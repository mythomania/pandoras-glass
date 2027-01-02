-- Writes the markup of a text with marks, such as Markdown or HTML, as a list of strings.
local nested_markup = require("documents.nested_markup")

local M = {}

function M.create_nested_markup_writer(markup_segments, escape_text)
	return {
		start_inline_mark_piece = function(markup_range)
			local mark_markup = markup_range.mark_markup
			markup_segments[#markup_segments + 1] = mark_markup.opening
			if mark_markup.replacement then markup_segments[#markup_segments + 1] = mark_markup.replacement end
		end,
		add_text_segment = function(segment_text) markup_segments[#markup_segments + 1] = escape_text(segment_text) end,
		end_inline_mark_piece = function(markup_range) markup_segments[#markup_segments + 1] = markup_range.mark_markup.closing end,
	}
end
--: is(M.create_nested_markup_writer, nested_markup.NestedMarkupWriterConstructor)

return M
