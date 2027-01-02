-- Numbers the footnotes of a document for a list at its end.
local document_content_kinds = require("documents.document_content_kinds")
local documents = require("documents.document")
local nested_text_marks = require("documents.nested_text_marks")

local M = {}

-- footnote_numbers: start at 1.
--: function NumberedFootnotes(B) return { footnotes_in_order = List(documents.FootnoteMarkWithBlocks(B)), footnote_numbers = Map(documents.FootnoteMarkWithBlocks(B), Number) } end

-- The footnotes of the blocks come first, then those inside footnotes and inside other marks with blocks. Footnotes in a replaced text
-- (document_content_kinds.DocumentContentKinds) have no number.
function M.number_footnotes(blocks, kinds)
	--: is(blocks, List(B)); is(kinds, document_content_kinds.DocumentContentKinds(B, K))
	--: returns(NumberedFootnotes(B))
	local footnotes_in_order, footnote_numbers, waiting_blocks = {}, {}, { blocks }
	--: is(footnotes_in_order, List(documents.FootnoteMarkWithBlocks(B))); is(footnote_numbers, Map(documents.FootnoteMarkWithBlocks(B), Number)); is(waiting_blocks, List(List(B)))
	local function add_waiting_blocks(inner_blocks)
		--: is(inner_blocks, List(B))
		--: returns()
		waiting_blocks[#waiting_blocks + 1] = inner_blocks
	end
	local function add_footnotes_of_pieces(pieces)
		--: is(pieces, List(nested_text_marks.NestedTextPiece(K)))
		--: returns()
		for _, piece in ipairs(pieces) do
			if piece.discriminator == "mark" then
				local footnote = kinds.get_footnote_mark(piece.piece_mark)
				if footnote then
					footnotes_in_order[#footnotes_in_order + 1], footnote_numbers[footnote] = footnote, #footnotes_in_order + 1
					add_waiting_blocks(footnote.blocks)
				else kinds.visit_inline_mark_content(piece.piece_mark, add_waiting_blocks) end
				add_footnotes_of_pieces(piece.inner_pieces)
			else continue end
		end
	end
	local function add_footnotes_of_text(text, marks)
		--: is(text, String); is(marks, List(K))
		--: returns()
		if #marks == 0 then return end
		local has_blocks = false
		local function record_blocks()
			--: returns()
			has_blocks = true
		end
		for _, mark in ipairs(marks) do
			if kinds.get_footnote_mark(mark) then has_blocks = true else kinds.visit_inline_mark_content(mark, record_blocks) end
		end
		if has_blocks then add_footnotes_of_pieces(nested_text_marks.nest_marks(text, nested_text_marks.sort_marks_outermost_first(marks, kinds.get_marked_text_range), kinds.get_marked_text_range, kinds.is_marked_text_replaced)) end
	end
	local function add_footnotes_of_blocks(inner_blocks)
		--: is(inner_blocks, List(B))
		--: returns()
		for _, block in ipairs(inner_blocks) do kinds.visit_document_block_content(block, add_footnotes_of_blocks, add_footnotes_of_text) end
	end
	local index = 1
	while waiting_blocks[index] do
		add_footnotes_of_blocks(waiting_blocks[index] or {})
		index = index + 1
	end
	return { footnotes_in_order = footnotes_in_order, footnote_numbers = footnote_numbers }
end

return M
