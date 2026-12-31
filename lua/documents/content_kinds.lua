-- What has to be known of blocks and marks to find what is in them. Whoever has kinds of their own (documents.document) hands in functions for all of them, which leave the built-in kinds to those here:
--   visit_block_content = function(block, visit_blocks, visit_text)
--       if block.discriminator == "chart" then visit_blocks(block.caption) else content_kinds.visit_built_in_block(block, visit_blocks, visit_text) end
--   end
-- One that is forgotten is an error of the checker, as visit_built_in_block doesn't take it.
local documents = require("documents.document")

local M = {}

-- get_built_in_block: nil for any other kind.
--: function BuiltInBlockGetter(B, K) return { get_built_in_block = Function({ B }, { Optional(documents.BuiltInBlock(B, K)) }) } end
-- visit_block_content: calls these, in the order in which somebody reads it, with the blocks and the texts right in a block. visit_mark_content: the same with the blocks of a mark, but not with those of a note. is_text_replaced: whether something else stands for the text under a mark, such as a picture for its description.
--: function ContentKinds(B, K) return { get_built_in_block = Function({ B }, { Optional(documents.BuiltInBlock(B, K)) }), visit_block_content = Function({ B, Function({ List(B) }, {}), Function({ String, List(K) }, {}) }, {}), get_mark_span = Function({ K }, { documents.Span }), is_text_replaced = Function({ K }, { Boolean }), get_note = Function({ K }, { Optional(documents.NoteOf(B)) }), visit_mark_content = Function({ K, Function({ List(B) }, {}) }, {}) } end
--: extends(ContentKinds(B, K), BuiltInBlockGetter(B, K))

function M.visit_built_in_block(block, visit_blocks, visit_text)
	--: is(block, documents.BuiltInBlock(B, K)); is(visit_blocks, Function({ List(B) }, {})); is(visit_text, Function({ String, List(K) }, {}))
	--: returns()
	if block.discriminator == "paragraph" then visit_text(block.text, block.marks)
	elseif block.discriminator == "heading" then visit_text(block.text, block.marks)
	elseif block.discriminator == "code" then visit_text(block.text, block.marks)
	elseif block.discriminator == "list" then for _, item in ipairs(block.items) do visit_blocks(item.blocks) end
	elseif block.discriminator == "quote" then visit_blocks(block.blocks)
	elseif block.discriminator == "group" then visit_blocks(block.blocks)
	elseif block.discriminator == "table" then for _, row in ipairs(block.rows) do for _, cell in ipairs(row) do visit_blocks(cell.blocks) end end
	elseif block.discriminator == "line" then return
	elseif block.discriminator == "unknown" then return end
end

function M.get_built_in_mark_span(mark)
	--: is(mark, documents.BuiltInMark(A, B))
	--: returns(documents.Span)
	return mark
end

function M.is_built_in_text_replaced(mark)
	--: is(mark, documents.BuiltInMark(A, B))
	--: returns(Boolean)
	return mark.discriminator == "picture" or mark.discriminator == "formula" or mark.discriminator == "note" or mark.discriminator == "citation"
end

function M.get_built_in_note(mark)
	--: is(mark, documents.BuiltInMark(A, B))
	--: returns(Optional(documents.NoteOf(B)))
	if mark.discriminator == "note" then return mark else return nil end
end

-- For blocks without any other kinds.
M.built_in = {
	get_built_in_block = function(block) return block end,
	visit_block_content = M.visit_built_in_block,
	get_mark_span = M.get_built_in_mark_span,
	is_text_replaced = M.is_built_in_text_replaced,
	get_note = M.get_built_in_note,
	visit_mark_content = function() end,
}
--: is(M.built_in, ContentKinds(documents.Block, documents.Mark))

return M
