-- What files had in the last commit of the Git repository that they're in (files.previous_versions), read from its files by a process that can do nothing else (repositories.git_objects_work).
--
--   git_commit({ start, files, memory, root, at, wake, now_ms, log }) -> an Earlier. start: of sandboxed_process.process. files, memory: as linux.system has them. at(path): a folder.Folder of this computer
--
-- For a file outside of any repository, it's looked once whether a folder above it has something called ".git", and that's all. For others:
--   The folders of the repository are read through folders.disk_folder, so a slow disk keeps nobody waiting. The process only says which part of which file it needs, and only gets those that Git has there.
--   HEAD, packed-refs and the branch are followed. A repository is given up when the last of its files is closed.
--   The process answers one after the other, and ends soon after the last. So does that of the disk.
-- A repository in a folder that's called otherwise ($GIT_DIR) isn't found. repositories.git_objects says what else isn't read.
local earlier = require("files.previous_versions")
local file_of = require("files.file")
local folders = require("folders.folder")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local on_disk = require("files.file_system")
local paths = require("path")
local processes = require("sandboxed_process.process")
local results = require("results")

-- MOST: bytes of a text that it's worth for. MOST_ASKED: what the process may ask for at once, and MOST_STEPS how often for one file. SMALL: of the files that lead to another folder.
local MOST, MOST_ASKED, MOST_STEPS, SMALL = 10 * 2 ^ 20, 2 ^ 24, 50000, 4096
-- START_MS, STEP_MS: how long it may calculate. IDLE_MS: how long it stays for another question. GATHER_MS: a commit changes several files.
local START_MS, STEP_MS, IDLE_MS, GATHER_MS = 10000, 20000, 2000, 150
local LIMITS = { max_memory_bytes = 768 * 2 ^ 20, max_shared_memory_bytes = MOST + 65536 } --: is(LIMITS, processes.SandboxLimits)

--: Options = { start = Function({ processes.SandboxedProcessOptions }, { Optional(processes.SandboxedProcess), Optional(String) }), files = on_disk.FileSystem, memory = memories.Memory, root = String, get_folder = Function({ String }, { folders.Folder }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(Options)
-- path: in the repository. known: the id of what it was told.
--: Listener = { path = String, known = String, told = earlier.PreviousContentCallback, is_asked = Boolean }
--: Watch = { name = String, stop = Function({}, {}) }
-- own: the folder of this working tree, with HEAD; common: that of all working trees of the repository. Nil until they're known. watches: by the folder that is followed, as a path in the repository's.
--: Repository = { own = Optional(folders.Folder), common = Optional(folders.Folder), listeners = List(Listener), watches = Map(String, Watch), is_changed = Boolean, look = Function({}, {}) }
--: Job = { repository = Repository, listener = Listener, steps = Number, found = Map(String, file_of.File) }
--: Run = { process = processes.SandboxedProcess, film = on_disk.OpenFile }

local function is_allowed(name)
	--: is(name, String)
	--: returns(Boolean)
	if name == "HEAD" or name == "packed-refs" then return true end
	if name:find("^objects/%x%x/%x+$") or name:find("^objects/pack/pack%-%x+%.idx$") or name:find("^objects/pack/pack%-%x+%.pack$") then return true end
	return name:find("^refs/[^%z]+$") ~= nil and not ("/" .. name .. "/"):find("/%.*/") and #name <= 1024
end

return function(o)
	--: is(o, Options)
	local repositories, waiting, job, run, said = {}, {}, nil, nil, {}
	--: is(repositories, Map(String, Repository)); is(waiting, List(Job)); is(job, Optional(Job)); is(run, Optional(Run)); is(said, Set(String))
	local go_on

	local function complain(why)
		--: is(why, String)
		--: returns()
		if not said[why] then o.log("no marks for changes since the last commit: " .. why) end
		said[why] = true
	end
	local function finish()
		--: returns()
		local own = run
		run = nil
		if own then
			own.process:close()
			own.film:close()
		end
	end

	-- What is done with one file is over.
	local function done(own, id, bytes)
		--: is(own, Job); is(id, Optional(String)); is(bytes, Optional(String))
		--: returns()
		if job ~= own then return end
		job = nil
		local listener = own.listener
		if id and id ~= listener.known then
			listener.known = id
			listener.told(bytes)
		end
		go_on()
	end

	-- The file or folder with this name, step by step, or nil. told_last(folder, name, rest): the last folder on the way, and what was looked for there.
	local function walk(folder, name, told, told_last)
		--: is(folder, folders.Folder); is(name, String); is(told, Function({ Optional(folders.Entry), Optional(String) }, {})); is(told_last, Optional(Function({ folders.Folder, String, String }, {})))
		--: returns()
		local first, rest = name:match("^([^/]+)/(.+)$")
		folder.find_entry_by_name(first or name, function(found)
			if found.discriminator ~= "done" then return told(nil, results.error_message_from_result(found)) end
			local one = found.value
			if one and one.discriminator == "folder" and rest then return walk(one, rest, told, told_last) end
			if told_last then told_last(folder, first or name, rest or "") end
			told(not rest and one or nil, nil)
		end)
	end

	-- key: which of the followed places it is; another folder or name replaces it.
	local function watch(repository, key, folder, name)
		--: is(repository, Repository); is(key, String); is(folder, folders.Folder); is(name, String)
		--: returns()
		local before = repository.watches[key]
		if before and before.name == name then return end
		if before then before.stop() end
		repository.watches[key] = nil
		local follow = folder.subscribe_to_changes
		if not follow then return end
		local running = follow({ on_started = function()
			-- It could have changed before that.
			repository.look()
		end, on_event = function(one) if one == name then repository.look() end end, on_interrupted = function() end })
		repository.watches[key] = { name = name, stop = running.cancel }
	end
	local function unwatch(repository)
		--: is(repository, Repository)
		--: returns()
		for _, one in pairs(repository.watches) do one.stop() end
		repository.watches = {}
	end

	local answered
	local function give(own, bytes)
		--: is(own, Job); is(bytes, Optional(String))
		--: returns()
		local now = run
		if job ~= own then return end
		if not now then return done(own, nil, nil) end
		if bytes and #bytes > 0 and not (now.film:seek(0) and now.film:write(o.memory.view(bytes))) then
			complain("no room for what is read")
			finish()
			return done(own, nil, nil)
		end
		now.process:send_request({ bytes and #bytes or -1 }, "here", STEP_MS, function(answer, why) answered(own, answer, why) end)
	end
	local function fail(own, why)
		--: is(own, Job); is(why, String)
		--: returns()
		complain(why)
		-- What the process said can't be relied on, or it still waits for something.
		finish()
		done(own, nil, nil)
	end

	local function read(own, name, from, count)
		--: is(own, Job); is(name, String); is(from, Number); is(count, Number)
		--: returns()
		local repository = own.repository
		local folder = name == "HEAD" and repository.own or repository.common
		if not folder then return give(own, nil) end
		local function part(file)
			--: is(file, file_of.File)
			--: returns()
			file.read_part({ from_byte = from, byte_count = count }, function(result)
				if job ~= own then return end
				if result.discriminator ~= "done" then return fail(own, results.error_message_from_result(result)) end
				give(own, result.value)
			end)
		end
		local known = own.found[name]
		if known then return part(known) end
		local is_branch = name:sub(1, 5) == "refs/"
		walk(folder, name, function(one, why)
			if job ~= own then return end
			if why then return fail(own, why) end
			if not one or one.discriminator ~= "file" then return give(own, nil) end
			own.found[name] = one.file
			part(one.file)
		end, is_branch and function(last, wanted, rest)
			--: is(last, folders.Folder); is(wanted, String); is(rest, String)
			-- A branch that is only in packed-refs has no file until its next commit, and perhaps no folder.
			watch(repository, "branch", last, wanted)
		end or nil)
	end

	function answered(own, answer, why)
		--: is(own, Job); is(answer, Optional(message.Message)); is(why, Optional(String))
		--: returns()
		local now = run
		if job ~= own or not now then return end
		if not answer then return fail(own, why or "") end
		local what, size, from, count = answer.numbers[1] or 0, answer.numbers[2] or -1, answer.numbers[3] or -1, answer.numbers[4] or -1
		own.steps = own.steps + 1
		if size < 0 or size > LIMITS.max_shared_memory_bytes or from < 0 or count < 0 or count > MOST_ASKED or own.steps > MOST_STEPS then return fail(own, "its reader answered wrongly") end
		local text = ""
		if size > 0 then
			local room = o.memory.Bytes(size)
			if not now.process:read_from_shared_memory(0, room) then return fail(own, "its reader answered wrongly") end
			text = room:text(0, size)
		end
		if what == 1 and is_allowed(text) then return read(own, text, from, count) end
		if what == 2 and text == "objects/pack" and own.repository.common then
			return walk(own.repository.common, text, function(one, trouble)
				if job ~= own then return end
				if trouble then return fail(own, trouble) end
				if not one or one.discriminator ~= "folder" then return give(own, nil) end
				local names = {} --: is(names, List(String))
				local is_failed = false
				local add
				function add(result)
					--: is(result, results.Result(results.ListPage(folders.Entry)))
					if job ~= own or is_failed then return end
					if result.discriminator ~= "done" then
						is_failed = true
						return fail(own, results.error_message_from_result(result))
					end
					for _, each in ipairs(result.value.items) do if #names < 2 ^ 16 then names[#names + 1] = each.name .. "\0" end end
					local more = result.value.list_more
					if more then more(add) else give(own, table.concat(names)) end
				end
				--: is(add, results.ResultCallback(results.ListPage(folders.Entry)))
				one.list(add)
			end, nil)
		end
		if what == 3 then
			local id, at = text:match("^(%x+)\n()")
			if not id or not at then return fail(own, "its reader answered wrongly") end
			return done(own, id, text:sub(tonumber(at) or 0))
		elseif what == 4 then return done(own, nil, nil)
		elseif what == 5 then return done(own, "", nil) end
		fail(own, "its reader answered wrongly")
	end

	local function begin(own)
		--: is(own, Job)
		--: returns()
		local now = run
		if now and now.process:find_exit_error_message() then
			finish()
			now = nil
		end
		if not now then
			local film, trouble = o.files.create_memory_file("repository", "")
			if not film then return fail(own, trouble or "no room for what is read") end
			local process, why = o.start({ module_folder_path = o.root .. "/lua/", module_name = "repositories/git_objects_work", libraries = {}, input_file = film, readable_file_paths = {}, limits = LIMITS, max_start_cpu_ms = START_MS })
			if not process then
				film:close()
				return fail(own, why or "its reader can't be started")
			end
			now = { process = process, film = film } --: is(now, Run)
			run = now
		end
		local asked = own.listener.known .. "\0" .. own.listener.path
		if not (now.film:seek(0) and now.film:write(o.memory.view(asked))) then return fail(own, "no room for what is read") end
		now.process:send_request({ #asked, MOST }, "find", STEP_MS, function(answer, why) answered(own, answer, why) end)
	end

	function go_on()
		--: returns()
		if job then return end
		local own = table.remove(waiting, 1)
		if not own then return o.schedule(finish, o.now_ms() + IDLE_MS) end
		o.schedule(finish, nil)
		job, own.listener.is_asked = own, false
		begin(own)
	end
	local function ask(repository, listener)
		--: is(repository, Repository); is(listener, Listener)
		--: returns()
		if listener.is_asked then return end
		listener.is_asked = true
		waiting[#waiting + 1] = { repository = repository, listener = listener, steps = 0, found = {} }
	end

	-- The folders of a repository, and then what its files had.
	local function open(repository, above)
		--: is(repository, Repository); is(above, String)
		--: returns()
		local function ready(own, common)
			--: is(own, folders.Folder); is(common, folders.Folder)
			--: returns()
			if #repository.listeners == 0 then return end
			repository.own, repository.common = own, common
			watch(repository, "HEAD", own, "HEAD")
			watch(repository, "packed-refs", common, "packed-refs")
			for _, one in ipairs(repository.listeners) do ask(repository, one) end
			go_on()
		end
		-- A text of one line, which leads to a folder.
		local function led(folder, name, told)
			--: is(folder, folders.Folder); is(name, String); is(told, Function({ Optional(String) }, {}))
			--: returns()
			folder.find_entry_by_name(name, function(found)
				local one = found.discriminator == "done" and found.value or nil
				if not one or one.discriminator ~= "file" then return told(nil) end
				one.file.read_part({ from_byte = 0, byte_count = SMALL }, function(result) told(result.discriminator == "done" and result.value:match("^[^\r\n%z]+") or nil) end)
			end)
		end
		local function based(base, to)
			--: is(base, String); is(to, String)
			--: returns(String)
			return paths.is_absolute(to) and to or paths.normalize(paths.join(base, to))
		end
		local function with(place)
			--: is(place, String)
			--: returns()
			local own = o.get_folder(place)
			led(own, "commondir", function(common) ready(own, common and o.get_folder(based(place, common)) or own) end)
		end
		local place = paths.join(above, ".git")
		if o.files.find_file_type(place) == "dir" then return with(place) end
		-- Of a submodule, or of another working tree.
		led(o.get_folder(above), ".git", function(line)
			local to = line and line:match("^gitdir: (.+)$")
			if to then with(based(above, to)) end
		end)
	end

	local function repository_at(above)
		--: is(above, String)
		--: returns(Repository, Boolean)
		local known = repositories[above]
		if known then return known, false end
		local own = { own = nil, common = nil, listeners = {}, watches = {}, is_changed = false, look = function() end } --: is(own, Repository)
		local function look_now()
			own.is_changed = false
			for _, one in ipairs(own.listeners) do ask(own, one) end
			go_on()
		end
		function own.look()
			if own.is_changed or #own.listeners == 0 then return end
			own.is_changed = true
			o.schedule(look_now, o.now_ms() + GATHER_MS)
		end
		repositories[above] = own
		return own, true
	end

	local last_commit = { label = "last commit", subscribe = function(path, told)
		local whole = o.files.realpath(path) or path
		local above, last = paths.dirname(whole), whole
		while above ~= last and not o.files.find_file_type(paths.join(above, ".git")) do above, last = paths.dirname(above), above end
		-- What is in the repository's own folder isn't in its commits.
		if above == last or whole:sub(#above + 1):find("^/?%.git/") then return nil end
		local repository, is_new = repository_at(above)
		local listener = { path = whole:sub(#above + 1):gsub("^/", ""), known = "", told = told, is_asked = false } --: is(listener, Listener)
		repository.listeners[#repository.listeners + 1] = listener
		if is_new then open(repository, above)
		elseif repository.own then
			ask(repository, listener)
			o.schedule(go_on, o.now_ms())
		end
		return function()
			for i, one in ipairs(repository.listeners) do if one == listener then table.remove(repository.listeners, i) break end end
			for i, one in ipairs(waiting) do if one.listener == listener then table.remove(waiting, i) break end end
			listener.told = function() end
			if #repository.listeners == 0 and repositories[above] == repository then
				repositories[above] = nil
				unwatch(repository)
			end
		end
	end } --: is(last_commit, earlier.PreviousVersionSource)
	return last_commit
end
