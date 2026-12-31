-- Edits that are proposed, and applied in part (text.edit_set).
local edit_set = require("text.edit_set")
local edits = require("text.edit")
local support = ...
local eq = support.eq
local T = {}

local function part(text, from, to, replacement) return { text = text, from_byte = from, to_byte = to, replacement = replacement } end

function T.any_of_the_entries()
	local set = { title = "Move", texts = { { address = "a", content = "one two three" }, { address = "b", content = "" } }, entries = {
		{ edit_parts = { part(1, 4, 8, ""), part(2, 0, 0, "two\n") } },
		{ edit_parts = { part(1, 13, 13, " four") } },
		{ edit_parts = { part(1, 13, 13, " five"), part(2, 0, 0, "five\n") } },
	} }
	local both = edit_set.compute_resulting_contents(set, { true, true, true })
	eq(both[1], "one three four five") eq(both[2], "two\nfive\n")
	local some = edit_set.compute_resulting_contents(set, { [3] = true })
	eq(some[1], "one two three five") eq(some[2], "five\n")
	-- As one step in the text itself.
	local on = edits.new({ text = set.texts[1].content, multiline = true, now_ms = function() return 0 end })
	on:replace_ranges(edit_set.compute_replacements_by_text(set, { true, true, true })[1], "set", { { anchor = 0, caret = 0 } })
	eq(on:text(), both[1]) on:undo() eq(on:text(), "one two three")
	set.validate_content = function(i, content) return i == 1 and not content:find("two") and "two is needed" or nil end
	local none, why = edit_set.compute_resulting_contents(set, { true })
	eq(none, nil) eq(why, "two is needed") eq(edit_set.compute_resulting_contents(set, { false, true })[1], "one two three four")
end

function T.what_does_not_fit()
	local set = { title = "", texts = { { address = "a", content = "abcdef" } }, entries = { { edit_parts = { part(1, 0, 3, "x") } }, { edit_parts = { part(1, 2, 4, "y") } }, { edit_parts = { part(1, 5, 9, "") } } } }
	eq((edit_set.compute_replacements_by_text(set, { true, true })), nil) eq((edit_set.compute_replacements_by_text(set, { [3] = true })), nil) eq(edit_set.compute_resulting_contents(set, { [2] = true })[1], "abyef")
end

function T.several_texts_in_one_step()
	local function text_of(content) return edits.new({ text = content, multiline = true, now_ms = function() return 0 end }) end
	local set = { title = "Move", texts = { { address = "a", content = "one\ntwo\nthree\n" }, { address = "b", content = "x\n" } }, entries = {
		{ edit_parts = { part(1, 4, 8, ""), part(2, 0, 0, "two\n") } }, { edit_parts = { part(1, 8, 13, "THREE!") } } } }
	local a, b = text_of(set.texts[1].content), text_of("x\n")
	a:select(14, 14) b:select(0, 0)
	a:replace(0, 0, "new\n", "type", 4, 4) a:select(17, 17)
	local done = edit_set.apply(set, { true, true }, { a, b })
	eq(a:text(), "new\none\nTHREE!\n") eq(b:text(), "two\nx\n") eq(a.caret, 14)
	-- Other places may be edited until it is taken back.
	a:replace(0, 4, "", "type", 0, 0)
	local again = done.undo()
	eq(a:text(), "one\ntwo\nthree\n") eq(b:text(), "x\n")
	local back = again.undo()
	eq(a:text(), "one\nTHREE!\n") eq(b:text(), "two\nx\n")
	-- One is taken back by itself; the other one follows.
	b:undo() eq(b:text(), "x\n")
	assert(back.undo()) eq(a:text(), "one\ntwo\nthree\n") eq(b:text(), "x\n")
	-- An edit in the same place: nothing is changed anywhere.
	done = edit_set.apply({ title = "", texts = { { address = "a", content = a:text() }, { address = "b", content = "x\n" } }, entries = { { edit_parts = { part(1, 0, 3, "ONE") } }, { edit_parts = { part(2, 0, 1, "y") } } } }, { true, true }, { a, b })
	b:replace(0, 1, "z", "type", 1, 1)
	local none, why, which = done.undo()
	eq(none, nil) assert(why) eq(#which, 1) eq(which[1], 2) eq(a:text(), "ONE\ntwo\nthree\n") eq(b:text(), "z\n")
	local locked = edits.new({ text = "x\n", multiline = true, can_change = false, now_ms = function() return 0 end })
	none, why, which = edit_set.apply(set, { true }, { text_of(set.texts[1].content), locked })
	eq(none, nil) eq(which[1], 2)
end

function T.a_text_that_has_changed_since()
	local set = { title = "", texts = { { address = "a", content = "a\nb\nc\nd\n" } }, entries = { { edit_parts = { part(1, 0, 1, "A") } }, { edit_parts = { part(1, 2, 3, "B") } }, { edit_parts = { part(1, 6, 7, "D") } } } }
	local now, left_out = edit_set.rebase(set, { "new\na\nx\nc\nd\n" })
	eq(#left_out, 1) eq(left_out[1], 2) eq(edit_set.compute_resulting_contents(now, { true, true })[1], "new\nA\nx\nc\nD\n")
end

return T
