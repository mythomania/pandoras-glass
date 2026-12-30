-- Finding and replacing in an editable text (ui.field_search).
local handed = require("pdog_tests.handed")
local field_search = require("ui.field_search")
local fields = require("ui.text_field")
local timers = require("ui.timer")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local eq = support.eq
local T = {}

local function new(text)
	local field = fields.new({ text = text, multiline = true, now_ms = function() return 0 end })
	field:select(0, 0)
	local running = timers.new()
	local own = field_search.new(field, running)
	local editing = assert(own.editing)
	editing.begins()
	return field, own, editing
end

local function chosen(field)
	--: is(field, fields.Field)
	--: returns(String)
	local anchor, caret = field:selection()
	return anchor .. "-" .. caret
end

function T.going_through_matches()
	local field, own, editing = new("one two one\nOne")
	own.set_search_text("one")
	eq(chosen(field), "0-3")
	eq(own.state().count, 3) eq(own.state().current_match_index, 1)
	own.move_by_matches(1) eq(chosen(field), "8-11")
	own.move_by_matches(1) own.move_by_matches(1) eq(own.state().current_match_index, 1)
	own.move_by_matches(-1) eq(chosen(field), "12-15")
	editing.check("case", true)
	eq(own.state().count, 2)
	own.set_search_text("(")
	eq(own.state().wrong, nil)
	editing.check("pattern", true)
	eq(type(own.state().wrong), "string")
end

function T.searching_follows_edits()
	local field, own = new("a b a")
	own.set_search_text("a")
	field.edited_text:replace(0, 0, "a ", "type")
	field:touched()
	eq(own.state().count, 3)
end

function T.replacing()
	local field, own, editing = new("one two one two one")
	field:select(9, 9)
	editing.begins()
	own.set_search_text("one")
	eq(chosen(field), "16-19")
	own.move_by_matches(-1)
	editing.replace("1")
	eq(field:text(), "one two 1 two one")
	eq(chosen(field), "14-17")
	eq(editing.replace_all("three"), 2)
	eq(field:text(), "three two 1 two three")
	field:undo_or_redo(false)
	eq(field:text(), "one two 1 two one")
	field.edited_text:set_text(("ab\n"):rep(500))
	editing.check("pattern", true)
	own.set_search_text("(a)b")
	eq(editing.replace_all("$1c"), 500)
	eq(field:text(), ("ac\n"):rep(500))
end

function T.going_to_a_line()
	local field, own, editing = new("a\n\tbéc\nd")
	eq(editing.count_lines(), 3)
	eq(editing.go_to_line("2"), true) eq(chosen(field), "2-2")
	editing.go_to_line("2:4") eq(chosen(field), "6-6")
	editing.go_to_line("2:99") eq(chosen(field), "7-7")
	editing.go_to_line("99") eq(chosen(field), "8-8")
	eq(editing.go_to_line("x"), false)
end

return T
