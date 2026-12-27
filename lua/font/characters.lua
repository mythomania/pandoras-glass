-- The characters of a font by the blocks of Unicode. A character's place counts from 1, in the order of the code points.
--
--   characters.sections(ranges, blocks) -> those blocks that the font has something of: name, first: the place of its first character, count. ranges: as in font.reading's Face; blocks: of unicode.names
--   characters.at(ranges, place) -> its code point
local names = require("unicode.names")

local M = {}

--: Section = { name = String, first = Number, count = Number }

local UNKNOWN = "Other"

function M.sections(ranges, blocks)
	--: is(ranges, List(Number)); is(blocks, List(names.Block))
	local out, place, block = {}, 1, 1 --: is(out, List(Section)); is(place, Number)
	local function add(name, count)
		--: is(name, String); is(count, Number)
		local last = out[#out]
		if last and last.name == name then last.count = last.count + count else out[#out + 1] = { name = name, first = place, count = count } end
		place = place + count
	end
	--: is_function(add, { String, Number }, {})
	for i = 1, #ranges, 2 do
		local from, to = ranges[i] or 0, ranges[i + 1] or -1
		while from <= to do
			while true do
				local passed = blocks[block]
				if not passed or passed.last >= from then break end
				block = block + 1
			end
			local now, last = blocks[block], to
			if not now then
				add(UNKNOWN, to - from + 1)
			elseif now.first > from then
				last = math.min(to, now.first - 1)
				add(UNKNOWN, last - from + 1)
			else
				last = math.min(to, now.last)
				add(now.name, last - from + 1)
			end
			from = last + 1
		end
	end
	return out
end
--: is_function(M.sections, { List(Number), List(names.Block) }, { List(Section) })

function M.at(ranges, place)
	--: is(ranges, List(Number)); is(place, Number)
	local passed = 0
	for i = 1, #ranges, 2 do
		local from, to = ranges[i] or 0, ranges[i + 1] or -1
		if place <= passed + to - from + 1 then return from + place - passed - 1 end
		passed = passed + to - from + 1
	end
	return 0
end
--: is_function(M.at, { List(Number), Number }, { Number })

return M
