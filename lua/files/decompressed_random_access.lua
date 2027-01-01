-- Random access to compressed content that can only be read sequentially.
--
--   Stream: read(told): the next part, of any size; "" only at the end. One call at a time. close(): stops reading
--   unpacked.reader(tools, start, size, name) -> read_part of a File. start() -> a new Stream from the beginning. size: the expected size, or nil if unknown.
--     Reading or skipping forward continues the same Stream. Going back starts a new one. Calls of read_part run one at a time
--   unpacked.inflating(tools, file, from_byte, count_bytes, head, tail) -> a Stream: inflates this range of the file, with `head` before and `tail` behind it
--   unpacked.slowly(tools, steps, text, take, next_): take(slice) for each slice, letting other tasks run in between; take returns an error or nil. Then next_(that)
local files = require("files.file")
local create_inflate = require("inflate")
local memories = require("bind.memory")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), memory = memories.Memory }
--: extends(Tools, results.EventLoop)
--: Stream = { read = Function({ results.ResultCallback(String) }, { Running }), close = Function({}, {}) }

-- How many bytes are packed or unpacked before other tasks run. Packed bytes can expand a thousandfold.
M.IN_A_ROW, M.PACKED_IN_A_ROW = 131072, 16384
local PIECE = 2 ^ 20

function M.slowly(tools, steps, text, take, next_)
	--: is(tools, results.EventLoop)
	--: is(steps, results.OperationSequence)
	--: is(text, String)
	--: is(take, Function({ String }, { Optional(String) }))
	--: is(next_, Function({ Optional(String) }, {}))
	--: returns()
	local position = 0
	local function go_on()
		--: returns()
		if position >= #text then return next_(nil) end
		local why = take(text:sub(position + 1, position + M.IN_A_ROW))
		position = position + M.IN_A_ROW
		if why or position >= #text then return next_(why) end
		if steps.is_canceled() then return next_("it was stopped") end
		tools.schedule(go_on, tools.now_ms())
	end
	go_on()
end

function M.inflating(tools, file, from_byte, count_bytes, head, tail)
	--: is(tools, Tools)
	--: is(file, files.File)
	--: is(from_byte, Number)
	--: is(count_bytes, Optional(Number))
	--: is(head, String); is(tail, String)
	--: returns(Stream)
	local decoder, packed, packed_at, read, is_all, is_over = create_inflate(tools.memory).create_decoder(), head, 0, 0, false, false
	return { close = function() is_over = true end, read = function(callback)
		local steps, parts = results.create_operation_sequence(), {}
		--: is(parts, List(String))
		local function emit(chunk)
			--: is(chunk, String)
			--: returns()
			parts[#parts + 1] = chunk
		end
		local function go_on()
			--: returns()
			if is_over then return callback(results.success("")) end
			if steps.is_canceled() then return callback({ discriminator = "stopped" }) end
			if packed_at < #packed then
				local some = packed:sub(packed_at + 1, packed_at + M.PACKED_IN_A_ROW)
				packed_at = packed_at + #some
				local ok, error_message = decoder:push(some, emit)
				if not ok then return callback(results.failed("it's damaged: " .. (error_message or "unknown error"))) end
				if #parts > 0 then return callback(results.success(table.concat(parts))) end
				return tools.schedule(go_on, tools.now_ms())
			end
			if is_all then
				is_over = true
				local ok, error_message = decoder:finish()
				if not ok then return callback(results.failed("it's damaged: " .. (error_message or "unknown error"))) end
				return callback(results.success(""))
			end
			local count = math.min(PIECE, count_bytes and count_bytes - read or PIECE)
			local function got(part)
				--: is(part, results.Result(String))
				if part.discriminator ~= "done" then return callback(part) end
				packed, packed_at, read = part.value, 0, read + #part.value
				is_all = #part.value < count or read == count_bytes
				if is_all then packed = packed .. tail end
				tools.schedule(go_on, tools.now_ms())
			end
			--: is(got, results.ResultCallback(String))
			steps.set_current_operation(file.read_part({ from_byte = from_byte + read, byte_count = count }, got))
		end
		tools.schedule(go_on, tools.now_ms())
		return steps.operation
	end }
end

function M.reader(tools, start, size)
	--: is(tools, results.EventLoop)
	--: is(start, Function({}, { Stream }))
	--: is(size, Optional(Number))
	--: returns(Function({ files.Range, results.ResultCallback(String) }, { Running }))
	-- rest: received but not yet read; it begins at `at`. came: the total number of bytes received
	local stream, rest, at, came, is_all = nil, "", 0, 0, false
	--: is(stream, Optional(Stream))
	local queue, is_busy = {}, false
	--: is(queue, List(Function({}, {})))
	local function begin()
		local old = stream
		if old then old.close() end
		stream, rest, at, came, is_all = nil, "", 0, 0, false
	end
	local function next_one()
		is_busy = false
		local first = table.remove(queue, 1)
		if first then
			is_busy = true
			tools.schedule(first, tools.now_ms())
		end
	end
	return function(range, callback)
		local steps, parts, left, from = results.create_operation_sequence(), {}, range.byte_count, range.from_byte
		--: is(parts, List(String))
		local function finish(result)
			--: is(result, results.Result(String))
			next_one()
			callback(result)
		end
		--: is(finish, results.ResultCallback(String))
		local function fail(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			begin()
			finish(trouble)
		end
		local function go_on()
			--: returns()
			if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
			-- Skips what precedes the range.
			if at < from then
				local skipped = math.min(from - at, #rest)
				rest, at = rest:sub(skipped + 1), at + skipped
			end
			if at == from and #rest > 0 then
				local some = left < #rest and rest:sub(1, left) or rest
				parts[#parts + 1], rest = some, rest:sub(#some + 1)
				at, from, left = at + #some, from + #some, left - #some
			end
			-- If the range ends at the end of the content, the stream is read to its end, because checksums are only checked there.
			if is_all or left <= 0 and came ~= size then return finish(results.success(table.concat(parts))) end
			local own = stream or start()
			stream = own
			steps.set_current_operation(own.read(function(result)
				if result.discriminator ~= "done" then return fail(result) end
				came = came + #result.value
				if size and came > size then return fail(results.failed(("it's damaged: it unpacks to more than the expected %.0f bytes"):format(size))) end
				if result.value == "" then
					is_all = true
					if size and came < size then return fail(results.failed(("it's damaged: it unpacks to only %.0f of %.0f bytes"):format(came, size))) end
				else rest = rest .. result.value end
				go_on()
			end))
		end
		local function first()
			if from < at then begin() end
			go_on()
		end
		local problem = files.find_size_error(range.byte_count)
		if problem then return results.deliver_later(tools, callback, results.failed(problem)) end
		if is_busy then queue[#queue + 1] = first
		else
			is_busy = true
			tools.schedule(first, tools.now_ms())
		end
		return steps.operation
	end
end

return M
