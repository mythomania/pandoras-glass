-- processes(options) -> the processes.running_program.RunningPrograms of this computer's kernel, and one(pid, began) -> the RunningProgram of the process with this number that began then
-- (starttime of /proc/PID/stat); nil: it has ended. options:
--   tools; machine: linux.proc_and_sys; read_file(path) -> text or nil, for /proc alone; watch: linux.watcher's watch_process; signal(pid, which) -> whether it was sent, and why not
--   user_id, below: only those of this user, and only what this process has started, nil for any. Whoever has the RunningPrograms gets no others
--
-- A process is paused together with all that it has started. What it started and let go of (a daemon) belongs to nobody any more, and is on its own in the
-- list. The kernel has no name for "all of it": they are looked for until there is no new one, which ends, as one that is stopped starts nothing. Who started the process
-- can see that it was stopped, as a shell does.
--
-- A number is used again for another process at some time. So each is known by when it began, too, and that is looked at right before a signal. Between
-- the two are microseconds in which it could end and all other numbers be used up: libc has no way yet to send a signal to a descriptor of a process.
local proc_and_sys = require("linux.proc_and_sys")
local results = require("results")
local running = require("processes.running_program")

local Machine = {} --: is_interface(Machine)
function Machine.processes()
	--: returns(List(Number))
end
function Machine.process(process_id)
	--: is(process_id, Number)
	--: returns(Optional(proc_and_sys.Process), Optional(String))
end
--: Signal = OneOf("stop", "continue", "terminate", "kill")
--: Options = { event_loop = results.EventLoop, machine = Machine, read_file = Function({ String }, { Optional(String) }), watch = Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }),
--:     signal = Function({ Number, Signal }, { Boolean, Optional(String) }), user_id = Optional(Number), ancestor_pid = Optional(Number) }
--: is_data_type(Options)
--: Known = { pid = Number, began = Number }

-- include/asm-generic/param.h: USER_HZ, in which /proc counts time on every architecture that this runs on.
local TICKS = 100
-- How many are read before others have their turn, and how often it's asked whether a process has stopped (ms).
local AT_ONCE, LOOK_MS = 64, 2

return function(options)
	--: is(options, Options)
	local tools, machine = options.event_loop, options.machine
	local knowns = weak_map() --: is(knowns, Map(running.RunningProgram, Known))

	-- One that is dead but not yet asked about by who started it doesn't run any more.
	local function look(known)
		--: is(known, Known)
		--: returns(Optional(proc_and_sys.Process))
		local own = machine.process(known.pid)
		if not own or own.fields.starttime ~= known.began or own.state == "Z" or own.state == "X" then return nil end
		return own
	end
	local function is_stopped(own)
		--: is(own, proc_and_sys.Process)
		--: returns(Boolean)
		return own.state == "T" or own.state == "t"
	end

	-- What this one has started, and those what they have, not itself.
	local function all_below(known)
		--: is(known, Known)
		--: returns(List(Known))
		local children, all = {}, {}
		--: is(children, Map(Number, List(Known))); is(all, List(Known))
		for _, pid in ipairs(machine.processes()) do
			local own = machine.process(pid)
			local parent, began = own and own.fields.ppid, own and own.fields.starttime
			if own and parent and began and own.state ~= "Z" then
				local list = children[parent] or {}
				list[#list + 1] = { pid = pid, began = began }
				children[parent] = list
			end
		end
		local function add(pid)
			--: is(pid, Number)
			--: returns()
			for _, one in ipairs(children[pid] or {}) do
				all[#all + 1] = one
				add(one.pid)
			end
		end
		add(known.pid)
		return all
	end

	-- nil, or why not. One that is gone is fine: nothing is left to do with it.
	local function send(known, which)
		--: is(known, Known)
		--: is(which, Signal)
		--: returns(Optional(String))
		if not look(known) then return nil end
		local was_sent, why = options.signal(known.pid, which)
		if was_sent or not look(known) then return nil end
		return why or "the kernel refuses it"
	end

	-- done(why): once all of it stands still, or nil as why. A signal arrives a little after it was sent.
	local function stop_all(known, steps, done)
		--: is(known, Known)
		--: is(steps, results.OperationSequence)
		--: is(done, Function({ Optional(String) }, {}))
		--: returns()
		local is_over = false
		local again = function() end
		again = function()
			if is_over then return end
			local waits = false
			local all = all_below(known)
			table.insert(all, 1, known)
			for _, one in ipairs(all) do
				local own = look(one)
				if own and not is_stopped(own) then
					waits = true
					local why = send(one, "stop")
					if why then
						is_over = true
						return done(why)
					end
				end
			end
			if waits then return tools.schedule(again, tools.now_ms() + LOOK_MS) end
			is_over = true
			done(nil)
		end
		steps.set_current_operation({ cancel = function()
			if is_over then return end
			is_over = true
			tools.schedule(again, nil)
			done("stopped")
		end })
		tools.schedule(again, tools.now_ms())
	end
	local function go_on_all(known)
		--: is(known, Known)
		--: returns(Optional(String))
		local trouble = nil --: is(trouble, Optional(String))
		-- Itself last: until then it can't see that some of what it started go on and some don't.
		for _, one in ipairs(all_below(known)) do trouble = send(one, "continue") or trouble end
		return send(known, "continue") or trouble
	end

	local function wait_for_end(known, begin, told)
		--: is(known, Known)
		--: is(begin, Function({}, { Optional(String) }))
		--: is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local is_over, stop_watching = false, function() end
		local function tell(result)
			--: is(result, results.Result(results.NoValue))
			--: returns()
			if is_over then return end
			is_over = true
			stop_watching()
			told(result)
		end
		tools.schedule(function()
			if is_over then return end
			-- First, so that its end can't be missed; and if the number belongs to another one by now, look says so.
			local stop, why = options.watch(known.pid, function() tell(results.success_without_value) end)
			if not look(known) then
				if stop then stop() end
				return tell(results.success_without_value)
			end
			if not stop then return tell(results.failed(why or "it can't be watched")) end
			stop_watching = stop
			local trouble = begin()
			if trouble then tell(results.failed(trouble)) end
		end, tools.now_ms())
		return { cancel = function() tell({ discriminator = "unclear", error_message = "it was asked to end, and may still do so" }) end }
	end

	local function kilobytes(text, key)
		--: is(text, String)
		--: is(key, String)
		--: returns(Number)
		return (tonumber(text:match("\n" .. key .. ":%s*(%d+)") or "") or 0) * 1024
	end

	local began_at = tonumber((options.read_file("/proc/stat") or ""):match("\nbtime (%d+)") or "")
	local function program_of(known, own)
		--: is(known, Known)
		--: is(own, proc_and_sys.Process)
		--: returns(running.RunningProgram)
		local name = own.command
		-- The kernel keeps 15 bytes of it.
		local whole = (own.arguments[1] or ""):match("[^/]*$") or ""
		if whole:sub(1, #name) == name then name = whole end

		local function measure(told)
			--: is(told, results.ResultCallback(running.Use))
			--: returns(results.Operation)
			if not look(known) then return results.deliver_later(tools, told, results.failed("it has ended")) end
			local seconds = 0
			local use = { processor_seconds = nil, memory_bytes = 0, read_bytes = nil, written_bytes = nil }
			--: is(use, running.Use)
			local all = all_below(known)
			table.insert(all, 1, known)
			local read, written = 0, 0
			--: is(read, Optional(Number)); is(written, Optional(Number))
			for i, one in ipairs(all) do
				local now = look(one)
				if now then
					-- Of its children, those that ended already are counted in it once it asked about them.
					seconds = seconds + ((now.fields.utime or 0) + (now.fields.stime or 0) + (now.fields.cutime or 0) + (now.fields.cstime or 0)) / TICKS
					use.memory_bytes = use.memory_bytes + kilobytes(options.read_file(("/proc/%d/status"):format(one.pid)) or "", "RssAnon")
					local io = options.read_file(("/proc/%d/io"):format(one.pid))
					local more_read, more_written = tonumber((io or ""):match("\nread_bytes: (%d+)") or ""), tonumber((io or ""):match("\nwrite_bytes: (%d+)") or "")
					read, written = read and more_read and read + more_read, written and more_written and written + more_written
				elseif i == 1 then return results.deliver_later(tools, told, results.failed("it has ended")) end
			end
			use.processor_seconds, use.read_bytes, use.written_bytes = seconds, read, written
			return results.deliver_later(tools, told, results.success(use))
		end

		local program = { name = name, command = #own.arguments > 0 and table.concat(own.arguments, " ") or nil, started_at_unix_seconds = began_at and began_at + known.began / TICKS or nil,
			find_state = function(told)
				local now, state = look(known), "ended"
				--: is(state, running.State)
				if now then state = is_stopped(now) and "paused" or "running" end
				return results.deliver_later(tools, told, results.success(state))
			end, measure = measure, pausing = { pause = function(told)
				if not look(known) then return results.deliver_later(tools, told, results.failed("it has ended")) end
				local steps = results.create_operation_sequence()
				stop_all(known, steps, function(why)
					if steps.is_canceled() then
						go_on_all(known)
						return told({ discriminator = "stopped" })
					end
					if why then
						go_on_all(known)
						return told(results.failed(why))
					end
					told(results.success_without_value)
				end)
				return steps.operation
			end, go_on = function(told)
				if not look(known) then return results.deliver_later(tools, told, results.failed("it has ended")) end
				local why = go_on_all(known)
				return results.deliver_later(tools, told, why and results.failed(why) or results.success_without_value)
			end }, ask_to_end = function(told)
				return wait_for_end(known, function()
					local why = send(known, "terminate")
					return why or go_on_all(known)
				end, told)
			end, end_now = function(told)
				return wait_for_end(known, function()
					-- Its own first, so that it starts nothing in place of what ends.
					local all = all_below(known)
					local why = send(known, "kill")
					for _, one in ipairs(all) do why = send(one, "kill") or why end
					return why
				end, told)
			end, is_same_as = function(other)
				local theirs = knowns[other]
				return theirs ~= nil and theirs.pid == known.pid and theirs.began == known.began
			end }
		--: is(program, running.RunningProgram)
		knowns[program] = known
		return program
	end

	return { one = function(pid, began)
		--: is(pid, Number); is(began, Number)
		local known = { pid = pid, began = began } --: is(known, Known)
		local own = look(known)
		return own and program_of(known, own) or nil
	end, list = function(told)
		--: is(told, results.ResultCallback(List(running.RunningProgram)))
		local numbers, at, is_over = machine.processes(), 1, false
		local seen, children = {}, {}
		--: is(seen, Map(Number, proc_and_sys.Process)); is(children, Map(Number, List(Number)))
		local wanted, below = options.user_id, options.ancestor_pid
		local function finish()
			local all, chosen = {}, {}
			--: is(all, List(running.RunningProgram)); is(chosen, List(Number))
			if below then
				local function add(pid)
					--: is(pid, Number)
					--: returns()
					for _, one in ipairs(children[pid] or {}) do
						chosen[#chosen + 1] = one
						add(one)
					end
				end
				add(below)
			else chosen = numbers end
			for _, pid in ipairs(chosen) do
				local own = seen[pid]
				local began = own and own.fields.starttime
				if own and began then all[#all + 1] = program_of({ pid = pid, began = began }, own) end
			end
			is_over = true
			told(results.success(all))
		end
		local go_on = function() end
		go_on = function()
			if is_over then return end
			for _ = 1, AT_ONCE do
				local pid = numbers[at]
				if not pid then return finish() end
				at = at + 1
				local own = machine.process(pid)
				local parent = own and own.fields.ppid
				if own and parent and own.state ~= "Z" and own.state ~= "X" then
					local list = children[parent] or {}
					list[#list + 1] = pid
					children[parent] = list
					local whose = wanted and tonumber((options.read_file(("/proc/%d/status"):format(pid)) or ""):match("\nUid:%s*(%d+)") or "")
					if not wanted or whose == wanted then seen[pid] = own end
				end
			end
			tools.schedule(go_on, tools.now_ms())
		end
		tools.schedule(go_on, tools.now_ms())
		return { cancel = function()
			if is_over then return end
			is_over = true
			tools.schedule(go_on, nil)
			told({ discriminator = "stopped" })
		end }
	end }
end
