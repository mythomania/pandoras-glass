-- Runs programs, on Windows. Nothing here waits: what a program writes and how it ends is told while the program waits for something.
--
--   commands(opts) -> commands.process_runner's Commands; opts: { c, memory, turns, files, random, notes, now_ms, environment, is_shut_in, log }: as windows.system has them.
--     environment: "NAME=value", what every program gets; without SystemRoot, most don't start. is_shut_in: whether each runs in an AppContainer of its own, which gets at nothing but the
--     places that it's given and the network, if it may. What it can use is noted in the access lists of these files while it runs, and in `notes`, a folder where windows.system finds it after a crash. What Windows can't shut in isn't run
-- A program and all that it starts are in a job object, so they end together.
local hash = require("web.hash")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local path = require("path")
local places_of = require("commands.path_capabilities")
local running = require("commands.process_runner")
local starting = require("windows.starting")
local texts = require("windows.buffer_strings")
local turns_of = require("windows.event_loop")
local win = require("c.win")
local words = require("commands.argument_list")

--: local Call = words.Call
--: local Place = places_of.PathCapability
--: local Refusal = running.StartErrorCode
--: local How = running.RunOptions
--: local Change = running.ProcessFileChange
--: local Changes = running.FileChanges
--: local Ending = running.ProcessResult
--: local On = running.ProcessListener
--: Options = { c = win.Library, memory = memories.Memory, turns = turns_of.M, files = on_disk.FileSystem, random_bytes = Function({ Number }, { String }), notes = String, now_ms = Function({}, { Number }), environment = List(String), is_shut_in = Boolean, log = Function({ String }, {}) }
--: Seen = { size = Number, mtime = Number, mtime_nsec = Number }
--: Snapshot = { files = Map(String, Seen), is_whole = Boolean }

local CHUNK, MOST_AT_ONCE = 65536, 1048576
local LOOK_MS = 10
-- How long it has to end by itself after stop, and how long its pipes may stay open after it ended.
local GRACE_MS, LEFT_OPEN_MS = 3000, 500
local MOST_FILES = 5000

-- winerror.h
local WHY = { [2] = "missing", [3] = "missing", [5] = "not_allowed", [8] = "not_now", [14] = "not_now", [32] = "not_now", [1260] = "not_allowed", [1455] = "not_now" }
--: is(WHY, Map(Number, Refusal))
local function refusal(code)
	--: is(code, Optional(Number))
	--: returns(Refusal)
	return WHY[math.abs(code or 0)] or "wrong"
end

return function(opts)
	--: is(opts, Options)
	local c, turns, files = opts.c, opts.turns, opts.files
	local places, start = places_of(), starting(c, opts.memory, turns).program
	local text = texts(c, opts.memory)
	local why_of = text.why

	-- What is there now, in the places that a program may write to.
	local function snapshot(wanted)
		--: is(wanted, List(Place))
		--: returns(Snapshot)
		local seen = {} --: is(seen, Map(String, Seen))
		local count, is_whole = 0, true
		local function look(at)
			--: is(at, String)
			--: returns()
			local status = files.status(at)
			if not status then return end
			count = count + 1
			if count > MOST_FILES then
				is_whole = false
				return
			end
			if status.file_type == "dir" then
				for _, entry in ipairs(files.list_directory(at) or {}) do
					if count <= MOST_FILES then look(path.join(at, entry.name)) end
				end
			else seen[at] = { size = status.size, mtime = status.mtime, mtime_nsec = status.mtime_nsec } end
		end
		for _, place in ipairs(wanted) do look(place.path) end
		return { files = seen, is_whole = is_whole }
	end
	local function compare(before, after)
		--: is(before, Snapshot); is(after, Snapshot)
		--: returns(Changes)
		local list = {} --: is(list, List(Change))
		for at, now in pairs(after.files) do
			local was = before.files[at]
			if not was then list[#list + 1] = { path = at, change_type = "new" }
			elseif was.size ~= now.size or was.mtime ~= now.mtime or was.mtime_nsec ~= now.mtime_nsec then list[#list + 1] = { path = at, change_type = "changed" } end
		end
		for at in pairs(before.files) do
			if not after.files[at] then list[#list + 1] = { path = at, change_type = "gone" } end
		end
		table.sort(list, function(a, b) return a.path < b.path end)
		return { changed_files = list, is_complete = before.is_whole and after.is_whole }
	end

	local function shut(program, handed, has_network)
		--: is(program, String); is(handed, List(Place)); is(has_network, Boolean)
		--: returns(Optional(win.win_container), Optional(String), Optional(Refusal))
		local container, code = c.win_shut("pdog." .. hash.hex_from_bytes(opts.random_bytes(16)), has_network and 1 or 0, opts.notes)
		if not container then return nil, "it can't be shut in: " .. why_of(code), refusal(code) end
		-- What comes with it is usually beside it.
		local wanted, rights = { path.dirname(program) }, { "read" } --: is(rights, List(String))
		for _, place in ipairs(handed) do wanted[#wanted + 1], rights[#rights + 1] = place.root_path, place.access end
		for index, at in ipairs(wanted) do
			local ok, reason = c.win_let_at(container, at, rights[index] == "write" and 1 or 0)
			-- Programs of Windows itself can be read by every container, and nobody but Windows may change that.
			if not ok and index > 1 then
				c.win_unshut(container)
				return nil, "it can't be given " .. at .. ": " .. why_of(reason), refusal(reason)
			end
		end
		return container, nil, nil
	end

	local Run = {}
	Run.__index = Run
	local function send(self)
		--: is(self, Run)
		--: returns()
		local to = self.program.to
		while #self.queue > 0 do
			local first = self.queue[1] or ""
			local n = to:write(first)
			if n == 0 then return to:watch(function() send(self) end, "write") end
			if n then
				self.queued = self.queued - n
				if n == #first then table.remove(self.queue, 1) else self.queue[1] = first:sub(n + 1) end
			else
				-- It doesn't read any more, which is no failure.
				self.queue, self.queued, self.is_input_done = {}, 0, true
			end
		end
		to:watch(nil)
		-- What was given to the pipe still arrives.
		if self.is_input_done then to:close() end
	end
	function Run:write(bytes)
		--: is(bytes, String)
		--: returns()
		if self.is_input_done or bytes == "" then return end
		self.queue[#self.queue + 1] = bytes
		self.queued = self.queued + #bytes
		send(self)
	end
	function Run:finish_input()
		if self.is_input_done then return end
		self.is_input_done = true
		send(self)
	end
	function Run:get_buffered_byte_count() return self.queued end

	-- Takes what a pipe has. told: nil if nobody wants it, but it has to be taken, or the program stands still.
	local function take(self, which)
		--: is(self, Run); is(which, Number)
		--: returns()
		local stream = which == 1 and self.program.from or self.program.said
		local told, got = self.told[which], 0
		while got < MOST_AT_ONCE and not self.is_held do
			local piece = stream:read(CHUNK)
			if not piece then
				stream:close()
				self.is_open[which] = nil
				return self.look()
			end
			if piece == "" then return end
			got = got + #piece
			if told then told(piece) end
		end
	end
	local function hear(self)
		--: is(self, Run)
		--: returns()
		for which in pairs(self.is_open) do
			local stream = which == 1 and self.program.from or self.program.said
			stream:watch(not self.is_held and function() take(self, which) end or nil, "read")
		end
	end
	function Run:pause_reading()
		self.is_held = true
		hear(self)
	end
	function Run:resume_reading()
		if not self.is_held then return end
		self.is_held = false
		hear(self)
	end
	function Run:stop()
		if self.is_over or self.stop_at then return end
		-- Only what has a window can be asked to end.
		self.stop_at = opts.now_ms() + (c.win_ask_to_end(self.program.own) ~= 0 and GRACE_MS or 0)
		self:resume_reading()
		self.look()
	end
	--: extends(Run, running.RunningProcess)

	local Program = {}
	Program.__index = Program
	function Program:run(call, how, on)
		--: is(call, Call); is(how, How); is(on, On)
		--: returns(Optional(Run), Optional(String), Optional(Refusal))
		if call.program ~= self.name then return nil, "this is " .. self.name .. ", and the call is for " .. call.program, "wrong" end
		local writable, handed = {}, { how.process_working_directory } --: is(writable, List(Place)); is(handed, List(Place))
		for _, place in ipairs(call.path_capabilities) do handed[#handed + 1] = place end
		for _, place in ipairs(handed) do
			if not places.is_issued_capability(place) then return nil, "nobody gave " .. place.path, "not_allowed" end
			if place.access == "write" then writable[#writable + 1] = place end
		end
		local container = nil --: is(container, Optional(win.win_container))
		if opts.is_shut_in then
			local made, why, reason = shut(self.path, handed, how.allows_network == true)
			if not made then return nil, why, reason end
			container = made
		end
		local environment = {} --: is(environment, List(String))
		for _, entry in ipairs(opts.environment) do environment[#environment + 1] = entry end
		for _, entry in ipairs(how.environment or {}) do environment[#environment + 1] = entry end
		-- Without it, Windows doesn't start what is in a container (ERROR_ENVVAR_NOT_FOUND). The program gets the path of a folder that only its container has.
		if container then
			local own = text.take(function(room) return c.win_about(c.WIN_LOCAL_DATA, room) end)
			environment[#environment + 1] = "LOCALAPPDATA=" .. files.native_path_from_path(own or "/C:/")
		end
		local limits, before, began = how.resource_limits, how.records_file_changes and snapshot(writable) or nil, opts.now_ms()
		local program, why, code = start({ path = self.path, words = call.arguments, directory = how.process_working_directory.path, environment = environment, container = container,
			most_bytes = limits and limits.max_memory_bytes, pipes = how.uses_separate_pipes and c.WIN_PIPES_3_AND_4 or c.WIN_USUAL_PIPES })
		if not program then
			if container then c.win_unshut(container) end
			return nil, why, refusal(code)
		end
		local run = setmetatable({ program = program, is_open = { true, true }, told = {}, queue = {}, queued = 0, is_input_done = false, is_held = false, is_over = false, is_too_long = false, stop_at = nil,
			look = function() end }, Run)
		--: is(run.is_open, Map(Number, Boolean)); is(run.told, Map(Number, Function({ String }, {}))); is(run.queue, List(String)); is(run.stop_at, Optional(Number))
		if on.on_output then run.told[1] = on.on_output end
		if on.on_stderr then run.told[2] = on.on_stderr end
		local ending, ended_at, unwatch = nil, 0, function() end --: is(ending, Optional(Ending))
		function run.look()
			if run.is_over then return end
			local now = opts.now_ms()
			if not ending then
				local result = c.win_program_result(program.own)
				if result < 0 then
					local seconds = limits and limits.max_duration_seconds
					if seconds and not run.stop_at and now - began >= seconds * 1000 then
						run.is_too_long = true
						return run:stop()
					end
					if run.stop_at and now >= run.stop_at then c.win_end(program.own) end
					local next_look = run.stop_at and now + LOOK_MS or seconds and began + seconds * 1000 or nil
					return turns.wake(run.look, next_look)
				end
				ended_at = now
				ending = { process_exit_code = result, termination_signal = nil, was_stopped = run.stop_at ~= nil and not run.is_too_long, has_exceeded_time_limit = run.is_too_long, duration_ms = now - began, file_changes = nil }
			end
			-- The last it wrote may still be in the pipes.
			if next(run.is_open) and (run.is_held or now - ended_at < LEFT_OPEN_MS) then return turns.wake(run.look, now + LOOK_MS) end
			run.is_over = true
			turns.wake(run.look, nil)
			unwatch()
			run.is_open, run.queue, run.queued = {}, {}, 0
			run.is_input_done = true
			program.close()
			if container then c.win_unshut(container) end
			local told = ending
			if before and told then told.file_changes = compare(before, snapshot(writable)) end
			if told then on.on_exit(told) end
		end
		unwatch = turns.watch(function() return ending == nil and c.win_program_result(program.own) >= 0 end, run.look)
		hear(run)
		if not how.accepts_input then run:finish_input() end
		run.look()
		return run, nil, nil
	end
	--: extends(Program, running.Program)

	-- The name of a program can go without its ending, as people write it.
	local function open(where)
		--: is(where, String)
		--: returns(Optional(running.Program), Optional(String), Optional(Refusal))
		if not path.is_absolute(where) then return nil, "a program needs an absolute path", "wrong" end
		-- What has no ending could be a script for another system beside it.
		local own = files.find_file_type(where .. ".exe") == "file" and where .. ".exe" or files.find_file_type(where) == "file" and where or nil
		if not own then return nil, where .. " isn't there", "missing" end
		return setmetatable({ path = own, name = where:match("[^/]*$") or where, is_sandboxed = opts.is_shut_in }, Program), nil, nil
	end
	return { place = places.issue_capability, open = open }
end
