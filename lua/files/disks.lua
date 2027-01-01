-- Asynchronous disk access: separate processes do all blocking operations (files.disk_worker_tasks), so that a disk that must spin up, or an unreachable network drive, never blocks the program.
--
--   disks({ start, wake, now_ms, is_low }) -> disk() -> a Disk, for one folder, so that a slow one only delays itself; close(): ends all processes. start: of worker_process.lua. is_low: they have low priority
--   Disk: ask(name, given, done): done(values, why): values: nil if it failed. why: nil if the process ended before it answered, so that the outcome is unknown
--     What a Disk asks is done in order, by one process, which it has to itself until all is answered. Then others get it, unless a file is being written: hold(), let_go()
--     A process without work ends after IDLE_MS
local process_protocol = require("library_process.protocol")
local worker_processes = require("worker_process")
local streams = require("net.streams")

-- MOST: processes at once. Further Disks wait. High, since each can be held up by a disk that doesn't answer.
local IDLE_MS, MOST = 10000, 32

--: local Value = process_protocol.Value
--: Done = Function({ Optional(List(Value)), Optional(String) }, {})
--: Options = { start = worker_processes.StartWorkerProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), is_low = Optional(Boolean) }
--: Disk = { ask = Function({ String, List(Value), Done }, {}), acquire = Function({}, {}), release = Function({}, {}) }
-- count: of requests without an answer. rest(): when it might be free
--: Process = { link = Optional(streams.Link), waiting = Map(Number, Done), last = Number, count = Number, free_since = Number, rest = Function({}, {}), ended = Function({}, {}) }

return function(opts)
	--: is(opts, Options)
	-- free: the one that worked last is at the end, and is taken first, so that the others can end.
	local all, free, queue = {}, {}, {}
	--: is(all, List(Process)); is(free, List(Process)); is(queue, List(Function({}, {})))
	local is_closed = false
	local function without(list, process)
		--: is(list, List(Process)); is(process, Process)
		for i, each in ipairs(list) do if each == process then return table.remove(list, i) end end
		return nil
	end
	local function end_(process)
		--: is(process, Process)
		--: returns()
		local link = process.link
		if not link then return end
		process.link = nil
		link:close()
		without(all, process)
		without(free, process)
		local left = process.waiting
		process.waiting, process.count = {}, 0
		process.ended()
		for _, done in pairs(left) do done(nil, nil) end
		local next_ = table.remove(queue, 1)
		if next_ then next_() end
	end
	local function end_idle()
		--: returns()
		local before = opts.now_ms() - IDLE_MS
		while free[1] and free[1].free_since <= before do end_(free[1]) end
		opts.schedule(end_idle, free[1] and free[1].free_since + IDLE_MS or nil)
	end
	local function nothing() end
	local function release(process)
		--: is(process, Process)
		process.rest, process.ended = nothing, nothing
		process.free_since = opts.now_ms()
		free[#free + 1] = process
		local next_ = table.remove(queue, 1)
		if next_ then return next_() end
		if #free == 1 then opts.schedule(end_idle, process.free_since + IDLE_MS) end
	end
	local function start()
		--: returns(Optional(Process), Optional(String))
		local stream, error_message = opts.start("files/disk_worker_start.lua", opts.is_low and { "low" } or {})
		if not stream then return nil, error_message end
		local read = process_protocol.reader()
		local process = { link = nil, waiting = {}, last = 0, count = 0, free_since = 0, rest = nothing, ended = nothing } --: is(process, Process)
		process.link = streams.create_link(stream, { on_data = function(data)
			local messages = read(data)
			if not messages then return end_(process) end
			for _, message in ipairs(messages) do
				local done = process.waiting[message.id]
				if done then
					process.waiting[message.id], process.count = nil, process.count - 1
					local why_not = message.values[1]
					if message.word == "done" then done(message.values, nil) else done(nil, type(why_not) == "string" and why_not or "unknown error") end
				end
			end
			process.rest()
		end, on_ended = function() end_(process) end })
		all[#all + 1] = process
		return process, nil
	end
	local function send(process, name, values, done)
		--: is(process, Process); is(name, String); is(values, List(Value)); is(done, Done)
		--: returns()
		local link = process.link
		if not link then return done(nil, nil) end
		process.last, process.count = process.last + 1, process.count + 1
		process.waiting[process.last] = done
		local message = { word = "do", id = process.last, name = name, values = values }
		--: is(message, process_protocol.Message)
		link:send(process_protocol.write(message))
	end

	local function disk()
		--: returns(Disk)
		local mine, held, asked = nil, 0, {}
		--: is(mine, Optional(Process)); is(held, Number); is(asked, List({ name = String, given = List(Value), done = Done }))
		local function rest()
			local process = mine
			if not process or process.count > 0 or held > 0 then return end
			mine = nil
			release(process)
		end
		local function go_on()
			--: returns()
			if is_closed then return end
			local process, why = table.remove(free), nil
			if not process then process, why = start() end
			local all_asked = asked
			asked = {}
			if not process then
				local reason = why or "the process for disk access couldn't be started"
				-- Later: whoever asks doesn't expect an answer yet.
				return opts.schedule(function() for _, one in ipairs(all_asked) do one.done(nil, reason) end end, opts.now_ms())
			end
			mine = process
			process.rest, process.ended = rest, function() mine, held = nil, 0 end
			for _, one in ipairs(all_asked) do send(process, one.name, one.given, one.done) end
		end
		local own = { ask = function(name, values, done)
			--: is(name, String); is(values, List(Value)); is(done, Done)
			local process = mine
			if process then return send(process, name, values, done) end
			asked[#asked + 1] = { name = name, given = values, done = done }
			if #asked > 1 then return end
			if #free > 0 or #all < MOST then return go_on() end
			queue[#queue + 1] = go_on
		end, acquire = function() held = held + 1 end, release = function()
			held = math.max(0, held - 1)
			rest()
		end } --: is(own, Disk)
		return own
	end
	return disk, function()
		is_closed = true
		opts.schedule(end_idle, nil)
		queue = {}
		local process = all[1]
		while process do
			end_(process)
			process = all[1]
		end
	end
end
