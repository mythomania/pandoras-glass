-- A working copy of a folder in a Subversion repository.
--
--   svn_repository({ tools, program, place, folder, login, branches }) -> a repository.Repository. program: svn, as linux.commands opens it. place: where
--     to run it, with write access, and folder: the same as a folder.Folder. It's the outermost of the working copy. login: who the server is to know
--     the user as, if it asks. branches: { main = "trunk", folder = "branches" }: the folders in the repository that are the main branch and that has the
--     others, as Subversion itself has only folders; nil: there are no branches then
--
-- The versions are on the server, and nowhere else: what is saved is there for all at once, the server says who the author is, and everything but
-- list_unsaved has to reach it. If others have saved since, nothing can be saved before take_in_what_others_saved. The folder is always at one
-- version as a whole. What isn't noted yet is noted by list_unsaved, as with "svn add" and "svn delete". The content of a link begins with "link " in a
-- version. Properties go along, but aren't told. The history of a branch goes on in that of where it came from.
local commands = require("commands.process_runner")
local files_of = require("repositories.files")
local folders = require("folders.folder")
local keeping = require("repositories.repository_implementation")
local places = require("commands.path_capabilities")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.command_queue")
local svn = require("commands.made.svn")
local rfc3339 = require("services.rfc3339")
local words = require("commands.argument_list")
local xml = require("net.xml")

--: Layout = { main = String, folder = String }
--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, folder = folders.Folder, login = Optional(results.Credentials), branches = Optional(Layout) }
--: local Steps = results.OperationSequence
-- root: the address of the repository. at: the folder in it that this one is of, "" or as "/trunk", as in an address
--: Info = { root = String, at = String, revision = Number }
--: Status = { path = String, what = String, has_conflict = Boolean }
--: Clash = { left = Set(String), going = List(String) }
--: Logged = { found = keeping.Found, revision = Number }

-- For an address. "@" is what comes before a revision.
local function encoded(path)
	--: is(path, String)
	--: returns(String)
	return (path:gsub("[^%w%-._~/!$&'()*+,;=:@]", function(c)
		--: is(c, String)
		return ("%%%02X"):format(c:byte() or 0)
	end))
end
local function decoded(path)
	--: is(path, String)
	--: returns(String)
	return (path:gsub("%%(%x%x)", function(c)
		--: is(c, String)
		return string.char(tonumber(c, 16) or 0)
	end))
end
-- A version is a folder in the repository, as in an address, and a revision.
local function id_of(at, revision)
	--: is(at, String)
	--: is(revision, Number)
	--: returns(String)
	return ("%s@%d"):format(at, revision)
end
local function parts_of(id)
	--: is(id, String)
	--: returns(String, Number)
	local at, revision = id:match("^(.*)@(%d+)$")
	return at or "", tonumber(revision or "") or 0
end
-- Of the folder: nothing in it is taken for an option or a revision.
local function here(path)
	--: is(path, String)
	--: returns(words.Argument)
	return words.create_raw_argument("./" .. path .. "@")
end
local function text_in(element, name)
	--: is(element, Optional(xml.XmlElement))
	--: is(name, String)
	--: returns(String)
	local child = element and xml.find_child_element(element, name)
	return child and xml.get_text_content(child) or ""
end

return function(options)
	--: is(options, Options)
	local folder, login, layout = options.folder, options.login, options.branches
	local runner = running.new({ event_loop = options.tools, program = options.program, working_directory = options.place, environment = {}, is_busy_message = function(said)
		-- svn_error_codes.h: SVN_ERR_WC_LOCKED
		return said:find("E155004", 1, true) ~= nil
	end })
	local function ask(steps, call, is_change, fail, next_)
		--: is(steps, Steps)
		--: is(call, words.Call)
		--: is(is_change, Boolean)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		local all = { words.create_raw_argument("--non-interactive"), words.create_raw_argument("--no-auth-cache") }
		--: is(all, List(words.Argument))
		-- Others can see the words of a command.
		if login then all[#all + 1], all[#all + 2] = words.create_raw_argument("--username=" .. login.user_name), words.create_raw_argument("--password-from-stdin") end
		local first = { table.remove(call.arguments, 1) or "" }
		local with = words.create_call(call.program, first, all)
		for _, one in ipairs(call.arguments) do with.arguments[#with.arguments + 1] = one end
		running.ask(runner, steps, with, { has_side_effects = is_change, input = login and login.password .. "\n" or nil, network = true }, fail, function(output) next_(output) end)
	end
	-- arguments: after the name of the command
	local function call(name, arguments)
		--: is(name, String)
		--: is(arguments, List(words.Argument))
		--: returns(words.Call)
		return words.create_call("svn", { name }, arguments)
	end
	local function read(steps, what, fail, next_)
		--: is(steps, Steps)
		--: is(what, words.Call)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ xml.XmlElement }, {}))
		--: returns()
		ask(steps, what, false, fail, function(output)
			local element, why = xml.parse(output)
			if element then next_(element) else fail(results.failed("svn told something else than XML: " .. (why or ""))) end
		end)
	end
	local function run(steps, what, fail, next_)
		--: is(steps, Steps)
		--: is(what, words.Call)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		ask(steps, what, true, fail, function() next_() end)
	end

	local function info(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Info }, {}))
		--: returns()
		read(steps, svn.info.call({ svn.info.xml(), svn.info.text(".") }), fail, function(told)
			local entry = xml.find_child_element(told, "entry")
			local root = text_in(entry and xml.find_child_element(entry, "repository"), "root")
			local revision = tonumber(entry and entry.attributes.revision or "")
			if root == "" or not revision then return fail(results.failed("svn told something else than what this folder is of")) end
			next_({ root = root, at = text_in(entry, "relative-url"):gsub("^%^", ""):gsub("/$", ""), revision = revision })
		end)
	end
	local root = nil
	--: is(root, Optional(String))
	-- next_(the address of what is at `path` in a version, or of its folder if that is nil)
	local function address(steps, id, path, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(path, Optional(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		local at, revision = parts_of(id)
		local function known(own)
			--: is(own, String)
			--: returns()
			next_(("%s%s%s@%d"):format(own, at, path and "/" .. encoded(path) or "", revision))
		end
		if root then return known(root) end
		info(steps, fail, function(now)
			root = now.root
			known(now.root)
		end)
	end
	-- The versions of the folder of `id`, the newest first, from that revision on.
	local function log(steps, id, count, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(count, Optional(Number))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Logged) }, {}))
		--: returns()
		local at, revision = parts_of(id)
		if revision == 0 then return next_({}) end
		address(steps, id, nil, fail, function(url)
			local arguments = { words.create_raw_argument("--xml"), words.create_raw_argument("--verbose"), words.create_raw_argument(("--revision=%d:0"):format(revision)), words.create_raw_argument(url) }
			if count then arguments[#arguments + 1] = words.create_raw_argument(("--limit=%d"):format(count)) end
			read(steps, call("log", arguments), fail, function(told)
				local all, place = {}, decoded(at)
				--: is(all, List(Logged))
				for _, entry in ipairs(xml.get_child_elements(told, "logentry")) do
					local own = tonumber(entry.attributes.revision or "") or 0
					if own > 0 then all[#all + 1] = { revision = own, found = { id = id_of(encoded(place), own), description = text_in(entry, "msg"), author_name = text_in(entry, "author"), saved_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(text_in(entry, "date")) or 0 } } end
					-- Before it was copied to where it is, it was somewhere else.
					local paths, longest, from = xml.find_child_element(entry, "paths"), "", nil
					--: is(from, Optional(String))
					for _, one in ipairs(paths and xml.get_child_elements(paths, "path") or {}) do
						local path, source = xml.get_text_content(one), one.attributes["copyfrom-path"]
						if source and #path > #longest and (place == path or place:sub(1, #path + 1) == path .. "/") then longest, from = path, source end
					end
					if from then place = from .. place:sub(#longest + 1) end
				end
				next_(all)
			end)
		end)
	end
	-- next_(the id of the newest version that is in the folder, or "")
	local function current(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String, Info }, {}))
		--: returns()
		info(steps, fail, function(now) log(steps, id_of(now.at, now.revision), 1, fail, function(all)
			next_(all[1] and all[1].found.id or "", now)
		end) end)
	end
	local function files(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(String) }, {}))
		--: returns()
		if id == "" then return next_({}) end
		address(steps, id, nil, fail, function(url)
			read(steps, call("list", { words.create_raw_argument("--xml"), words.create_raw_argument("--recursive"), words.create_raw_argument(url) }), fail, function(told)
				local all, list = {}, xml.find_child_element(told, "list")
				--: is(all, List(String))
				for _, entry in ipairs(list and xml.get_child_elements(list, "entry") or {}) do if entry.attributes.kind == "file" then all[#all + 1] = text_in(entry, "name") end end
				next_(all)
			end)
		end)
	end

	local function read_status(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Status) }, {}))
		--: returns()
		read(steps, svn.status.call({ svn.status.xml(), svn.status.text(".") }), fail, function(told)
			local all, target = {}, xml.find_child_element(told, "target")
			--: is(all, List(Status))
			for _, entry in ipairs(target and xml.get_child_elements(target, "entry") or {}) do
				local status = xml.find_child_element(entry, "wc-status")
				local what = status and status.attributes.item or ""
				-- An "external" is of another repository.
				if status and what ~= "external" then
					all[#all + 1] = { path = (entry.attributes.path or ""):gsub("^%./", ""), what = what, has_conflict = what == "conflicted" or status.attributes.props == "conflicted" or status.attributes["tree-conflicted"] == "true" }
				end
			end
			next_(all)
		end)
	end
	-- Lets svn note what is new, gone, or something else than it was; next_(all that isn't saved, folders too)
	local function note(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Status) }, {}))
		--: returns()
		read_status(steps, fail, function(all)
			local gone, is_new, back, left = {}, false, {}, {}
			--: is(gone, List(String)); is(back, List(String)); is(left, List(String))
			for _, one in ipairs(all) do
				-- svn notes nothing beside a conflict. It's done once there is none.
				if one.has_conflict then return next_(all) end
				-- What is below a folder goes with it.
				local last = gone[#gone]
				if one.what == "missing" or one.what == "obstructed" then
					if not last or one.path:sub(1, #last + 1) ~= last .. "/" then gone[#gone + 1] = one.path end
				end
				if one.what == "unversioned" or one.what == "obstructed" then is_new = true end
				if one.what == "deleted" then left[#left + 1] = one.path end
			end
			local function add()
				if #gone == 0 and not is_new then return next_(all) end
				local arguments = { words.create_raw_argument("--force"), words.create_raw_argument("--quiet"), words.create_raw_argument(".") }
				for _, path in ipairs(back) do arguments[#arguments + 1] = here(path) end
				run(steps, call("add", arguments), fail, function() read_status(steps, fail, next_) end)
			end
			local function go_on()
				--: returns()
				local path = table.remove(left)
				if path then
					-- Noted as gone, and there again.
					return files_of.find_entry(steps, folder, path, fail, function(entry)
						if entry then back[#back + 1], is_new = path, true end
						go_on()
					end)
				end
				if #gone == 0 then return add() end
				local arguments = { words.create_raw_argument("--keep-local"), words.create_raw_argument("--quiet"), words.create_raw_argument("--force") }
				for _, one in ipairs(gone) do arguments[#arguments + 1] = here(one) end
				run(steps, call("delete", arguments), fail, add)
			end
			go_on()
		end)
	end
	local function unsaved(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(keeping.Differing) }, {}))
		--: returns()
		note(steps, fail, function(status)
			local function sort_out(before)
				--: is(before, List(String))
				--: returns()
				local all, left, was_there, seen = {}, {}, {}, {}
				--: is(all, List(keeping.Differing)); is(left, List(Status)); is(was_there, Set(String)); is(seen, Set(String))
				for _, path in ipairs(before) do was_there[path] = true end
				for i, one in ipairs(status) do
					left[#status + 1 - i] = one
					seen[one.path] = true
				end
				local function go_on()
					--: returns()
					local one = table.remove(left)
					if not one then return next_(all) end
					if one.path == "." or one.path == "" then return go_on() end
					files_of.find_entry(steps, folder, one.path, fail, function(entry)
						local is_there, was = false, was_there[one.path] == true
						if entry then if entry.discriminator == "folder" then is_there = false else is_there = true end end
						if one.what == "modified" or one.what == "conflicted" then was = is_there or was end
						if is_there or was then all[#all + 1] = { path = one.path, was_there = was, is_there = is_there } end
						-- Of a folder that is gone, only itself is told.
						if one.what == "deleted" then
							for _, path in ipairs(before) do
								if path:sub(1, #one.path + 1) == one.path .. "/" and not seen[path] then
									seen[path], all[#all + 1] = true, { path = path, was_there = true, is_there = false }
								end
							end
						end
						go_on()
					end)
				end
				go_on()
			end
			for _, one in ipairs(status) do
				-- Folders are told like files, so it has to be asked what was a file.
				if one.what ~= "modified" and one.what ~= "added" then return current(steps, fail, function(id) files(steps, id, fail, sort_out) end) end
			end
			sort_out({})
		end)
	end
	-- Fails if somebody has saved since: what was in the folder would be saved together with something that nobody here has seen.
	local function unless_behind(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Info }, {}))
		--: returns()
		info(steps, fail, function(now)
			read(steps, call("info", { words.create_raw_argument("--xml"), words.create_raw_argument(now.root .. now.at .. "@HEAD") }), fail, function(told)
				local entry = xml.find_child_element(told, "entry")
				local commit = entry and xml.find_child_element(entry, "commit")
				if (tonumber(commit and commit.attributes.revision or "") or 0) > now.revision then return fail(results.failed("others have saved since, which has to be taken in first")) end
				next_(now)
			end)
		end)
	end
	local function update(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		run(steps, call("update", { words.create_raw_argument("--accept=postpone"), words.create_raw_argument("--quiet"), words.create_raw_argument(".") }), fail, next_)
	end
	-- Whether a merge is to be finished, of which all is settled. svn can't tell that from other changes.
	local is_merging = false
	-- Folders with a conflict, as one side has removed them: the files in them that somebody has to decide about, and those that go with the folder.
	local clashes = {}
	--: is(clashes, Map(String, Clash))
	-- paths: nil for all
	local function commit(steps, description, paths, fail, next_)
		--: is(steps, Steps)
		--: is(description, String)
		--: is(paths, Optional(List(String)))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		-- An own message can look like the name of a file.
		local arguments = { words.create_raw_argument("--quiet"), words.create_raw_argument("--force-log"), words.create_raw_argument("--encoding=UTF-8"), words.create_raw_argument("--message=" .. description) }
		if paths then arguments[#arguments + 1] = words.create_raw_argument("--depth=empty") end
		for _, path in ipairs(paths or {}) do arguments[#arguments + 1] = here(path) end
		if not paths then arguments[#arguments + 1] = words.create_raw_argument(".") end
		run(steps, call("commit", arguments), fail, function()
			is_merging = false
			update(steps, function(trouble) fail({ discriminator = "unclear", error_message = "it was saved, but: " .. results.error_message_from_result(trouble) }) end, next_)
		end)
	end
	-- Only when nothing that somebody has made isn't saved: then all that is different comes from what is taken back.
	local function revert(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		is_merging, clashes = false, {}
		run(steps, call("revert", { words.create_raw_argument("--recursive"), words.create_raw_argument("--remove-added"), words.create_raw_argument("--quiet"), words.create_raw_argument(".") }), fail, next_)
	end

	local function differing(steps, before, after, fail, next_)
		--: is(steps, Steps)
		--: is(before, String)
		--: is(after, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(keeping.Differing) }, {}))
		--: returns()
		address(steps, before, nil, fail, function(old) address(steps, after, nil, fail, function(new)
			read(steps, call("diff", { words.create_raw_argument("--summarize"), words.create_raw_argument("--xml"), words.create_raw_argument("--old=" .. old), words.create_raw_argument("--new=" .. new) }), fail, function(told)
				local all, by_path, paths = {}, {}, xml.find_child_element(told, "paths")
				--: is(all, List(keeping.Differing)); is(by_path, Map(String, keeping.Differing))
				local up = old:gsub("@%d+$", "") .. "/"
				for _, one in ipairs(paths and xml.get_child_elements(paths, "path") or {}) do
					local text, item = xml.get_text_content(one), one.attributes.item
					if one.attributes.kind == "file" and text:sub(1, #up) == up then
						local path = decoded(text:sub(#up + 1))
						local own = by_path[path]
						-- A file in the place of another is told as both.
						if own then own.was_there, own.is_there = true, true else
							own = { path = path, was_there = item ~= "added", is_there = item ~= "deleted" }
							--: is(own, keeping.Differing)
							by_path[path], all[#all + 1] = own, own
						end
					end
				end
				next_(all)
			end)
		end) end)
	end

	-- The conflicts at `path`; next_(whether they're from a merge, and them).
	local function read_conflict(steps, path, id, fail, next_)
		--: is(steps, Steps)
		--: is(path, String)
		--: is(id, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Boolean, List(keeping.OpenConflict) }, {}))
		--: returns()
		read(steps, call("info", { words.create_raw_argument("--xml"), here(path) }), fail, function(told)
			local entry = xml.find_child_element(told, "entry")
			local own = { path = path, before = nil, ours = nil, theirs = nil }
			--: is(own, keeping.OpenConflict)
			local is_merge, unsaved_file, is_folder = true, "", false
			for _, conflict in ipairs(entry and xml.get_child_elements(entry) or {}) do
				if conflict.name == "conflict" or conflict.name == "tree-conflict" then
					is_merge = is_merge and conflict.attributes.operation == "merge"
					unsaved_file = text_in(conflict, "prev-wc-file")
					for _, version in ipairs(xml.get_child_elements(conflict, "version")) do
						local there, revision = version.attributes["path-in-repos"] or "", tonumber(version.attributes.revision or "")
						is_folder = is_folder or version.attributes.kind == "dir"
						if revision then
							local side = { id = id_of(encoded(#there > #path and "/" .. there:sub(1, #there - #path - 1) or ""), revision), path = path }
							--: is(side, keeping.Side)
							if version.attributes.side == "source-left" then own.before = side else own.theirs = side end
						end
					end
				end
			end
			local up = text_in(entry and xml.find_child_element(entry, "wc-info"), "wcroot-abspath") .. "/"
			if not is_merge and unsaved_file:sub(1, #up) == up then
				-- What wasn't saved is in no version, only in a file beside it, until it's settled.
				own.ours = { id = nil, path = unsaved_file:sub(#up + 1) }
				return next_(is_merge, { own })
			end
			local before, theirs = own.before and own.before.id or "", own.theirs and own.theirs.id or ""
			-- What of these is there is what the versions say, as svn tells the place of what is gone, too.
			files(steps, id, fail, function(ours_all) files(steps, before, fail, function(before_all) files(steps, theirs, fail, function(theirs_all)
				local function side(all, version, at)
					--: is(all, List(String))
					--: is(version, String)
					--: is(at, String)
					--: returns(Optional(keeping.Side))
					for _, one in ipairs(all) do if one == at then return { id = version, path = at } end end
					return nil
				end
				local function conflict_at(at)
					--: is(at, String)
					--: returns(keeping.OpenConflict)
					return { path = at, before = side(before_all, before, at), ours = side(ours_all, id, at), theirs = side(theirs_all, theirs, at) }
				end
				if not is_folder then
					local one = conflict_at(path)
					if is_merge then return next_(true, { one }) end
					-- The folder is at the newer version already, but the file is as somebody here has made it.
					return files_of.find_entry(steps, folder, path, fail, function(entry)
						one.ours = entry and { id = nil, path = path } or nil
						next_(false, { one })
					end)
				end
				local clash, found = clashes[path], {}
				--: is(found, List(keeping.OpenConflict))
				local function tell(now_known)
					--: is(now_known, Clash)
					--: returns()
					for at in pairs(now_known.left) do
						local one = conflict_at(at)
						if not is_merge then one.ours = one.ours and { id = nil, path = at } or nil end
						found[#found + 1] = one
					end
					table.sort(found, function(a, b) return a.path < b.path end)
					next_(is_merge, found)
				end
				if clash then return tell(clash) end
				differing(steps, before, id, fail, function(changed) read_status(steps, fail, function(status)
					local own_clash, is_changed = { left = {}, going = {} }, {}
					--: is(own_clash, Clash); is(is_changed, Set(String))
					local function mark(at)
						--: is(at, String)
						--: returns()
						if at:sub(1, #path + 1) == path .. "/" then is_changed[at], own_clash.left[at] = true, true end
					end
					for _, one in ipairs(changed) do mark(one.path) end
					if not is_merge then for _, one in ipairs(status) do mark(one.path) end end
					for _, at in ipairs(ours_all) do
						if at:sub(1, #path + 1) == path .. "/" and not is_changed[at] and not side(theirs_all, theirs, at) then own_clash.going[#own_clash.going + 1] = at end
					end
					-- Somebody has to decide something, or it would stay open.
					if next(own_clash.left) == nil then
						for _, at in ipairs(own_clash.going) do own_clash.left[at] = true end
						own_clash.going = {}
						if next(own_clash.left) == nil then own_clash.left[path] = true end
					end
					clashes[path] = own_clash
					tell(own_clash)
				end) end)
			end) end) end)
		end)
	end
	local function open(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(keeping.OpenMerge) }, {}))
		--: returns()
		read_status(steps, fail, function(status)
			local left, conflicts, can_give_up = {}, {}, true
			--: is(left, List(String)); is(conflicts, List(keeping.OpenConflict))
			for i = #status, 1, -1 do
				local one = status[i]
				if one and one.has_conflict then left[#left + 1] = one.path end
			end
			if #left == 0 then
				-- Somebody else may have taken it back or saved it.
				is_merging, clashes = is_merging and #status > 0, {}
				return next_(is_merging and { conflicts = {}, can_give_up = false } or nil)
			end
			is_merging = true
			current(steps, fail, function(id)
				local function go_on()
					--: returns()
					local path = table.remove(left)
					if not path then return next_({ conflicts = conflicts, can_give_up = can_give_up }) end
					read_conflict(steps, path, id, fail, function(is_merge, found)
						can_give_up = can_give_up and is_merge
						for _, one in ipairs(found) do conflicts[#conflicts + 1] = one end
						go_on()
					end)
				end
				go_on()
			end)
		end)
	end
	local function has_conflicts(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Boolean, List(Status) }, {}))
		--: returns()
		read_status(steps, fail, function(status)
			local is_any = false
			for _, one in ipairs(status) do is_any = is_any or one.has_conflict end
			next_(is_any, status)
		end)
	end

	local function settle(steps, path, content, fail, next_)
		--: is(steps, Steps)
		--: is(path, String)
		--: is(content, Optional(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local function put(also)
			--: is(also, List(String))
			--: returns()
			local function go_on()
				--: returns()
				local gone = table.remove(also)
				if gone then return files_of.set(steps, folder, gone, nil, fail, go_on) end
				files_of.set(steps, folder, path, content, fail, next_)
			end
			go_on()
		end
		read_status(steps, fail, function(status)
			for _, one in ipairs(status) do
				local at = one.path
				local clash = clashes[at]
				if one.has_conflict and (at == path or clash and clash.left[path]) then
					local function resolve(going)
						--: is(going, List(String))
						--: returns()
						run(steps, call("resolve", { words.create_raw_argument("--accept=working"), words.create_raw_argument("--quiet"), here(at) }), fail, function() put(going) end)
					end
					if not clash then return resolve({}) end
					clash.left[path] = nil
					if next(clash.left) ~= nil then return files_of.set(steps, folder, path, content, fail, next_) end
					clashes[at] = nil
					return resolve(clash.going)
				end
			end
			put({})
		end)
	end

	local function branches_of(own)
		--: is(own, Layout)
		--: returns(keeping.Branches)
		local function place_of(name)
			--: is(name, String)
			--: returns(String)
			return "/" .. encoded(name == own.main:match("[^/]*$") and own.main or own.folder .. "/" .. name)
		end
		-- next_(the address of a branch and the folder here)
		local function url_of(steps, name, fail, next_)
			--: is(steps, Steps)
			--: is(name, String)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ String, Info }, {}))
			--: returns()
			info(steps, fail, function(now) next_(now.root .. place_of(name), now) end)
		end
		local function list(steps, fail, next_)
			--: is(steps, Steps)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ List(keeping.FoundBranch) }, {}))
			--: returns()
			info(steps, fail, function(now)
				local all = {}
				--: is(all, List(keeping.FoundBranch))
				local function add(name, entry)
					--: is(name, String)
					--: is(entry, xml.XmlElement)
					--: returns()
					local at, commit = place_of(name), xml.find_child_element(entry, "commit")
					local revision = tonumber(commit and commit.attributes.revision or "")
					all[#all + 1] = { name = name, newest = revision and id_of(at, revision) or nil, is_current = now.at == at, is_own = true }
				end
				read(steps, call("info", { words.create_raw_argument("--xml"), words.create_raw_argument(now.root .. "/" .. encoded(own.main) .. "@HEAD") }), fail, function(main)
					local entry = xml.find_child_element(main, "entry")
					if entry then add(own.main:match("[^/]*$") or own.main, entry) end
					read(steps, call("list", { words.create_raw_argument("--xml"), words.create_raw_argument(now.root .. "/" .. encoded(own.folder) .. "@HEAD") }), function(trouble)
						-- svn_error_codes.h: SVN_ERR_FS_NOT_FOUND, as before the first branch.
						if results.error_message_from_result(trouble):find("W160013", 1, true) then next_(all) else fail(trouble) end
					end, function(told)
						local found = xml.find_child_element(told, "list")
						for _, one in ipairs(found and xml.get_child_elements(found, "entry") or {}) do if one.attributes.kind == "dir" then add(text_in(one, "name"), one) end end
						next_(all)
					end)
				end)
			end)
		end
		return { list = list, add = function(steps, name, fail, next_)
			if name:find("/", 1, true) or name == own.main:match("[^/]*$") then return fail(results.failed("no branch can be called " .. name .. " here")) end
			url_of(steps, name, fail, function(url, now)
				run(steps, call("copy", { words.create_raw_argument("--parents"), words.create_raw_argument("--quiet"), words.create_raw_argument("--message=The branch " .. name), words.create_raw_argument(("%s%s@%d"):format(now.root, now.at, now.revision)), words.create_raw_argument(url .. "@") }), fail, next_)
			end)
		end, switch = function(steps, name, fail, next_)
			url_of(steps, name, fail, function(url) run(steps, call("switch", { words.create_raw_argument("--quiet"), words.create_raw_argument("--accept=postpone"), words.create_raw_argument(url .. "@HEAD"), words.create_raw_argument(".") }), fail, next_) end)
		end, remove = function(steps, name, fail, next_)
			-- Its versions stay on the server, for whoever knows the revision.
			url_of(steps, name, fail, function(url, now)
				if now.at == place_of(name) then return fail(results.failed(name .. " is the current branch")) end
				if name == own.main:match("[^/]*$") then return fail(results.failed(name .. " is what the others came from")) end
				run(steps, call("delete", { words.create_raw_argument("--quiet"), words.create_raw_argument("--message=Without the branch " .. name), words.create_raw_argument(url .. "@") }), fail, next_)
			end)
		end, merge = function(steps, branch, description, fail, next_)
			unless_behind(steps, fail, function(now)
				local function back(trouble)
					--: is(trouble, results.ErrorResult)
					--: returns()
					revert(steps, function(other) fail({ discriminator = "unclear", error_message = results.error_message_from_result(trouble) .. "; and it can't be taken back: " .. results.error_message_from_result(other) }) end, function() fail(trouble) end)
				end
				run(steps, call("merge", { words.create_raw_argument("--accept=postpone"), words.create_raw_argument("--quiet"), words.create_raw_argument(now.root .. (branch.newest or "")), words.create_raw_argument(".") }), back, function() has_conflicts(steps, back, function(is_any, status)
					if is_any then
						is_merging = true
						return next_("conflicted")
					end
					local is_new = false
					for _, one in ipairs(status) do is_new = is_new or one.path ~= "." and one.path ~= "" end
					-- That it was looked at is noted at the folder itself.
					if not is_new then return revert(steps, fail, function() next_("nothing new") end) end
					commit(steps, description, nil, back, function() next_("merged") end)
				end) end)
			end)
		end }
	end

	return keeping({ runner = runner, folder = folder, is_seen_by_others = true }, {
		log = function(steps, from, count, fail, next_)
			local function told(id)
				--: is(id, String)
				--: returns()
				log(steps, id, count, fail, function(all)
					local found = {}
					--: is(found, List(keeping.Found))
					for i, one in ipairs(all) do found[i] = one.found end
					next_(found)
				end)
			end
			if from then told(from) else info(steps, fail, function(now) told(id_of(now.at, now.revision)) end) end
		end,
		unsaved = unsaved,
		files = files,
		content = function(steps, id, path, fail, next_)
			address(steps, id, path, fail, function(url) ask(steps, call("cat", { words.create_raw_argument(url) }), false, fail, next_) end)
		end,
		differing = differing,
		restore = function(steps, id, fail, next_)
			revert(steps, fail, function() current(steps, fail, function(now)
				if now == id then return next_() end
				address(steps, now, nil, fail, function(from) address(steps, id, nil, fail, function(to)
					run(steps, call("merge", { words.create_raw_argument("--ignore-ancestry"), words.create_raw_argument("--accept=postpone"), words.create_raw_argument("--quiet"), words.create_raw_argument(from), words.create_raw_argument(to), words.create_raw_argument(".") }), fail, next_)
				end) end)
			end) end)
		end,
		save = function(steps, description, paths, fail, next_)
			unless_behind(steps, fail, function()
				if not paths then return commit(steps, description, nil, fail, next_) end
				read_status(steps, fail, function(status) current(steps, fail, function(id) files(steps, id, fail, function(before)
					local above, chosen, all = {}, {}, {}
					--: is(above, Set(String)); is(chosen, Set(String)); is(all, List(String))
					for _, path in ipairs(paths) do
						chosen[path] = true
						local up = path:match("^(.*)/")
						while up do above[up], up = true, up:match("^(.*)/") end
					end
					for _, one in ipairs(status) do
						-- New folders have to go along with what is in them, and gone ones can only go as a whole.
						if chosen[one.path] or above[one.path] and one.what == "added" then all[#all + 1] = one.path end
						if above[one.path] and one.what == "deleted" then
							all[#all + 1] = one.path
							for _, path in ipairs(before) do
								if path:sub(1, #one.path + 1) == one.path .. "/" and not chosen[path] then return fail(results.failed(("%s is gone as a whole, and %s isn't chosen"):format(one.path, path))) end
							end
						end
					end
					commit(steps, description, all, fail, next_)
				end) end) end)
			end)
		end,
		has_lines = function() return true end,
		lines = function(steps, id, path, fail, next_)
			address(steps, id, path, fail, function(url)
				read(steps, call("blame", { words.create_raw_argument("--xml"), words.create_raw_argument("--force"), words.create_raw_argument(url) }), fail, function(told) ask(steps, call("cat", { words.create_raw_argument(url) }), false, fail, function(content)
					read(steps, call("log", { words.create_raw_argument("--xml"), words.create_raw_argument(url) }), fail, function(versions)
						local descriptions, texts, all = {}, {}, {}
						--: is(descriptions, Map(String, String)); is(texts, List(String)); is(all, List(repositories.Line))
						for _, one in ipairs(xml.get_child_elements(versions, "logentry")) do descriptions[one.attributes.revision or ""] = text_in(one, "msg"):match("^[^\n]*") end
						for line in (content:gsub("\n$", "") .. "\n"):gmatch("([^\n]*)\n") do texts[#texts + 1] = line end
						local target = xml.find_child_element(told, "target")
						for i, entry in ipairs(target and xml.get_child_elements(target, "entry") or {}) do
							local by = xml.find_child_element(entry, "commit")
							all[i] = { text = texts[i] or "", author_name = text_in(by, "author"), saved_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(text_in(by, "date")) or 0, description = by and descriptions[by.attributes.revision or ""] or "" }
						end
						next_(all)
					end)
				end) end)
			end)
		end,
		take_in = function(steps, fail, next_)
			current(steps, fail, function(before) update(steps, fail, function() has_conflicts(steps, fail, function(is_any)
				if is_any then
					is_merging = true
					return next_("conflicted")
				end
				current(steps, fail, function(after) next_(after == before and "nothing new" or "merged") end)
			end) end) end)
		end,
		merges = { open = open, settle = settle, finish = function(steps, description, fail, next_) note(steps, fail, function() commit(steps, description, nil, fail, next_) end) end, give_up = revert },
		branches = layout and branches_of(layout) or nil,
	})
end
