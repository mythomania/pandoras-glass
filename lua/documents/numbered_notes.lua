-- The notes of a text in the order in which a list at its end has them.
local documents = require("documents.document")
local nested_marks = require("documents.nested_marks")

local M = {}

-- The number of the first note is 1.
--: function NumberedNotes(A) return { ordered_notes = List(documents.AddressedNote(A)), note_numbers = Map(documents.AddressedNote(A), Number) } end

-- First those of the blocks, then those in notes. Without those that nobody can see, as something else stands for the text that they are in.
function M.number_notes(blocks, is_text_replaced)
	--: is(blocks, List(documents.AddressedBlock(A))); is(is_text_replaced, Function({ documents.AddressedMark(A) }, { Boolean }))
	--: returns(NumberedNotes(A))
	local ordered_notes, note_numbers = {}, {}
	--: is(ordered_notes, List(documents.AddressedNote(A))); is(note_numbers, Map(documents.AddressedNote(A), Number))
	local function add_notes_of_pieces(pieces)
		--: is(pieces, List(nested_marks.NestedPiece(A)))
		--: returns()
		for _, piece in ipairs(pieces) do
			if piece.discriminator == "mark" then
				local mark = piece.piece_mark
				if mark.discriminator == "note" then ordered_notes[#ordered_notes + 1], note_numbers[mark] = mark, #ordered_notes + 1 else add_notes_of_pieces(piece.inner_pieces) end
			else continue end
		end
	end
	local function add_notes_of_text(text, marks)
		--: is(text, String); is(marks, List(documents.AddressedMark(A)))
		--: returns()
		local has_note = false
		for _, mark in ipairs(marks) do has_note = has_note or mark.discriminator == "note" end
		if has_note then add_notes_of_pieces(nested_marks.nest_marks(text, nested_marks.sort_marks_outermost_first(marks), is_text_replaced)) end
	end
	local function add_notes_of_blocks(inner_blocks)
		--: is(inner_blocks, List(documents.AddressedBlock(A)))
		--: returns()
		for _, block in ipairs(inner_blocks) do
			if block.discriminator == "paragraph" then add_notes_of_text(block.text, block.marks)
			elseif block.discriminator == "heading" then add_notes_of_text(block.text, block.marks)
			elseif block.discriminator == "code" then add_notes_of_text(block.text, block.marks)
			elseif block.discriminator == "list" then for _, item in ipairs(block.items) do add_notes_of_blocks(item.blocks) end
			elseif block.discriminator == "quote" then add_notes_of_blocks(block.blocks)
			elseif block.discriminator == "group" then add_notes_of_blocks(block.blocks)
			elseif block.discriminator == "table" then for _, row in ipairs(block.rows) do for _, cell in ipairs(row) do add_notes_of_blocks(cell.blocks) end end
			else end
		end
	end
	add_notes_of_blocks(blocks)
	local index = 1
	while ordered_notes[index] do
		local note = ordered_notes[index]
		if note then add_notes_of_blocks(note.blocks) end
		index = index + 1
	end
	return { ordered_notes = ordered_notes, note_numbers = note_numbers }
end

return M
