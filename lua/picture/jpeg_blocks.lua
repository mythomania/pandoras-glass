-- What encoders of JPEG files share (ITU-T T.81): blocks of 8 by 8 samples as numbers, and the usual tables by which these are divided.
--
--   jpeg_blocks(memory) -> Blocks; memory: bind.memory
--     tables(quality) -> light, color: the tables of annex K at this quality, 1 to 100, as libjpeg counts it: 64 whole numbers each, in the order of the file
--     divisors(list) -> such a table for `turn`
--     turn(samples, at, row, by, to, out): the samples of a block, centered on 0, whose first one is at `at` and whose rows are `row` apart, to 64 numbers in the order of the file, from out[to] on
local memories = require("bind.memory")

local floor, max, min = math.floor, math.max, math.min

-- Annex K.1 and K.2, by rows.
local LIGHT = { 16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, 14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
	18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92, 49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99 }
local COLOR = { 17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, 24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99, 99,
	99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99 }

--: Blocks = { tables = Function({ Number }, { List(Number), List(Number) }), divisors = Function({ List(Number) }, { memories.Doubles }), turn = Function({ memories.Floats, Number, Number, memories.Doubles, Number, memories.Int16s }, {}) }

return function(memory)
	--: is(memory, memories.Memory)

	-- For each place in the zigzag of figure 5, the place in a block.
	local zigzag = memory.Int32s(64)
	do
		local x, y, is_up = 0, 0, true
		for i = 0, 63 do
			zigzag:set(i, y * 8 + x)
			if is_up then
				if x == 7 then y, is_up = y + 1, false elseif y == 0 then x, is_up = x + 1, false else x, y = x + 1, y - 1 end
			else
				if y == 7 then x, is_up = x + 1, true elseif x == 0 then y, is_up = y + 1, true else x, y = x - 1, y + 1 end
			end
		end
	end
	-- Annex A.3.3, one direction: by frequency, then by place.
	local cosines = memory.Doubles(64)
	for u = 0, 7 do
		for x = 0, 7 do cosines:set(u * 8 + x, (u == 0 and 0.5 ^ 0.5 or 1) / 2 * math.cos((2 * x + 1) * u * math.pi / 16)) end
	end
	local half = memory.Doubles(64)

	local function scaled(all, quality)
		--: is(all, List(Number)); is(quality, Number)
		local scale, out = quality < 50 and floor(5000 / quality) or 200 - quality * 2, {} --: is(out, List(Number))
		for i = 0, 63 do out[i + 1] = max(1, min(255, floor(((all[zigzag:get(i) + 1] or 0) * scale + 50) / 100))) end
		return out
	end
	--: is_function(scaled, { List(Number), Number }, { List(Number) })

	local own = { tables = function(quality) return scaled(LIGHT, quality), scaled(COLOR, quality) end, divisors = function(list)
		local out = memory.Doubles(64)
		for i, n in ipairs(list) do out:set(i - 1, n) end
		return out
	end, turn = function(samples, at, row, by, to, out)
		for i = 0, 7 do
			local from = at + i * row
			for u = 0, 7 do
				local sum = 0
				for k = 0, 7 do sum = sum + samples:get(from + k) * cosines:get(u * 8 + k) end
				half:set(i * 8 + u, sum)
			end
		end
		for i = 0, 63 do
			local place, sum = zigzag:get(i), 0
			local u = place % 8
			local v = (place - u) / 8
			for k = 0, 7 do sum = sum + half:get(k * 8 + u) * cosines:get(v * 8 + k) end
			out:set(to + i, floor(sum / by:get(i) + 0.5))
		end
	end } --: is(own, Blocks)
	return own
end
