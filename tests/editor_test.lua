-- Editing a text (text.editor).
local editor = require("text.editor")
local layout = require("text.layout")
local support = ...

local eq = support.eq
local style = support.style(16)

local clock

local function new(text, opts)
	clock = 0
	opts = opts or {}
	opts.text, opts.style, opts.now_ms = text, style, function() return clock end
	return editor.new(opts)
end

local function state(ed) return ed.text:sub(1, ed.caret) .. "|" .. ed.text:sub(ed.caret + 1) end

local T = {}

function T.typing_and_deleting()
	local ed = new("ab")
	ed:type("c") ed:move_left() ed:type("x")
	eq(state(ed), "abx|c")
	ed:delete(-1, "char") eq(state(ed), "ab|c")
	ed:delete(1, "char") eq(state(ed), "ab|")
	ed:delete(1, "char") eq(state(ed), "ab|")
	ed:select_all() eq(ed:selected_text(), "ab")
	ed:type("e\204\129👩‍👧") -- e and a combining accent; a family
	ed:delete(-1, "char") eq(state(ed), "e\204\129|")
	ed:delete(-1, "char") eq(state(ed), "|")
end

function T.one_line_and_many()
	local ed = new("a\nb")
	eq(ed.text, "a b")
	ed:paste("\r\nc\226\128\168d") eq(ed.text, "a b c d")
	ed = new("a\nb", { multiline = true })
	ed:paste("\r\nc") eq(ed.text, "a\nb\nc")
end

function T.words()
	local ed = new("one two, three")
	ed:move_word_left() eq(state(ed), "one two, |three")
	ed:move_word_left() eq(state(ed), "one |two, three")
	ed:move_word_right(true) eq(ed:selected_text(), "two")
	ed:delete(-1, "word") eq(state(ed), "one |, three")
	ed:delete(-1, "word") eq(state(ed), "|, three")
	ed:delete(1, "word") eq(state(ed), "|")
end

-- In right-to-left text left is forward.
function T.bidirectional_movement()
	local ed = new("אבג דהו")
	ed:move_start()
	ed:move_left() eq(ed.caret, 2)
	ed:move_word_left() eq(ed.caret, 6)
	ed:move_word_right() eq(ed.caret, 0)
	ed:select_all()
	ed:move_right() eq(ed.caret, 0, "the selection's right end")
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
	eq(ed.caret, #ed.text)
end

function T.lines()
	local ed = new("a long first line\nb\nanother long line", { multiline = true })
	ed:move_lines(-1) eq(state(ed):match("[^\n]*|[^\n]*"), "b|")
	ed:move_lines(9) eq(ed.caret, #ed.text)
	ed:select(27, 27)
	local x = ed:caret_rect()
	ed:move_lines(-1) eq(state(ed):match("[^\n]*|[^\n]*"), "b|")
	ed:move_lines(-1) assert(math.abs(ed:caret_rect() - x) < 10, "the x is kept past a short line")
	ed:move_lines(2) eq(ed.caret, 27)
	ed:move_line_start() eq(state(ed):match("|.*"), "|another long line")
	ed:move_lines(-9, true) eq(ed.caret, 0) eq(ed.anchor, #ed.text - 17)
	ed:move_line_end() eq(ed.caret, 17)
end

function T.the_pointer()
	local ed = new("one two three\nnext", { multiline = true })
	local h = ed.layout.lines[1].height
	local function x_of(pos) return (ed.layout:caret_rect(pos)) end
	ed:press(x_of(5), 1, "char") eq(ed.caret, 5)
	ed:drag(x_of(9), 1) eq(ed:selected_text(), "wo t")
	ed:press(x_of(5), 1, "word") eq(ed:selected_text(), "two")
	ed:drag(x_of(9), 1) eq(ed:selected_text(), "two three")
	ed:drag(x_of(1), 1) eq(ed:selected_text(), "one two")
	ed:press(0, h * 1.5, "paragraph") eq(ed:selected_text(), "next")
	ed:press(x_of(3), 1, "char", true) eq(ed.anchor, 14) eq(ed.caret, 3)
end

function T.undo_by_words_and_pauses()
	local ed = new("")
	for c in ("one two"):gmatch(".") do ed:type(c) end
	ed:undo() eq(state(ed), "one |")
	ed:undo() eq(state(ed), "|")
	ed:undo() eq(ed.text, "")
	ed:redo() ed:redo() eq(state(ed), "one two|")
	clock = clock + 5000
	ed:type("x")
	ed:undo() eq(ed.text, "one two", "typed after a pause")
	ed:type("y") ed:move_left() ed:move_right() ed:type("z")
	ed:undo() eq(ed.text, "one twoy", "typed after a move")
	ed:select(0, 3) ed:type("1")
	ed:undo() eq(ed:selected_text(), "one", "the selection comes back")
	ed:type("2") ed:redo() eq(ed.text, "2 twoy", "an edit ends what could be redone")
	ed:set_text("new") ed:undo() eq(ed.text, "2 twoy")
end

function T.preedit()
	local ed = new("ab")
	ed:move_left()
	ed:ime({ preedit = { text = "にほん", cursor_begin = 3, cursor_end = 9,
		segments = { { start = 3, finish = 9, style = "highlight" } } } })
	eq(ed.text, "ab") eq(ed.layout.text, "aにほんb")
	local x = ed:caret_rect()
	eq(x, (ed.layout:caret_rect(4)))
	local shown = ed:visible(0, 10)
	eq(#shown.underline, 1) eq(#shown.highlight, 1) eq(#shown.selection, 0)
	eq(shown.highlight[1].x, x)
	eq(ed:position_at(1000, 0), 2, "positions are the text's")
	ed:ime({ preedit = { text = "日本" } })
	eq(ed.layout.text, "a日本b") eq(ed:caret_rect(), nil, "the caret is hidden")
	ed:ime({ commit = "日本" })
	eq(state(ed), "a日本|b") eq(ed.layout.text, ed.text)
	-- A click within it drops it where it was.
	ed:ime({ preedit = { text = "xyz", cursor_begin = 3 } })
	ed:press(0, 0, "char")
	eq(ed.layout.text, "a日本b") eq(ed.caret, 0)
	-- Preedit replaces the selection, which undo gives back.
	ed:select_all() ed:ime({ preedit = { text = "q" } }) ed:drop_preedit()
	eq(ed.text, "") ed:undo() eq(ed:selected_text(), "a日本b")
end

function T.an_input_method_deletes_around_the_selection()
	for _, d in ipairs({ { 0, 2, "ab[cd]g" }, { 1, 0, "a[cd]efg" }, { 1, 1, "a[cd]fg" }, { 9, 9, "[cd]" } }) do
		for _, backward in ipairs({ false, true }) do
			local ed = new("abcdefg")
			if backward then ed:select(4, 2) else ed:select(2, 4) end
			ed:ime({ delete = { before = d[1], after = d[2] } })
			local a, b = math.min(ed.anchor, ed.caret), math.max(ed.anchor, ed.caret)
			eq(ed.text:sub(1, a) .. "[" .. ed.text:sub(a + 1, b) .. "]" .. ed.text:sub(b + 1), d[3], "deleted " .. d[1] .. ", " .. d[2])
			eq(ed.caret < ed.anchor, backward, "which end the caret is at")
			ed:undo()
			eq(ed.text, "abcdefg", "undone at once") eq(ed:selected_text(), "cd")
		end
	end
	-- What is committed with it takes the selection's place.
	local ed = new("abcdefg")
	ed:select(2, 4)
	ed:ime({ delete = { before = 0, after = 2 }, commit = "X" })
	eq(state(ed), "abX|g")
	-- Never part of a character.
	ed = new("aé") ed:ime({ delete = { before = 1, after = 0 } }) eq(ed.text, "a")
end

function T.what_the_input_method_is_told()
	local ed = new(("é"):rep(4000), { multiline = true })
	ed:select(4000, 4010)
	local s = ed:text_input(100, 50, 2)
	assert(#s.text <= 4000 and #s.text > 3900 and #s.text % 2 == 0, #s.text)
	eq(s.cursor - s.anchor, 10) eq(s.multiline, true)
	local x, y, h = ed:caret_rect()
	eq(s.rect.x, 100 + 2 * x) eq(s.rect.y, 50 + 2 * y) eq(s.rect.h, 2 * h)
end

function T.a_password_shows_and_gives_nothing()
	local ed = new("pässword", { password = true })
	eq(ed.layout.text, ("•"):rep(8))
	ed:move_left() eq(ed.caret, 8)
	ed:move_word_left() eq(ed.caret, 0)
	ed:select_all() eq(ed:selected_text(), nil)
	eq(#ed:visible(0, 10).selection, 1)
	local s = ed:text_input(0, 0, 1)
	eq(s.purpose, "password") eq(s.text, "")
	ed:move_end() ed:type("x") eq(ed.text, "pässwordx") eq(ed.layout.text, ("•"):rep(9))
	ed:restyle(style, true) eq(ed.layout.text, "pässwordx")
	ed:undo() eq(ed.text, "pässword") eq(ed.layout.text, "pässword")
end

-- The selection of a long text is worked out once, for the lines shown.
function T.a_long_selection_costs_the_lines_shown()
	local ed = new(("some words\n"):rep(3000), { multiline = true })
	ed:select_all()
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
	local ed = editor.new({ text = "one", style = style, now_ms = function() return now end })
	ed:type(" two") now = 5000 ed:type(" three") ed:undo() ed:move_left(true)
	local saved = ed:out()
	ed:type("X") ed:undo() ed:undo()
	local other = editor.new({ text = "not this", style = style, now_ms = function() return 0 end, saved = saved })
	eq(other.text, "one two") eq(other:selected_text(), "o")
	other:redo() eq(other.text, "one two three")
	other:type("!") other:undo() eq(other.text, "one two three", "not joined to typing before")
	other:undo() other:undo() eq(other.text, "one")
	eq(editor.new({ style = style, password = true, now_ms = function() return 0 end }):out(), nil)
end

return T
