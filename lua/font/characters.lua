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
	local sections, next_character_index, block_index = {}, 1, 1 --: is(sections, List(BlockSection)); is(next_character_index, Number)
	local function add(name, count)
		--: is(name, String); is(count, Number)
		--: returns()
		local last_section = sections[#sections]
		if last_section and last_section.section_block_name == name then last_section.character_count = last_section.character_count + count else sections[#sections + 1] = { section_block_name = name, first_character_index = next_character_index, character_count = count } end
		next_character_index = next_character_index + count
	end
	for i = 1, #ranges, 2 do
		local first_code_point, last_code_point = ranges[i] or 0, ranges[i + 1] or -1
		while first_code_point <= last_code_point do
			while true do
				local previous_block = blocks[block_index]
				if not previous_block or previous_block.last_code_point >= first_code_point then break end
				block_index = block_index + 1
			end
			local current_block, last_in_block = blocks[block_index], last_code_point
			if not current_block then
				add(UNKNOWN, last_code_point - first_code_point + 1)
			elseif current_block.first_code_point > first_code_point then
				last_in_block = math.min(last_code_point, current_block.first_code_point - 1)
				add(UNKNOWN, last_in_block - first_code_point + 1)
			else
				last_in_block = math.min(last_code_point, current_block.last_code_point)
				add(current_block.block_name, last_in_block - first_code_point + 1)
			end
			first_code_point = last_in_block + 1
		end
	end
	return sections
end

-- Returns 0 if the font has fewer characters.
function M.code_point_at_index(ranges, character_index)
	--: is(ranges, List(Number)); is(character_index, Number)
	--: returns(Number)
	local preceding_character_count = 0
	for i = 1, #ranges, 2 do
		local first_code_point, last_code_point = ranges[i] or 0, ranges[i + 1] or -1
		if character_index <= preceding_character_count + last_code_point - first_code_point + 1 then return first_code_point + character_index - preceding_character_count - 1 end
		preceding_character_count = preceding_character_count + last_code_point - first_code_point + 1
	end
	return 0
end

return M
