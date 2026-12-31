-- Lists the characters of a font by Unicode block. Character indices count from 1, in the order of the code points.
local names = require("unicode.character_names")

local M = {}

-- The characters of a font in one block. first_character_index: The index of the first one.
--: BlockSection = { section_block_name = String, first_character_index = Number, character_count = Number }

local UNKNOWN = "Other"

-- Returns the blocks that the font has characters of. Characters outside all blocks are in sections called "Other".
-- ranges: The first and last code point of each range, as in FaceDescription. blocks: In the order of their code points.
function M.list_block_sections(ranges, blocks)
	--: is(ranges, List(Number)); is(blocks, List(names.UnicodeBlock))
	--: returns(List(BlockSection))
	local out, place, block = {}, 1, 1 --: is(out, List(BlockSection)); is(place, Number)
	local function add(name, count)
		--: is(name, String); is(count, Number)
		--: returns()
		local last = out[#out]
		if last and last.section_block_name == name then last.character_count = last.character_count + count else out[#out + 1] = { section_block_name = name, first_character_index = place, character_count = count } end
		place = place + count
	end
	for i = 1, #ranges, 2 do
		local from, to = ranges[i] or 0, ranges[i + 1] or -1
		while from <= to do
			while true do
				local passed = blocks[block]
				if not passed or passed.last_code_point >= from then break end
				block = block + 1
			end
			local now, last = blocks[block], to
			if not now then
				add(UNKNOWN, to - from + 1)
			elseif now.first_code_point > from then
				last = math.min(to, now.first_code_point - 1)
				add(UNKNOWN, last - from + 1)
			else
				last = math.min(to, now.last_code_point)
				add(now.block_name, last - from + 1)
			end
			from = last + 1
		end
	end
	return out
end

-- Returns 0 if the font has fewer characters.
function M.code_point_at_index(ranges, place)
	--: is(ranges, List(Number)); is(place, Number)
	--: returns(Number)
	local passed = 0
	for i = 1, #ranges, 2 do
		local from, to = ranges[i] or 0, ranges[i + 1] or -1
		if place <= passed + to - from + 1 then return from + place - passed - 1 end
		passed = passed + to - from + 1
	end
	return 0
end

return M
