-- Gives the headings of a document the names that links within it use as their targets.
local document_block_mapping = require("documents.document_block_mapping")
--: local documents = require("documents.document")

local M = {}

-- Replaces the names of all headings, including those in lists, quotes, tables and footnotes, by what create_heading_name returns. It's called
-- in document order, except that the headings in a footnote come before the heading that the footnote belongs to. The names have to be unique in
-- the document, for which there is documents.unique_names.
function M.replace_heading_names(blocks, create_heading_name)
	--: is(blocks, List(documents.DocumentBlock)); is(create_heading_name, Function({ documents.HeadingBlock }, { String }))
	--: returns(List(documents.DocumentBlock))
	return document_block_mapping.replace_document_blocks_and_inline_marks(blocks, function(block)
		--: is(block, documents.DocumentBlock)
		--: returns(documents.DocumentBlock)
		if block.discriminator ~= "heading" then return block end
		return { discriminator = "heading", text = block.text, marks = block.marks, level = block.level, name = create_heading_name(block) }
	end, function(mark)
		--: is(mark, documents.InlineMark)
		--: returns(Optional(documents.InlineMark))
		return mark
	end)
end

return M
