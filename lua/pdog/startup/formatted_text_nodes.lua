-- Chooses the converters for the formatted texts of pages and windows. This file is also compiled to JavaScript, for live pages.
local document_block_converters = require("documents.document_block_converters")
local document_content_kinds = require("documents.document_content_kinds")
local document_conversion = require("documents.document_conversion")
local formatted_text_markup = require("ui.formatted_text_markup")
local markup = require("ui.markup")

local M = {}

function M.create_formatted_text_converter(get_highlighted_ranges)
	--: is(get_highlighted_ranges, formatted_text_markup.GetHighlightedRanges)
	--: returns(markup.CreateFormattedTextNodes)
	return function(content_blocks, markup_options)
		local formatted_text_id = markup_options.formatted_text_id
		local heading_links = formatted_text_markup.create_formatted_text_heading_links(formatted_text_id, content_blocks)
		local block_converters = formatted_text_markup.create_formatted_text_block_converters(heading_links.get_heading_id, get_highlighted_ranges)
		local mark_converters = formatted_text_markup.create_formatted_text_mark_converters(formatted_text_id, heading_links.get_formatted_text_link_url, markup_options.create_image_node)
		return document_conversion.convert_document_blocks(content_blocks, {
			document_content_kinds = document_content_kinds.built_in,
			convert_block = function(block, context) return { (document_block_converters.convert_document_block(block, block_converters, context)) } end,
			create_marked_text_handler = function(text_nodes, convert_text_segment, context)
				return formatted_text_markup.create_formatted_text_marked_text_handler(text_nodes, convert_text_segment, function(mark) return document_block_converters.convert_inline_mark(mark, mark_converters, context) end)
			end,
			convert_footnotes = function(footnotes, convert_inner_blocks) return formatted_text_markup.create_formatted_text_footnote_nodes(formatted_text_id, footnotes, convert_inner_blocks) end,
		})
	end
end

return M
