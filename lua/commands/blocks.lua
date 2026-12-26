-- What the readers of descriptions make of a page, whatever it's written in: paragraphs, how far each is indented, and which of
-- its letters stand out. What a paragraph is about follows from the indentation alone, as for somebody who reads the page.
--
-- depth: in columns. text: without a break, but for "line" exactly as it stands. fonts: as long as the text: "B" bold, "I" italic,
-- "R" neither; "" where the source has no fonts. tag: whether the source itself says that this is what the deeper ones after
-- it explain. A tab in a text separates the cells of a table
--: Kind = OneOf("heading", "subheading", "text", "line")
--: Block = { kind = Kind, depth = Number, text = String, fonts = String, tag = Boolean }
--: Blocks = List(Block)

local M = {}

function M.new(kind, depth, text, fonts, tag)
	--: is(kind, Kind)
	--: is(depth, Number)
	--: is(text, String)
	--: is(fonts, String)
	--: is(tag, Boolean)
	return { kind = kind, depth = depth, text = text, fonts = fonts, tag = tag }
end
--: is_function(M.new, { Kind, Number, String, String, Boolean }, { Block })

-- Both without the spaces around, and with one space for several.
function M.tidy(text, fonts)
	--: is(text, String)
	--: is(fonts, String)
	local texts, kept = {}, {}
	for from, word, to in text:gmatch("()(%S+)()") do
		texts[#texts + 1] = word
		kept[#kept + 1] = fonts:sub(from, to - 1)
	end
	if fonts == "" then return table.concat(texts, " "), "" end
	-- A space between two bold words is as bold as the word before it.
	local joined = {}
	for index, piece in ipairs(kept) do joined[index] = index < #kept and piece .. piece:sub(-1) or piece end
	return table.concat(texts, " "), table.concat(joined)
end

return M
