-- Editing a text (text.editor).
local edits = require("text.edit")
local editor = require("text.editor")
local kept_json = require("ui.kept_json")
local layout = require("text.layout")
local support = ...

local eq = support.eq
local style = support.style(16)

local clock

local function new(text, opts)
	clock = 0
	opts = opts or {}
	opts.text, opts.now_ms = text, function() return clock end
	return editor.new(edits.new(opts), style)
end

local function state(ed) return ed.on:text():sub(1, ed.on.caret) .. "|" .. ed.on:text():sub(ed.on.caret + 1) end

local T = {}

function T.typing_and_deleting()
	local ed = new("ab")
	ed.on:type("c") ed:move_left() ed.on:type("x")
	eq(state(ed), "abx|c")
	ed:delete(-1, "char") eq(state(ed), "ab|c")
	ed:delete(1, "char") eq(state(ed), "ab|")
	ed:delete(1, "char") eq(state(ed), "ab|")
	ed.on:select_all() eq(ed.on:selected_text(), "ab")
	ed.on:type("e\204\129👩‍👧") -- e and a combining accent; a family
	ed:delete(-1, "char") eq(state(ed), "e\204\129|")
	ed:delete(-1, "char") eq(state(ed), "|")
end

function T.one_line_and_many()
	local ed = new("a\nb")
	eq(ed.on:text(), "a b")
	ed.on:paste("\r\nc\226\128\168d") eq(ed.on:text(), "a b c d")
	ed = new("a\nb", { multiline = true })
	ed.on:paste("\r\nc") eq(ed.on:text(), "a\nb\nc")
end

function T.words()
	local ed = new("one two, three")
	ed:move_word_left() eq(state(ed), "one two, |three")
	ed:move_word_left() eq(state(ed), "one |two, three")
	ed:move_word_right(true) eq(ed.on:selected_text(), "two")
	ed:delete(-1, "word") eq(state(ed), "one |, three")
	ed:delete(-1, "word") eq(state(ed), "|, three")
	ed:delete(1, "word") eq(state(ed), "|")
end

-- In right-to-left text left is forward.
function T.bidirectional_movement()
	local ed = new("אבג דהו")
	ed:move_start()
	ed:move_left() eq(ed.on.caret, 2)
	ed:move_word_left() eq(ed.on.caret, 6)
	ed:move_word_right() eq(ed.on.caret, 0)
	ed.on:select_all()
	ed:move_right() eq(ed.on.caret, 0, "the selection's right end")
	-- Through a left-to-right line, the caret goes across the screen.
	ed = new("ab גד ef")
	ed:move_start()
	local x = -1
	for _ = 1, 8 do
		local before = x
		x = ed:caret_rect()
		assert(x > before, x .. " after " .. before)
		ed:move_right()
	end
	eq(ed.on.caret, #ed.on:text())
end

function T.lines()
	local ed = new("a long first line\nb\nanother long line", { multiline = true })
	ed:move_lines(-1) eq(state(ed):match("[^\n]*|[^\n]*"), "b|")
	ed:move_lines(9) eq(ed.on.caret, #ed.on:text())
	ed.on:select(27, 27)
	local x = ed:caret_rect()
	ed:move_lines(-1) eq(state(ed):match("[^\n]*|[^\n]*"), "b|")
	ed:move_lines(-1) assert(math.abs(ed:caret_rect() - x) < 10, "the x is kept past a short line")
	ed:move_lines(2) eq(ed.on.caret, 27)
	ed:move_line_start() eq(state(ed):match("|.*"), "|another long line")
	ed:move_lines(-9, true) eq(ed.on.caret, 0) eq(ed.on.anchor, #ed.on:text() - 17)
	ed:move_line_end() eq(ed.on.caret, 17)
end

function T.the_pointer()
	local ed = new("one two three\nnext", { multiline = true })
	ed:show(0, 100)
	local h = ed.layout.lines[1].height
	local function x_of(pos) return (ed.layout:caret_rect(pos)) end
	ed:press(x_of(5), 1, "char") eq(ed.on.caret, 5)
	ed:drag(x_of(9), 1) eq(ed.on:selected_text(), "wo t")
	ed:press(x_of(5), 1, "word") eq(ed.on:selected_text(), "two")
	ed:drag(x_of(9), 1) eq(ed.on:selected_text(), "two three")
	ed:drag(x_of(1), 1) eq(ed.on:selected_text(), "one two")
	ed:press(0, h * 1.5, "paragraph") eq(ed.on:selected_text(), "next")
	ed:press(x_of(3), 1, "char", true) eq(ed.on.anchor, 14) eq(ed.on.caret, 3)
end

function T.undo_by_words_and_pauses()
	local ed = new("")
	for c in ("one two"):gmatch(".") do ed.on:type(c) end
	ed.on:undo() eq(state(ed), "one |")
	ed.on:undo() eq(state(ed), "|")
	ed.on:undo() eq(ed.on:text(), "")
	ed.on:redo() ed.on:redo() eq(state(ed), "one two|")
	clock = clock + 5000
	ed.on:type("x")
	ed.on:undo() eq(ed.on:text(), "one two", "typed after a pause")
	ed.on:type("y") ed:move_left() ed:move_right() ed.on:type("z")
	ed.on:undo() eq(ed.on:text(), "one twoy", "typed after a move")
	ed.on:select(0, 3) ed.on:type("1")
	ed.on:undo() eq(ed.on:selected_text(), "one", "the selection comes back")
	ed.on:type("2") ed.on:redo() eq(ed.on:text(), "2 twoy", "an edit ends what could be redone")
	ed.on:set_text("new") ed.on:undo() eq(ed.on:text(), "2 twoy")
end

function T.preedit()
	local ed = new("ab")
	ed:move_left()
	ed:ime({ preedit = { text = "にほん", cursor_begin = 3, cursor_end = 9,
		segments = { { start = 3, finish = 9, style = "highlight" } } } })
	eq(ed.on:text(), "ab") eq(ed:shown_text(), "aにほんb")
	local x = ed:caret_rect()
	eq(x, (ed.layout:caret_rect(4)))
	local shown = ed:visible(0, 10)
	eq(#shown.underline, 1) eq(#shown.highlight, 1) eq(#shown.selection, 0)
	eq(shown.highlight[1].x, x)
	eq(ed:position_at(1000, 0), 2, "positions are the text's")
	ed:ime({ preedit = { text = "日本" } })
	eq(ed:shown_text(), "a日本b") eq(ed:caret_rect(), nil, "the caret is hidden")
	ed:ime({ commit = "日本" })
	eq(state(ed), "a日本|b") eq(ed:shown_text(), ed.on:text())
	-- A click within it drops it where it was.
	ed:ime({ preedit = { text = "xyz", cursor_begin = 3 } })
	ed:press(0, 0, "char")
	eq(ed:shown_text(), "a日本b") eq(ed.on.caret, 0)
	-- Preedit replaces the selection, which undo gives back.
	ed.on:select_all() ed:ime({ preedit = { text = "q" } }) ed:drop_preedit()
	eq(ed.on:text(), "") ed.on:undo() eq(ed.on:selected_text(), "a日本b")
end

function T.an_input_method_deletes_around_the_selection()
	for _, d in ipairs({ { 0, 2, "ab[cd]g" }, { 1, 0, "a[cd]efg" }, { 1, 1, "a[cd]fg" }, { 9, 9, "[cd]" } }) do
		for _, backward in ipairs({ false, true }) do
			local ed = new("abcdefg")
			if backward then ed.on:select(4, 2) else ed.on:select(2, 4) end
			ed:ime({ delete = { before = d[1], after = d[2] } })
			local a, b = math.min(ed.on.anchor, ed.on.caret), math.max(ed.on.anchor, ed.on.caret)
			eq(ed.on:text():sub(1, a) .. "[" .. ed.on:text():sub(a + 1, b) .. "]" .. ed.on:text():sub(b + 1), d[3], "deleted " .. d[1] .. ", " .. d[2])
			eq(ed.on.caret < ed.on.anchor, backward, "which end the caret is at")
			ed.on:undo()
			eq(ed.on:text(), "abcdefg", "undone at once") eq(ed.on:selected_text(), "cd")
		end
	end
	-- What is committed with it takes the selection's place.
	local ed = new("abcdefg")
	ed.on:select(2, 4)
	ed:ime({ delete = { before = 0, after = 2 }, commit = "X" })
	eq(state(ed), "abX|g")
	-- Never part of a character.
	ed = new("aé") ed:ime({ delete = { before = 1, after = 0 } }) eq(ed.on:text(), "a")
end

function T.what_the_input_method_is_told()
	local ed = new(("é"):rep(4000), { multiline = true })
	ed.on:select(4000, 4010)
	local s = ed:text_input(100, 50, 2)
	assert(#s.text <= 4000 and #s.text > 3900 and #s.text % 2 == 0, #s.text)
	eq(s.cursor - s.anchor, 10) eq(s.multiline, true)
	local x, y, h = ed:caret_rect()
	eq(s.rect.x, 100 + 2 * x) eq(s.rect.y, 50 + 2 * y) eq(s.rect.h, 2 * h)
end

function T.a_password_shows_and_gives_nothing()
	local ed = new("pässword", { password = true })
	eq(ed:shown_text(), ("•"):rep(8))
	ed:move_left() eq(ed.on.caret, 8)
	ed:move_word_left() eq(ed.on.caret, 0)
	ed.on:select_all() eq(ed.on:selected_text(), nil)
	eq(#ed:visible(0, 10).selection, 1)
	local s = ed:text_input(0, 0, 1)
	eq(s.purpose, "password") eq(s.text, "")
	ed:move_end() ed.on:type("x") eq(ed.on:text(), "pässwordx") eq(ed:shown_text(), ("•"):rep(9))
	ed:restyle(style, true) eq(ed:shown_text(), "pässwordx")
	ed.on:undo() eq(ed.on:text(), "pässword") eq(ed:shown_text(), "pässword")
end

-- The selection of a long text is worked out once, for the lines shown.
function T.a_long_selection_costs_the_lines_shown()
	local ed = new(("some words\n"):rep(3000), { multiline = true })
	ed.on:select_all()
	ed:show(0, 100)
	local h = ed.layout.lines[1].height
	local real, calls = layout.new("", style).selection_rects, 0
	ed.layout.selection_rects = function(...)
		calls = calls + 1
		return real(...)
	end
	local shown = ed:visible(1000.5 * h, 1019.5 * h)
	eq(shown.last - shown.first, 19) eq(calls, 1)
	for _, r in ipairs(shown.selection) do
		assert(r.line >= shown.first and r.line <= shown.last, "a rectangle on line " .. r.line)
	end
	eq(#shown.selection, 40, "each line's words and its break")
end

-- What it gives out is all there is to it, and is its own.
function T.out_and_back()
	local now = 0
	local style = support.style(20)
	local ed = editor.new(edits.new({ text = "one", now_ms = function() return now end }), style)
	ed.on:type(" two") now = 5000 ed.on:type(" three") ed.on:undo() ed:move_left(true)
	local saved = ed.on:out()
	ed.on:type("X") ed.on:undo() ed.on:undo()
	local other = editor.new(edits.new({ text = "not this", now_ms = function() return 0 end, saved = saved }), style)
	eq(other.on:text(), "one two") eq(other.on:selected_text(), "o")
	other.on:redo() eq(other.on:text(), "one two three")
	other.on:type("!") other.on:undo() eq(other.on:text(), "one two three", "not joined to typing before")
	other.on:undo() other.on:undo() eq(other.on:text(), "one")
	eq(edits.new({ password = true, now_ms = function() return 0 end }):out(), nil)
end

function T.several_places_are_one_edit()
	local ed = new("one two\nthree two", { multiline = true })
	local function part(pos, removed, inserted) return { pos = pos, removed = removed, inserted = inserted } end
	local function at(n) return { { anchor = n, caret = n } } end
	-- Typed in both, letter by letter.
	ed.on:select(3, 3)
	ed.on:change({ part(3, "", "a"), part(13, "", "a") }, "type", at(15))
	ed.on:change({ part(4, "", "b"), part(15, "", "b") }, "type", at(17))
	eq(ed.on:text(), "oneab two\nthreeab two") eq(ed:shown_text(), ed.on:text()) eq(#ed.on.done, 1)
	local all = ed.on:text()
	ed.on:undo() eq(ed.on:text(), "one two\nthree two") eq(ed:shown_text(), ed.on:text()) eq(ed.on.caret, 3)
	ed.on:redo() eq(ed.on:text(), all) eq(ed:shown_text(), all) eq(ed.on.caret, 17)
	-- Deleted in both, backwards.
	ed.on:change({ part(4, "b", ""), part(16, "b", "") }, "delete_before", at(15))
	ed.on:change({ part(3, "a", ""), part(14, "a", "") }, "delete_before", at(13))
	eq(ed.on:text(), "one two\nthree two") eq(#ed.on.done, 2)
	eq(require("text.pieces").get_text(edits.taken_back(ed.on.content, ed.on.done[2])), all)
	-- What is written down, and what was before edits had several places.
	local read = kept_json.read_edits(kept_json.write_edits(ed.on.done))
	eq(#read, 2) eq(#read[2].parts, 2) eq(read[2].parts[2].removed, "ab") eq(read[2].after[1].caret, 13) eq(read[2].kind, "delete_before")
	local old = kept_json.read_edits({ is = "list", items = { { is = "list", items = { "type", 4, "", "xyz", 4, 4, 7, 7, 12 } } } })[1]
	eq(old.parts[1].pos, 4) eq(old.parts[1].inserted, "xyz") eq(old.before[1].caret, 4) eq(old.after[1].caret, 7) eq(old.at, 12)
	eq(pcall(function() ed.on:change({ part(3, "", "a"), part(1, "", "a") }, "type", at(1)) end), false)
end

return T
