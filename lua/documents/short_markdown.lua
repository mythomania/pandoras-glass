-- Short texts in Markdown, such as the explanation of a name in a program.
--
--   short_markdown.blocks(text) -> its Blocks; {} if it isn't a text
--   short_markdown.plain(text, most_bytes) -> its words, without the marks
--   short_markdown.cut(text, most_bytes) -> not longer than that but for the "…" at the end, and never within a character
local documents = require("documents.document")
local markdown = require("documents.markdown")

local M = {}

local language = nil --: is(language, Optional(Function({ String }, { List(documents.Block) })))
function M.blocks(text)
	--: is(text, String)
	local known = language
	if not known then
		local own = markdown.language(markdown.usual)
		known = function(content)
			local reading = own.read({ content })
			return reading and reading.blocks or {}
		end
		language = known
	end
	return known((text:gsub("\r\n?", "\n")))
end
--: is_function(M.blocks, { String }, { List(documents.Block) })

function M.cut(text, most)
	--: is(text, String); is(most, Number)
	if #text <= most then return text end
	most = math.max(0, most)
	-- The byte after the cut tells whether it's within a character.
	while most > 0 do
		local next_ = text:byte(most + 1) or 0
		if next_ < 0x80 or next_ >= 0xc0 then break end
		most = most - 1
	end
	return text:sub(1, most) .. "…"
end
--: is_function(M.cut, { String, Number }, { String })

function M.plain(text, most)
	--: is(text, String); is(most, Number)
	return M.cut(documents.plain(M.blocks(text)):gsub("%s+$", ""), most)
end
--: is_function(M.plain, { String, Number }, { String })

return M
