-- Marks of a text can cross each other, but elements can't. Here a text with its marks becomes a tree, in which a mark that crosses another one is there more than once.
local documents = require("documents.document")
local texts = require("unicode.text_operations")

local M = {}

-- Where it begins in the whole text, as in a Mark.
--: PieceOfText = { piece_start_byte = Number }
--: UnmarkedPiece = { discriminator = "text", piece_start_byte = Number, piece_text = String }
--: extends(UnmarkedPiece, PieceOfText)
-- piece_end_byte: before the end of the mark if the mark goes on in another piece. inner_pieces: none if something else stands for the text.
--: function MarkPiece(K) return { discriminator = "mark", piece_start_byte = Number, piece_end_byte = Number, piece_mark = K, inner_pieces = List(NestedPiece(K)) } end
--: extends(MarkPiece(K), PieceOfText)
--: function NestedPiece(K) return OneOf(UnmarkedPiece, MarkPiece(K)) end

-- The marks that begin first come first, and of those that begin at the same place, the longest. Those with the same place stay in their order.
function M.sort_marks_outermost_first(marks, get_span)
	--: is(marks, List(K)); is(get_span, Function({ K }, { documents.Span }))
	--: returns(List(K))
	if #marks < 2 then return marks end
	local sorted_marks = {}
	--: is(sorted_marks, List(K))
	for _, mark in ipairs(marks) do sorted_marks[#sorted_marks + 1] = mark end
	table.sort(sorted_marks, function(mark, other_mark)
		--: is(mark, K); is(other_mark, K)
		local span, other_span = get_span(mark), get_span(other_mark)
		if span.from_byte ~= other_span.from_byte then return span.from_byte < other_span.from_byte end
		return span.to_byte > other_span.to_byte
	end)
	return sorted_marks
end

-- marks: sorted by where they begin; of those that begin at the same place, one is inside of those before it. A mark that begins in a text that is replaced begins after that, if it goes on.
-- is_text_replaced: whether something else stands for the text under a mark, such as a picture for its description. A mark that crosses the end of another one within such a text has a piece with nothing in it (drop_empty_pieces).
function M.nest_marks(text, marks, get_span, is_text_replaced)
	--: is(text, String); is(marks, List(K)); is(get_span, Function({ K }, { documents.Span })); is(is_text_replaced, Function({ K }, { Boolean }))
	--: returns(List(NestedPiece(K)))
	local pieces = {}
	--: is(pieces, List(NestedPiece(K)))
	if #marks == 0 then
		if text ~= "" then pieces[1] = { discriminator = "text", piece_start_byte = 0, piece_text = text } end
		return pieces
	end
	local ends, last_byte, is_in_order = {}, 0, true
	--: is(ends, List(Number))
	for _, mark in ipairs(marks) do
		local span = get_span(mark)
		is_in_order = is_in_order and span.from_byte >= last_byte and span.to_byte >= span.from_byte
		last_byte = span.to_byte
		ends[#ends + 1] = span.from_byte
		ends[#ends + 1] = span.to_byte
	end
	if not is_in_order then table.sort(ends, function(byte, other_byte) return byte < other_byte end) end
	local cuts, last_cut = { 0 }, 0
	--: is(cuts, List(Number))
	for _, byte in ipairs(ends) do
		if byte ~= last_cut then cuts[#cuts + 1], last_cut = byte, byte end
	end
	-- parts[i + 1] begins at cuts[i].
	local parts = texts.split_at_bytes(text, cuts)
	local open_pieces, waiting_marks, next_index, replaced_until = {}, {}, 1, 0
	--: is(open_pieces, List(MarkPiece(K))); is(waiting_marks, List(K))
	local function add_piece(piece)
		--: is(piece, NestedPiece(K))
		--: returns()
		local innermost = open_pieces[#open_pieces]
		if innermost then innermost.inner_pieces[#innermost.inner_pieces + 1] = piece else pieces[#pieces + 1] = piece end
	end
	local function open_piece(mark, start_byte)
		--: is(mark, K); is(start_byte, Number)
		--: returns()
		local span = get_span(mark)
		local piece = { discriminator = "mark", piece_start_byte = start_byte, piece_end_byte = span.to_byte, piece_mark = mark, inner_pieces = {} }
		--: is(piece, MarkPiece(K))
		add_piece(piece)
		if is_text_replaced(mark) then replaced_until = math.max(replaced_until, span.to_byte)
		elseif span.to_byte > start_byte then open_pieces[#open_pieces + 1] = piece end
	end
	for index, byte in ipairs(cuts) do
		-- What is inside of a mark that ends here ends with it, and begins again if it goes on.
		local kept_count = 0
		for depth, piece in ipairs(open_pieces) do
			if kept_count == depth - 1 and get_span(piece.piece_mark).to_byte > byte then kept_count = depth end
		end
		local continued_marks = {}
		--: is(continued_marks, List(K))
		for depth, piece in ipairs(open_pieces) do
			if depth > kept_count then
				piece.piece_end_byte = byte
				if get_span(piece.piece_mark).to_byte > byte then continued_marks[#continued_marks + 1] = piece.piece_mark end
			end
		end
		while #open_pieces > kept_count do table.remove(open_pieces) end
		for _, mark in ipairs(continued_marks) do open_piece(mark, byte) end
		local beginning_marks, still_waiting = waiting_marks, {}
		--: is(still_waiting, List(K))
		while next_index <= #marks do
			local next_mark = marks[next_index]
			if next_mark and get_span(next_mark).from_byte <= byte then
				beginning_marks[#beginning_marks + 1] = next_mark
				next_index = next_index + 1
			else break end
		end
		for _, mark in ipairs(beginning_marks) do
			local span = get_span(mark)
			if byte >= replaced_until then
				if span.to_byte > byte or span.from_byte == byte then open_piece(mark, byte) end
			elseif span.to_byte > byte then still_waiting[#still_waiting + 1] = mark end
		end
		waiting_marks = still_waiting
		local part = parts[index + 1] or ""
		if part ~= "" and byte >= replaced_until then add_piece({ discriminator = "text", piece_start_byte = byte, piece_text = part }) end
	end
	return pieces
end

-- All that is under a mark, also if a piece is only a part of it.
function M.get_covered_text(text, span)
	--: is(text, String); is(span, documents.Span)
	--: returns(String)
	return texts.split_at_bytes(text, { span.from_byte, span.to_byte })[2] or ""
end

-- Without the parts of marks that have nothing in them, also in the pieces that it is handed. What is at a place stays, and so does what stands for a text.
function M.drop_empty_pieces(pieces, get_span, is_text_replaced)
	--: is(pieces, List(NestedPiece(K))); is(get_span, Function({ K }, { documents.Span })); is(is_text_replaced, Function({ K }, { Boolean }))
	--: returns(List(NestedPiece(K)))
	local kept_pieces = {}
	--: is(kept_pieces, List(NestedPiece(K)))
	for _, piece in ipairs(pieces) do
		if piece.discriminator == "text" then kept_pieces[#kept_pieces + 1] = piece
		else
			local mark = piece.piece_mark
			local span = get_span(mark)
			piece.inner_pieces = M.drop_empty_pieces(piece.inner_pieces, get_span, is_text_replaced)
			if #piece.inner_pieces > 0 or span.from_byte == span.to_byte or is_text_replaced(mark) then kept_pieces[#kept_pieces + 1] = piece end
		end
	end
	return kept_pieces
end

-- What the pieces become. A piece can become several things, or none. convert_mark_piece also gets a function that converts what is inside of the piece.
function M.convert_pieces(pieces, convert_text_piece, convert_mark_piece)
	--: is(pieces, List(NestedPiece(K))); is(convert_text_piece, Function({ UnmarkedPiece }, { List(R) })); is(convert_mark_piece, Function({ MarkPiece(K), Function({}, { List(R) }) }, { List(R) }))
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
