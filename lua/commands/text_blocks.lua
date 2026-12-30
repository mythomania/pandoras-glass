-- What the readers of descriptions make of a page, whatever it's written in: paragraphs, how far each is indented, and which of
-- its letters stand out. What a paragraph is about follows from the indentation alone, as for somebody who reads the page.
--
-- depth: in columns. text: without a break, but for "line" exactly as it stands. fonts: as long as the text: "B" bold, "I" italic,
-- "R" neither; "" where the source has no fonts. tag: whether the source itself says that this is what the deeper ones after
-- it explain. A tab in a text separates the cells of a table
--: BlockType = OneOf("heading", "subheading", "text", "line")
--: Block = { text_block_type = BlockType, indent_columns = Number, text = String, character_fonts = String, is_tag = Boolean }
--: Blocks = List(Block)

local M = {}

function M.create_block(block_type, indent_columns, text, character_fonts, is_tag)
	--: is(block_type, BlockType)
	--: is(indent_columns, Number)
	--: is(text, String)
	--: is(character_fonts, String)
	--: is(is_tag, Boolean)
	--: returns(Block)
	return { text_block_type = block_type, indent_columns = indent_columns, text = text, character_fonts = character_fonts, is_tag = is_tag }
end

-- Both without the spaces around, and with one space for several.
function M.collapse_spaces(text, character_fonts)
	--: is(text, String)
	--: is(character_fonts, String)
	--: returns(String, String)
	local words, word_fonts = {}, {}
	for start_position, word, end_position in text:gmatch("()(%S+)()") do
		words[#words + 1] = word
		word_fonts[#word_fonts + 1] = character_fonts:sub(start_position, end_position - 1)
	end
	if character_fonts == "" then return table.concat(words, " "), "" end
	-- A space between two bold words is as bold as the word before it.
	local font_parts = {}
	for index, fonts_of_word in ipairs(word_fonts) do font_parts[index] = index < #word_fonts and fonts_of_word .. fonts_of_word:sub(-1) or fonts_of_word end
	return table.concat(words, " "), table.concat(font_parts)
end

return M
