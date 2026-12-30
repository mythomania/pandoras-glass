-- A folder that git keeps the versions of.
--
--   git_repository({ tools, program, place, folder, author, ssh }) -> a repository.Repository. program: git, as linux.commands opens it. place: where to
--     run it, with write access, and folder: the same as a folder.Folder. It's the outermost of the repository. author: { name, address }
--     ssh: for sources that are reached with SSH (git_login.over_ssh), or nil
--
-- What is staged and what isn't is all the same here: a version has everything, or what is chosen. Hooks and signing are as the repository has them set
-- up. Of a merge only the side that this folder was on is told, with the merge itself as one version. save_some and save_parts leave a file called
-- pdog-index beside git's own index.
local commands = require("commands.process_runner")
local files_of = require("repositories.files")
local folders = require("folders.folder")
local git = require("commands.made.git")
local git_login = require("repositories.git_login")
local keeping = require("repositories.repository_implementation")
local places = require("commands.path_capabilities")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.command_queue")
local words = require("commands.argument_list")

--: Author = { name = String, address = String }
--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, folder = folders.Folder, author = Author, ssh = Optional(git_login.Ssh) }
--: local Steps = results.OperationSequence

-- The folder that git runs in, which is all files.
local ALL = "."
local FORMAT = "tformat:%H%x00%an%x00%at%x00%B"
local NO_FILE = "000000"
-- Sides of a conflict are kept under this and the id of their content, as they needn't be in any version.
local CONTENT = "content "

local function split(text)
	--: is(text, String)
	--: returns(List(String))
	local all = {}
	--: is(all, List(String))
	for one in text:gmatch("([^%z]*)%z") do all[#all + 1] = one end
	return all
end
-- For what reads lists that way.
local function joined(paths)
	--: is(paths, List(String))
	--: returns(String)
	return #paths > 0 and table.concat(paths, "\0") .. "\0" or ""
end
local function versions(output)
	--: is(output, String)
	--: returns(List(keeping.Found))
	local fields, found = split(output), {}
	--: is(found, List(keeping.Found))
	for i = 1, #fields - 3, 4 do
		found[#found + 1] = { id = fields[i] or "", author_name = fields[i + 1] or "", saved_at_unix_seconds = tonumber(fields[i + 2] or "") or 0, description = fields[i + 3] or "" }
	end
	return found
end

return function(options)
	--: is(options, Options)
	local author, folder = options.author, options.folder
	local environment = git_login.over_ssh(options.ssh)
	for _, one in ipairs({
		"GIT_AUTHOR_NAME=" .. author.name, "GIT_AUTHOR_EMAIL=" .. author.address, "GIT_COMMITTER_NAME=" .. author.name, "GIT_COMMITTER_EMAIL=" .. author.address,
		"GIT_TERMINAL_PROMPT=0", "GIT_EDITOR=true", "GIT_OPTIONAL_LOCKS=0", "GIT_LITERAL_PATHSPECS=1" }) do environment[#environment + 1] = one end
	local runner = running.new({ event_loop = options.tools, program = options.program, working_directory = options.place, is_busy_message = function(said) return said:find("%.lock': File exists") ~= nil end, environment = environment })
	local function look(steps, call, fail, next_)
		--: is(steps, Steps)
		--: is(call, words.Call)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		running.run_read_only(runner, steps, call, fail, next_)
	end
	local function run(steps, call, fail, next_)
		--: is(steps, Steps)
		--: is(call, words.Call)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		running.run(runner, steps, call, fail, function() next_() end)
	end
	-- next_("" before the first commit)
	local function head(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		look(steps, git.status.call({ git.status.porcelain("v2"), git.status.branch(), git.status.untracked_files("no") }), fail, function(state)
			next_(state:match("# branch%.oid (%x+)") or "")
		end)
	end
	-- next_(the lines of ls-files for what a merge, or something like it, has left open)
	local function unmerged(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(String) }, {}))
		--: returns()
		look(steps, git.ls_files.call({ git.ls_files.unmerged(), git.ls_files.z() }), fail, function(output) next_(split(output)) end)
	end
	-- To save would take the marks of a conflict for what was meant. Not only merges leave them, but also "git stash pop" and the like.
	local function unless_unmerged(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		unmerged(steps, fail, function(left)
			if left[1] then return fail(results.failed((left[1]:match("\t(.*)") or "a file") .. " has conflicts")) end
			next_()
		end)
	end
	local function commit(description)
		--: is(description, String)
		--: returns(words.Call)
		return git.commit.call({ git.commit.quiet(), git.commit.cleanup("verbatim"), git.commit.message(description) })
	end

	-- Saves only these parts: in an index of its own, as the usual one can't have a path without all that is below it, or a file only in part.
	local function save_parts(steps, description, parts, fail, next_)
		--: is(steps, Steps)
		--: is(description, String)
		--: is(parts, List(keeping.Part))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local gone, there, contents, paths = {}, {}, {}, {}
		--: is(gone, List(String)); is(there, List(String)); is(contents, List(keeping.Part)); is(paths, List(String))
		local left = {}
		--: is(left, List(keeping.Part))
		for i, part in ipairs(parts) do left[#parts + 1 - i], paths[i] = part, part.path end
		local function save(index)
			--: is(index, String)
			--: returns()
			local environment = { "GIT_INDEX_FILE=" .. index }
			local function own(call, input, go_on)
				--: is(call, words.Call)
				--: is(input, Optional(String))
				--: is(go_on, Function({ String }, {}))
				--: returns()
				running.ask(runner, steps, call, { has_side_effects = true, input = input, environment = environment }, fail, function(output) go_on(output) end)
			end
			local update = git.update_index
			local function finish()
				own(commit(description), nil, function()
					local reset = git.reset
					running.ask(runner, steps, reset.call({ reset.quiet(), reset.raw("--pathspec-from-file=-"), reset.pathspec_file_nul() }), { has_side_effects = true, input = joined(paths) }, function(trouble)
						fail({ discriminator = "unclear", error_message = "it was saved, but: " .. results.error_message_from_result(trouble) })
					end, function() next_() end)
				end)
			end
			local function put_contents()
				--: returns()
				local part = table.remove(contents)
				local content = part and part.content
				if not part or not content then return finish() end
				-- As a program or a link, if it is one.
				own(git.ls_files.call({ git.ls_files.stage(), git.ls_files.z(), git.ls_files.raw("--"), git.ls_files.raw(part.path) }), nil, function(listed)
					local mode = "100644"
					for _, line in ipairs(split(listed)) do if line:match("\t(.*)") == part.path then mode = line:match("^%d+") or mode end end
					own(git.hash_object.call({ git.hash_object.w(), git.hash_object.stdin(), git.hash_object.raw("--path=" .. part.path) }), content, function(id)
						own(update.call({ update.add(), update.replace(), update.z(), update.index_info() }), ("%s %s\t%s\0"):format(mode, id:match("%x+") or "", part.path), put_contents)
					end)
				end)
			end
			head(steps, fail, function(current)
				own(git.read_tree.call({ current == "" and git.read_tree.empty() or git.read_tree.text(current) }), nil, function()
					own(update.call({ update.force_remove(), update.z(), update.stdin() }), joined(gone), function()
						own(update.call({ update.add(), update.replace(), update.z(), update.stdin() }), joined(there), put_contents)
					end)
				end)
			end)
		end
		local function sort_out()
			--: returns()
			local part = table.remove(left)
			if not part then return look(steps, git.rev_parse.call({ git.rev_parse.absolute_git_dir() }), fail, function(directory) save((directory:gsub("\n$", "")) .. "/pdog-index") end) end
			if part.content then contents[#contents + 1] = part end
			files_of.find_entry(steps, folder, part.path, fail, function(entry)
				local is_there = false
				if entry then if entry.discriminator == "folder" then is_there = false else is_there = true end end
				if is_there then there[#there + 1] = part.path elseif not part.content then gone[#gone + 1] = part.path end
				sort_out()
			end)
		end
		unless_unmerged(steps, fail, sort_out)
	end

	local function list_branches(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(keeping.FoundBranch) }, {}))
		--: returns()
		look(steps, git.for_each_ref.call({ git.for_each_ref.format("%(refname)%00%(objectname)%00%(HEAD)%00%(symref)%00"), git.for_each_ref.text("refs/heads"), git.for_each_ref.text("refs/remotes") }), fail, function(output)
			local all, fields = {}, split(output)
			--: is(all, List(keeping.FoundBranch))
			for i = 1, #fields - 3, 4 do
				-- "origin/HEAD" is another name for one of the others.
				local where, name = (fields[i] or ""):match("^\n?refs/(%w+)/(.*)$")
				if where and name and fields[i + 3] == "" then all[#all + 1] = { name = name, newest = fields[i + 1], is_current = fields[i + 2] == "*", is_own = where == "heads" } end
			end
			next_(all)
		end)
	end
	-- next_(how many branches and names have this version among theirs)
	local function count_with(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Number }, {}))
		--: returns()
		look(steps, git.for_each_ref.call({ git.for_each_ref.format("%(refname)"), git.for_each_ref.contains(id) }), fail, function(output)
			local _, count = output:gsub("[^\n]+", "")
			next_(count)
		end)
	end
	local function has_open_merge(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Boolean }, {}))
		--: returns()
		look(steps, git.rev_parse.call({ git.rev_parse.verify(), git.rev_parse.quiet(), git.rev_parse.text("MERGE_HEAD") }), function(trouble)
			if trouble.discriminator == "failed" then next_(false) else fail(trouble) end
		end, function() next_(true) end)
	end
	local function open(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(keeping.OpenMerge) }, {}))
		--: returns()
		has_open_merge(steps, fail, function(is_open)
			if not is_open then return next_(nil) end
			unmerged(steps, fail, function(lines)
				local conflicts, by_path = {}, {}
				--: is(conflicts, List(keeping.OpenConflict)); is(by_path, Map(String, keeping.OpenConflict))
				for _, line in ipairs(lines) do
					local id, stage, path = line:match("^%d+ (%x+) (%d)\t(.*)$")
					if id and path then
						local known = by_path[path]
						local one = known or { path = path, before = nil, ours = nil, theirs = nil }
						--: is(one, keeping.OpenConflict)
						local side = { id = CONTENT .. id, path = path }
						--: is(side, keeping.Side)
						if stage == "1" then one.before = side elseif stage == "2" then one.ours = side else one.theirs = side end
						if not known then by_path[path], conflicts[#conflicts + 1] = one, one end
					end
				end
				next_({ conflicts = conflicts, can_give_up = true })
			end)
		end)
	end

	local function list_sources(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(repositories.NewSource) }, {}))
		--: returns()
		look(steps, git.remote.call({ git.remote.verbose() }), fail, function(output)
			local all = {}
			--: is(all, List(repositories.NewSource))
			for name, address in output:gmatch("([^\t\n]+)\t([^\n]*) %(fetch%)") do all[#all + 1] = { name = name, address = address } end
			next_(all)
		end)
	end
	return keeping({ runner = runner, folder = folder, is_seen_by_others = false }, {
		log = function(steps, from, count, fail, next_)
			local function log(id)
				--: is(id, String)
				-- Before the first commit there is no HEAD, and log would fail.
				if id == "" then return next_({}) end
				look(steps, git.log.call({ git.log.first_parent(), git.log.max_count(count), git.log.z(), git.log.format(FORMAT), git.log.text(id) }), fail, function(output) next_(versions(output)) end)
			end
			if from then log(from) else head(steps, fail, log) end
		end,
		unsaved = function(steps, fail, next_)
			look(steps, git.status.call({ git.status.porcelain("v2"), git.status.z(), git.status.no_renames(), git.status.untracked_files("all") }), fail, function(output)
				local all, by_path = {}, {}
				--: is(all, List(keeping.Differing)); is(by_path, Map(String, keeping.Differing))
				for _, line in ipairs(split(output)) do
					local before, after, path = line:match("^1 %S+ %S+ (%d+) %d+ (%d+) %x+ %x+ (.*)$")
					if not path then before, after, path = line:match("^u %S+ %S+ %d+ (%d+) %d+ (%d+) %x+ %x+ %x+ (.*)$") end
					if not path then before, after, path = NO_FILE, "", line:match("^%? (.*)$") end
					if path then
						local one = by_path[path]
						-- Staged as gone, and there again.
						if one then one.is_there = true else
							one = { path = path, was_there = before ~= NO_FILE, is_there = after ~= NO_FILE }
							--: is(one, keeping.Differing)
							by_path[path] = one
							if one.was_there or one.is_there then all[#all + 1] = one end
						end
					end
				end
				next_(all)
			end)
		end,
		files = function(steps, id, fail, next_)
			look(steps, git.ls_tree.call({ git.ls_tree.r(), git.ls_tree.z(), git.ls_tree.name_only(), git.ls_tree.full_tree(), git.ls_tree.text(id) }), fail, function(output) next_(split(output)) end)
		end,
		content = function(steps, id, path, fail, next_)
			look(steps, git.cat_file.call({ git.cat_file.text("blob"), git.cat_file.text(id:sub(1, #CONTENT) == CONTENT and id:sub(#CONTENT + 1) or id .. ":" .. path) }), fail, next_)
		end,
		differing = function(steps, before, after, fail, next_)
			look(steps, git.diff_tree.call({ git.diff_tree.r(), git.diff_tree.z(), git.diff_tree.no_renames(), git.diff_tree.name_status(), git.diff_tree.text(before), git.diff_tree.text(after) }), fail, function(output)
				local all, fields = {}, split(output)
				--: is(all, List(keeping.Differing))
				for i = 1, #fields - 1, 2 do all[#all + 1] = { path = fields[i + 1] or "", was_there = fields[i] ~= "A", is_there = fields[i] ~= "D" } end
				next_(all)
			end)
		end,
		restore = function(steps, id, fail, next_)
			run(steps, git.restore.call({ git.restore.source(id), git.restore.staged(), git.restore.worktree(), git.restore.text(ALL) }), fail, next_)
		end,
		save = function(steps, description, paths, fail, next_)
			if paths then
				local parts = {}
				--: is(parts, List(keeping.Part))
				for i, path in ipairs(paths) do parts[i] = { path = path, content = nil } end
				return save_parts(steps, description, parts, fail, next_)
			end
			unless_unmerged(steps, fail, function() run(steps, git.add.call({ git.add.all(), git.add.text(ALL) }), fail, function() run(steps, commit(description), fail, next_) end) end)
		end,
		save_parts = save_parts,
		has_lines = function(id) return id:sub(1, #CONTENT) ~= CONTENT end,
		lines = function(steps, id, path, fail, next_)
			look(steps, git.blame.call({ git.blame.line_porcelain(), git.blame.text(id), git.blame.raw("--"), git.blame.raw(path) }), fail, function(output)
				local all, author_name, at, description = {}, "", 0, ""
				--: is(all, List(repositories.Line))
				for line in output:gmatch("([^\n]*)\n?") do
					--: is(line, String)
					if line:sub(1, 1) == "\t" then all[#all + 1] = { text = line:sub(2), author_name = author_name, saved_at_unix_seconds = at, description = description } end
					author_name, at, description = line:match("^author (.*)$") or author_name, tonumber(line:match("^author%-time (%d+)$") or "") or at, line:match("^summary (.*)$") or description
				end
				next_(all)
			end)
		end,
		names = { list = function(steps, fail, next_)
			look(steps, git.for_each_ref.call({ git.for_each_ref.format("%(refname)%00%(objecttype)%00%(objectname)%00%(*objecttype)%00%(*objectname)%00"), git.for_each_ref.text("refs/tags") }), fail, function(output)
				local fields, found, ids, id_of = split(output), {}, {}, {}
				--: is(found, List(keeping.FoundName)); is(ids, List(String)); is(id_of, Map(String, String))
				local named = {}
				--: is(named, List(String))
				for i = 1, #fields - 4, 5 do
					local name = (fields[i] or ""):match("^\n?refs/tags/(.*)$")
					local id = fields[i + 1] == "commit" and fields[i + 2] or fields[i + 3] == "commit" and fields[i + 4] or nil
					if name and id then named[#named + 1], ids[#ids + 1], id_of[name] = name, id, id end
				end
				if #ids == 0 then return next_({}) end
				running.ask(runner, steps, git.log.call({ git.log.no_walk(nil), git.log.z(), git.log.format(FORMAT), git.log.stdin() }), { has_side_effects = false, input = table.concat(ids, "\n") .. "\n" }, fail, function(log)
					local by_id = {}
					--: is(by_id, Map(String, keeping.Found))
					for _, one in ipairs(versions(log)) do by_id[one.id] = one end
					for _, name in ipairs(named) do
						local one = by_id[id_of[name] or ""]
						if one then found[#found + 1] = { name = name, found = one } end
					end
					next_(found)
				end)
			end)
		end, add = function(steps, id, name, fail, next_) run(steps, git.tag.call({ git.tag.no_sign(), git.tag.text(name), git.tag.text(id) }), fail, next_) end,
			remove = function(steps, name, fail, next_) run(steps, git.tag.call({ git.tag.delete(), git.tag.text(name) }), fail, next_) end },
		branches = { list = list_branches, add = function(steps, name, fail, next_) run(steps, git.branch.call({ git.branch.no_track(), git.branch.text(name) }), fail, next_) end,
			switch = function(steps, name, fail, next_)
				head(steps, fail, function(current) count_with(steps, current, fail, function(count)
					if count == 0 then return fail(results.failed("the newest version here is in no branch, and would be lost")) end
					run(steps, git.switch.call({ git.switch.quiet(), git.switch.no_guess(), git.switch.text(name) }), fail, next_)
				end) end)
			end, remove = function(steps, name, fail, next_)
				count_with(steps, "refs/heads/" .. name, fail, function(count)
					if count < 2 then return fail(results.failed(name .. " has versions that are nowhere else")) end
					run(steps, git.branch.call({ git.branch.delete(), git.branch.force(), git.branch.text(name) }), fail, next_)
				end)
			end, merge = function(steps, branch, description, fail, next_)
				local merge = git.merge
				head(steps, fail, function(before)
					run(steps, merge.call({ merge.no_edit(), merge.commit(), merge.no_squash(), merge.cleanup("verbatim"), merge.raw("--message=" .. description), merge.text(branch.newest or "") }), function(trouble)
						if trouble.discriminator ~= "failed" then return fail(trouble) end
						has_open_merge(steps, fail, function(is_open) if is_open then next_("conflicted") else fail(trouble) end end)
					end, function() head(steps, fail, function(after) next_(after == before and "nothing new" or "merged") end) end)
				end)
			end },
		merges = { open = open, settle = function(steps, path, content, fail, next_)
				local rm = git.rm
				if not content then return run(steps, rm.call({ rm.quiet(), rm.force(), rm.ignore_unmatch(), rm.raw("--"), rm.raw(path) }), fail, next_) end
				files_of.set(steps, folder, path, content, fail, function() run(steps, git.add.call({ git.add.force(), git.add.raw("--"), git.add.raw(path) }), fail, next_) end)
			end, finish = function(steps, description, fail, next_) run(steps, commit(description), fail, next_) end,
			give_up = function(steps, fail, next_) run(steps, git.merge.call({ git.merge.abort() }), fail, next_) end },
		sources = { list = list_sources, add = function(steps, source, fail, next_)
			run(steps, git.remote.call({ git.remote.text("add"), git.remote.text(source.name), git.remote.text(source.address) }), fail, function() next_(source) end)
		end, remove = function(steps, name, fail, next_) run(steps, git.remote.call({ git.remote.text("remove"), git.remote.text(name) }), fail, next_) end, get = function(steps, source, login, fail, next_)
			git_login.ask(runner, steps, git.fetch.call({ git.fetch.quiet(), git.fetch.no_recurse_submodules(), git.fetch.text(source.name) }), source, login, fail, next_)
		end, send = function(steps, source, login, fail, next_)
			list_branches(steps, fail, function(all)
				for _, one in ipairs(all) do
					if one.is_current then return git_login.ask(runner, steps, git.push.call({ git.push.quiet(), git.push.text(source.name), git.push.text("refs/heads/" .. one.name .. ":refs/heads/" .. one.name) }), source, login, fail, next_) end
				end
				fail(results.failed("no branch is the current one"))
			end)
		end },
	})
end
