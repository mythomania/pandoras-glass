-- Converts documents to an output with nested elements, such as HTML. This part is the same for all outputs: numbering the footnotes, nesting
-- overlapping marks, and calling the converters for the content of blocks and marks. The type variable R stands for a node of the output.
local document_content_kinds = require("documents.document_content_kinds")
local documents = require("documents.document")
local footnote_numbering = require("documents.footnote_numbering")
local nested_text_marks = require("documents.nested_text_marks")

local M = {}

-- convert_inner_blocks: converts the blocks inside a block or mark.
--: function InnerBlocksConverter(B, R) return { convert_inner_blocks = Function({ List(B) }, { List(R) }) } end
-- convert_marked_text: converts a text with marks. Its callback converts a part of the text without marks.
-- It gets that part and the byte offset at which it starts.
--: function BlockConversionContext(B, K, R) return { convert_inner_blocks = Function({ List(B) }, { List(R) }), convert_marked_text = Function({ String, List(K), Function({ String, Number }, { List(R) }) }, { List(R) }), get_built_in_document_block = Function({ B }, { Optional(documents.BuiltInDocumentBlock(B, K)) }) } end
--: extends(BlockConversionContext(B, K, R), document_content_kinds.BuiltInBlockGetter(B, K)); extends(BlockConversionContext(B, K, R), InnerBlocksConverter(B, R))
-- get_marked_text: returns the whole text of a mark, even if the mark has several pieces.
--: function MarkConversionContext(B, R) return { get_marked_text = Function({ documents.MarkedTextRange }, { String }), get_footnote_number = Function({ documents.FootnoteMarkWithBlocks(B) }, { Number }), convert_inner_blocks = Function({ List(B) }, { List(R) }) } end
-- create_marked_text_handler: returns a handler for one text, which adds the nodes of the text to the list.
-- convert_footnotes: converts the texts of the footnotes, which come after all other blocks. It's only called if there are footnotes, and
-- gets them in the order of their numbers.
--: function DocumentConversion(B, K, R) return { document_content_kinds = document_content_kinds.DocumentContentKinds(B, K), convert_block = Function({ B, BlockConversionContext(B, K, R) }, { List(R) }), create_marked_text_handler = Function({ List(R), Function({ String, Number }, { List(R) }), MarkConversionContext(B, R) }, { nested_text_marks.MarkedTextHandler(K) }), convert_footnotes = Function({ List(documents.FootnoteMarkWithBlocks(B)), Function({ List(B) }, { List(R) }) }, { List(R) }) } end
--: extends(MarkConversionContext(B, R), InnerBlocksConverter(B, R))
--: is_data_type(InnerBlocksConverter); is_data_type(BlockConversionContext); is_data_type(MarkConversionContext); is_data_type(DocumentConversion)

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
	local function convert_marked_text(text, marks, convert_text_segment)
		--: is(text, String); is(marks, List(K)); is(convert_text_segment, Function({ String, Number }, { List(R) }))
		--: returns(List(R))
		if #marks == 0 then return text ~= "" and convert_text_segment(text, 0) or {} end
		local nodes = {} --: is(nodes, List(R))
		local mark_context = { get_marked_text = function(marked_range) return nested_text_marks.get_covered_text(text, marked_range) end, get_footnote_number = get_footnote_number, convert_inner_blocks = convert_inner_blocks }
		--: is(mark_context, MarkConversionContext(B, R))
		nested_text_marks.nest_marks(text, nested_text_marks.sort_marks_outermost_first(marks, kinds.get_marked_text_range), kinds.get_marked_text_range, kinds.is_marked_text_replaced, document_conversion.create_marked_text_handler(nodes, convert_text_segment, mark_context))
		return nodes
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
