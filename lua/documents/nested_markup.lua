-- Writes text with marks for formats that nest markup, such as Markdown and HTML. Marks can overlap in a Document, but not in these
-- formats, so an overlapping mark is closed and opened again.
local documents = require("documents.document")

--: local Mark = documents.InlineMark
-- What to write for a mark.
-- replacement: What to write in place of the marked text, or nil to write the text itself.
--: MarkMarkup = { opening = String, closing = String, replacement = Optional(String) }
-- Reports what a format can't express: the description of the lost item, the reason and optionally its content, as in results.DataLoss.
--: DataLossCallback = Function({ String, String, Optional(String) }, {})

local M = {}

-- create_mark_markup(mark, marked_text): Returns nil to write the text without the mark.
function M.serialize_nested_marks(text, marks, escape_text, create_mark_markup)
	--: is(text, String); is(marks, List(Mark)); is(escape_text, Function({ String }, { String })); is(create_mark_markup, Function({ Mark, String }, { Optional(MarkMarkup) }))
	--: returns(String)
	local original_indexes, sorted_marks = {}, {}
	--: is(original_indexes, Map(Mark, Number)); is(sorted_marks, List(Mark))
	for i, mark in ipairs(marks) do original_indexes[mark], sorted_marks[i] = i, mark end
	table.sort(sorted_marks, function(a, b)
		if a.start_byte ~= b.start_byte then return a.start_byte < b.start_byte end
		-- An empty mark comes before the marks that begin at the same place.
		if (a.start_byte == a.end_byte) ~= (b.start_byte == b.end_byte) then return a.start_byte == a.end_byte end
		if a.end_byte ~= b.end_byte then return a.end_byte > b.end_byte end
		return (original_indexes[a] or 0) < (original_indexes[b] or 0)
	end)
	local output_parts, open_marks, markup_by_mark, written_byte_count = {}, {}, {}, 0
	--: is(output_parts, List(String)); is(open_marks, List(Mark)); is(markup_by_mark, Map(Mark, MarkMarkup))
	local function close_marks_until(end_byte)
		--: is(end_byte, Number)
		--: returns()
		while true do
			local next_end_byte = nil
			--: is(next_end_byte, Optional(Number))
			for _, open_mark in ipairs(open_marks) do if open_mark.end_byte <= end_byte and (not next_end_byte or open_mark.end_byte < next_end_byte) then next_end_byte = open_mark.end_byte end end
			if not next_end_byte then return end
			if next_end_byte > written_byte_count then output_parts[#output_parts + 1] = escape_text(text:sub(written_byte_count + 1, next_end_byte)) end
			written_byte_count = math.max(written_byte_count, next_end_byte)
			local reopened_marks = {}
			--: is(reopened_marks, List(Mark))
			local first_closed_index = #open_marks + 1
			for i, open_mark in ipairs(open_marks) do if open_mark.end_byte <= next_end_byte then first_closed_index = i break end end
			for _ = first_closed_index, #open_marks do
				local open_mark = table.remove(open_marks)
				if open_mark then
					local mark_markup = markup_by_mark[open_mark]
					if mark_markup then output_parts[#output_parts + 1] = mark_markup.closing end
					if open_mark.end_byte > next_end_byte then table.insert(reopened_marks, 1, open_mark) end
				end
			end
			for _, open_mark in ipairs(reopened_marks) do
				local mark_markup = markup_by_mark[open_mark]
				if mark_markup then output_parts[#output_parts + 1] = mark_markup.opening end
				open_marks[#open_marks + 1] = open_mark
			end
		end
	end
	for _, mark in ipairs(sorted_marks) do
		-- A mark within a replacement is part of it already.
		if mark.start_byte >= written_byte_count then
			close_marks_until(mark.start_byte)
			local mark_markup = create_mark_markup(mark, text:sub(mark.start_byte + 1, mark.end_byte))
			if mark_markup then
				if mark.start_byte > written_byte_count then output_parts[#output_parts + 1] = escape_text(text:sub(written_byte_count + 1, mark.start_byte)) end
				written_byte_count = mark.start_byte
				if mark_markup.replacement or mark.start_byte == mark.end_byte then
					output_parts[#output_parts + 1] = mark_markup.opening .. (mark_markup.replacement or "") .. mark_markup.closing
					written_byte_count = mark.end_byte
				else
					markup_by_mark[mark] = mark_markup
					output_parts[#output_parts + 1] = mark_markup.opening
					open_marks[#open_marks + 1] = mark
				end
			end
		end
	end
	close_marks_until(#text)
	if written_byte_count < #text then output_parts[#output_parts + 1] = escape_text(text:sub(written_byte_count + 1)) end
	return table.concat(output_parts)
end

return M
