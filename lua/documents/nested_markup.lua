-- Writes text with marks for formats that nest markup, such as Markdown and HTML. Marks can overlap in a Document, but not in these
-- formats, so an overlapping mark is closed and opened again.
local document_content_kinds = require("documents.document_content_kinds")
local documents = require("documents.document")
local nested_text_marks = require("documents.nested_text_marks")

--: local Mark = documents.InlineMark
-- What to write for a mark.
-- replacement: What to write in place of the marked text, or nil to write the text itself.
--: MarkMarkup = { opening = String, closing = String, replacement = Optional(String) }
--: MarkupRange = { start_byte = Number, end_byte = Number, mark_markup = MarkMarkup }
--: extends(MarkupRange, documents.MarkedTextRange)
-- Reports what a format can't express: the description of the lost item, the reason and optionally its content, as in results.DataLoss.
--: DataLossCallback = Function({ String, String, Optional(String) }, {})

local M = {}

-- Supports marks of kinds that a library user has added.
-- create_mark_markup(mark, marked_text): Returns nil to write the text without the mark.
function M.serialize_nested_marks_of_any_kind(text, marks, get_marked_text_range, escape_text, create_mark_markup)
	--: is(text, String); is(marks, List(K)); is(get_marked_text_range, Function({ K }, { documents.MarkedTextRange })); is(escape_text, Function({ String }, { String })); is(create_mark_markup, Function({ K, String }, { Optional(MarkMarkup) }))
	--: returns(String)
	if #marks == 0 then return (escape_text(text)) end
	local sorted_marks = {}
	--: is(sorted_marks, List(K))
	for i, mark in ipairs(marks) do sorted_marks[i] = mark end
	if #sorted_marks > 1 then table.sort(sorted_marks, function(mark, other_mark)
		--: is(mark, K); is(other_mark, K)
		local a, b = get_marked_text_range(mark), get_marked_text_range(other_mark)
		if a.start_byte ~= b.start_byte then return a.start_byte < b.start_byte end
		-- An empty mark comes before the marks that begin at the same place.
		if (a.start_byte == a.end_byte) ~= (b.start_byte == b.end_byte) then return a.start_byte == a.end_byte end
		return a.end_byte > b.end_byte
	end) end
	local markup_ranges, replaced_end_byte = {}, 0
	--: is(markup_ranges, List(MarkupRange))
	for _, mark in ipairs(sorted_marks) do
		local marked_range = get_marked_text_range(mark)
		-- A mark within a replacement is part of it already.
		if marked_range.start_byte >= replaced_end_byte then
			local mark_markup = create_mark_markup(mark, text:sub(marked_range.start_byte + 1, marked_range.end_byte))
			if mark_markup then
				markup_ranges[#markup_ranges + 1] = { start_byte = marked_range.start_byte, end_byte = marked_range.end_byte, mark_markup = mark_markup }
				if mark_markup.replacement then replaced_end_byte = marked_range.end_byte end
			end
		end
	end
	local pieces = nested_text_marks.nest_marks(text, markup_ranges, function(markup_range) return markup_range end, function(markup_range) return markup_range.mark_markup.replacement ~= nil end)
	return table.concat(nested_text_marks.convert_pieces(pieces, function(piece) return { (escape_text(piece.piece_text)) } end, function(piece, convert_inner_pieces)
		local mark_markup = piece.piece_mark.mark_markup
		return { mark_markup.opening .. (mark_markup.replacement or table.concat((convert_inner_pieces()))) .. mark_markup.closing }
	end))
end

-- create_mark_markup(mark, marked_text): Returns nil to write the text without the mark.
function M.serialize_nested_marks(text, marks, escape_text, create_mark_markup)
	--: is(text, String); is(marks, List(Mark)); is(escape_text, Function({ String }, { String })); is(create_mark_markup, Function({ Mark, String }, { Optional(MarkMarkup) }))
	--: returns(String)
	return M.serialize_nested_marks_of_any_kind(text, marks, document_content_kinds.get_built_in_marked_text_range, escape_text, create_mark_markup)
end

return M
