-- Reads places all over a file that is never loaded whole, for a parser that is written as if the bytes were there: it stands still while a
-- part is fetched (in_pieces). For formats whose headers point anywhere in the file, such as PE and ELF.
--
--   window.run(size, need, body, fail): runs body(view). An error in it, also one of the view, ends it with fail(why). The body tells its own result
--     need(at, count, give): give(the bytes from `at`, counted from 0; fewer or "" if they can't be read). It may give at once
--   View: places are counted from 0. Everything is an error if it isn't in the file ("the file is truncated"), so a body needs no checks of its own
--     for that; what it has to limit is how often it asks
--     part(at, count) -> so many bytes. number(at, bytes, is_big) -> a whole number of 1 to 8 bytes without a sign; above 2^53 it's rounded
--     text(at, most) -> the bytes up to a zero byte, at most `most`, also if the file ends before one
--
-- A file from a stranger: at most MOST bytes are fetched for one file, in blocks of BLOCK, and one part has at most MOST_PART.
local tensors = require("weights.tensor")

local M = {}

--: View = {
--:   size = Number,
--:   part = Function({ Number, Number }, { String }),
--:   number = Function({ Number, Number, Boolean }, { Number }),
--:   text = Function({ Number, Number }, { String }),
--: }

-- Bytes.
local BLOCK, MOST, MOST_PART = 2 ^ 16, 2 ^ 25, 2 ^ 22
M.CUT = "the file is truncated"
local LARGE = ("its headers are spread over more than %d MiB"):format(MOST / 2 ^ 20)

local floor = math.floor

function M.run(size, need, body, fail)
	--: is(size, Number); is(need, tensors.Need); is(body, Function({ View }, {})); is(fail, Function({ String }, {}))
	local blocks, fetched, is_over = {}, 0, false --: is(blocks, Map(Number, String))
	local go_on = nil --: is(go_on, Optional(Function({}, { Boolean })))
	local function step()
		local own = go_on
		if is_over or not own then return end
		local _, why = attempt(function() return own() end)
		if why and not is_over then
			is_over = true
			fail(why)
		end
	end
	--: is_function(step, {}, {})
	go_on = in_pieces(function(pause)
		local function block(i)
			--: is(i, Number)
			local known = blocks[i]
			if known then return known end
			local wanted = math.min(BLOCK, size - i * BLOCK)
			if fetched + wanted > MOST then error(LARGE, 0) end
			fetched = fetched + wanted
			local got, is_paused = nil, false --: is(got, Optional(String))
			need(i * BLOCK, wanted, function(bytes)
				got = bytes
				if is_paused then step() end
			end)
			if got == nil then
				is_paused = true
				pause()
			end
			local own = got or ""
			if #own < wanted then error(M.CUT, 0) end
			blocks[i] = own
			return own
		end
		--: is_function(block, { Number }, { String })
		local function part(at, count)
			--: is(at, Number); is(count, Number)
			if at < 0 or count < 0 or at ~= floor(at) or count ~= floor(count) or at + count > size then error(M.CUT, 0) end
			if count > MOST_PART then error(LARGE, 0) end
			if count == 0 then return "" end
			local first, last = floor(at / BLOCK), floor((at + count - 1) / BLOCK)
			if first == last then return block(first):sub(at - first * BLOCK + 1, at - first * BLOCK + count) end
			local out = {} --: is(out, List(String))
			for i = first, last do out[#out + 1] = block(i) end
			return table.concat(out):sub(at - first * BLOCK + 1, at - first * BLOCK + count)
		end
		--: is_function(part, { Number, Number }, { String })
		local function number(at, bytes, is_big)
			--: is(at, Number); is(bytes, Number); is(is_big, Boolean)
			local s, n = part(at, bytes), 0
			for i = 1, bytes do n = n * 256 + (s:byte(is_big and i or bytes + 1 - i) or 0) end
			return n
		end
		--: is_function(number, { Number, Number, Boolean }, { Number })
		local function text(at, most)
			--: is(at, Number); is(most, Number)
			local s = part(at, math.max(0, math.min(most, size - at)))
			return s:match("^[^%z]*") or ""
		end
		--: is_function(text, { Number, Number }, { String })
		local view = { size = size, part = part, number = number, text = text } --: is(view, View)
		body(view)
	end)
	step()
end
--: is_function(M.run, { Number, tensors.Need, Function({ View }, {}), Function({ String }, {}) }, {})

return M
