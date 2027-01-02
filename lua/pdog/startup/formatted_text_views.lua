-- Creates the views of formatted texts in windows.
local document_element = require("pages.document_element")
local document_view = require("pages.document_view")
local formatted_text_markup = require("ui.formatted_text_markup")
local formatted_text_nodes = require("pdog.startup.formatted_text_nodes")
local formatted_text_view = require("ui.formatted_text_view")
local formatted_text_view_implementation = require("ui.formatted_text_view_implementation")

local M = {}

function M.create_formatted_text_view(formatted_text_placement, get_highlighted_ranges)
	--: is(formatted_text_placement, formatted_text_view.FormattedTextPlacement); is(get_highlighted_ranges, formatted_text_markup.GetHighlightedRanges)
	--: returns(formatted_text_view.FormattedTextView)
	return formatted_text_view_implementation.create_formatted_text_view({
		formatted_text_placement = formatted_text_placement, create_formatted_text_converter = formatted_text_nodes.create_formatted_text_converter, get_highlighted_ranges = get_highlighted_ranges,
		create_viewed_document = document_view.create, create_scrollable_document = document_element.create,
	})
end

return M
