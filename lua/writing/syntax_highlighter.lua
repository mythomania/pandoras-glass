-- What stands where in a text, for who draws it: this is a comment, that is a function. It knows no colors: a look has these (ui.code_colors), by the names given here.
--
--   Colorer: open(language, read, around) -> a Colored, or nil if it knows nothing about this language (writing.languages). read(most) -> the text as it is by then, or nil if it has more bytes than that, with all that change was told of: it's called now, and
--       later if the colorer has to begin anew, never within change. around: the name of the language that the text is in besides, as languages.of finds it for a template, or nil
--   Colored: change(edits): what was done to the text, one after the other, each speaking of the text as the one before left it. It's cheap, and nothing waits for it
--     ask(from_byte, to_byte, told): told(marks, is_partial) runs later, as often as something becomes known of this part, until somebody asks again: with the marks as they are in the text by then.
--       is_partial: parts in other languages are missing, and it's told again with them. Never within ask, change or close. Nothing comes while it can't be known, such as of a text that takes too long, until it has become another one
--     close()
--   Mark: from_byte (0 is the first) to before to_byte. name: such as "comment", "keyword" or "function.call": who has nothing for "function.call" takes "function". Those of a list are in the order
--     of the text, and none lies in another
--
-- For any marks:
--   colorer.moved(marks, edits): the list, in which they are where these edits have moved them. One that is typed in or right after grows, until somebody knows better
--   colorer.first(marks, byte) -> the number of the first one that ends after this byte, or one more than there are
local M = {}

--: HighlightedRange = { from_byte = Number, to_byte = Number, name = String }
-- At the byte `at`, `removed` bytes went and `added` came.
--: Edit = { start_byte = Number, removed = Number, added = String }
--: Told = Function({ List(HighlightedRange), Optional(Boolean) }, {})
--: HighlightingSession = { change = Function({ List(Edit) }, {}), ask = Function({ Number, Number, Told }, {}), close = Function({}, {}) }
--: Colorer = { open = Function({ String, Function({ Number }, { Optional(String) }), Optional(String) }, { Optional(HighlightingSession) }) }

function M.find_first_index_after(marks, byte)
	--: is(marks, List(HighlightedRange)); is(byte, Number)
	--: returns(Number)
	local from, to = 1, #marks + 1
	while from < to do
		local middle = math.floor((from + to) / 2)
		local one = marks[middle]
		if one and one.to_byte <= byte then from = middle + 1 else to = middle end
	end
	return from
end

function M.apply_edits(marks, edits)
	--: is(marks, List(HighlightedRange)); is(edits, List(Edit))
	--: returns(List(HighlightedRange))
	for _, edit in ipairs(edits) do
		local at, ends, by = edit.start_byte, edit.start_byte + edit.removed, #edit.added - edit.removed
		-- A new word isn't part of the one before.
		local grows = edit.added ~= "" and not edit.added:find("^[%s%p]")
		local out = {} --: is(out, List(HighlightedRange))
		for _, one in ipairs(marks) do
			local from, to = one.from_byte, one.to_byte
			if to < at or to == at and not grows then out[#out + 1] = one
			elseif from >= ends then
				out[#out + 1] = { from_byte = from + by, to_byte = to + by, name = one.name }
			else
				local new_to = to >= ends and to + by or at
				local new_from = from <= at and from or ends + by
				if new_from < new_to then out[#out + 1] = { from_byte = new_from, to_byte = new_to, name = one.name } end
			end
		end
		marks = out
	end
	return marks
end

return M
