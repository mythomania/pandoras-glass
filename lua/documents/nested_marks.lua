-- Marks of a text can cross each other, but elements can't. Here a text with its marks becomes a tree, in which a mark that crosses another one is there more than once.
local documents = require("documents.document")
local texts = require("unicode.text_operations")

local M = {}

-- Where it begins in the whole text, as in a Mark.
--: PieceOfText = { piece_start_byte = Number }
--: UnmarkedPiece = { discriminator = "text", piece_start_byte = Number, piece_text = String }
--: extends(UnmarkedPiece, PieceOfText)
-- piece_end_byte: before the end of the mark if the mark goes on in another piece. covered_text: all that is under the mark, also if this is only a part of it. inner_pieces: none if something else stands for the text.
--: CoveringMark = { covered_text = String }
--: function MarkPiece(A) return { discriminator = "mark", piece_start_byte = Number, piece_end_byte = Number, piece_mark = documents.AddressedMark(A), covered_text = String, inner_pieces = List(NestedPiece(A)) } end
--: extends(MarkPiece(A), PieceOfText)
--: extends(MarkPiece(A), CoveringMark)
--: function NestedPiece(A) return OneOf(UnmarkedPiece, MarkPiece(A)) end

-- The marks that begin first come first, and of those that begin at the same place, the longest.
function M.sort_marks_outermost_first(marks)
	--: is(marks, List(documents.AddressedMark(A)))
	--: returns(List(documents.AddressedMark(A)))
	local sorted_marks, indexes = {}, {}
	--: is(sorted_marks, List(documents.AddressedMark(A))); is(indexes, Map(documents.AddressedMark(A), Number))
	for index, mark in ipairs(marks) do sorted_marks[index], indexes[mark] = mark, index end
	table.sort(sorted_marks, function(mark, other_mark)
		--: is(mark, documents.AddressedMark(A)); is(other_mark, documents.AddressedMark(A))
		if mark.from_byte ~= other_mark.from_byte then return mark.from_byte < other_mark.from_byte end
		if mark.to_byte ~= other_mark.to_byte then return mark.to_byte > other_mark.to_byte end
		return (indexes[mark] or 0) < (indexes[other_mark] or 0)
	end)
	return sorted_marks
end

-- Whether something else stands for the text under a mark, such as a picture for its description.
function M.is_text_replaced(mark)
	--: is(mark, documents.AddressedMark(A))
	--: returns(Boolean)
	return mark.discriminator == "picture" or mark.discriminator == "formula" or mark.discriminator == "note" or mark.discriminator == "citation"
end

-- marks: sorted by where they begin; of those that begin at the same place, one is inside of those before it. A mark that begins in a text that is replaced begins after that, if it goes on.
-- A mark that crosses the end of another one within a replaced text has a piece with nothing in it (drop_empty_pieces).
function M.nest_marks(text, marks, is_text_replaced)
	--: is(text, String); is(marks, List(documents.AddressedMark(A))); is(is_text_replaced, Function({ documents.AddressedMark(A) }, { Boolean }))
	--: returns(List(NestedPiece(A)))
	local cuts, part_indexes = { 0 }, { [0] = 1 }
	--: is(cuts, List(Number)); is(part_indexes, Map(Number, Number))
	for _, mark in ipairs(marks) do
		for _, byte in ipairs({ mark.from_byte, mark.to_byte }) do
			if not part_indexes[byte] then cuts[#cuts + 1], part_indexes[byte] = byte, 1 end
		end
	end
	table.sort(cuts, function(byte, other_byte) return byte < other_byte end)
	for index, byte in ipairs(cuts) do part_indexes[byte] = index end
	-- parts[i + 1] begins at cuts[i].
	local parts = texts.split_at_bytes(text, cuts)
	local function get_covered_text(mark)
		--: is(mark, documents.AddressedMark(A))
		--: returns(String)
		local covered_parts = {}
		--: is(covered_parts, List(String))
		for index = part_indexes[mark.from_byte] or 1, (part_indexes[mark.to_byte] or 1) - 1 do covered_parts[#covered_parts + 1] = parts[index + 1] or "" end
		return table.concat(covered_parts)
	end
	local pieces, open_pieces, waiting_marks, next_index, replaced_until = {}, {}, {}, 1, 0
	--: is(pieces, List(NestedPiece(A))); is(open_pieces, List(MarkPiece(A))); is(waiting_marks, List(documents.AddressedMark(A)))
	local function add_piece(piece)
		--: is(piece, NestedPiece(A))
		--: returns()
		local innermost = open_pieces[#open_pieces]
		if innermost then innermost.inner_pieces[#innermost.inner_pieces + 1] = piece else pieces[#pieces + 1] = piece end
	end
	local function open_piece(mark, start_byte)
		--: is(mark, documents.AddressedMark(A)); is(start_byte, Number)
		--: returns()
		local piece = { discriminator = "mark", piece_start_byte = start_byte, piece_end_byte = mark.to_byte, piece_mark = mark, covered_text = get_covered_text(mark), inner_pieces = {} }
		--: is(piece, MarkPiece(A))
		add_piece(piece)
		if is_text_replaced(mark) then replaced_until = math.max(replaced_until, mark.to_byte)
		elseif mark.to_byte > start_byte then open_pieces[#open_pieces + 1] = piece end
	end
	for index, byte in ipairs(cuts) do
		-- What is inside of a mark that ends here ends with it, and begins again if it goes on.
		local kept_count = 0
		for depth, piece in ipairs(open_pieces) do
			if kept_count == depth - 1 and piece.piece_mark.to_byte > byte then kept_count = depth end
		end
		local continued_marks = {}
		--: is(continued_marks, List(documents.AddressedMark(A)))
		for depth, piece in ipairs(open_pieces) do
			if depth > kept_count then
				piece.piece_end_byte = byte
				if piece.piece_mark.to_byte > byte then continued_marks[#continued_marks + 1] = piece.piece_mark end
			end
		end
		while #open_pieces > kept_count do table.remove(open_pieces) end
		for _, mark in ipairs(continued_marks) do open_piece(mark, byte) end
		local beginning_marks, still_waiting = waiting_marks, {}
		--: is(still_waiting, List(documents.AddressedMark(A)))
		local next_mark = marks[next_index]
		while next_mark and next_mark.from_byte <= byte do
			beginning_marks[#beginning_marks + 1] = next_mark
			next_index = next_index + 1
			next_mark = marks[next_index]
		end
		for _, mark in ipairs(beginning_marks) do
			if byte >= replaced_until then
				if mark.to_byte > byte or mark.from_byte == byte then open_piece(mark, byte) end
			elseif mark.to_byte > byte then still_waiting[#still_waiting + 1] = mark end
		end
		waiting_marks = still_waiting
		local part = parts[index + 1] or ""
		if part ~= "" and byte >= replaced_until then add_piece({ discriminator = "text", piece_start_byte = byte, piece_text = part }) end
	end
	return pieces
end

-- Without the parts of marks that have nothing in them. What is at a place stays, and so does what stands for a text.
function M.drop_empty_pieces(pieces, is_text_replaced)
	--: is(pieces, List(NestedPiece(A))); is(is_text_replaced, Function({ documents.AddressedMark(A) }, { Boolean }))
	--: returns(List(NestedPiece(A)))
	local kept_pieces = {}
	--: is(kept_pieces, List(NestedPiece(A)))
	for _, piece in ipairs(pieces) do
		if piece.discriminator == "text" then kept_pieces[#kept_pieces + 1] = piece
		else
			local mark, inner_pieces = piece.piece_mark, M.drop_empty_pieces(piece.inner_pieces, is_text_replaced)
			if #inner_pieces > 0 or mark.from_byte == mark.to_byte or is_text_replaced(mark) then
				kept_pieces[#kept_pieces + 1] = { discriminator = "mark", piece_start_byte = piece.piece_start_byte, piece_end_byte = piece.piece_end_byte, piece_mark = mark, covered_text = piece.covered_text, inner_pieces = inner_pieces }
			end
		end
	end
	return kept_pieces
end

-- What the pieces become. A piece can become several things, or none. convert_mark_piece also gets a function that converts what is inside of the piece.
function M.convert_pieces(pieces, convert_text_piece, convert_mark_piece)
	--: is(pieces, List(NestedPiece(A))); is(convert_text_piece, Function({ UnmarkedPiece }, { List(R) })); is(convert_mark_piece, Function({ MarkPiece(A), Function({}, { List(R) }) }, { List(R) }))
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
