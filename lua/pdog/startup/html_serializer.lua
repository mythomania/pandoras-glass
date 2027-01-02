-- Chooses the converters that write documents as HTML files and in them.
local document_block_converters = require("documents.document_block_converters")
local document_content_kinds = require("documents.document_content_kinds")
local html = require("documents.html")
local html_serializers = require("documents.html_serializer")
local nested_markup_writer = require("documents.nested_markup_writer")

local M = {}

function M.create_html_serializer()
	--: returns(html_serializers.HtmlSerializer)
	return {
		serialize_document_blocks_as_html = function(blocks, report_data_loss, first_footnote_number)
			local block_converters, mark_converters = html.create_html_block_converters(report_data_loss), html.create_html_mark_converters(report_data_loss)
			return html.serialize_blocks_as_html(blocks, {
				get_marked_text_range = document_content_kinds.get_built_in_marked_text_range,
				serialize_html_block = function(block, context) return document_block_converters.convert_document_block(block, block_converters, context) end,
				create_html_mark_markup = function(mark, context) return document_block_converters.convert_inline_mark(mark, mark_converters, context) end,
				create_nested_markup_writer = nested_markup_writer.create_nested_markup_writer,
				footnote_serializers = html.create_html_footnote_serializers(),
			}, first_footnote_number)
		end,
		serialize_inline_mark_as_html = function(mark, marked_text, report_data_loss)
			return document_block_converters.convert_inline_mark(mark, html.create_html_mark_converters(report_data_loss), { marked_text = marked_text, get_footnote_markup = function() return nil end })
		end,
	}
end

return M
