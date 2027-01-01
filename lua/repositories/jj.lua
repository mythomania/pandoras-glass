-- A folder that Jujutsu keeps the versions of.
--
--   jj_repository({ tools, program, place, folder, author, git_path, ssh }) -> a repository.Repository. The options are those of repositories.git, but for
--     program: jj. git_path: where git is, which jj needs to reach others; nil: there are no sources then
--
-- jj sees each change of a file as soon as it is run. So a version is what it calls a commit with a new one begun after it, and what isn't saved is
-- what is in that new one. It has no current branch, only bookmarks that stay where they are. Here one of them is the current one and goes along with
-- what is saved: the one that switch_to was last called of, which is kept as pdog.branch in jj's settings of the repository, as long as it's at
-- the newest version, or else the only one that is there. There may be none.
local commands = require("commands.process_runner")
local files_of = require("repositories.files")
local folders = require("folders.folder")
local git_login = require("repositories.git_login")
local jj = require("commands.made.jj")
local json = require("web.json")
local keeping = require("repositories.repository_implementation")
local places = require("commands.path_capabilities")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.command_queue")
local schema = require("net.json_schema")
local rfc3339 = require("services.rfc3339")
local words = require("commands.argument_list")

--: Author = { name = String, address = String }
--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, folder = folders.Folder, author = Author, git_path = Optional(String), ssh = Optional(git_login.Ssh) }
--: local Steps = results.OperationSequence
--: Bookmark = { name = String, source = Optional(String), id = Optional(String) }
-- What was last done, which can be more than one operation of jj: the operation before it and the last of it, and what the current branch was.
--: Done = { before = String, after = String, branch = String }

local CURRENT = "pdog.branch"
-- What it was kept as until the program's name changed. It's only read, and the next switch writes the other one.
local EARLIER_CURRENT = "everything.branch"

local function split(text)
	--: is(text, String)
	--: returns(List(String))
	local all = {}
	--: is(all, List(String))
	for one in text:gmatch("([^%z]*)%z") do all[#all + 1] = one end
	return all
end
-- Each line as JSON's fields; nil if one isn't.
local function read_lines(output)
	--: is(output, String)
	--: returns(Optional(List(schema.Fields)))
	local all = {}
	--: is(all, List(schema.Fields))
	for line in output:gmatch("[^\n]+") do
		--: is(line, String)
		local fields = schema.fields_from_json((json.parse(line)))
		if not fields then return nil end
		all[#all + 1] = fields
	end
	return all
end
-- In the language that jj has for sets of files, and in its settings.
local function quoted(text)
	--: is(text, String)
	--: returns(String)
	return '"' .. text:gsub('[\\"]', "\\%0") .. '"'
end
local function file(path)
	--: is(path, String)
	--: returns(String)
	return "root-file:" .. quoted(path)
end
local function exact(name)
	--: is(name, String)
	--: returns(String)
	return "exact:" .. quoted(name)
end

return function(options)
	--: is(options, Options)
	local folder = options.folder
	local environment = git_login.over_ssh(options.ssh)
	for _, one in ipairs({ "JJ_USER=" .. options.author.name, "JJ_EMAIL=" .. options.author.address, "JJ_EDITOR=true", "GIT_TERMINAL_PROMPT=0" }) do environment[#environment + 1] = one end
	local runner = running.new({ event_loop = options.tools, program = options.program, working_directory = options.place, is_busy_message = function() return false end,
		environment = environment })
	-- With the words that all commands of jj have in common.
	local function common(call)
		--: is(call, words.Call)
		--: returns(words.Call)
		local all = { words.create_raw_argument("--no-pager"), words.create_raw_argument("--color=never") }
		--: is(all, List(words.Argument))
		local git_path = options.git_path
		if git_path then all[#all + 1] = words.create_raw_argument("--config=git.executable-path=" .. quoted(git_path)) end
		local with = words.create_call(call.program, call.arguments, all)
		for _, place in ipairs(call.path_capabilities) do with.path_capabilities[#with.path_capabilities + 1] = place end
		return with
	end
	local function look(steps, call, fail, next_)
		--: is(steps, Steps)
		--: is(call, words.Call)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		running.run_read_only(runner, steps, common(call), fail, next_)
	end
	local function run(steps, call, fail, next_)
		--: is(steps, Steps)
		--: is(call, words.Call)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		running.run(runner, steps, common(call), fail, function() next_() end)
	end
	local function ids_of(steps, revisions, fail, next_)
		--: is(steps, Steps)
		--: is(revisions, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(String) }, {}))
		--: returns()
		look(steps, jj.log.call({ jj.log.no_graph(), jj.log.revision(revisions), jj.log.template('commit_id ++ "\\0"') }), fail, function(output) next_(split(output)) end)
	end
	local function log(steps, revisions, count, fail, next_)
		--: is(steps, Steps)
		--: is(revisions, String)
		--: is(count, Optional(Number))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(keeping.Found) }, {}))
		--: returns()
		look(steps, jj.log.call({ jj.log.no_graph(), jj.log.raw(count and ("--limit=%d"):format(count) or "--no-graph"), jj.log.revision(revisions), jj.log.template('json(self) ++ "\\n"') }), fail, function(output)
			local found, all = {}, read_lines(output)
			--: is(found, List(keeping.Found))
			for i, fields in ipairs(all or {}) do
				local author, id = schema.fields_from_json(fields.author), schema.text_from_json(fields.commit_id)
				if not author or not id then return fail(results.failed("jj told something else than its log")) end
				found[i] = { id = id, author_name = schema.text_from_json(author.name) or "", saved_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(schema.text_from_json(author.timestamp) or "") or 0, description = schema.text_from_json(fields.description) or "" }
			end
			if not all then return fail(results.failed("jj told something else than its log")) end
			next_(found)
		end)
	end
	local function files(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(String) }, {}))
		--: returns()
		look(steps, jj.file_list.call({ jj.file_list.revision(id), jj.file_list.template('path ++ "\\0"') }), fail, function(output) next_(split(output)) end)
	end
	-- before, after: nil for what isn't saved
	local function differing(steps, before, after, fail, next_)
		--: is(steps, Steps)
		--: is(before, Optional(String))
		--: is(after, Optional(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(keeping.Differing) }, {}))
		--: returns()
		local diff = jj.diff
		local which = { diff.template('if(status == "renamed", "removed\\0" ++ source.path() ++ "\\0added\\0", status ++ "\\0") ++ path ++ "\\0"') }
		if before and after then which[2], which[3] = diff.from(before), diff.to(after) end
		look(steps, diff.call(which), fail, function(output)
			local all, fields = {}, split(output)
			--: is(all, List(keeping.Differing))
			for i = 1, #fields - 1, 2 do
				local is_new = fields[i] == "added" or fields[i] == "copied"
				all[#all + 1] = { path = fields[i + 1] or "", was_there = not is_new, is_there = fields[i] ~= "removed" }
			end
			next_(all)
		end)
	end

	-- Bookmarks, here and as they were in the sources. id: nil if it's in more than one place, after two have moved it.
	local function list_bookmarks(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Bookmark) }, {}))
		--: returns()
		look(steps, jj.bookmark_list.call({ jj.bookmark_list.all_remotes(), jj.bookmark_list.template('json(self) ++ "\\n"') }), fail, function(output)
			local found, all = {}, read_lines(output)
			--: is(found, List(Bookmark))
			for _, fields in ipairs(all or {}) do
				local name, source, targets = schema.text_from_json(fields.name), schema.text_from_json(fields.remote), schema.items_from_json(fields.target)
				-- jj's own copy for git, and those that are gone.
				if name and targets and source ~= "git" and #targets > 0 then found[#found + 1] = { name = name, source = source, id = #targets == 1 and schema.text_from_json(targets[1]) or nil } end
			end
			if not all then return fail(results.failed("jj told something else than its bookmarks")) end
			next_(found)
		end)
	end
	-- next_(what is kept as the current one). "": none, as somebody said so; nil: nobody has said anything.
	local function kept(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(String) }, {}))
		--: returns()
		local function read(name, told)
			--: is(name, String); is(told, Function({ Optional(String) }, {}))
			--: returns()
			look(steps, jj.config_list.call({ jj.config_list.repo(), jj.config_list.template("value"), jj.config_list.text(name) }), fail, function(output)
				local value = json.parse(output)
				told(type(value) == "string" and value or nil)
			end)
		end
		read(CURRENT, function(value) if value then next_(value) else read(EARLIER_CURRENT, next_) end end)

	end
	local function keep(steps, name, fail, next_)
		--: is(steps, Steps)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		run(steps, jj.config_set.call({ jj.config_set.repo(), jj.config_set.text(CURRENT), jj.config_set.text(quoted(name)) }), fail, next_)
	end
	-- next_(all bookmarks, the name of the current one or "", the newest version or "")
	local function where(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Bookmark), String, String }, {}))
		--: returns()
		ids_of(steps, "first_parent(@) ~ root()", fail, function(ids) list_bookmarks(steps, fail, function(all) kept(steps, fail, function(name)
			local newest = ids[1] or ""
			local here = {}
			--: is(here, List(String))
			for _, one in ipairs(all) do
				if not one.source and one.id == newest then
					if one.name == name then return next_(all, one.name, newest) end
					here[#here + 1] = one.name
				end
			end
			next_(all, name ~= "" and #here == 1 and here[1] or "", newest)
		end) end) end)
	end

	local last = nil
	--: is(last, Optional(Done))
	local function operation(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		local list = jj.operation_log
		look(steps, list.call({ list.no_graph(), list.raw("--limit=1"), list.template("id") }), fail, next_)
	end
	-- do_it(fail, next, the current branch), as one thing that undo takes back. If it fails, what was done of it is taken back at once.
	local function as_one(steps, fail, next_, do_it)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: is(do_it, Function({ Function({ results.ErrorResult }, {}), Function({}, {}), String }, {}))
		--: returns()
		where(steps, fail, function(_, branch) operation(steps, fail, function(before)
			do_it(function(trouble)
				if trouble.discriminator == "unclear" then return fail(trouble) end
				run(steps, jj.operation_restore.call({ jj.operation_restore.text(before) }), function(other) fail({ discriminator = "unclear", error_message = results.error_message_from_result(trouble) .. "; and it can't be taken back: " .. results.error_message_from_result(other) }) end, function() fail(trouble) end)
			end, function()
				local function noted(after)
					--: is(after, Optional(String))
					--: returns()
					last = after and { before = before, after = after, branch = branch } or nil
					next_()
				end
				operation(steps, function() noted(nil) end, noted)
			end, branch)
		end) end)
	end
	-- Lets the current branch go along with what was saved.
	local function go_along(steps, branch, fail, next_)
		--: is(steps, Steps)
		--: is(branch, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		if branch == "" then return next_() end
		run(steps, jj.bookmark_set.call({ jj.bookmark_set.revision("@-"), jj.bookmark_set.text(quoted(branch)) }), fail, next_)
	end
	local function commit(steps, description, paths, branch, fail, next_)
		--: is(steps, Steps)
		--: is(description, String)
		--: is(paths, Optional(List(String)))
		--: is(branch, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		-- In one word, as jj doesn't take a value of its own that begins with "-".
		local all = { jj.commit.raw("--message=" .. description) }
		for _, path in ipairs(paths or {}) do all[#all + 1] = jj.commit.text(file(path)) end
		run(steps, jj.commit.call(all), fail, function() go_along(steps, branch, fail, next_) end)
	end

	-- Of a merge, what isn't saved has more than one version before it: nothing else is what makes it one.
	local function open(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(keeping.OpenMerge) }, {}))
		--: returns()
		ids_of(steps, "@-", fail, function(parents)
			if #parents < 2 then return next_(nil) end
			ids_of(steps, "first_parent(@)", fail, function(first)
				local ours, theirs = first[1] or "", ""
				for _, id in ipairs(parents) do if id ~= ours then theirs = id end end
				ids_of(steps, ("fork_point(%s | %s)"):format(ours, theirs), fail, function(before)
					look(steps, jj.log.call({ jj.log.no_graph(), jj.log.revision("@"), jj.log.template('self.conflicted_files().map(|f| f.path() ++ "\\0").join("")') }), fail, function(output)
						local paths, conflicts, sides = split(output), {}, { before[1] or "", ours, theirs }
						--: is(conflicts, List(keeping.OpenConflict))
						for i, path in ipairs(paths) do conflicts[i] = { path = path, before = nil, ours = nil, theirs = nil } end
						if #paths == 0 then return next_({ conflicts = {}, can_give_up = true }) end
						local function look_at(i)
							--: is(i, Number)
							--: returns()
							local id = sides[i]
							if not id then return next_({ conflicts = conflicts, can_give_up = true }) end
							files(steps, id, fail, function(there)
								local has = {}
								--: is(has, Set(String))
								for _, path in ipairs(there) do has[path] = true end
								for _, one in ipairs(conflicts) do
									if has[one.path] then
										local side = { id = id, path = one.path }
										--: is(side, keeping.Side)
										if i == 1 then one.before = side elseif i == 2 then one.ours = side else one.theirs = side end
									end
								end
								look_at(i + 1)
							end)
						end
						look_at(1)
					end)
				end)
			end)
		end)
	end
	local function merge(steps, theirs, description, fail, next_)
		--: is(steps, Steps)
		--: is(theirs, String)
		--: is(description, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ keeping.Became }, {}))
		--: returns()
		ids_of(steps, theirs .. " & ::@-", fail, function(known)
			if #known > 0 then return next_("nothing new") end
			-- Only what isn't in theirs keeps it from being the newest version as it is.
			ids_of(steps, ("(@- ~ root()) ~ ::%s"):format(theirs), fail, function(own)
				local function done(became)
					--: is(became, keeping.Became)
					--: returns(Function({}, {}))
					return function() next_(became) end
				end
				if #own == 0 then
					return as_one(steps, fail, done("merged"), function(failed, go_on, branch)
						run(steps, jj.new.call({ jj.new.text(theirs) }), failed, function() go_along(steps, branch, failed, go_on) end)
					end)
				end
				local is_open = false
				as_one(steps, fail, function() next_(is_open and "conflicted" or "merged") end, function(failed, go_on, branch)
					run(steps, jj.new.call({ jj.new.text("@-"), jj.new.text(theirs) }), failed, function() open(steps, failed, function(now)
						if now and #now.conflicts > 0 then
							is_open = true
							return go_on()
						end
						commit(steps, description, nil, branch, failed, go_on)
					end) end)
				end)
			end)
		end)
	end

	local function list_sources(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(repositories.NewSource) }, {}))
		--: returns()
		look(steps, jj.git_remote_list.call({}), fail, function(output)
			local all = {}
			--: is(all, List(repositories.NewSource))
			for name, address in output:gmatch("(%S+) ([^\n]+)") do all[#all + 1] = { name = name, address = address } end
			next_(all)
		end)
	end
	-- For a call that may need a login.
	local function reach(steps, call, source, login, fail, next_)
		--: is(steps, Steps)
		--: is(call, words.Call)
		--: is(source, repositories.NewSource)
		--: is(login, Optional(results.Credentials))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(String) }, {}))
		--: returns()
		git_login.ask(runner, steps, common(call), source, login, fail, next_)
	end
	-- jj moves a bookmark of our own along with the one it's for in a source. Nothing here is to change by getting versions, so they're put back.
	local function put_back(steps, before, fail, next_)
		--: is(steps, Steps)
		--: is(before, List(Bookmark))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		list_bookmarks(steps, fail, function(after)
			local own, left = {}, {}
			--: is(own, Map(String, Bookmark)); is(left, List(Bookmark))
			for _, one in ipairs(after) do if not one.source then own[one.name] = one end end
			for _, one in ipairs(before) do
				local now = own[one.name]
				if not one.source and one.id and (not now or now.id ~= one.id) then left[#left + 1] = one end
			end
			local function go_on()
				--: returns()
				local one = table.remove(left)
				local id = one and one.id
				if not one or not id then return next_() end
				run(steps, jj.bookmark_set.call({ jj.bookmark_set.allow_backwards(), jj.bookmark_set.revision(id), jj.bookmark_set.text(quoted(one.name)) }), fail, go_on)
			end
			go_on()
		end)
	end
	local sources = { list = list_sources, add = function(steps, source, fail, next_)
		run(steps, jj.git_remote_add.call({ jj.git_remote_add.text(source.name), jj.git_remote_add.text(source.address) }), fail, function() next_(source) end)
	end, remove = function(steps, name, fail, next_) run(steps, jj.git_remote_remove.call({ jj.git_remote_remove.text(name) }), fail, next_) end, get = function(steps, source, login, fail, next_)
		list_bookmarks(steps, fail, function(before)
			reach(steps, jj.git_fetch.call({ jj.git_fetch.remote(exact(source.name)) }), source, login, fail, function(for_what)
				if for_what then return next_(for_what) end
				put_back(steps, before, fail, function() next_(nil) end)
			end)
		end)
	end, send = function(steps, source, login, fail, next_)
		where(steps, fail, function(all, branch, newest)
			if branch == "" then return fail(results.failed("no branch is the current one")) end
			local function push()
				reach(steps, jj.git_push.call({ jj.git_push.remote(source.name), jj.git_push.bookmark(exact(branch)) }), source, login, fail, next_)
			end
			for _, one in ipairs(all) do
				if one.source == source.name and one.name == branch then
					local theirs = one.id
					if not theirs then return fail(results.failed(branch .. " is in more than one place there")) end
					-- jj would take away what is only there.
					return ids_of(steps, ("%s ~ ::%s"):format(theirs, newest), fail, function(unknown)
						if #unknown > 0 then return fail(results.failed(source.name .. " has versions that aren't here")) end
						local track = jj.bookmark_track
						run(steps, track.call({ track.remote(exact(source.name)), track.text(exact(branch)) }), fail, push)
					end)
				end
			end
			push()
		end)
	end }
	--: is(sources, keeping.Sources)

	-- The branch and the operation before it, while a version is brought back: that and the saving after it are one thing.
	local restored = nil
	--: is(restored, Optional(String))

	return keeping({ runner = runner, folder = folder, is_seen_by_others = false }, {
		log = function(steps, from, count, fail, next_) log(steps, "first_ancestors(" .. (from or "first_parent(@)") .. ") ~ root()", count, fail, next_) end,
		unsaved = function(steps, fail, next_) differing(steps, nil, nil, fail, next_) end,
		files = files,
		content = function(steps, id, path, fail, next_)
			look(steps, jj.file_show.call({ jj.file_show.revision(id), jj.file_show.text(file(path)) }), fail, next_)
		end,
		differing = differing,
		restore = function(steps, id, fail, next_)
			operation(steps, fail, function(before)
				restored = before
				run(steps, jj.restore.call({ jj.restore.from(id) }), fail, next_)
			end)
		end,
		save = function(steps, description, paths, fail, next_)
			local before = restored
			restored = nil
			as_one(steps, fail, function()
				if before and last then last.before = before end
				next_()
			end, function(failed, go_on, branch) commit(steps, description, paths, branch, failed, go_on) end)
		end,
		has_lines = function() return true end,
		lines = function(steps, id, path, fail, next_)
			local annotate = jj.file_annotate
			look(steps, annotate.call({ annotate.revision(id), annotate.template('json(commit.author()) ++ "\\n" ++ json(commit.description().first_line()) ++ "\\n" ++ json(content) ++ "\\n"'), annotate.text(path) }), fail, function(output)
				local all, parts = {}, {}
				--: is(all, List(repositories.Line)); is(parts, List(String))
				for part in output:gmatch("[^\n]+") do parts[#parts + 1] = part end
				for i = 1, #parts - 2, 3 do
					local author, description, content = schema.fields_from_json((json.parse(parts[i] or ""))), schema.text_from_json((json.parse(parts[i + 1] or ""))), json.parse(parts[i + 2] or "")
					if not author then return fail(results.failed("jj told something else than who wrote the lines")) end
					local text = schema.text_from_json(content) or ""
					-- It tells bytes, each as a number.
					for _, byte in ipairs(schema.items_from_json(content) or {}) do text = text .. string.char(schema.number_from_json(byte) or 0) end
					all[#all + 1] = { text = text:gsub("\n$", ""), author_name = schema.text_from_json(author.name) or "", saved_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(schema.text_from_json(author.timestamp) or "") or 0, description = description or "" }
				end
				next_(all)
			end)
		end,
		undo = function(steps, fail, next_)
			local done = last
			last = nil
			local list = jj.operation_log
			look(steps, list.call({ list.no_graph(), list.raw("--limit=1000"), list.template('id ++ " " ++ snapshot ++ "\\n"') }), fail, function(output)
				-- jj notes each look at changed files as an operation too, which isn't what somebody did.
				local newest, before, is_first = nil, nil, true
				--: is(newest, Optional(String)); is(before, Optional(String))
				for id, is_look in output:gmatch("(%x+) (%a+)") do
					if newest then
						before = id
						break
					end
					if is_look == "false" then newest = id else is_first = false end
				end
				if done and done.after == newest then
					return run(steps, jj.operation_restore.call({ jj.operation_restore.text(done.before) }), fail, function() keep(steps, done.branch, fail, next_) end)
				end
				-- jj's own goes on further back each time.
				if is_first then return run(steps, jj.undo.call({}), fail, next_) end
				if not before then return fail(results.failed("nothing was done yet")) end
				run(steps, jj.operation_restore.call({ jj.operation_restore.text(before) }), fail, next_)
			end)
		end,
		names = { list = function(steps, fail, next_)
			look(steps, jj.tag_list.call({ jj.tag_list.template('json(self) ++ "\\n"') }), fail, function(output)
				local all, ids, names = read_lines(output), {}, {}
				--: is(ids, List(String)); is(names, List(String))
				for _, fields in ipairs(all or {}) do
					local name, target = schema.text_from_json(fields.name), schema.items_from_json(fields.target)
					local id = target and #target == 1 and schema.text_from_json(target[1])
					if name and id and not schema.text_from_json(fields.remote) then names[#names + 1], ids[#ids + 1] = name, id end
				end
				if not all then return fail(results.failed("jj told something else than its tags")) end
				if #ids == 0 then return next_({}) end
				log(steps, table.concat(ids, " | "), nil, fail, function(versions)
					local found, by_id = {}, {}
					--: is(found, List(keeping.FoundName)); is(by_id, Map(String, keeping.Found))
					for _, one in ipairs(versions) do by_id[one.id] = one end
					for i, name in ipairs(names) do
						local one = by_id[ids[i] or ""]
						if one then found[#found + 1] = { name = name, found = one } end
					end
					next_(found)
				end)
			end)
		end, add = function(steps, id, name, fail, next_)
			as_one(steps, fail, next_, function(failed, go_on) run(steps, jj.tag_set.call({ jj.tag_set.revision(id), jj.tag_set.text(quoted(name)) }), failed, go_on) end)
		end, remove = function(steps, name, fail, next_)
			as_one(steps, fail, next_, function(failed, go_on) run(steps, jj.tag_delete.call({ jj.tag_delete.text(exact(name)) }), failed, go_on) end)
		end },
		branches = { list = function(steps, fail, next_)
			where(steps, fail, function(found, current)
				local all = {}
				--: is(all, List(keeping.FoundBranch))
				for i, one in ipairs(found) do
					local source = one.source
					all[i] = { name = source and source .. "/" .. one.name or one.name, newest = one.id, is_current = not source and one.name == current, is_own = not source }
				end
				next_(all)
			end)
		end, add = function(steps, name, fail, next_)
			as_one(steps, fail, next_, function(failed, go_on, branch)
				-- The new one is at the same place. Whichever was the current one stays it, even if that was none.
				run(steps, jj.bookmark_create.call({ jj.bookmark_create.revision("@-"), jj.bookmark_create.text(quoted(name)) }), failed, function() keep(steps, branch, failed, go_on) end)
			end)
		end, switch = function(steps, name, fail, next_)
			as_one(steps, fail, next_, function(failed, go_on)
				run(steps, jj.new.call({ jj.new.text(quoted(name)) }), failed, function() keep(steps, name, failed, go_on) end)
			end)
		end, remove = function(steps, name, fail, next_)
			where(steps, fail, function(all, current)
				if name == current then return fail(results.failed(name .. " is the current branch")) end
				local id, others = "", { "@" }
				--: is(others, List(String))
				for _, one in ipairs(all) do
					local own = one.id
					if own and not one.source and one.name == name then id = own elseif own then others[#others + 1] = own end
				end
				if id == "" then return fail(results.failed("there is no branch called " .. name)) end
				ids_of(steps, ("%s ~ ::(%s)"):format(id, table.concat(others, " | ")), fail, function(only)
					if #only > 0 then return fail(results.failed(name .. " has versions that are nowhere else")) end
					as_one(steps, fail, next_, function(failed, go_on) run(steps, jj.bookmark_delete.call({ jj.bookmark_delete.text(exact(name)) }), failed, go_on) end)
				end)
			end)
		end, merge = function(steps, branch, description, fail, next_) merge(steps, branch.newest or "", description, fail, next_) end },
		merges = { open = open, settle = function(steps, path, content, fail, next_)
			files_of.set(steps, folder, path, content, fail, next_)
		end, finish = function(steps, description, fail, next_)
			as_one(steps, fail, next_, function(failed, go_on, branch) commit(steps, description, nil, branch, failed, go_on) end)
		end, give_up = function(steps, fail, next_)
			as_one(steps, fail, next_, function(failed, go_on) ids_of(steps, "@", failed, function(merged)
				run(steps, jj.new.call({ jj.new.text("first_parent(@)") }), failed, function() run(steps, jj.abandon.call({ jj.abandon.text(merged[1] or "") }), failed, go_on) end)
			end) end)
		end },
		sources = options.git_path and sources or nil,
	})
end
