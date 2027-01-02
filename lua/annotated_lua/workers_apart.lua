-- The processes that help a program of this folder, for workers.lua. Only on Linux.
--
--   start(programs, count, kept_in, program, arguments) -> { send, receive, stop }, or nil where it can't. programs: lua/script_host.lua. kept_in: the folder where results are kept, or ""
--     Each runs that program with these arguments and two more: "-" and its number.
--     send(index, line): what one reads next. receive() -> index, text: the next line that one wrote as "<its number> <text>"; text is "" once it has ended; nil when all have.
--     stop(): ends them. What they print is dropped
--   lines(sys) -> line, write: in such a process. sys: a WorkerContext of worker_process.lua. line(): the next line, or nil once there are no more. write(text): a line
local streams = require("net.streams")

local M = {}

-- What came and wasn't asked for yet: put(value), and take() -> the first one, or nil
local function new_queue()
	local list, first, last = {}, 1, 0
	return function(value) last, list[last + 1] = last + 1, value end, function()
		if first > last then return nil end
		local value = list[first]
		list[first], first = nil, first + 1
		return value
	end
end

-- got(line) for each line of what comes in pieces
local function in_lines(got)
	local rest = ""
	return function(piece)
		rest = rest .. piece
		local from = 1
		while true do
			local at = rest:find("\n", from, true)
			if not at then break end
			got(rest:sub(from, at - 1))
			from = at + 1
		end
		rest = rest:sub(from)
	end
end

function M.start(programs, count, kept_in, program, arguments)
	if programs.os ~= "Linux" then return nil end
	local c, memory = programs.c, programs.memory
	local socket = require("linux.sockets").create_socket_event_loop(c, memory, function(why) error(why, 0) end)
	local now_ms = require("linux.processes").create_process_functions(c).now_ms
	local start_worker_process = require("linux.worker_process").create_worker_process_starter({ c = c, memory = memory, architecture = programs.arch == "arm64" and "aarch64" or "x86_64", root = programs.root, socket_event_loop = socket, now_ms = now_ms })
	local links, open, put, take = {}, 0, new_queue()
	local function hear(index, text) put({ index, text }) end
	for index = 1, count do
		local words = { kept_in, program }
		for _, one in ipairs(arguments) do words[#words + 1] = one end
		words[#words + 1], words[#words + 2] = "-", ("%d"):format(index)
		local stream = start_worker_process("start=annotated_lua.worker", words)
		if stream then
			open = open + 1
			links[index] = streams.create_link(stream, { on_data = in_lines(function(line) hear(index, line:match("^%d+ ?(.*)$")) end), on_ended = function()
				open = open - 1
				hear(index, "")
			end })
		else hear(index, "") end
	end
	return {
		send = function(index, line) if links[index] then links[index]:send(line .. "\n") end end,
		receive = function()
			while true do
				local one = take()
				if one then return one[1], one[2] end
				if open == 0 then return nil end
				socket.wait_for_events(-1)
			end
		end,
		stop = function() for _, link in pairs(links) do link:close() end end,
	}
end

function M.lines(sys)
	local is_over, put, take = false, new_queue()
	local link = streams.create_link(sys.parent_stream, { on_data = in_lines(put), on_ended = function() is_over = true end })
	return function()
		while true do
			local line = take()
			if line or is_over then return line end
			sys.wait(-1)
		end
	end, function(text) link:send(text .. "\n") end
end

return M
