-- Starts programs and changes files, for the Lua here and in lua/annotated_lua/ that builds, fetches, checks or arranges things. No shell is in between: the words reach a
-- program as they are. It is outside (lua/sandbox.lua); what it returns can be handed inside.
--
--   dofile(root .. "/lua/script_host.lua")(root, modules) -> programs. modules: sandbox.modules() of root's lua/, which it installs
--
--   root: of the repository, absolute. files: files.file_system of this computer. memory: bind.memory. c: the C library, or on Windows win. shown(path): as other programs take it. os, arch: LuaJIT's jit.os and jit.arch
--   get(name) -> of the environment, or nil if it's missing or empty; get(name, true): also ""
--   find(name) -> its path by PATH, or nil
--   run(words, how?) -> its exit code; 128 and the signal if one ended it, as shells have it; 127 if there is no such program. how, each if wanted:
--     at: the folder it runs in. set: { NAME = text, or false for none }: other than in this environment
--     input: a text that it reads; without, it reads what this program does. seconds: it's ended after so many, with 124
--     output: "text": returned after the code; "error": to the standard error; "nothing": nowhere; { path }: into that file, which is made anew. said: the same for its standard error; "output": where the output goes
--     most_bytes: only on Windows, how much memory it can have. For Linux: limit_memory(bytes), which holds for this process and all that it starts from then on
--   must(words, how?) -> like run, but fails unless it's 0, and returns only the text
--   each(jobs, most, ended?) -> whether all returned 0. job: { words = , how = }. So many run at the same time, in this order; ended(job, code, text) is called as each ends, and nothing more
--     is started once it returns false
--   leave(words, how?): starts it, and nobody waits for it
--   luajit(words) -> the words that run a Lua file with this repository's LuaJIT. checking(words) -> those that run a program of lua/annotated_lua/ (run.lua there)
--   replace(words, how): this process becomes that program, with the same id. Only returns if it can't. Only on Linux
--   processors() -> how many this process may use. lock_of_user(name, count): waits until fewer than `count` others of this user have a lock of this name, and takes one, which is
--     given back when this process and all that it starts from then on have ended. On Windows it does nothing
--   fresh(within?) -> a new folder that only this user can look into, in that one or where temporary files go
--   temporary(body, within?) -> what body(folder) returns. The folder is new, and gone afterwards, also if body fails or this program is asked to end: then what runs is waited for, nothing more is started
--   write(path, text), append(path, text), read(path), copy(from, to), make_dirs(path), remove_all(path), names(folder, pattern?) -> sorted: they fail if they can't
--     copy takes folders too, links as they are, and with whatever can be run
--   sha256(path) -> as hex
--   tell(text): to the standard error. fail(text): ends what main runs. main(name, body): runs it, and ends this process with the number that it returns, or 0; a failure is told as "name: text", with 1
local ffi = require("ffi")

return function(given_root, modules)
	modules.install()
	local is_windows = jit.os == "Windows"
	local sys = dofile(given_root .. (is_windows and "/lua/windows.lua" or "/lua/linux.lua"))({ root = given_root, only_c = true, libraries = is_windows and { "win" } or nil })
	local c, memory = is_windows and sys.libraries.win or sys.c, sys.memory
	local own_files = modules.require(is_windows and "windows.files" or "linux.files")(c, memory)
	local files = is_windows and own_files.on_disk or own_files.on_disk()
	local path, hash = modules.require("path"), modules.require("web.hash")
	local M = { files = files, memory = memory, c = c, shown = files.native_path_from_path, os = jit.os, arch = jit.arch }

	local Failure = {}
	Failure.__index = Failure
	function Failure:__tostring() return self.text end
	local function fail(text) error(setmetatable({ text = text }, Failure), 0) end
	M.fail = fail
	function M.tell(text) io.stderr:write(text) end
	local function must(value, why)
		if not value then fail(tostring(why)) end
		return value
	end
	M.root = must(files.realpath(must(files.path_from_native_path(given_root), given_root)))

	function M.get(name, also_empty)
		local value = os.getenv(name)
		return (value ~= "" or also_empty) and value or nil
	end
	function M.luajit(words)
		local all = { M.shown(M.root .. "/bin/luajit" .. (is_windows and ".exe" or "")) }
		for _, word in ipairs(words) do all[#all + 1] = word end
		return all
	end
	-- start.lua finds its folder by the "/" before its name, on Windows, too.
	function M.checking(words) return M.luajit({ (M.shown(M.root):gsub("\\", is_windows and "/" or "%0")) .. "/lua/pdog/start.lua", "start=annotated_lua.run", unpack(words) }) end

	-- Files ------------------------------------------------------------------------------------------

	function M.read(p) return must(files.read_file(p)) end
	function M.write(p, text) must(files.replace_file(p, text, true)) end
	function M.append(p, text)
		local file = assert(io.open(M.shown(p), "ab"))
		assert(file:write(text))
		assert(file:close())
	end
	function M.make_dirs(p)
		if files.find_file_type(p) == "dir" then return end
		local up = path.dirname(p)
		if up ~= p then M.make_dirs(up) end
		local ok, why = (files.make_unsynced_dir or files.make_dir)(p)
		if not ok and files.find_file_type(p) ~= "dir" then fail(why) end
	end
	function M.names(folder, pattern)
		local all = {}
		for _, entry in ipairs(must(files.list(folder))) do
			if not pattern or entry.name:find(pattern) then all[#all + 1] = entry.name end
		end
		return all
	end
	function M.remove_all(p)
		if not files.is_link(p) then
			local kind = files.find_file_type(p)
			if not kind then return end
			if kind == "dir" then
				for _, name in ipairs(M.names(p)) do M.remove_all(path.join(p, name)) end
				must(files.remove_dir(p))
				return
			end
		end
		must(files.remove(p))
	end
	function M.copy(from, to)
		if files.is_link(from) then
			must((files.make_unsynced_link or files.make_link)(must(files.read_link(from)), to))
		elseif files.find_file_type(from) == "dir" then
			M.make_dirs(to)
			for _, name in ipairs(M.names(from)) do M.copy(path.join(from, name), path.join(to, name)) end
		else
			M.write(to, M.read(from))
			local status = not is_windows and files.status(from)
			if status and math.floor(status.rights / 64) % 2 == 1 then must(files.set_rights(to, 493)) end -- 0755
		end
	end
	function M.sha256(p)
		local file, sum = must(files.open(p)), hash.sha256_in_pieces()
		while true do
			local bytes = must(file:read(1048576))
			if bytes == "" then break end
			sum.add(bytes)
		end
		file:close()
		return hash.hex(sum.finish())
	end

	-- Programs ---------------------------------------------------------------------------------------

	local TOO_LATE, MISSING = 124, 127
	-- start(words, how) -> look(may_wait) -> its code once it has ended, and the text; or MISSING
	local start, pause
	if is_windows then
		ffi.cdef("int _putenv(const char *);")
		local turns = modules.require("windows.event_loop")(c, function(text) io.stderr:write(text, "\n") end)
		local program = modules.require("windows.starting")(c, memory, turns).program
		function pause(ms) turns.wait(ms) end
		function M.find(name)
			if name:find("[/\\]") then return files.path_from_native_path(name) end
			if not name:lower():find("%.exe$") then name = name .. ".exe" end
			for folder in (os.getenv("PATH") or ""):gmatch("[^;]+") do
				local at = files.path_from_native_path(folder .. "\\" .. name)
				if at and files.find_file_type(at) == "file" then return at end
			end
		end
		function start(words, how)
			local at = M.find(words[1])
			if not at then
				if how.said ~= "nothing" then io.stderr:write("there is no ", words[1], "\n") end
				return function() return MISSING, "" end
			end
			-- What is started takes this process' environment.
			local before = {}
			for name, value in pairs(how.set or {}) do
				before[name] = os.getenv(name) or ""
				ffi.C._putenv(name .. "=" .. (value or ""))
			end
			local own, why = program({ path = at, words = { unpack(words, 2) }, directory = how.at or must(files.cwd()), most_bytes = how.most_bytes, pipes = c.WIN_USUAL_PIPES })
			for name, value in pairs(before) do ffi.C._putenv(name .. "=" .. value) end
			if not own then
				io.stderr:write(why, "\n")
				return function() return MISSING, "" end
			end
			local until_ms = how.seconds and c.win_now_ms() + how.seconds * 1000
			local rest, parts, is_late = how.input or "", {}, false
			local function feed()
				if rest ~= "" then
					local n = own.to:write(rest)
					-- It reads no more, which is no failure.
					rest = n and rest:sub(n + 1) or ""
				end
				if rest == "" then own.to:close() else own.to:watch(feed, "write") end
			end
			local open = 2
			-- C's library there ends lines with "\r\n" in what a program prints, and would do it once more in what this one does.
			local function take(from, to, file)
				local kept = ""
				from:watch(function()
					local text = from:read(65536)
					if not text then
						from:close()
						open = open - 1
						text = kept
						kept = ""
					elseif type(to) ~= "table" then
						text = kept .. text
						kept = text:sub(-1) == "\r" and "\r" or ""
						text = text:sub(1, #text - #kept):gsub("\r\n", "\n")
					end
					if to == "text" then parts[#parts + 1] = text elseif to ~= "nothing" then file:write(text) end
				end)
			end
			local output = how.output
			local into = type(output) == "table" and assert(io.open(M.shown(output[1]), "wb"))
			take(own.from, output, output == "error" and io.stderr or into or io.stdout)
			-- These are two pipes there, so with "output" the order between the two isn't always the one in which they were written.
			local said_into = type(how.said) == "table" and assert(io.open(M.shown(how.said[1]), "wb"))
			if how.said == "output" then take(own.said, output, output == "error" and io.stderr or into or io.stdout) else take(own.said, how.said, said_into or io.stderr) end
			feed()
			return function(may_wait)
				repeat
					local code = c.win_program_result(own.own)
					if until_ms and code < 0 and c.win_now_ms() >= until_ms then
						is_late, until_ms = true, nil
						c.win_end(own.own)
					end
					if code >= 0 and open == 0 or is_late then
						own.close()
						if into then into:close() end
						if said_into then said_into:close() end
						return is_late and TOO_LATE or code, table.concat(parts)
					end
					if may_wait then turns.wait(10) end
				until not may_wait
			end
		end
	else
		local ending = modules.require("linux.termination_signals")(c)
		ffi.cdef("int execve(const char *path, char *const *words, char *const *environment); int dup2(int from, int to); int fcntl(int fd, int what, ...); int close(int fd); int open(const char *path, int how, ...);")
		-- Nothing is ever written to it.
		local quiet = assert(c.pipe2(c.O_CLOEXEC))
		local asked = c.new.pollfd(1)
		asked:set_fd(0, quiet)
		asked:set_events(0, c.POLLIN)
		function pause(ms) c.poll(asked, ms) end
		function M.find(name)
			if name:find("/", 1, true) then return name end
			for folder in (os.getenv("PATH") or ""):gmatch("[^:]+") do
				local at = folder .. "/" .. name
				if files.find_file_type(at) == "file" and c.access(at, c.X_OK) then return at end
			end
		end
		local function environment(set)
			local all = {}
			for entry in M.read("/proc/self/environ"):gmatch("[^%z]+") do
				if (set or {})[entry:match("^[^=]*")] == nil then all[#all + 1] = entry end
			end
			local names = {}
			for name, value in pairs(set or {}) do names[#names + 1] = value and name or nil end
			table.sort(names)
			for _, name in ipairs(names) do all[#all + 1] = name .. "=" .. set[name] end
			return all
		end
		local function listed(texts)
			local list = ffi.new("const char *[?]", #texts + 1)
			for index, text in ipairs(texts) do list[index - 1] = text end
			return ffi.cast("char *const *", list), list
		end
		function M.replace(words, how)
			local at = M.find(words[1]) or fail("there is no " .. words[1])
			io.stdout:flush()
			local all = environment(how and how.set)
			local own_words, first = listed(words)
			local own_environment, second = listed(all)
			ffi.C.execve(at, own_words, own_environment)
			fail("cannot start " .. at .. (first and second and ""))
		end
		function M.limit_memory(bytes)
			local limit = c.new.rlimit(1)
			limit:set_rlim_cur(0, bytes)
			limit:set_rlim_max(0, bytes)
			must(c.setrlimit(c.RLIMIT_AS, limit), "cannot limit the memory")
		end
		function start(words, how)
			local at = M.find(words[1])
			if not at then
				if how.said ~= "nothing" then io.stderr:write("there is no ", words[1], "\n") end
				return function() return MISSING, "" end
			end
			io.stdout:flush()
			-- The files that it's given. As a shell does it, this process' own 0 to 2 lead to them while it's started: the binding hands no descriptor to a program twice, as
			-- "output" needs it, nor this process' own. Each is a file that is made here, or one of these three.
			local given, before, text, nowhere = {}, {}, nil, nil
			local function lead(fd, number)
				before[fd] = before[fd] or ffi.C.fcntl(fd, c.F_DUPFD_CLOEXEC, ffi.new("int", 3))
				assert(ffi.C.dup2(number, fd) == fd, "cannot lead a descriptor elsewhere")
			end
			-- The standard error may lead elsewhere by then.
			local function lead_back()
				for fd, number in pairs(before) do
					ffi.C.dup2(number, fd)
					ffi.C.close(number)
				end
			end
			local function number_of(where)
				if where == "error" then return c.STDERR_FILENO end
				if where == "nothing" then
					nowhere = nowhere or ffi.C.open("/dev/null", c.O_WRONLY + c.O_CLOEXEC)
					return nowhere
				end
				local file
				if where == "text" then
					file = must(files.in_memory("output", ""))
					text = file
				else
					if files.find_file_type(where[1]) then must(files.remove(where[1])) end
					file = must(files.create(where[1]))
					must(files.set_rights(where[1], 420)) -- 0644
					given[#given + 1] = file
				end
				return file.fd:get_number()
			end
			if how.input then
				given[1] = must(files.in_memory("input", how.input))
				must(given[1]:seek(0))
			end
			local output = how.output and number_of(how.output) or c.STDOUT_FILENO
			local said = how.said and (how.said == "output" and output or number_of(how.said))
			local all = environment(how.set)
			if how.input then lead(0, given[1].fd:get_number()) end
			if how.output then lead(1, output) end
			if said then lead(2, said) end
			local _, actions = c.posix_spawn_file_actions_init()
			if how.at then assert(c.posix_spawn_file_actions_addchdir_np(actions, how.at)) end
			local id, why = ending.spawn(at, actions, nil, words, all)
			lead_back()
			c.posix_spawn_file_actions_destroy(actions)
			for _, file in ipairs(given) do file:close() end
			if nowhere then ffi.C.close(nowhere) end
			if not id then
				if why == c.EAGAIN then fail("asked to end") end
				io.stderr:write("cannot start ", at, ": ", c.strerror(why), "\n")
				return function() return MISSING, "" end
			end
			local until_ms, is_late = how.seconds and M.now_ms() + how.seconds * 1000, false
			return function(may_wait)
				repeat
					local gone, status = c.waitpid(id, (may_wait and not until_ms) and 0 or c.WNOHANG)
					if gone and gone ~= 0 then
						-- WTERMSIG and WEXITSTATUS of sys/wait.h
						local signal, all = status % 128, ""
						if text then
							must(text:seek(0))
							all = must(text:read(must(text:size())))
							text:close()
						end
						return is_late and TOO_LATE or signal > 0 and 128 + signal or math.floor(status / 256) % 256, all
					end
					if until_ms and M.now_ms() >= until_ms then
						is_late, until_ms = true, nil
						c.kill(id, c.SIGTERM)
					elseif may_wait and until_ms then pause(5) end
				until not may_wait
			end
		end
		local time = c.new.timespec(1)
		function M.now_ms()
			c.clock_gettime(c.CLOCK_MONOTONIC, time)
			return time:get_tv_sec(0) * 1000 + time:get_tv_nsec(0) / 1e6
		end
	end

	function M.run(words, how) return start(words, how or {})(true) end
	function M.leave(words, how) start(words, how or {}) end
	function M.must(words, how)
		local code, text = M.run(words, how)
		if code ~= 0 then fail(words[1] .. " ended with " .. code) end
		return text
	end
	function M.each(jobs, most, ended)
		local running, next_one, all_good, goes_on = {}, 1, true, true
		while true do
			while goes_on and #running < most and jobs[next_one] do
				local job = jobs[next_one]
				local ok, look = pcall(start, job.words, job.how or {})
				if not ok then
					-- What it writes to may be removed after this.
					for _, one in ipairs(running) do one.look(true) end
					error(look, 0)
				end
				running[#running + 1] = { job = job, look = look }
				next_one = next_one + 1
			end
			if #running == 0 then return all_good end
			local has_ended = false
			for index = #running, 1, -1 do
				local one = running[index]
				local code, text = one.look(false)
				if code then
					table.remove(running, index)
					has_ended, all_good = true, all_good and code == 0
					if ended and ended(one.job, code, text) == false then goes_on = false end
				end
			end
			if not has_ended then pause(5) end
		end
	end

	function M.processors()
		if is_windows then return tonumber(os.getenv("NUMBER_OF_PROCESSORS")) or 1 end
		local count = 0
		for part in M.read("/proc/self/status"):match("\nCpus_allowed_list:%s*([^\n]*)"):gmatch("[^,]+") do
			local first, last = part:match("^(%d+)%-(%d+)$")
			count = count + (first and last - first + 1 or 1)
		end
		return count
	end

	function M.lock_of_user(name, count)
		if is_windows then return end
		local all = {}
		for index = 1, count do
			local p = ("/tmp/%s-%d-%d"):format(name, c.getuid(), index)
			local new = files.create(p)
			if new then new:close() end
			-- Without O_CLOEXEC: what is started has it, too, so it's locked as long as any of that runs.
			all[index] = assert(c.open(p, c.O_RDONLY), "cannot open " .. p)
		end
		for _, own in ipairs(all) do if c.flock(own, c.LOCK_EX + c.LOCK_NB) then return end end
		c.flock(all[1], c.LOCK_EX)
	end

	-- The rest ---------------------------------------------------------------------------------------

	function M.fresh(within)
		within = within or must(files.path_from_native_path(is_windows and os.getenv("TEMP") or M.get("TMPDIR") or "/tmp"))
		local folder = within .. "/pdog." .. hash.hex(own_files.random(8))
		must(files.make_private(folder))
		return folder
	end
	local depth = 0
	function M.temporary(body, within)
		local ending = not is_windows and modules.require("linux.termination_signals")(c)
		if ending and depth == 0 then ending.hold(true) end
		local folder = M.fresh(within)
		depth = depth + 1
		local result = { pcall(body, folder) }
		local is_gone, why = pcall(M.remove_all, folder)
		depth = depth - 1
		-- Ends this process here if it was asked to.
		if ending and depth == 0 then ending.hold(false) end
		if not result[1] then error(result[2], 0) end
		if not is_gone then error(why, 0) end
		return unpack(result, 2, table.maxn(result))
	end

	function M.main(name, body)
		local ok, code = xpcall(body, function(trouble)
			return getmetatable(trouble) == Failure and trouble or debug.traceback(tostring(trouble), 2)
		end)
		if not ok then io.stderr:write(name, ": ", tostring(code), "\n") end
		os.exit(ok and (code or 0) or 1)
	end
	return M
end
