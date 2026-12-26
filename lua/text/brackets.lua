-- Which brackets of a text belong together: ( ), [ ] and { }.
--
--   brackets.beside(content, at) -> where the bracket is that the caret is at: the one after it, or else the one before it. nil: none
--   brackets.partner(content, at, marks, most) -> where the other one of the bracket at `at` is, or nil if there is none within `most` bytes. marks: a writing.coloring, so that brackets in strings and
--     comments don't count for those outside of them; nil: all count
local colorings = require("writing.coloring")
local pieces = require("text.pieces")

local M = {}

local CLOSES = { ["("] = ")", ["["] = "]", ["{"] = "}" } --: is(CLOSES, Map(String, String))
local OPENS = { [")"] = "(", ["]"] = "[", ["}"] = "{" } --: is(OPENS, Map(String, String))
-- How much is looked at in one go.
local WINDOW = 8192

function M.beside(content, at)
	--: is(content, pieces.Pieces); is(at, Number)
	for _, place in ipairs({ at, at - 1 }) do
		local one = place >= 0 and pieces.between(content, place, place + 1) or ""
		if CLOSES[one] or OPENS[one] then return place end
	end
	return nil
end
--: is_function(M.beside, { pieces.Pieces, Number }, { Optional(Number) })

-- What kind of text each place is in, for places asked for in one direction: "string", "comment", or "" for all others.
local function kinds_of(marks, from, to, is_back)
	--: is(marks, Optional(colorings.Coloring)); is(from, Number); is(to, Number); is(is_back, Boolean)
	local list = marks and marks:between(from, to) or {}
	local i = is_back and #list or 1
	return function(at)
		--: is(at, Number)
		local one = list[i]
		while one and (is_back and one.from_byte > at or not is_back and one.to_byte <= at) do
			i = i + (is_back and -1 or 1)
			one = list[i]
		end
		if not one or at < one.from_byte or at >= one.to_byte then return "" end
		local kind = one.name:match("^[^.]*")
		return (kind == "string" or kind == "comment") and kind or ""
	end
end
--: is_function(kinds_of, { Optional(colorings.Coloring), Number, Number, Boolean }, { Function({ Number }, { String }) })

function M.partner(content, at, marks, most)
	--: is(content, pieces.Pieces); is(at, Number); is(marks, Optional(colorings.Coloring)); is(most, Number)
	local own = pieces.between(content, at, at + 1)
	local is_back = OPENS[own] ~= nil
	local other = CLOSES[own] or OPENS[own]
	if not other then return nil end
	local kind, depth = kinds_of(marks, at, at + 1, false)(at), 0
	local wanted = "[%" .. own .. "%" .. other .. "]"
	local from, to = at, at + 1
	while math.abs((is_back and from or to) - at) <= most do
		if is_back then from, to = math.max(0, to - WINDOW), to else from, to = from, math.min(pieces.length(content), from + WINDOW) end
		if from >= to then return nil end
		local text, places = pieces.between(content, from, to), {}
		--: is(places, List(Number))
		local found = text:find(wanted)
		while found do
			places[#places + 1] = found
			found = text:find(wanted, found + 1)
		end
		local kind_at = kinds_of(marks, from, to, is_back)
		for n = 1, #places do
			local place = places[is_back and #places + 1 - n or n] or 1
			if kind_at(from + place - 1) == kind then
				depth = depth + (text:sub(place, place) == own and 1 or -1)
				if depth == 0 then return from + place - 1 end
			end
		end
		if is_back then to = from else from = to end
	end
	return nil
end
--: is_function(M.partner, { pieces.Pieces, Number, Optional(colorings.Coloring), Number }, { Optional(Number) })

return M
