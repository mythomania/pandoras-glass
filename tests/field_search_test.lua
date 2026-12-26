-- Finding and replacing in an editable text (ui.field_search).
local field_search = require("ui.field_search")
local fields = require("ui.field")
local timers = require("ui.timer")
local support = ...

local eq = support.eq
local T = {}

local function new(text)
	local field = fields.new({ text = text, multiline = true, now_ms = function() return 0 end })
	field:select(0, 0)
	local running = timers.new()
	local own = field_search.new(field, running)
	own.editing.begins()
	return field, own, running
end

local function chosen(field)
	local anchor, caret = field:selection()
	return anchor .. "-" .. caret
end

function T.going_through_matches()
	local field, own = new("one two one\nOne")
	own.find("one")
	eq(chosen(field), "0-3")
	eq(own.state().count, 3) eq(own.state().at, 1)
	own.go(1) eq(chosen(field), "8-11")
	own.go(1) own.go(1) eq(own.state().at, 1)
	own.go(-1) eq(chosen(field), "12-15")
	own.editing.check("case", true)
	eq(own.state().count, 2)
	own.find("(")
	eq(own.state().wrong, nil)
	own.editing.check("pattern", true)
	eq(type(own.state().wrong), "string")
end

function T.searching_follows_edits()
	local field, own = new("a b a")
	own.find("a")
	field.on:replace(0, 0, "a ", "type")
	field:touched()
	eq(own.state().count, 3)
end

function T.replacing()
	local field, own = new("one two one two one")
	field:select(9, 9)
	own.editing.begins()
	own.find("one")
	eq(chosen(field), "16-19")
	own.go(-1)
	own.editing.replace("1")
	eq(field:text(), "one two 1 two one")
	eq(chosen(field), "14-17")
	eq(own.editing.replace_all("three"), 2)
	eq(field:text(), "three two 1 two three")
	field:step(false)
	eq(field:text(), "one two 1 two one")
	field.on:set_text(("ab\n"):rep(500))
	own.editing.check("pattern", true)
	own.find("(a)b")
	eq(own.editing.replace_all("$1c"), 500)
	eq(field:text(), ("ac\n"):rep(500))
end

function T.long_texts_wait()
	local field, own, running = new(("word\n"):rep(200000))
	own.find("word")
	eq(own.state().is_done, false)
	local now = 0
	while not own.state().is_done and now < 100000 do
		now = now + 200
		running:run(now)
		if own.state().count > 0 then break end
	end
	eq(own.state().count, 100000)
	eq(chosen(field), "0-4")
end

function T.going_to_a_line()
	local field, own = new("a\n\tbéc\nd")
	eq(own.editing.count_lines(), 3)
	eq(own.editing.go_to_line("2"), true) eq(chosen(field), "2-2")
	own.editing.go_to_line("2:4") eq(chosen(field), "6-6")
	own.editing.go_to_line("2:99") eq(chosen(field), "7-7")
	own.editing.go_to_line("99") eq(chosen(field), "8-8")
	eq(own.editing.go_to_line("x"), false)
end

return T
