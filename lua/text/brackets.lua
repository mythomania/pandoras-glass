-- Finds brackets that belong together: ( ), [ ] and { }.
local colorings = require("writing.live_highlighting")
local pieces = require("text.piece_tree")

local M = {}

local CLOSING_BRACKETS = { ["("] = ")", ["["] = "]", ["{"] = "}" } --: is(CLOSING_BRACKETS, Map(String, String))
local OPENING_BRACKETS = { [")"] = "(", ["]"] = "[", ["}"] = "{" } --: is(OPENING_BRACKETS, Map(String, String))
-- How much of the text is read at once.
local WINDOW_BYTES = 8192

-- Returns the offset of the bracket after the caret, or else of the one before it, or nil.
function M.find_adjacent_bracket(content, offset)
	--: is(content, pieces.PieceTree); is(offset, Number)
	--: returns(Optional(Number))
	for _, place in ipairs({ offset, offset - 1 }) do
		local character = place >= 0 and pieces.get_text_range(content, place, place + 1) or ""
		if CLOSING_BRACKETS[character] or OPENING_BRACKETS[character] then return place end
	end
	return nil
end

-- Returns a function that returns the kind of text at an offset: "string", "comment", or "" for everything else. The offsets have to be
-- asked for in one direction.
local function create_text_kind_reader(coloring, start_byte, end_byte, is_backward)
	--: is(coloring, Optional(colorings.LiveHighlighting)); is(start_byte, Number); is(end_byte, Number); is(is_backward, Boolean)
	--: returns(Function({ Number }, { String }))
	local ranges = coloring and coloring:get_ranges_between(start_byte, end_byte) or {}
	local range_index = is_backward and #ranges or 1
	return function(offset)
		--: is(offset, Number)
		local range = ranges[range_index]
		while range and (is_backward and range.start_byte > offset or not is_backward and range.end_byte <= offset) do
			range_index = range_index + (is_backward and -1 or 1)
			range = ranges[range_index]
		end
		if not range or offset < range.start_byte or offset >= range.end_byte then return "" end
		local text_kind = range.highlight_name:match("^[^.]*")
		return (text_kind == "string" or text_kind == "comment") and text_kind or ""
	end
end

-- Returns the offset of the bracket that belongs to the one at `offset`, or nil if there is none within max_distance_bytes. coloring: With
-- it, brackets in strings and comments don't match those outside of them. nil: All brackets count.
function M.find_partner(content, offset, coloring, max_distance_bytes)
	--: is(content, pieces.PieceTree); is(offset, Number); is(coloring, Optional(colorings.LiveHighlighting)); is(max_distance_bytes, Number)
	--: returns(Optional(Number))
	local bracket = pieces.get_text_range(content, offset, offset + 1)
	local is_backward = OPENING_BRACKETS[bracket] ~= nil
	local partner_bracket = CLOSING_BRACKETS[bracket] or OPENING_BRACKETS[bracket]
	if not partner_bracket then return nil end
	local bracket_text_kind, depth = create_text_kind_reader(coloring, offset, offset + 1, false)(offset), 0
	local bracket_pattern = "[%" .. bracket .. "%" .. partner_bracket .. "]"
	local start_byte, end_byte = offset, offset + 1
	while math.abs((is_backward and start_byte or end_byte) - offset) <= max_distance_bytes do
		if is_backward then start_byte, end_byte = math.max(0, end_byte - WINDOW_BYTES), end_byte else start_byte, end_byte = start_byte, math.min(content.byte_count, start_byte + WINDOW_BYTES) end
		if start_byte >= end_byte then return nil end
		local text, bracket_positions = pieces.get_text_range(content, start_byte, end_byte), {}
		--: is(bracket_positions, List(Number))
		local bracket_position = text:find(bracket_pattern)
		while bracket_position do
			bracket_positions[#bracket_positions + 1] = bracket_position
			bracket_position = text:find(bracket_pattern, bracket_position + 1)
		end
		local get_text_kind = create_text_kind_reader(coloring, start_byte, end_byte, is_backward)
		for n = 1, #bracket_positions do
			local character_position = bracket_positions[is_backward and #bracket_positions + 1 - n or n] or 1
			if get_text_kind(start_byte + character_position - 1) == bracket_text_kind then
				depth = depth + (text:sub(character_position, character_position) == bracket and 1 or -1)
				if depth == 0 then return start_byte + character_position - 1 end
			end
		end
		if is_backward then end_byte = start_byte else start_byte = end_byte end
	end
	return nil
end

return M
