-- Converts documents to an output with nested elements, such as HTML. This part is the same for all outputs: numbering the footnotes, nesting
-- overlapping marks, and calling the converters for the content of blocks and marks. The type variable R stands for a node of the output.
local document_content_kinds = require("documents.document_content_kinds")
local documents = require("documents.document")
local footnote_numbering = require("documents.footnote_numbering")
local nested_text_marks = require("documents.nested_text_marks")

local M = {}

-- convert_inner_blocks: converts the blocks inside a block or mark.
--: function InnerBlocksConverter(B, R) return { convert_inner_blocks = Function({ List(B) }, { List(R) }) } end
-- convert_marked_text: converts a text with marks. Its callback converts a piece of the text without marks.
--: function BlockConversionContext(B, K, R) return { convert_inner_blocks = Function({ List(B) }, { List(R) }), convert_marked_text = Function({ String, List(K), Function({ nested_text_marks.UnmarkedTextPiece }, { List(R) }) }, { List(R) }), get_built_in_document_block = Function({ B }, { Optional(documents.BuiltInDocumentBlock(B, K)) }) } end
--: extends(BlockConversionContext(B, K, R), document_content_kinds.BuiltInBlockGetter(B, K)); extends(BlockConversionContext(B, K, R), InnerBlocksConverter(B, R))
-- A mark that overlaps others can have several pieces, which are converted separately.
-- get_marked_text: returns the whole marked text. convert_piece_content: converts the text and the marks inside the piece.
--: function MarkPieceConversionContext(B, R) return { get_marked_text = Function({}, { String }), convert_piece_content = Function({}, { List(R) }), is_last_piece = Boolean, get_footnote_number = Function({ documents.FootnoteMarkWithBlocks(B) }, { Number }), convert_inner_blocks = Function({ List(B) }, { List(R) }) } end
-- convert_footnotes: converts the texts of the footnotes, which come after all other blocks. It's only called if there are footnotes, and
-- gets them in the order of their numbers.
--: function DocumentConversion(B, K, R) return { document_content_kinds = document_content_kinds.DocumentContentKinds(B, K), convert_block = Function({ B, BlockConversionContext(B, K, R) }, { List(R) }), convert_mark_piece = Function({ K, MarkPieceConversionContext(B, R) }, { List(R) }), convert_footnotes = Function({ List(documents.FootnoteMarkWithBlocks(B)), Function({ List(B) }, { List(R) }) }, { List(R) }) } end
--: extends(MarkPieceConversionContext(B, R), InnerBlocksConverter(B, R))
--: is_data_type(InnerBlocksConverter); is_data_type(BlockConversionContext); is_data_type(MarkPieceConversionContext); is_data_type(DocumentConversion)

function M.convert_document_blocks(blocks, document_conversion)
	--: is(blocks, List(B)); is(document_conversion, DocumentConversion(B, K, R))
	--: returns(List(R))
	local kinds = document_conversion.document_content_kinds
	local numbered_footnotes = footnote_numbering.number_footnotes(blocks, kinds)
	local function get_footnote_number(footnote)
		--: is(footnote, documents.FootnoteMarkWithBlocks(B))
		--: returns(Number)
		return numbered_footnotes.footnote_numbers[footnote] or error("DocumentContentKinds doesn't visit the block or mark that contains this footnote", 0)
	end
	local convert_blocks = nil
	--: is(convert_blocks, Optional(Function({ List(B) }, { List(R) })))
	local function convert_inner_blocks(inner_blocks)
		--: is(inner_blocks, List(B))
		--: returns(List(R))
		local convert = convert_blocks
		return convert and convert(inner_blocks) or {}
	end
	local function convert_marked_text(text, marks, convert_unmarked_piece)
		--: is(text, String); is(marks, List(K)); is(convert_unmarked_piece, Function({ nested_text_marks.UnmarkedTextPiece }, { List(R) }))
		--: returns(List(R))
		if #marks == 0 then return text ~= "" and convert_unmarked_piece({ discriminator = "text", piece_start_byte = 0, piece_text = text }) or {} end
		local pieces = nested_text_marks.nest_marks(text, nested_text_marks.sort_marks_outermost_first(marks, kinds.get_marked_text_range), kinds.get_marked_text_range, kinds.is_marked_text_replaced)
		return nested_text_marks.convert_pieces(nested_text_marks.drop_empty_pieces(pieces, kinds.get_marked_text_range, kinds.is_marked_text_replaced), convert_unmarked_piece, function(piece, convert_piece_content)
			local marked_range = kinds.get_marked_text_range(piece.piece_mark)
			return document_conversion.convert_mark_piece(piece.piece_mark, { get_marked_text = function() return nested_text_marks.get_covered_text(text, marked_range) end, convert_piece_content = convert_piece_content, is_last_piece = piece.piece_end_byte == marked_range.end_byte, get_footnote_number = get_footnote_number, convert_inner_blocks = convert_inner_blocks })
		end)
	end
	local context = { convert_inner_blocks = convert_inner_blocks, convert_marked_text = convert_marked_text, get_built_in_document_block = kinds.get_built_in_document_block }
	--: is(context, BlockConversionContext(B, K, R))
	convert_blocks = function(inner_blocks)
		--: is(inner_blocks, List(B))
		--: returns(List(R))
		local nodes = {}
		--: is(nodes, List(R))
		for _, block in ipairs(inner_blocks) do
			for _, node in ipairs(document_conversion.convert_block(block, context)) do nodes[#nodes + 1] = node end
		end
		return nodes
	end
	local nodes = convert_inner_blocks(blocks)
	if #numbered_footnotes.footnotes_in_order > 0 then
		for _, node in ipairs(document_conversion.convert_footnotes(numbered_footnotes.footnotes_in_order, convert_inner_blocks)) do nodes[#nodes + 1] = node end
	end
	return nodes
end

return M
