-- The functions that code needs to find the content of blocks and marks without knowing their kinds. A library user who adds kinds of blocks
-- or marks (documents.document) writes a DocumentContentKinds for them, and calls the functions below for the built-in kinds:
--   visit_document_block_content = function(block, visit_blocks, visit_text)
--       if block.discriminator == "chart" then visit_blocks(block.caption_blocks)
--       else document_content_kinds.visit_built_in_document_block_content(block, visit_blocks, visit_text) end
--   end
local documents = require("documents.document")

local M = {}

-- get_built_in_document_block: returns nil for a block of an added kind.
--: function BuiltInBlockGetter(B, K) return { get_built_in_document_block = Function({ B }, { Optional(documents.BuiltInDocumentBlock(B, K)) }) } end
--: function MarkedTextRangeGetter(K) return { get_marked_text_range = Function({ K }, { documents.MarkedTextRange }) } end
-- visit_document_block_content: calls the callbacks for the lists of blocks and the texts directly in a block, in reading order.
-- visit_inline_mark_content: calls the callback for the lists of blocks directly in a mark, except for those of a footnote.
-- is_marked_text_replaced: whether something is shown in place of the marked text, such as an image in place of its alternative text.
--: function DocumentContentKinds(B, K) return { get_built_in_document_block = Function({ B }, { Optional(documents.BuiltInDocumentBlock(B, K)) }), visit_document_block_content = Function({ B, Function({ List(B) }, {}), Function({ String, List(K) }, {}) }, {}), get_marked_text_range = Function({ K }, { documents.MarkedTextRange }), is_marked_text_replaced = Function({ K }, { Boolean }), get_footnote_mark = Function({ K }, { Optional(documents.FootnoteMarkWithBlocks(B)) }), visit_inline_mark_content = Function({ K, Function({ List(B) }, {}) }, {}) } end
--: extends(DocumentContentKinds(B, K), BuiltInBlockGetter(B, K)); extends(DocumentContentKinds(B, K), MarkedTextRangeGetter(K)); is_data_type(MarkedTextRangeGetter); is_data_type(DocumentContentKinds); is_data_type(BuiltInBlockGetter)

function M.visit_built_in_document_block_content(block, visit_blocks, visit_text)
	--: is(block, documents.BuiltInDocumentBlock(B, K)); is(visit_blocks, Function({ List(B) }, {})); is(visit_text, Function({ String, List(K) }, {}))
	--: returns()
	if block.discriminator == "paragraph" then visit_text(block.text, block.marks)
	elseif block.discriminator == "heading" then visit_text(block.text, block.marks)
	elseif block.discriminator == "code" then visit_text(block.text, block.marks)
	elseif block.discriminator == "list" then for _, item in ipairs(block.items) do visit_blocks(item.blocks) end
	elseif block.discriminator == "quote" then visit_blocks(block.blocks)
	elseif block.discriminator == "group" then visit_blocks(block.blocks)
	elseif block.discriminator == "table" then for _, row in ipairs(block.rows) do for _, cell in ipairs(row) do visit_blocks(cell.blocks) end end
	elseif block.discriminator == "thematic break" then return
	elseif block.discriminator == "unknown" then return end
end

function M.get_built_in_marked_text_range(mark)
	--: is(mark, documents.BuiltInInlineMark(D, B))
	--: returns(documents.MarkedTextRange)
	return mark
end

function M.is_built_in_marked_text_replaced(mark)
	--: is(mark, documents.BuiltInInlineMark(D, B))
	--: returns(Boolean)
	return mark.discriminator == "image" or mark.discriminator == "formula" or mark.discriminator == "footnote" or mark.discriminator == "citation"
end

function M.get_built_in_footnote_mark(mark)
	--: is(mark, documents.BuiltInInlineMark(D, B))
	--: returns(Optional(documents.FootnoteMarkWithBlocks(B)))
	if mark.discriminator == "footnote" then return mark else return nil end
end

-- For documents that only contain the built-in kinds.
M.built_in = {
	get_built_in_document_block = function(block) return block end,
	visit_document_block_content = M.visit_built_in_document_block_content,
	get_marked_text_range = M.get_built_in_marked_text_range,
	is_marked_text_replaced = M.is_built_in_marked_text_replaced,
	get_footnote_mark = M.get_built_in_footnote_mark,
	visit_inline_mark_content = function() end,
}
--: is(M.built_in, DocumentContentKinds(documents.DocumentBlock, documents.InlineMark))

return M
