-- The notes of a text in the order in which a list at its end has them.
local content_kinds = require("documents.content_kinds")
local documents = require("documents.document")
local nested_marks = require("documents.nested_marks")

local M = {}

-- The number of the first note is 1.
--: function NumberedNotes(B) return { ordered_notes = List(documents.NoteOf(B)), note_numbers = Map(documents.NoteOf(B), Number) } end

-- First those of the blocks, then those in notes and in other marks that have blocks. Without those that nobody can see, as something else stands for the text that they are in.
function M.number_notes(blocks, kinds)
	--: is(blocks, List(B)); is(kinds, content_kinds.ContentKinds(B, K))
	--: returns(NumberedNotes(B))
	local ordered_notes, note_numbers, waiting_blocks = {}, {}, { blocks }
	--: is(ordered_notes, List(documents.NoteOf(B))); is(note_numbers, Map(documents.NoteOf(B), Number)); is(waiting_blocks, List(List(B)))
	local function add_waiting_blocks(inner_blocks)
		--: is(inner_blocks, List(B))
		--: returns()
		waiting_blocks[#waiting_blocks + 1] = inner_blocks
	end
	local function add_notes_of_pieces(pieces)
		--: is(pieces, List(nested_marks.NestedPiece(K)))
		--: returns()
		for _, piece in ipairs(pieces) do
			if piece.discriminator == "mark" then
				local note = kinds.get_note(piece.piece_mark)
				if note then
					ordered_notes[#ordered_notes + 1], note_numbers[note] = note, #ordered_notes + 1
					add_waiting_blocks(note.blocks)
				else kinds.visit_mark_content(piece.piece_mark, add_waiting_blocks) end
				add_notes_of_pieces(piece.inner_pieces)
			else continue end
		end
	end
	local function add_notes_of_text(text, marks)
		--: is(text, String); is(marks, List(K))
		--: returns()
		if #marks == 0 then return end
		local has_blocks = false
		local function note_blocks()
			--: returns()
			has_blocks = true
		end
		for _, mark in ipairs(marks) do
			if kinds.get_note(mark) then has_blocks = true else kinds.visit_mark_content(mark, note_blocks) end
		end
		if has_blocks then add_notes_of_pieces(nested_marks.nest_marks(text, nested_marks.sort_marks_outermost_first(marks, kinds.get_mark_span), kinds.get_mark_span, kinds.is_text_replaced)) end
	end
	local function add_notes_of_blocks(inner_blocks)
		--: is(inner_blocks, List(B))
		--: returns()
		for _, block in ipairs(inner_blocks) do kinds.visit_block_content(block, add_notes_of_blocks, add_notes_of_text) end
	end
	local index = 1
	while waiting_blocks[index] do
		add_notes_of_blocks(waiting_blocks[index] or {})
		index = index + 1
	end
	return { ordered_notes = ordered_notes, note_numbers = note_numbers }
end

return M
