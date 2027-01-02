-- Turns a text with marks into a tree, for outputs in which elements are nested. Marks can overlap, so a mark can have several pieces.
local documents = require("documents.document")
local text_operations = require("unicode.text_operations")

local M = {}

-- The byte offset in the whole text, as in documents.MarkedTextRange.
--: TextPiecePosition = { piece_start_byte = Number }
--: UnmarkedTextPiece = { discriminator = "text", piece_start_byte = Number, piece_text = String }
--: extends(UnmarkedTextPiece, TextPiecePosition)
-- piece_end_byte: less than the end of the mark if the mark continues in another piece. inner_pieces: empty if the marked text is replaced.
--: function MarkedTextPiece(K) return { discriminator = "mark", piece_start_byte = Number, piece_end_byte = Number, piece_mark = K, inner_pieces = List(NestedTextPiece(K)) } end
--: extends(MarkedTextPiece(K), TextPiecePosition)
--: function NestedTextPiece(K) return OneOf(UnmarkedTextPiece, MarkedTextPiece(K)) end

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
-- after that text. If another mark ends inside a replaced text, pieces without content can result, which drop_empty_pieces removes.
function M.nest_marks(text, marks, get_marked_text_range, is_marked_text_replaced)
	--: is(text, String); is(marks, List(K)); is(get_marked_text_range, Function({ K }, { documents.MarkedTextRange })); is(is_marked_text_replaced, Function({ K }, { Boolean }))
	--: returns(List(NestedTextPiece(K)))
	local pieces = {}
	--: is(pieces, List(NestedTextPiece(K)))
	if #marks == 0 then
		if text ~= "" then pieces[1] = { discriminator = "text", piece_start_byte = 0, piece_text = text } end
		return pieces
	end
	local ends, last_byte, is_in_order = {}, 0, true
	--: is(ends, List(Number))
	for _, mark in ipairs(marks) do
		local marked_range = get_marked_text_range(mark)
		is_in_order = is_in_order and marked_range.start_byte >= last_byte and marked_range.end_byte >= marked_range.start_byte
		last_byte = marked_range.end_byte
		ends[#ends + 1] = marked_range.start_byte
		ends[#ends + 1] = marked_range.end_byte
	end
	if not is_in_order then table.sort(ends, function(byte, other_byte) return byte < other_byte end) end
	local cuts, last_cut = { 0 }, 0
	--: is(cuts, List(Number))
	for _, byte in ipairs(ends) do
		if byte ~= last_cut then cuts[#cuts + 1], last_cut = byte, byte end
	end
	-- parts[i + 1] starts at cuts[i].
	local parts = text_operations.split_at_utf8_byte_offsets(text, cuts)
	local open_pieces, waiting_marks, next_index, replaced_until = {}, {}, 1, 0
	--: is(open_pieces, List(MarkedTextPiece(K))); is(waiting_marks, List(K))
	local function add_piece(piece)
		--: is(piece, NestedTextPiece(K))
		--: returns()
		local innermost = open_pieces[#open_pieces]
		if innermost then innermost.inner_pieces[#innermost.inner_pieces + 1] = piece else pieces[#pieces + 1] = piece end
	end
	local function open_piece(mark, start_byte)
		--: is(mark, K); is(start_byte, Number)
		--: returns()
		local marked_range = get_marked_text_range(mark)
		local piece = { discriminator = "mark", piece_start_byte = start_byte, piece_end_byte = marked_range.end_byte, piece_mark = mark, inner_pieces = {} }
		--: is(piece, MarkedTextPiece(K))
		add_piece(piece)
		if is_marked_text_replaced(mark) then replaced_until = math.max(replaced_until, marked_range.end_byte)
		elseif marked_range.end_byte > start_byte then open_pieces[#open_pieces + 1] = piece end
	end
	for index, byte in ipairs(cuts) do
		-- When a mark ends here, the pieces inside it end too. A mark that continues gets another piece.
		local kept_count = 0
		for depth, piece in ipairs(open_pieces) do
			if kept_count == depth - 1 and get_marked_text_range(piece.piece_mark).end_byte > byte then kept_count = depth end
		end
		local continued_marks = {}
		--: is(continued_marks, List(K))
		for depth, piece in ipairs(open_pieces) do
			if depth > kept_count then
				piece.piece_end_byte = byte
				if get_marked_text_range(piece.piece_mark).end_byte > byte then continued_marks[#continued_marks + 1] = piece.piece_mark end
			end
		end
		while #open_pieces > kept_count do table.remove(open_pieces) end
		for _, mark in ipairs(continued_marks) do open_piece(mark, byte) end
		local beginning_marks, still_waiting = waiting_marks, {}
		--: is(still_waiting, List(K))
		while next_index <= #marks do
			local next_mark = marks[next_index]
			if next_mark and get_marked_text_range(next_mark).start_byte <= byte then
				beginning_marks[#beginning_marks + 1] = next_mark
				next_index = next_index + 1
			else break end
		end
		for _, mark in ipairs(beginning_marks) do
			local marked_range = get_marked_text_range(mark)
			if byte >= replaced_until then
				if marked_range.end_byte > byte or marked_range.start_byte == byte then open_piece(mark, byte) end
			elseif marked_range.end_byte > byte then still_waiting[#still_waiting + 1] = mark end
		end
		waiting_marks = still_waiting
		local part = parts[index + 1] or ""
		if part ~= "" and byte >= replaced_until then add_piece({ discriminator = "text", piece_start_byte = byte, piece_text = part }) end
	end
	return pieces
end

-- Returns the whole marked text, even if a mark has several pieces.
function M.get_covered_text(text, marked_range)
	--: is(text, String); is(marked_range, documents.MarkedTextRange)
	--: returns(String)
	return text_operations.split_at_utf8_byte_offsets(text, { marked_range.start_byte, marked_range.end_byte })[2] or ""
end

-- Returns the pieces without those that have no content, and removes them from inner_pieces too. Pieces of marks with an empty range and of
-- marks whose text is replaced stay.
function M.drop_empty_pieces(pieces, get_marked_text_range, is_marked_text_replaced)
	--: is(pieces, List(NestedTextPiece(K))); is(get_marked_text_range, Function({ K }, { documents.MarkedTextRange })); is(is_marked_text_replaced, Function({ K }, { Boolean }))
	--: returns(List(NestedTextPiece(K)))
	local kept_pieces = {}
	--: is(kept_pieces, List(NestedTextPiece(K)))
	for _, piece in ipairs(pieces) do
		if piece.discriminator == "text" then kept_pieces[#kept_pieces + 1] = piece
		else
			local mark = piece.piece_mark
			local marked_range = get_marked_text_range(mark)
			piece.inner_pieces = M.drop_empty_pieces(piece.inner_pieces, get_marked_text_range, is_marked_text_replaced)
			if #piece.inner_pieces > 0 or marked_range.start_byte == marked_range.end_byte or is_marked_text_replaced(mark) then kept_pieces[#kept_pieces + 1] = piece end
		end
	end
	return kept_pieces
end

-- Converts each piece to any number of results, and returns all of them in order. convert_mark_piece also gets a function that converts
-- inner_pieces.
function M.convert_pieces(pieces, convert_text_piece, convert_mark_piece)
	--: is(pieces, List(NestedTextPiece(K))); is(convert_text_piece, Function({ UnmarkedTextPiece }, { List(R) })); is(convert_mark_piece, Function({ MarkedTextPiece(K), Function({}, { List(R) }) }, { List(R) }))
	--: returns(List(R))
	local converted = {}
	--: is(converted, List(R))
	for _, piece in ipairs(pieces) do
		local converted_piece = {}
		--: is(converted_piece, List(R))
		if piece.discriminator == "text" then converted_piece = convert_text_piece(piece)
		else converted_piece = convert_mark_piece(piece, function() return M.convert_pieces(piece.inner_pieces, convert_text_piece, convert_mark_piece) end) end
		for _, result in ipairs(converted_piece) do converted[#converted + 1] = result end
	end
	return converted
end

return M
