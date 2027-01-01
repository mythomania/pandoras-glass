-- A folder that Pijul keeps the versions of.
--
--   pijul_repository({ tools, program, place, folder, identity, environment, gzip, tar }) -> a repository.Repository. program: pijul, as linux.commands opens it.
--     place: where to run it, with write access, and folder: the same as a folder.Folder. It's the outermost of the repository. identity: the name of
--     that whose versions these are, which Pijul has to know. environment: what Pijul needs for it, such as "SSH_AUTH_SOCK=..."
--     gzip, tar: these Formats, as Pijul only gives a version as a tar.gz
--
-- Pijul keeps changes, not versions: a version is the state after one of them, in one of its channels, which are the branches. It can't make the files as
-- they were in a state, but it can write an archive of it. So bring_back makes the files that differ through `folder`, and that can't make links or
-- programs: if one of them differs, it fails. A description comes back with one empty line after the first.
--
-- A merge takes the changes of the other channel in one by one, as they are, so there is no version for it, and its description isn't used. Conflicts are
-- part of the state then, until a version is saved that has none. Only the Repository that began the merge knows what it came from and can give it up.
-- Who wrote the lines can only be asked for in the newest version of a channel. A source is known by its address, its branches as "ADDRESS/CHANNEL", and
-- only the channel called like the current one is brought. What is new is noted as such by list_unsaved, as with "pijul add".
local commands = require("commands.process_runner")
local contents = require("files.file")
local files_of = require("repositories.files")
local folders = require("folders.folder")
local json = require("web.json")
local keeping = require("repositories.repository_implementation")
local insides = require("files.container_formats")
local pijul = require("commands.made.pijul")
local places = require("commands.path_capabilities")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.command_queue")
local schema = require("net.json_schema")
local rfc3339 = require("services.rfc3339")
local words = require("commands.argument_list")

--: Options = { tools = results.EventLoop, gzip = insides.ContainerFormat, tar = insides.ContainerFormat, program = commands.Program, place = places.PathCapability, folder = folders.Folder, identity = String, environment = List(String) }
--: local Steps = results.OperationSequence
-- content: of a link where it leads
--: Entry = { discriminator = OneOf("file", "link"), content = String, can_run = Boolean }
--: Files = Map(String, Entry)
--: Logged = { hash = String, state = String, found = keeping.Found, is_first = Boolean }
--: Status = { path = String, what = String }
--: Statuses = { channel = String, changes = List(Status), is_new = Boolean }
-- A merge that this Repository began: the state after it, what came in, and what has conflicts; is_in_text: whether that is marked in the file.
--: Clash = { path = String, is_in_text = Boolean }
--: Merging = { state = String, ours = Optional(String), theirs = Optional(String), hashes = List(String), clashes = List(Clash) }

local HIDDEN, ARCHIVE = ".pijul", "version-to-bring-back"
-- How many states are kept in memory, with all their files.
local MOST_STATES = 3

-- What the program needs to find a state again.
local function id_of(state, channel)
	--: is(state, String)
	--: is(channel, String)
	--: returns(String)
	return state .. " " .. channel
end
local function parts_of(id)
	--: is(id, String)
	--: returns(String, String)
	local state, channel = id:match("^(%S*) (.*)$")
	return state or "", channel or ""
end

return function(options)
	--: is(options, Options)
	local folder = options.folder
	local runner = running.new({ event_loop = options.tools, program = options.program, working_directory = options.place, is_busy_message = function() return false end, environment = options.environment })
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

	-- The files of the states that were read last, by id.
	local states, read_last = {}, {}
	--: is(states, Map(String, Files)); is(read_last, List(String))
	-- For bring_back: the newest state, and the one that is wanted.
	local newest, wanted = "", ""
	-- The state that has no conflicts for sure, so that not all files have to be looked through each time.
	local clean, merging, settled = nil, nil, {}
	--: is(clean, Optional(String)); is(merging, Optional(Merging)); is(settled, Set(String))
	-- The newest state of each channel, as far as it was looked at.
	local tips = {}
	--: is(tips, Map(String, String))

	-- The changes of a channel, the newest first, and the state after each. count: nil for all
	local function read_log(steps, channel, count, fail, next_)
		--: is(steps, Steps)
		--: is(channel, String)
		--: is(count, Optional(Number))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Logged) }, {}))
		--: returns()
		local list = pijul.log
		local arguments = { list.output_format("json"), list.state(), list.description(), list.raw("--channel=" .. channel) }
		if count then arguments[#arguments + 1] = list.raw(("--limit=%d"):format(count)) end
		look(steps, list.call(arguments), fail, function(output)
			local all = {}
			--: is(all, List(Logged))
			for i, one in ipairs(schema.items_from_json((json.parse(output))) or {}) do
				local fields = schema.fields_from_json(one)
				local state, hash, authors = schema.text_from_json(fields and fields.state), schema.text_from_json(fields and fields.hash), schema.items_from_json(fields and fields.authors) or {}
				if not fields or not state or not hash then return fail(results.failed("pijul told something else than its log")) end
				local first, more = schema.text_from_json(fields.message) or "", schema.text_from_json(fields.description) or ""
				all[i] = { hash = hash, state = state, is_first = #authors == 0 and first == "", found = { id = id_of(state, channel), author_name = (schema.text_from_json(authors[1]) or ""):gsub(" <[^<>]*>$", ""):gsub(" %(.*%)$", ""),
					description = first .. (more ~= "" and "\n\n" .. more or ""), saved_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(schema.text_from_json(fields.timestamp) or "") or 0 } }
			end
			if all[1] then tips[channel] = all[1].state end
			next_(all)
		end)
	end
	-- What differs from the newest state, folders too. is_new: whether something isn't noted yet.
	local function read_status(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Statuses }, {}))
		--: returns()
		look(steps, pijul.status.call({ pijul.status.output_format("json") }), fail, function(output)
			local fields = schema.fields_from_json((json.parse(output)))
			local changes, untracked, channel = schema.items_from_json(fields and fields.changes), schema.items_from_json(fields and fields.untracked), schema.text_from_json(fields and fields.channel)
			if not changes or not untracked or not channel then return fail(results.failed("pijul told something else than what has changed")) end
			local all = {}
			--: is(all, List(Status))
			for i, one in ipairs(changes) do
				local change = schema.fields_from_json(one)
				local path, whats = schema.text_from_json(change and change.path), {}
				--: is(whats, List(String))
				if not path then return fail(results.failed("pijul told something else than what has changed")) end
				for _, what in ipairs(schema.items_from_json(change and change.status) or {}) do whats[#whats + 1] = schema.text_from_json(what) or "" end
				all[i] = { path = path, what = table.concat(whats, " ") }
			end
			next_({ channel = channel, changes = all, is_new = #untracked > 0 })
		end)
	end
	local function add_all(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		run(steps, pijul.add.call({ pijul.add.recursive(), pijul.add.text(".") }), fail, next_)
	end
	-- next_(the id of the newest state, or "" in an empty repository)
	local function current(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		read_status(steps, fail, function(status) read_log(steps, status.channel, 1, fail, function(all)
			next_(all[1] and all[1].found.id or "")
		end) end)
	end

	-- All files of a tar.gz.
	local function unpack(steps, file, fail, next_)
		--: is(steps, Steps)
		--: is(file, contents.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Files }, {}))
		--: returns()
		local files = {}
		--: is(files, Files)
		local function walk(folder_there, prefix, done)
			--: is(folder_there, folders.Folder)
			--: is(prefix, String)
			--: is(done, Function({}, {}))
			--: returns()
			steps.set_current_operation(results.list_all_ignoring_data_losses(folder_there.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then return fail(listed) end
				local at = 0
				local function go_on()
					--: returns()
					at = at + 1
					local entry = listed.value[at]
					if not entry then return done() end
					local path = prefix .. entry.name
					if entry.discriminator == "folder" then return walk(entry, path .. "/", go_on)
					elseif entry.discriminator == "link" then files[path] = { discriminator = "link", content = entry.link_target, can_run = false }
					elseif entry.discriminator == "file" then
						local own = entry.file
						return steps.set_current_operation(own.read(function(content)
							if content.discriminator ~= "done" then return fail(content) end
							files[path] = { discriminator = "file", content = content.value, can_run = own.is_program == true }
							go_on()
						end))
					else return fail(results.failed(path .. " in the version isn't a file")) end
					go_on()
				end
				go_on()
			end))
		end
		steps.set_current_operation(options.gzip.read_inner_content(file, function(unpacked)
			if unpacked.discriminator ~= "done" then return fail(unpacked) end
			local content = unpacked.value
			if content.discriminator ~= "one content" then return fail(results.failed("the version isn't one content")) end
			steps.set_current_operation(options.tar.read_inner_content(content.file, function(inside)
				if inside.discriminator ~= "done" then return fail(inside) end
				local own = inside.value
				if own.discriminator ~= "folder" then return fail(results.failed("the version isn't a folder")) end
				-- What can't be shown would be taken away by bringing it back.
				if own.problems[1] then return fail(results.failed("the version can't be read: " .. own.problems[1])) end
				walk(own.folder, "", function() next_(files) end)
			end))
		end))
	end
	-- next_(all files of a state)
	local function read(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Files }, {}))
		--: returns()
		local known = states[id]
		if known then return next_(known) end
		local state, channel = parts_of(id)
		if state == "" then return next_({}) end
		local archive, name = pijul.archive, HIDDEN .. "/" .. ARCHIVE
		look(steps, archive.call({ archive.state(state), archive.raw("--channel=" .. channel), archive.o(name) }), fail, function()
			files_of.find_entry(steps, folder, name .. ".tar.gz", fail, function(written)
				if not written or written.discriminator ~= "file" then return fail(results.failed("pijul hasn't written the version")) end
				local remove = written.remove
				if not remove then return fail(results.failed("nothing can be removed from the folder")) end
				unpack(steps, written.file, fail, function(files)
					steps.set_current_operation(remove(function(removed)
						if removed.discriminator ~= "done" then return fail(removed) end
						states[id], read_last[#read_last + 1] = files, id
						if #read_last > MOST_STATES then states[table.remove(read_last, 1) or ""] = nil end
						next_(files)
					end))
				end)
			end)
		end)
	end
	-- What differs between two states, sorted.
	local function compare(before, after)
		--: is(before, Files)
		--: is(after, Files)
		--: returns(List(String))
		local paths = {}
		--: is(paths, List(String))
		for path, one in pairs(before) do
			local other = after[path]
			if not other or other.discriminator ~= one.discriminator or other.content ~= one.content or other.can_run ~= one.can_run then paths[#paths + 1] = path end
		end
		for path in pairs(after) do if not before[path] then paths[#paths + 1] = path end end
		table.sort(paths)
		return paths
	end
	-- Makes the files at these paths as they are in `files`, or takes them away.
	local function put(steps, paths, files, fail, next_)
		--: is(steps, Steps)
		--: is(paths, List(String))
		--: is(files, Files)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		-- Those that go are first, as a folder can take the place of a file.
		table.sort(paths, function(a, b)
			local is_gone, is_other_gone = files[a] == nil, files[b] == nil
			if is_gone ~= is_other_gone then return is_gone end
			return a < b
		end)
		local function go_on()
			--: returns()
			local path = table.remove(paths, 1)
			if not path then return next_() end
			files_of.set(steps, folder, path, files[path] and files[path].content, fail, go_on)
		end
		go_on()
	end

	local function unsaved(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(keeping.Differing) }, {}))
		--: returns()
		read_status(steps, fail, function(first)
			local function told(status)
				--: is(status, Statuses)
				--: returns()
				local function sort_out(before)
					--: is(before, Optional(Files))
					--: returns()
					local all, left = {}, {}
					--: is(all, List(keeping.Differing)); is(left, List(Status))
					for i, one in ipairs(status.changes) do left[#status.changes + 1 - i] = one end
					local function go_on()
						--: returns()
						local one = table.remove(left)
						if not one then return next_(all) end
						if one.what == "modified" then
							all[#all + 1] = { path = one.path, was_there = true, is_there = true }
							return go_on()
						end
						files_of.find_entry(steps, folder, one.path, fail, function(entry)
							local is_there, was_there = false, before ~= nil and before[one.path] ~= nil
							if entry then if entry.discriminator == "folder" then is_there = false else is_there = true end end
							if is_there or was_there then all[#all + 1] = { path = one.path, was_there = was_there, is_there = is_there } end
							go_on()
						end)
					end
					go_on()
				end
				for _, one in ipairs(status.changes) do
					if one.what ~= "modified" and one.what ~= "new file" then
						return current(steps, fail, function(id) read(steps, id, fail, sort_out) end)
					end
				end
				sort_out(nil)
			end
			-- Of what isn't noted yet, only the outermost folder is told.
			if first.is_new then add_all(steps, fail, function() read_status(steps, fail, told) end) else told(first) end
		end)
	end
	local function record(steps, description, paths, fail, next_)
		--: is(steps, Steps)
		--: is(description, String)
		--: is(paths, Optional(List(String)))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		-- In one word, as pijul doesn't take a value of its own that begins with "-".
		local arguments = { pijul.record.all(), pijul.record.identity(options.identity), pijul.record.raw("--message=" .. description) }
		if paths then arguments[#arguments + 1] = pijul.record.raw("--") end
		for _, path in ipairs(paths or {}) do arguments[#arguments + 1] = pijul.record.raw(path) end
		add_all(steps, fail, function() run(steps, pijul.record.call(arguments), fail, function()
			-- Nothing with a conflict gets here, so there is none now.
			current(steps, function() next_() end, function(id)
				clean, merging, settled = id, nil, {}
				next_()
			end)
		end) end)
	end

	-- next_(what has conflicts in the newest state). Pijul only tells it in the moment of the merge.
	local function find_clashes(steps, id, status, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(status, Statuses)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Clash) }, {}))
		--: returns()
		read(steps, id, fail, function(files)
			local all, left = {}, {}
			--: is(all, List(Clash)); is(left, List(String))
			-- One side has removed what the other has changed.
			for _, one in ipairs(status.changes) do if one.what:find("restored", 1, true) and files[one.path] then all[#all + 1] = { path = one.path, is_in_text = false } end end
			for path, one in pairs(files) do if ("\n" .. one.content):find("\n>>>>>>> %d") then left[#left + 1] = path end end
			table.sort(left)
			-- A file can also have such lines on purpose.
			local function go_on()
				--: returns()
				local path = table.remove(left)
				if not path then return next_(all) end
				look(steps, pijul.credit.call({ pijul.credit.output_format("json"), pijul.credit.raw("--"), pijul.credit.raw(path) }), fail, function(output)
					for _, one in ipairs(schema.items_from_json((json.parse(output))) or {}) do
						local fields = schema.fields_from_json(one)
						if fields and fields.type == "conflict" then
							all[#all + 1] = { path = path, is_in_text = true }
							break
						end
					end
					go_on()
				end)
			end
			go_on()
		end)
	end
	local function open(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(keeping.OpenMerge) }, {}))
		--: returns()
		read_status(steps, fail, function(status) read_log(steps, status.channel, 1, fail, function(log)
			local id = log[1] and log[1].found.id or ""
			if id == "" or id == clean then return next_(nil) end
			local function told(now)
				--: is(now, Merging)
				--: returns()
				if #now.clashes == 0 then
					clean = id
					return next_(nil)
				end
				local what_of = {}
				--: is(what_of, Map(String, String))
				for _, one in ipairs(status.changes) do what_of[one.path] = one.what end
				local function tell(ours, theirs)
					--: is(ours, Files)
					--: is(theirs, Files)
					--: returns()
					local conflicts = {}
					--: is(conflicts, List(keeping.OpenConflict))
					for _, one in ipairs(now.clashes) do
						local path, what = one.path, what_of[one.path] or ""
						if not settled[path] and not (one.is_in_text and (what:find("modified", 1, true) or what:find("deleted", 1, true))) then
							local conflict = { path = path, before = nil, ours = ours[path] and { id = now.ours, path = path } or nil, theirs = theirs[path] and { id = now.theirs, path = path } or nil }
							--: is(conflict, keeping.OpenConflict)
							conflicts[#conflicts + 1] = conflict
						end
					end
					next_({ conflicts = conflicts, can_give_up = now.ours ~= nil })
				end
				local ours, theirs = now.ours, now.theirs
				if not ours or not theirs then return tell({}, {}) end
				read(steps, ours, fail, function(own) read(steps, theirs, fail, function(other) tell(own, other) end) end)
			end
			local known = merging
			if known and known.state == id then return told(known) end
			find_clashes(steps, id, status, fail, function(clashes)
				local found = { state = id, ours = nil, theirs = nil, hashes = {}, clashes = clashes }
				--: is(found, Merging)
				merging = found
				told(found)
			end)
		end) end)
	end
	local function take(channel, more)
		--: is(channel, String)
		--: is(more, List(String))
		--: returns(words.Call)
		local all = { pijul.pull.all(), pijul.pull.no_notify(), pijul.pull.raw("--from-channel=" .. channel) }
		for _, one in ipairs(more) do all[#all + 1] = pijul.pull.raw(one) end
		return pijul.pull.call(all)
	end
	-- next_(what is in that channel of this repository, but not in the current one)
	local function only_in(steps, channel, fail, next_)
		--: is(steps, Steps)
		--: is(channel, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(String) }, {}))
		--: returns()
		read_status(steps, fail, function(status) read_log(steps, status.channel, nil, fail, function(own) read_log(steps, channel, nil, fail, function(theirs)
			local has, only = {}, {}
			--: is(has, Set(String)); is(only, List(String))
			for _, one in ipairs(own) do has[one.hash] = true end
			for _, one in ipairs(theirs) do if not has[one.hash] and not one.is_first then only[#only + 1] = one.hash end end
			next_(only)
		end) end) end)
	end
	local function merge(steps, branch, _, fail, next_)
		--: is(steps, Steps)
		--: is(branch, keeping.FoundBranch)
		--: is(_, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ keeping.Became }, {}))
		--: returns()
		only_in(steps, branch.name, fail, function(hashes)
			if #hashes == 0 then return next_("nothing new") end
			current(steps, fail, function(before)
				running.run(runner, steps, take(branch.name, { "--json", "." }), fail, function(output)
					current(steps, fail, function(after)
						local clashes, seen = {}, {}
						--: is(clashes, List(Clash)); is(seen, Set(String))
						for line in output:gmatch("[^\n]+") do
							--: is(line, String)
							local fields = schema.fields_from_json((json.parse(line)))
							for _, one in ipairs(schema.items_from_json(fields and fields.conflicts) or {}) do
								local clash = schema.fields_from_json(one)
								local path = schema.text_from_json(clash and clash.path)
								-- Each place in a file is told.
								if path and not seen[path] then
									seen[path] = true
									clashes[#clashes + 1] = { path = path, is_in_text = clash ~= nil and clash.kind == "order" }
								end
							end
						end
						if #clashes == 0 then
							clean = after
							return next_("merged")
						end
						read(steps, after, fail, function(files)
							-- A folder that one side has removed is settled with what is in it.
							local own = {}
							--: is(own, List(Clash))
							for _, one in ipairs(clashes) do if files[one.path] then own[#own + 1] = one end end
							merging, settled = { state = after, ours = before, theirs = branch.newest, hashes = hashes, clashes = #own > 0 and own or clashes }, {}
							next_("conflicted")
						end)
					end)
				end)
			end)
		end)
	end
	local function give_up(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local now = merging
		local ours = now and now.ours
		if not now or not ours then return fail(results.failed("what was there before the merge isn't known any more")) end
		local function lost(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			fail({ discriminator = "unclear", error_message = "the merge is only partly taken back: " .. results.error_message_from_result(trouble) })
		end
		local function reset(go_on)
			--: is(go_on, Function({}, {}))
			--: returns()
			run(steps, pijul.reset.call({}), lost, go_on)
		end
		read(steps, ours, fail, function(before) read(steps, now.state, fail, function(after)
			local come = {}
			--: is(come, List(String))
			for path in pairs(after) do if not before[path] then come[#come + 1] = path end end
			reset(function() read_status(steps, lost, function(status)
				-- Pijul doesn't take back a change that something depends on which isn't saved, and such is what it has put back there.
				local back = { pijul.remove.raw("--") }
				for _, one in ipairs(status.changes) do if one.what:find("restored", 1, true) then back[#back + 1] = pijul.remove.raw(one.path) end end
				local function unrecord()
					local all = {}
					for i, hash in ipairs(now.hashes) do all[i] = pijul.unrecord.text(hash) end
					run(steps, pijul.unrecord.call(all), lost, function() reset(function()
						put(steps, come, before, lost, function()
							clean, merging, settled = ours, nil, {}
							next_()
						end)
					end) end)
				end
				if #back == 1 then return unrecord() end
				run(steps, pijul.remove.call(back), function(trouble)
					-- They aren't noted any more if they were settled by removing them. If it's something else, the next step says so.
					if trouble.discriminator == "failed" then unrecord() else lost(trouble) end
				end, unrecord)
			end) end)
		end) end)
	end

	local function list_sources(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(repositories.NewSource) }, {}))
		--: returns()
		look(steps, pijul.remote.call({}), fail, function(output)
			local all = {}
			--: is(all, List(repositories.NewSource))
			for address in output:gmatch("[* ] %w+: ([^\n]+)") do
				--: is(address, String)
				-- Merging channels makes the repository a source of its own.
				if address ~= "." then all[#all + 1] = { name = address, address = address } end
			end
			next_(all)
		end)
	end
	local function reach(steps, call, fail, next_)
		--: is(steps, Steps)
		--: is(call, words.Call)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		running.ask(runner, steps, call, { has_side_effects = true, network = true }, fail, function() next_() end)
	end

	return keeping({ runner = runner, folder = folder, is_seen_by_others = false }, {
		log = function(steps, from, count, fail, next_)
			local function log(state, channel)
				--: is(state, Optional(String))
				--: is(channel, String)
				--: returns()
				read_log(steps, channel, not state and count + 1 or nil, fail, function(all)
					local found, has_begun = {}, state == nil
					--: is(found, List(keeping.Found))
					for _, one in ipairs(all) do
						has_begun = has_begun or one.state == state
						-- Nobody made the one that every repository begins with.
						if has_begun and not one.is_first and #found < count then found[#found + 1] = one.found end
					end
					next_(found)
				end)
			end
			if from then log(parts_of(from)) else read_status(steps, fail, function(status) log(nil, status.channel) end) end
		end,
		unsaved = unsaved,
		check = function(steps, id, fail, next_)
			current(steps, fail, function(now) read(steps, now, fail, function(own) read(steps, id, fail, function(other)
				newest, wanted = now, id
				for _, path in ipairs(compare(own, other)) do
					local before, after = own[path], other[path]
					for _, one in ipairs({ before or after, after or before }) do
						if one.discriminator ~= "file" then return fail(results.failed(path .. " is a link, which this can't make or take away")) end
					end
					if after and after.can_run ~= (before ~= nil and before.can_run) then return fail(results.failed(path .. " can be run as a program in only one of the versions, which this can't change")) end
				end
				next_()
			end) end) end)
		end,
		files = function(steps, id, fail, next_)
			read(steps, id, fail, function(files)
				local paths = {}
				--: is(paths, List(String))
				for path in pairs(files) do paths[#paths + 1] = path end
				next_(paths)
			end)
		end,
		content = function(steps, id, path, fail, next_)
			read(steps, id, fail, function(files)
				local one = files[path]
				if one then next_(one.content) else fail(results.failed("there is no " .. path .. " in that version")) end
			end)
		end,
		differing = function(steps, before, after, fail, next_)
			read(steps, before, fail, function(old) read(steps, after, fail, function(new)
				local all = {}
				--: is(all, List(keeping.Differing))
				for i, path in ipairs(compare(old, new)) do all[i] = { path = path, was_there = old[path] ~= nil, is_there = new[path] ~= nil } end
				next_(all)
			end) end)
		end,
		restore = function(steps, id, fail, next_)
			read(steps, newest, fail, function(own) read(steps, wanted, fail, function(other)
				put(steps, compare(own, other), id == wanted and other or own, fail, next_)
			end) end)
		end,
		save = record,
		has_lines = function(id)
			local state, channel = parts_of(id)
			return tips[channel] == state
		end,
		lines = function(steps, id, path, fail, next_)
			local state, channel = parts_of(id)
			read_log(steps, channel, nil, fail, function(log)
				if not log[1] or log[1].state ~= state then return fail(results.failed("this isn't the newest version any more, and only there it's known who wrote the lines")) end
				local place_of = {}
				--: is(place_of, Map(String, Number))
				for i, one in ipairs(log) do place_of[one.hash] = i end
				look(steps, pijul.credit.call({ pijul.credit.output_format("json"), pijul.credit.raw("--channel=" .. channel), pijul.credit.raw("--"), pijul.credit.raw(path) }), fail, function(output)
					local all = {}
					--: is(all, List(repositories.Line))
					for _, one in ipairs(schema.items_from_json((json.parse(output))) or {}) do
						local fields = schema.fields_from_json(one)
						local content = fields and schema.text_from_json(fields.content)
						if content then
							-- Those that have changed what is beside a line are told too, so it's from the oldest.
							local oldest = 0
							for _, hash in ipairs(schema.items_from_json(fields and fields.changes) or {}) do oldest = math.max(oldest, place_of[schema.text_from_json(hash) or ""] or 0) end
							local by = log[oldest] and log[oldest].found
							for text in (content:gsub("\n$", "") .. "\n"):gmatch("([^\n]*)\n") do
								all[#all + 1] = { text = text, author_name = by and by.author_name or "", saved_at_unix_seconds = by and by.saved_at_unix_seconds or 0, description = (by and by.description or ""):match("^[^\n]*") or "" }
							end
						end
					end
					next_(all)
				end)
			end)
		end,
		branches = { list = function(steps, fail, next_)
			look(steps, pijul.channel.call({}), fail, function(output) list_sources(steps, fail, function(known)
				local all, left = {}, {}
				--: is(all, List(keeping.FoundBranch)); is(left, List(keeping.FoundBranch))
				for mark, name in output:gmatch("([* ]) ([^\n]+)") do
					--: is(name, String)
					local is_own = true
					for _, one in ipairs(known) do if name:sub(1, #one.name + 1) == one.name .. "/" then is_own = false end end
					left[#left + 1] = { name = name, newest = nil, is_current = mark == "*", is_own = is_own }
				end
				local function go_on()
					--: returns()
					local one = table.remove(left, 1)
					if not one then return next_(all) end
					read_log(steps, one.name, 1, fail, function(log)
						one.newest, all[#all + 1] = log[1] and log[1].found.id, one
						go_on()
					end)
				end
				go_on()
			end) end)
		end, add = function(steps, name, fail, next_) run(steps, pijul.fork.call({ pijul.fork.text(name) }), fail, next_) end,
			switch = function(steps, name, fail, next_)
				current(steps, fail, function(now) read_log(steps, name, 1, fail, function(log) read(steps, now, fail, function(before) read(steps, log[1] and log[1].found.id or "", fail, function(after)
					run(steps, pijul.channel_switch.call({ pijul.channel_switch.text(name) }), fail, function()
						-- Pijul leaves the files that are only in the other one.
						local left = {}
						--: is(left, List(String))
						for path in pairs(before) do if not after[path] then left[#left + 1] = path end end
						put(steps, left, after, fail, next_)
					end)
				end) end) end) end)
			end,
			remove = function(steps, name, fail, next_)
				only_in(steps, name, fail, function(only)
					if #only > 0 then return fail(results.failed(name .. " has versions that aren't in the current branch")) end
					run(steps, pijul.channel_delete.call({ pijul.channel_delete.text(name) }), fail, next_)
				end)
			end, merge = merge },
		merges = { open = open, settle = function(steps, path, content, fail, next_)
				files_of.set(steps, folder, path, content, fail, function()
					settled[path] = true
					next_()
				end)
			end, finish = function(steps, description, fail, next_) record(steps, description, nil, fail, next_) end, give_up = give_up },
		sources = { list = list_sources, add = function(steps, source, fail, next_)
			read_status(steps, fail, function(status)
				-- It's known once it was asked.
				reach(steps, take(status.channel, { "--dry-run", source.address }), fail, function() next_({ name = source.address, address = source.address }) end)
			end)
		end, get = function(steps, source, _, fail, next_)
			read_status(steps, fail, function(status)
				reach(steps, take(status.channel, { "--to-channel=" .. source.address .. "/" .. status.channel, source.address }), fail, function() next_(nil) end)
			end)
		end, send = function(steps, source, _, fail, next_)
			read_status(steps, fail, function(status)
				local push = pijul.push
				reach(steps, push.call({ push.all(), push.no_notify(), push.raw("--from-channel=" .. status.channel), push.raw("--to-channel=" .. status.channel), push.raw(source.address) }), fail, function() next_(nil) end)
			end)
		end },
	})
end
