-- Determines which parts of a text are comments, keywords, functions and so on. It has no colors: ui.code_colors assigns them to the
-- highlight names.
local M = {}

-- The bytes from start_byte (from 0) to before end_byte. highlight_name: Such as "comment", "keyword" or "function.call". A style without
-- "function.call" uses the one for "function". The ranges of a list are in the order of the text and don't overlap.
--: HighlightedRange = { start_byte = Number, end_byte = Number, highlight_name = String }
-- Replaces removed_byte_count bytes at start_byte with added_text. In a list, each edit refers to the text as the previous one left it.
--: HighlighterEdit = { start_byte = Number, removed_byte_count = Number, added_text = String }
-- Receives the ranges in the current text. The Boolean is true if parts in other languages are still missing; the callback is called again
-- with them.
--: HighlightCallback = Function({ List(HighlightedRange), Optional(Boolean) }, {})
-- apply_edits(edits): Reports changes of the text. Doesn't wait for anything.
-- request_highlights(start_byte, end_byte, callback): Replaces the previous request. Calls back each time that something becomes
-- known about this part, but never during a call of this session. Doesn't call back while the highlights can't be determined, for example
-- because it takes too long. An edit starts another attempt.
local HighlightingSession = {} --: is_interface(HighlightingSession)
function HighlightingSession.apply_edits(edits)
	--: is(edits, List(HighlighterEdit))
	--: returns()
end
function HighlightingSession.request_highlights(start_byte, end_byte, on_highlights)
	--: is(start_byte, Number); is(end_byte, Number); is(on_highlights, HighlightCallback)
	--: returns()
end
function HighlightingSession.close()
	--: returns()
end
-- open_session(language_name, read_text, surrounding_language_name): Returns nil if the language isn't known or can't be highlighted.
-- read_text(max_byte_count): Returns the current text with all edits that were reported, or nil if it's longer. Can be called at any time
-- until the session is closed, but not during apply_edits. surrounding_language_name: The other language of a template, as
-- languages.find_language_by_file returns it.
local SyntaxHighlighter = {} --: is_interface(SyntaxHighlighter)
function SyntaxHighlighter.open_session(language_name, read_text, surrounding_language_name)
	--: is(language_name, String); is(read_text, Function({ Number }, { Optional(String) })); is(surrounding_language_name, Optional(String))
	--: returns(Optional(HighlightingSession))
end

-- Returns the index of the first range that ends after this byte, or #ranges + 1.
function M.find_first_range_index_after(ranges, byte_offset)
	--: is(ranges, List(HighlightedRange)); is(byte_offset, Number)
	--: returns(Number)
	local low, high = 1, #ranges + 1
	while low < high do
		local middle = math.floor((low + high) / 2)
		local range = ranges[middle]
		if range and range.end_byte <= byte_offset then low = middle + 1 else high = middle end
	end
	return low
end

-- Returns the ranges as they are after these edits. Text that is inserted within a range extends it. Text directly after a range does, too,
-- unless it starts with a space or punctuation.
function M.move_ranges_by_edits(ranges, edits)
	--: is(ranges, List(HighlightedRange)); is(edits, List(HighlighterEdit))
	--: returns(List(HighlightedRange))
	for _, edit in ipairs(edits) do
		local edit_start, edit_end, offset_change = edit.start_byte, edit.start_byte + edit.removed_byte_count, #edit.added_text - edit.removed_byte_count
		-- Text that starts a new word isn't part of the range before it.
		local extends_range = edit.added_text ~= "" and not edit.added_text:find("^[%s%p]")
		local moved_ranges = {} --: is(moved_ranges, List(HighlightedRange))
		for _, range in ipairs(ranges) do
			local start_byte, end_byte = range.start_byte, range.end_byte
			if end_byte < edit_start or end_byte == edit_start and not extends_range then moved_ranges[#moved_ranges + 1] = range
			elseif start_byte >= edit_end then
				moved_ranges[#moved_ranges + 1] = { start_byte = start_byte + offset_change, end_byte = end_byte + offset_change, highlight_name = range.highlight_name }
			else
				local new_end_byte = end_byte >= edit_end and end_byte + offset_change or edit_start
				local new_start_byte = start_byte <= edit_start and start_byte or edit_end + offset_change
				if new_start_byte < new_end_byte then moved_ranges[#moved_ranges + 1] = { start_byte = new_start_byte, end_byte = new_end_byte, highlight_name = range.highlight_name } end
			end
		end
		ranges = moved_ranges
	end
	return ranges
end

M.HighlightingSession = HighlightingSession
M.SyntaxHighlighter = SyntaxHighlighter

return M
