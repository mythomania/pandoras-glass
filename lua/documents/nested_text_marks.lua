-- Reports the content of a text with marks to a handler, for outputs in which elements are nested. Marks can overlap, so a mark can have
-- several pieces.
local documents = require("documents.document")
local text_operations = require("unicode.text_operations")

local M = {}

-- Receives the content of a text with marks in reading order, as ContentHandler does in SAX. K is the type of the marks.
local MarkedTextHandler = {} --: is_interface(MarkedTextHandler(K))
-- Each piece ends before the pieces around it. Nothing is reported between the start and the end of a mark whose text is replaced.
function MarkedTextHandler.start_inline_mark_piece(mark)
	--: is(mark, K)
	--: returns()
end
-- segment_start_byte: the byte offset in the whole text, as in documents.MarkedTextRange.
function MarkedTextHandler.add_text_segment(segment_text, segment_start_byte)
	--: is(segment_text, String); is(segment_start_byte, Number)
	--: returns()
end
-- If a mark ends inside a replaced text, a later piece of another mark can be without content.
function MarkedTextHandler.end_inline_mark_piece(mark, is_first_piece_of_mark, is_last_piece_of_mark)
	--: is(mark, K); is(is_first_piece_of_mark, Boolean); is(is_last_piece_of_mark, Boolean)
	--: returns()
end
M.MarkedTextHandler = MarkedTextHandler

-- Sorts by the start, then the longest first. Marks with the same range keep their order.
function M.sort_marks_outermost_first(marks, get_marked_text_range)
	--: is(marks, List(K)); is(get_marked_text_range, Function({ K }, { documents.MarkedTextRange }))
	--: returns(List(K))
	if #marks < 2 then return marks end
	local sorted_marks = {}
	--: is(sorted_marks, List(K))
	for _, mark in ipairs(marks) do sorted_marks[#sorted_marks + 1] = mark end
	table.sort(sorted_marks, function(mark, other_mark)
		--: is(mark, K); is(other_mark, K)
		local marked_range, other_marked_range = get_marked_text_range(mark), get_marked_text_range(other_mark)
		if marked_range.start_byte ~= other_marked_range.start_byte then return marked_range.start_byte < other_marked_range.start_byte end
		return marked_range.end_byte > other_marked_range.end_byte
	end)
	return sorted_marks
end

-- marks: sorted by their start. Of several marks with the same start, each is nested in those before it.
-- is_marked_text_replaced: see document_content_kinds.DocumentContentKinds. A mark that starts inside a replaced text only gets a piece for the part
-- after that text.
function M.nest_marks(text, marks, get_marked_text_range, is_marked_text_replaced, marked_text_handler)
	--: is(text, String); is(marks, List(K)); is(get_marked_text_range, Function({ K }, { documents.MarkedTextRange })); is(is_marked_text_replaced, Function({ K }, { Boolean })); is(marked_text_handler, MarkedTextHandler(K))
	--: returns()
	if #marks == 0 then
		if text ~= "" then marked_text_handler.add_text_segment(text, 0) end
		return
	end
	local cuts, last_cut, is_in_order = { 0 }, 0, true
	--: is(cuts, List(Number))
	for _, mark in ipairs(marks) do
		local marked_range = get_marked_text_range(mark)
		local start_byte, end_byte = marked_range.start_byte, marked_range.end_byte
		is_in_order = is_in_order and start_byte >= last_cut and end_byte >= start_byte
		if start_byte ~= last_cut then cuts[#cuts + 1] = start_byte end
		if end_byte ~= start_byte then cuts[#cuts + 1] = end_byte end
		last_cut = end_byte
	end
	-- The same offset can then be in the list several times. The text between two of them is empty.
	if not is_in_order then table.sort(cuts, function(byte, other_byte) return byte < other_byte end) end
	-- text_parts[i + 1] starts at cuts[i].
	local text_parts = text_operations.split_at_utf8_byte_offsets(text, cuts)
	local open_marks, has_earlier_piece, waiting_marks, next_index, replaced_until = {}, {}, {}, 1, 0
	--: is(open_marks, List(K)); is(has_earlier_piece, Set(K)); is(waiting_marks, List(K))
	for cut_index, byte in ipairs(cuts) do
		-- When a mark ends here, the pieces inside it end too. A mark that continues gets another piece.
		local first_ended_depth = #open_marks + 1
		for depth = #open_marks, 1, -1 do
			local open_mark = open_marks[depth]
			if open_mark and get_marked_text_range(open_mark).end_byte <= byte then first_ended_depth = depth end
		end
		for depth = #open_marks, first_ended_depth, -1 do
			local open_mark = open_marks[depth]
			if open_mark then marked_text_handler.end_inline_mark_piece(open_mark, not has_earlier_piece[open_mark], get_marked_text_range(open_mark).end_byte <= byte) end
		end
		local depth = first_ended_depth
		while depth <= #open_marks do
			local open_mark = open_marks[depth]
			if open_mark and get_marked_text_range(open_mark).end_byte > byte then
				has_earlier_piece[open_mark] = true
				marked_text_handler.start_inline_mark_piece(open_mark)
				depth = depth + 1
			else table.remove(open_marks, depth) end
		end
		while next_index <= #marks do
			local next_mark = marks[next_index]
			if not next_mark or get_marked_text_range(next_mark).start_byte > byte then break end
			waiting_marks[#waiting_marks + 1], next_index = next_mark, next_index + 1
		end
		local waiting_index = 1
		while waiting_index <= #waiting_marks do
			local mark = waiting_marks[waiting_index]
			if not mark then break end
			local marked_range = get_marked_text_range(mark)
			if byte < replaced_until and marked_range.end_byte > byte then waiting_index = waiting_index + 1
			else
				table.remove(waiting_marks, waiting_index)
				if byte >= replaced_until and (marked_range.end_byte > byte or marked_range.start_byte == byte) then
					marked_text_handler.start_inline_mark_piece(mark)
					local is_replaced = is_marked_text_replaced(mark)
					if is_replaced then replaced_until = marked_range.end_byte end
					if is_replaced or marked_range.end_byte == byte then marked_text_handler.end_inline_mark_piece(mark, true, true) else open_marks[#open_marks + 1] = mark end
				end
			end
		end
		local text_part = text_parts[cut_index + 1] or ""
		if text_part ~= "" and byte >= replaced_until then marked_text_handler.add_text_segment(text_part, byte) end
	end
end

-- Returns the whole marked text, even if a mark has several pieces.
function M.get_covered_text(text, marked_range)
	--: is(text, String); is(marked_range, documents.MarkedTextRange)
	--: returns(String)
	return text_operations.split_at_utf8_byte_offsets(text, { marked_range.start_byte, marked_range.end_byte })[2] or ""
end

return M
