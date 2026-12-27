-- Where copies are remembered: a Shelf. There are two, in memory and in a store.
--
--   Copy: a copy as it's remembered, a snapshot. id: unique in its shelf. name: unique in its shelf and stable, with an ending, such as "First line.txt". title: for people. text: the plain text, if it's short enough
--     to be searched (shelf.MOST_TEXT); then it isn't among the formats. formats: the first is the most useful one
--     left_out: what wasn't kept, for people. program: nil if unknown
--     is_on_shelf: the person put it on the program's shelf (docs/shelf.md), so it stays until they remove it. is_dropped: it's only there, and was never copied. only_copies: a file whose program didn't allow it to be moved
--   New: a copy to be remembered. key: two copies with the same key are the same copy, and the second only updates the first. expires: Unix time in seconds, nil: never
--   Shelf:
--     keep(new, told): told(copy), or told(nil, why)
--     find(words, told): newest first, at most shelf.MOST. one(name, told): told(nil) if there's none
--     hide(copies, is_hidden, told): hidden copies aren't found anymore, but come back with is_hidden false until they expire
--     on_shelf(told): all that are on the program's shelf, newest first. put_on_shelf(copies, is_on, until_, told): is_on false: the ones that were never copied are hidden, and expire at `until_`; the others are copies like any other again
--     erase(copies, told): permanently. erase_all(told): including hidden ones, but not what is on the shelf
--     tidy(now, most_bytes, told): erases what has expired, and then the oldest until the rest fits. Tagged copies and what is on the shelf stay
--     bytes(): the size of all copies, as far as known. note(name, value), noted(name): small values to remember, such as until when it's paused
--   For all functions, told is called later or at once, with nil or why it failed unless stated otherwise.
local M = {}

-- In bytes. Larger texts are only found by their beginning.
M.MOST_TEXT = 256 * 1024
M.MOST = 300

--: Format = { type = String, size = Number, read = Function({ Number, Number }, { Optional(String), Optional(String) }) }
--: Copy = { id = String, name = String, title = String, text = Optional(String), formats = List(Format), copied = Number, program = Optional(String), is_guess = Boolean, origin = String, left_out = Optional(String), bytes = Number, is_on_shelf = Boolean, is_dropped = Boolean, only_copies = Boolean }
--: NewFormat = { type = String, bytes = String }
--: New = { key = String, name = String, title = String, text = Optional(String), formats = List(NewFormat), copied = Number, expires = Optional(Number), program = Optional(String), is_guess = Boolean, origin = String, left_out = Optional(String), is_on_shelf = Boolean, only_copies = Boolean }
--: Kept = Function({ Optional(Copy), Optional(String) }, {})
--: Ended = Function({ Optional(String) }, {})
--: Shelf = { keep = Function({ New, Kept }, {}), find = Function({ String, Function({ List(Copy) }, {}) }, {}), one = Function({ String, Function({ Optional(Copy) }, {}) }, {}), hide = Function({ List(Copy), Boolean, Ended }, {}), on_shelf = Function({ Function({ List(Copy) }, {}) }, {}), put_on_shelf = Function({ List(Copy), Boolean, Number, Ended }, {}), erase = Function({ List(Copy), Ended }, {}), erase_all = Function({ Ended }, {}), tidy = Function({ Number, Number, Ended }, {}), bytes = Function({}, { Number }), note = Function({ String, Optional(Number) }, {}), noted = Function({ String }, { Optional(Number) }) }

function M.size_of(new)
	--: is(new, New)
	local bytes = #(new.text or "")
	for _, one in ipairs(new.formats) do bytes = bytes + #one.bytes end
	return bytes
end
--: is_function(M.size_of, { New }, { Number })

-- "First line.txt" -> "First line 2.txt"
function M.numbered(name, number)
	--: is(name, String); is(number, Number)
	if number == 1 then return name end
	local base, ending = name:match("^(.*)(%.%w+)$")
	return (base or name) .. " " .. number .. (ending or "")
end
--: is_function(M.numbered, { String, Number }, { String })

return M
