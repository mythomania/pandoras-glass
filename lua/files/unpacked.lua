-- Reading what is packed, for impls: content that only comes from its beginning on, as if any part could be read.
--
--   Stream: read(told): what comes next, as much as is handy; "" at the end, and only there. The next once this was told. close(): nobody reads on
--   unpacked.reader(tools, start, size, name) -> read_part of a File. start() -> a new Stream from the beginning. size: how much has to come out, or nil if nobody knows.
--     Reading on, or skipping some, goes on with the same Stream. Going back starts a new one. One read_part waits for the other
--   unpacked.inflating(tools, file, from_byte, count_bytes, head, tail) -> a Stream: what lua/inflate.lua makes of this part of the file, with `head` before and `tail` behind it
--   unpacked.slowly(tools, steps, text, take, next_): take(slice) for each slice, with others having their turn in between; take returns why it can't go on, or nil. Then next_(that)
local files = require("files.file")
local inflates = require("inflate")
local memories = require("bind.memory")
local results = require("results")

local M = {}

--: local Running = results.Running
--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), memory = memories.Memory }
--: extends(Tools, results.Tools)
--: Stream = { read = Function({ results.Told(String) }, { Running }), close = Function({}, {}) }

-- What is packed or unpacked before others have their turn. Packed bytes can become a thousand times as many.
M.IN_A_ROW, M.PACKED_IN_A_ROW = 131072, 16384
local PIECE = 2 ^ 20

function M.slowly(tools, steps, text, take, next_)
	--: is(tools, results.Tools)
	--: is(steps, results.Steps)
	--: is(text, String)
	--: is(take, Function({ String }, { Optional(String) }))
	--: is(next_, Function({ Optional(String) }, {}))
	local at = 0
	local function go_on()
		if at >= #text then return next_(nil) end
		local why = take(text:sub(at + 1, at + M.IN_A_ROW))
		at = at + M.IN_A_ROW
		if why or at >= #text then return next_(why) end
		if steps.is_stopped() then return next_("it was stopped") end
		tools.wake(go_on, tools.now_ms())
	end
	--: is_function(go_on, {}, {})
	go_on()
end
--: is_function(M.slowly, { results.Tools, results.Steps, String, Function({ String }, { Optional(String) }), Function({ Optional(String) }, {}) }, {})

function M.inflating(tools, file, from_byte, count_bytes, head, tail)
	--: is(tools, Tools)
	--: is(file, files.File)
	--: is(from_byte, Number)
	--: is(count_bytes, Optional(Number))
	--: is(head, String); is(tail, String)
	local decoder, packed, packed_at, read, is_all, is_over = inflates(tools.memory).decoder(), head, 0, 0, false, false
	return { close = function() is_over = true end, read = function(told)
		local steps, parts = results.steps(), {}
		--: is(parts, List(String))
		local function emit(chunk)
			--: is(chunk, String)
			parts[#parts + 1] = chunk
		end
		local function go_on()
			if is_over then return told(results.done("")) end
			if steps.is_stopped() then return told({ is = "stopped" }) end
			if packed_at < #packed then
				local some = packed:sub(packed_at + 1, packed_at + M.PACKED_IN_A_ROW)
				packed_at = packed_at + #some
				local ok, why = decoder:push(some, emit)
				if not ok then return told(results.failed("it's broken: " .. (why or "nobody knows how"))) end
				if #parts > 0 then return told(results.done(table.concat(parts))) end
				return tools.wake(go_on, tools.now_ms())
			end
			if is_all then
				is_over = true
				local ok, why = decoder:finish()
				if not ok then return told(results.failed("it's broken: " .. (why or "nobody knows how"))) end
				return told(results.done(""))
			end
			local count = math.min(PIECE, count_bytes and count_bytes - read or PIECE)
			local function got(part)
				--: is(part, results.Result(String))
				if part.is ~= "done" then return told(part) end
				packed, packed_at, read = part.value, 0, read + #part.value
				is_all = #part.value < count or read == count_bytes
				if is_all then packed = packed .. tail end
				tools.wake(go_on, tools.now_ms())
			end
			--: is(got, results.Told(String))
			steps.now(file.read_part({ from_byte = from_byte + read, count_bytes = count }, got))
		end
		--: is_function(go_on, {}, {})
		tools.wake(go_on, tools.now_ms())
		return steps.running
	end }
end
--: is_function(M.inflating, { Tools, files.File, Number, Optional(Number), String, String }, { Stream })

function M.reader(tools, start, size)
	--: is(tools, results.Tools)
	--: is(start, Function({}, { Stream }))
	--: is(size, Optional(Number))
	-- rest: what came and wasn't read yet; it begins at `at`. came: how much came at all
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
			tools.wake(first, tools.now_ms())
		end
	end
	return function(range, told)
		local steps, parts, left, from = results.steps(), {}, range.count_bytes, range.from_byte
		--: is(parts, List(String))
		local function finish(result)
			--: is(result, results.Result(String))
			next_one()
			told(result)
		end
		--: is(finish, results.Told(String))
		local function fail(trouble)
			--: is(trouble, results.Trouble)
			begin()
			finish(trouble)
		end
		local function go_on()
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			-- What is before the part.
			if at < from then
				local skipped = math.min(from - at, #rest)
				rest, at = rest:sub(skipped + 1), at + skipped
			end
			if at == from and #rest > 0 then
				local some = left < #rest and rest:sub(1, left) or rest
				parts[#parts + 1], rest = some, rest:sub(#some + 1)
				at, from, left = at + #some, from + #some, left - #some
			end
			-- At the end it's read on, as only that says whether all of it was right.
			if is_all or left <= 0 and came ~= size then return finish(results.done(table.concat(parts))) end
			local own = stream or start()
			stream = own
			steps.now(own.read(function(result)
				if result.is ~= "done" then return fail(result) end
				came = came + #result.value
				if size and came > size then return fail(results.failed(("it's broken: more than the %.0f bytes come out that it should have"):format(size))) end
				if result.value == "" then
					is_all = true
					if size and came < size then return fail(results.failed(("it's broken: only %.0f of %.0f bytes come out"):format(came, size))) end
				else rest = rest .. result.value end
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		local function first()
			if from < at then begin() end
			go_on()
		end
		local problem = files.problem_of_size(range.count_bytes)
		if problem then return results.later(tools, told, results.failed(problem)) end
		if is_busy then queue[#queue + 1] = first
		else
			is_busy = true
			tools.wake(first, tools.now_ms())
		end
		return steps.running
	end
end
--: is_function(M.reader, { results.Tools, Function({}, { Stream }), Optional(Number) }, { Function({ files.Range, results.Told(String) }, { Running }) })

return M
