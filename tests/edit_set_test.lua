-- Edits that are proposed, and applied in part (text.edit_set).
local edit_set = require("text.edit_set")
local edits = require("text.edit")
local support = ...
local eq = support.eq
local T = {}

local function part(text, from, to, replacement) return { text = text, from_byte = from, to_byte = to, replacement = replacement } end

function T.any_of_the_entries()
	local set = { title = "Move", texts = { { address = "a", content = "one two three" }, { address = "b", content = "" } }, entries = {
		{ parts = { part(1, 4, 8, ""), part(2, 0, 0, "two\n") } },
		{ parts = { part(1, 13, 13, " four") } },
		{ parts = { part(1, 13, 13, " five"), part(2, 0, 0, "five\n") } },
	} }
	local both = edit_set.result(set, { true, true, true })
	eq(both[1], "one three four five") eq(both[2], "two\nfive\n")
	local some = edit_set.result(set, { [3] = true })
	eq(some[1], "one two three five") eq(some[2], "five\n")
	-- As one step in the text itself.
	local on = edits.new({ text = set.texts[1].content, multiline = true, now_ms = function() return 0 end })
	on:change(edit_set.parts(set, { true, true, true })[1], "set", { { anchor = 0, caret = 0 } })
	eq(on:text(), both[1]) on:undo() eq(on:text(), "one two three")
	set.check = function(i, content) return i == 1 and not content:find("two") and "two is needed" or nil end
	local none, why = edit_set.result(set, { true })
	eq(none, nil) eq(why, "two is needed") eq(edit_set.result(set, { false, true })[1], "one two three four")
end

function T.what_does_not_fit()
	local set = { title = "", texts = { { address = "a", content = "abcdef" } }, entries = { { parts = { part(1, 0, 3, "x") } }, { parts = { part(1, 2, 4, "y") } }, { parts = { part(1, 5, 9, "") } } } }
	eq((edit_set.parts(set, { true, true })), nil) eq((edit_set.parts(set, { [3] = true })), nil) eq(edit_set.result(set, { [2] = true })[1], "abyef")
end

function T.a_text_that_has_changed_since()
	local set = { title = "", texts = { { address = "a", content = "a\nb\nc\nd\n" } }, entries = { { parts = { part(1, 0, 1, "A") } }, { parts = { part(1, 2, 3, "B") } }, { parts = { part(1, 6, 7, "D") } } } }
	local now, left_out = edit_set.moved(set, { "new\na\nx\nc\nd\n" })
	eq(#left_out, 1) eq(left_out[1], 2) eq(edit_set.result(now, { true, true })[1], "new\nA\nx\nc\nD\n")
end

return T
