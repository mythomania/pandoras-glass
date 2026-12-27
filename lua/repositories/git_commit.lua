-- What files had in the last commit of the Git repository that they're in (files.earlier), read from its files by a process that can do nothing else (repositories.git_objects_work).
--
--   git_commit({ start, files, memory, root, at, wake, now_ms, log }) -> an Earlier. start: of locked.process. files, memory: as linux.system has them. at(path): a folder.Folder of this computer
--
-- For a file outside of any repository, it's looked once whether a folder above it has something called ".git", and that's all. For others:
--   The folders of the repository are read through folders.on_disk, so a slow disk keeps nobody waiting. The process only says which part of which file it needs, and only gets those that Git has there.
--   HEAD, packed-refs and the branch are followed. A repository is given up when the last of its files is closed.
--   The process answers one after the other, and ends soon after the last. So does that of the disk.
-- A repository in a folder that's called otherwise ($GIT_DIR) isn't found. repositories.git_objects says what else isn't read.
local earlier = require("files.earlier")
local file_of = require("files.file")
local folders = require("folders.folder")
local memories = require("bind.memory")
local message = require("locked.message")
local on_disk = require("files.on_disk")
local path_of = require("path")
local processes = require("locked.process")
local results = require("results")

-- MOST: bytes of a text that it's worth for. MOST_ASKED: what the process may ask for at once, and MOST_STEPS how often for one file. SMALL: of the files that lead to another folder.
local MOST, MOST_ASKED, MOST_STEPS, SMALL = 10 * 2 ^ 20, 2 ^ 24, 50000, 4096
-- START_MS, STEP_MS: how long it may calculate. IDLE_MS: how long it stays for another question. GATHER_MS: a commit changes several files.
local START_MS, STEP_MS, IDLE_MS, GATHER_MS = 10000, 20000, 2000, 150
local LIMITS = { memory = 768 * 2 ^ 20, file = MOST + 65536 } --: is(LIMITS, processes.Limits)

--: Options = { start = Function({ processes.Work }, { Optional(processes.Process), Optional(String) }), files = on_disk.Files, memory = memories.Memory, root = String, at = Function({ String }, { folders.Folder }), wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
-- path: in the repository. known: the id of what it was told.
--: Listener = { path = String, known = String, told = earlier.Told, is_asked = Boolean }
--: Watch = { name = String, stop = Function({}, {}) }
-- own: the folder of this working tree, with HEAD; common: that of all working trees of the repository. Nil until they're known. watches: by the folder that is followed, as a path in the repository's.
--: Repository = { own = Optional(folders.Folder), common = Optional(folders.Folder), listeners = List(Listener), watches = Map(String, Watch), is_changed = Boolean, look = Function({}, {}) }
--: Job = { repository = Repository, listener = Listener, steps = Number, found = Map(String, file_of.File) }
--: Run = { process = processes.Process, film = on_disk.File }

local function is_allowed(name)
	--: is(name, String)
	if name == "HEAD" or name == "packed-refs" then return true end
	if name:find("^objects/%x%x/%x+$") or name:find("^objects/pack/pack%-%x+%.idx$") or name:find("^objects/pack/pack%-%x+%.pack$") then return true end
	return name:find("^refs/[^%z]+$") ~= nil and not ("/" .. name .. "/"):find("/%.*/") and #name <= 1024
end
--: is_function(is_allowed, { String }, { Boolean })

return function(o)
	--: is(o, Options)
	local repositories, waiting, job, run, said = {}, {}, nil, nil, {}
	--: is(repositories, Map(String, Repository)); is(waiting, List(Job)); is(job, Optional(Job)); is(run, Optional(Run)); is(said, Set(String))
	local go_on

	local function complain(why)
		--: is(why, String)
		if not said[why] then o.log("no marks for changes since the last commit: " .. why) end
		said[why] = true
	end
	local function finish()
		local own = run
		run = nil
		if own then
			own.process:close()
			own.film:close()
		end
	end
	--: is_function(finish, {}, {})

	-- What is done with one file is over.
	local function done(own, id, bytes)
		--: is(own, Job); is(id, Optional(String)); is(bytes, Optional(String))
		if job ~= own then return end
		job = nil
		local listener = own.listener
		if id and id ~= listener.known then
			listener.known = id
			listener.told(bytes)
		end
		go_on()
	end
	--: is_function(done, { Job, Optional(String), Optional(String) }, {})

	-- The file or folder with this name, step by step, or nil. told_last(folder, name, rest): the last folder on the way, and what was looked for there.
	local function walk(folder, name, told, told_last)
		--: is(folder, folders.Folder); is(name, String); is(told, Function({ Optional(folders.Entry), Optional(String) }, {})); is(told_last, Optional(Function({ folders.Folder, String, String }, {})))
		local first, rest = name:match("^([^/]+)/(.+)$")
		folder.find_one(first or name, function(found)
			if found.is ~= "done" then return told(nil, results.why(found)) end
			local one = found.value
			if one and one.is == "folder" and rest then return walk(one, rest, told, told_last) end
			if told_last then told_last(folder, first or name, rest or "") end
			told(not rest and one or nil, nil)
		end)
	end
	--: is_function(walk, { folders.Folder, String, Function({ Optional(folders.Entry), Optional(String) }, {}), Optional(Function({ folders.Folder, String, String }, {})) }, {})

	-- key: which of the followed places it is; another folder or name replaces it.
	local function watch(repository, key, folder, name)
		--: is(repository, Repository); is(key, String); is(folder, folders.Folder); is(name, String)
		local before = repository.watches[key]
		if before and before.name == name then return end
		if before then before.stop() end
		repository.watches[key] = nil
		local follow = folder.follow_changes
		if not follow then return end
		local running = follow({ started = function()
			-- It could have changed before that.
			repository.look()
		end, heard = function(one) if one == name then repository.look() end end, interrupted = function() end })
		repository.watches[key] = { name = name, stop = running.stop }
	end
	--: is_function(watch, { Repository, String, folders.Folder, String }, {})
	local function unwatch(repository)
		--: is(repository, Repository)
		for _, one in pairs(repository.watches) do one.stop() end
		repository.watches = {}
	end

	local answered
	local function give(own, bytes)
		--: is(own, Job); is(bytes, Optional(String))
		local now = run
		if job ~= own then return end
		if not now then return done(own, nil, nil) end
		if bytes and #bytes > 0 and not (now.film:seek(0) and now.film:write(o.memory.view(bytes))) then
			complain("no room for what is read")
			finish()
			return done(own, nil, nil)
		end
		now.process:ask({ bytes and #bytes or -1 }, "here", STEP_MS, function(answer, why) answered(own, answer, why) end)
	end
	--: is_function(give, { Job, Optional(String) }, {})
	local function fail(own, why)
		--: is(own, Job); is(why, String)
		complain(why)
		-- What the process said can't be relied on, or it still waits for something.
		finish()
		done(own, nil, nil)
	end
	--: is_function(fail, { Job, String }, {})

	local function read(own, name, from, count)
		--: is(own, Job); is(name, String); is(from, Number); is(count, Number)
		local repository = own.repository
		local folder = name == "HEAD" and repository.own or repository.common
		if not folder then return give(own, nil) end
		local function part(file)
			--: is(file, file_of.File)
			file.read_part({ from_byte = from, count_bytes = count }, function(result)
				if job ~= own then return end
				if result.is ~= "done" then return fail(own, results.why(result)) end
				give(own, result.value)
			end)
		end
		--: is_function(part, { file_of.File }, {})
		local known = own.found[name]
		if known then return part(known) end
		local is_branch = name:sub(1, 5) == "refs/"
		walk(folder, name, function(one, why)
			if job ~= own then return end
			if why then return fail(own, why) end
			if not one or one.is ~= "file" then return give(own, nil) end
			own.found[name] = one.file
			part(one.file)
		end, is_branch and function(last, wanted, rest)
			--: is(last, folders.Folder); is(wanted, String); is(rest, String)
			-- A branch that is only in packed-refs has no file until its next commit, and perhaps no folder.
			watch(repository, "branch", last, wanted)
		end or nil)
	end
	--: is_function(read, { Job, String, Number, Number }, {})

	function answered(own, answer, why)
		--: is(own, Job); is(answer, Optional(message.Message)); is(why, Optional(String))
		local now = run
		if job ~= own or not now then return end
		if not answer then return fail(own, why or "") end
		local what, size, from, count = answer.numbers[1] or 0, answer.numbers[2] or -1, answer.numbers[3] or -1, answer.numbers[4] or -1
		own.steps = own.steps + 1
		if size < 0 or size > LIMITS.file or from < 0 or count < 0 or count > MOST_ASKED or own.steps > MOST_STEPS then return fail(own, "its reader answered wrongly") end
		local text = ""
		if size > 0 then
			local room = o.memory.Bytes(size)
			if not now.process:read(0, room) then return fail(own, "its reader answered wrongly") end
			text = room:text(0, size)
		end
		if what == 1 and is_allowed(text) then return read(own, text, from, count) end
		if what == 2 and text == "objects/pack" and own.repository.common then
			return walk(own.repository.common, text, function(one, trouble)
				if job ~= own then return end
				if trouble then return fail(own, trouble) end
				if not one or one.is ~= "folder" then return give(own, nil) end
				local names = {} --: is(names, List(String))
				local is_failed = false
				local add
				function add(result)
					--: is(result, results.Result(results.Part(folders.Entry)))
					if job ~= own or is_failed then return end
					if result.is ~= "done" then
						is_failed = true
						return fail(own, results.why(result))
					end
					for _, each in ipairs(result.value.items) do if #names < 2 ^ 16 then names[#names + 1] = each.name .. "\0" end end
					local more = result.value.list_more
					if more then more(add) else give(own, table.concat(names)) end
				end
				--: is(add, results.Told(results.Part(folders.Entry)))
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
	--: is_function(answered, { Job, Optional(message.Message), Optional(String) }, {})

	local function begin(own)
		--: is(own, Job)
		local now = run
		if now and now.process:problem() then
			finish()
			now = nil
		end
		if not now then
			local film, trouble = o.files.in_memory("repository", "")
			if not film then return fail(own, trouble or "no room for what is read") end
			local process, why = o.start({ directory = o.root .. "/lua/", module = "repositories/git_objects_work", libraries = {}, film = film, readable = {}, limits = LIMITS, start_ms = START_MS })
			if not process then
				film:close()
				return fail(own, why or "its reader can't be started")
			end
			now = { process = process, film = film } --: is(now, Run)
			run = now
		end
		local asked = own.listener.known .. "\0" .. own.listener.path
		if not (now.film:seek(0) and now.film:write(o.memory.view(asked))) then return fail(own, "no room for what is read") end
		now.process:ask({ #asked, MOST }, "find", STEP_MS, function(answer, why) answered(own, answer, why) end)
	end
	--: is_function(begin, { Job }, {})

	function go_on()
		if job then return end
		local own = table.remove(waiting, 1)
		if not own then return o.wake(finish, o.now_ms() + IDLE_MS) end
		o.wake(finish, nil)
		job, own.listener.is_asked = own, false
		begin(own)
	end
	--: is_function(go_on, {}, {})
	local function ask(repository, listener)
		--: is(repository, Repository); is(listener, Listener)
		if listener.is_asked then return end
		listener.is_asked = true
		waiting[#waiting + 1] = { repository = repository, listener = listener, steps = 0, found = {} }
	end

	-- The folders of a repository, and then what its files had.
	local function open(repository, above)
		--: is(repository, Repository); is(above, String)
		local function ready(own, common)
			--: is(own, folders.Folder); is(common, folders.Folder)
			if #repository.listeners == 0 then return end
			repository.own, repository.common = own, common
			watch(repository, "HEAD", own, "HEAD")
			watch(repository, "packed-refs", common, "packed-refs")
			for _, one in ipairs(repository.listeners) do ask(repository, one) end
			go_on()
		end
		--: is_function(ready, { folders.Folder, folders.Folder }, {})
		-- A text of one line, which leads to a folder.
		local function led(folder, name, told)
			--: is(folder, folders.Folder); is(name, String); is(told, Function({ Optional(String) }, {}))
			folder.find_one(name, function(found)
				local one = found.is == "done" and found.value or nil
				if not one or one.is ~= "file" then return told(nil) end
				one.file.read_part({ from_byte = 0, count_bytes = SMALL }, function(result) told(result.is == "done" and result.value:match("^[^\r\n%z]+") or nil) end)
			end)
		end
		--: is_function(led, { folders.Folder, String, Function({ Optional(String) }, {}) }, {})
		local function based(base, to) return path_of.is_abs(to) and to or path_of.normalize(path_of.join(base, to)) end
		--: is_function(based, { String, String }, { String })
		local function with(place)
			--: is(place, String)
			local own = o.at(place)
			led(own, "commondir", function(common) ready(own, common and o.at(based(place, common)) or own) end)
		end
		--: is_function(with, { String }, {})
		local place = path_of.join(above, ".git")
		if o.files.kind(place) == "dir" then return with(place) end
		-- Of a submodule, or of another working tree.
		led(o.at(above), ".git", function(line)
			local to = line and line:match("^gitdir: (.+)$")
			if to then with(based(above, to)) end
		end)
	end
	--: is_function(open, { Repository, String }, {})

	local function repository_at(above)
		--: is(above, String)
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
			o.wake(look_now, o.now_ms() + GATHER_MS)
		end
		repositories[above] = own
		return own, true
	end
	--: is_function(repository_at, { String }, { Repository, Boolean })

	local last_commit = { label = "last commit", follow = function(path, told)
		local whole = o.files.realpath(path) or path
		local above, last = path_of.dirname(whole), whole
		while above ~= last and not o.files.kind(path_of.join(above, ".git")) do above, last = path_of.dirname(above), above end
		-- What is in the repository's own folder isn't in its commits.
		if above == last or whole:sub(#above + 1):find("^/?%.git/") then return nil end
		local repository, is_new = repository_at(above)
		local listener = { path = whole:sub(#above + 1):gsub("^/", ""), known = "", told = told, is_asked = false } --: is(listener, Listener)
		repository.listeners[#repository.listeners + 1] = listener
		if is_new then open(repository, above)
		elseif repository.own then
			ask(repository, listener)
			o.wake(go_on, o.now_ms())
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
	end } --: is(last_commit, earlier.Earlier)
	return last_commit
end
