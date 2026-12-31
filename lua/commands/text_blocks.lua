-- The common format of manual pages and help texts: a list of paragraphs with their indentation and fonts. The indentation alone shows
-- which paragraphs belong together.
--
-- text: without line breaks. A "line" block keeps its spaces. A tab separates the cells of a table.
-- character_fonts: One letter for each byte of the text: "B" bold, "I" italic, "R" regular. "" if the source has no fonts.
-- is_tag: Whether the source marks this block as the tag that the following, more indented blocks explain.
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

-- Trims the text and replaces each run of whitespace with one space. Returns the text and its fonts.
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
	-- A space between two words gets the font of the word before it.
	local font_parts = {}
	for index, fonts_of_word in ipairs(word_fonts) do font_parts[index] = index < #word_fonts and fonts_of_word .. fonts_of_word:sub(-1) or fonts_of_word end
	return table.concat(words, " "), table.concat(font_parts)
end

return M
