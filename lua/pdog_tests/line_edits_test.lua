-- Several selections, and what is done to lines (text.edit, text.editor, text.line_edits, text.brackets).
local handed = require("pdog_tests.handed")
local brackets = require("text.brackets")
local edits = require("text.edit")
local editor = require("text.editor")
local line_edits = require("text.line_edits")
local pieces = require("text.piece_tree")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local eq = support.eq
local style = support.style(16)
local T = {}

-- "|" is a caret, "[" and "]" are the ends of a selection.
local function new(marked)
	local text, all, from = "", {}, 0
	--: is(all, List(edits.Selection))
	for part, mark in (marked .. "\0"):gmatch("([^|%[%]%z]*)([|%[%]%z])") do
		text = text .. part
		if mark == "|" then all[#all + 1] = { anchor = #text, caret = #text }
		elseif mark == "[" then from = #text
		elseif mark == "]" then all[#all + 1] = { anchor = from, caret = #text } end
	end
	local on = edits.new({ text = text, multiline = true, now_ms = function() return 0 end })
	on:select_several(all)
	return on
end

local function shown(on)
	--: is(on, edits.Text)
	--: returns(String)
	local out, at = {}, 0
	local function upto(place, mark)
		out[#out + 1] = on:get_text_range(at, place) .. mark
		at = place
	end
	for _, one in ipairs(on:in_order()) do
		if one.anchor == one.caret then upto(one.caret, "|")
		else
			upto(math.min(one.anchor, one.caret), "[")
			upto(math.max(one.anchor, one.caret), "]")
		end
	end
	upto(on:length(), "")
	return table.concat(out)
end

-- What it makes of a text, and that undoing and redoing it leads there and back.
local function does(run, before, after)
	local on = new(before)
	run(on)
	eq(shown(on), after)
	if #on.undo_stack > 0 then
		on:undo() eq(shown(on), before)
		on:redo() eq(shown(on), after)
	end
end

function T.typing_at_several_places()
	does(function(on) on:type_text("x") end, "a|b|\n[cd]e", "ax|bx|\nx|e")
	does(function(on) on:paste("1\n2\n3") end, "a|b|\n[cd]e", "a1|b2|\n3|e")
	does(function(on) on:paste("1\n2") end, "a|b|c|", "a1\n2|b1\n2|c1\n2|")
	local on = new("[ab] c [d]")
	eq(on:selected_text(), "ab\nd")
	local ed = editor.new(on, style)
	ed:delete(-1, "char") eq(shown(on), "| c |")
	ed:delete(-1, "char") eq(shown(on), "| c|")
	ed:delete(-1, "char") eq(shown(on), "| |")
	ed:move_right() eq(shown(on), " |")
	eq(#on.selected, 1)
end

function T.overlapping_selections_become_one()
	eq(shown(new("[ab]cd")), "[ab]cd")
	local on = new("abcdef")
	on:select_several({ { anchor = 0, caret = 3 }, { anchor = 5, caret = 5 }, { anchor = 4, caret = 2 } })
	eq(shown(on), "[abcd]e|f") eq(on.anchor, 4) eq(on.caret, 0)
	on:select_several({ { anchor = 0, caret = 2 }, { anchor = 2, caret = 4 }, { anchor = 4, caret = 4 } })
	eq(shown(on), "[ab][cd]ef")
end

function T.adding_carets()
	local on = new("a wo|rd\nwo\nword words\n")
	local ed = editor.new(on, style)
	ed:add_caret(1) ed:add_caret(1) eq(shown(on), "a wo|rd\nwo|\nword| words\n")
	ed:move_lines(-1) eq(shown(on), "|a wo|rd\nwo|\nword words\n")
	on = new("a wo|rd\nwo\nword words\n")
	ed = editor.new(on, style)
	ed:select_same() eq(shown(on), "a [word]\nwo\nword words\n")
	ed:select_same() eq(shown(on), "a [word]\nwo\n[word] words\n")
	-- From a caret on, only whole words are the same.
	ed:select_same() eq(shown(on), "a [word]\nwo\n[word] words\n")
	on:select(2, 6)
	ed:select_same() ed:select_same() eq(shown(on), "a [word]\nwo\n[word] [word]s\n")
	on:select(2, 2) ed:select_all_same() eq(shown(on), "a [word]\nwo\n[word] words\n")
	on:select(7, 9) ed:select_all_same() eq(shown(on), "a [wo]rd\n[wo]\n[wo]rd [wo]rds\n")
end

function T.new_lines_in_blocks()
	local code = { unit = "\t", line = "--", blocks = { block_opening_words = { "then", "do", "else", "repeat" }, block_head_words = { "function" }, block_closing_words = { "end", "else", "elseif", "until" } } } --: is(code, line_edits.CodeLines)
	local function breaks(before, after) does(function(on) line_edits.break_line(on, code) end, before, after) end
	breaks("if a then|", "if a then\n\t|")
	breaks("\tx = f({|", "\tx = f({\n\t\t|")
	breaks("local f = function(a)|", "local f = function(a)\n\t|")
	breaks("local f = function() return 1 end|", "local f = function() return 1 end\n|")
	breaks("-- what comes then|", "-- what comes then\n|")
	breaks("\tathen|", "\tathen\n\t|")
	breaks("if a then\n\tb()\n\tend|", "if a then\n\tb()\nend\n|")
	breaks("if a then\n\tb()\n\telse|", "if a then\n\tb()\nelse\n\t|")
	breaks("if a then\n\tend|", "if a then\nend\n|")
	-- Already where it belongs.
	breaks("do\n\tif a then\n\t\tb()\n\tend|", "do\n\tif a then\n\t\tb()\n\tend\n\t|")
	breaks("if a then\n\tb()\n\tendpoint()|", "if a then\n\tb()\n\tendpoint()\n\t|")
	local function closes(before, after) does(function(on) line_edits.type_closing(on, code) end, before, after) end
	closes("a = {\n\tb,\n\t}|", "a = {\n\tb,\n}|")
	closes("a = {\n\tb }|", "a = {\n\tb }|")
end

function T.moving_lines()
	local function up(on) line_edits.move(on, -1) end
	local function down(on) line_edits.move(on, 1) end
	does(up, "a\nb|b\nc", "b|b\na\nc")
	does(up, "a\n[b\nc]", "[b\nc]\na")
	does(up, "a\nb\n|", "a\n|\nb")
	does(up, "|a\nb", "|a\nb")
	does(down, "a|\nb", "b\na|")
	does(down, "[a\n]b\nc", "b\n[a\n]c")
	does(down, "a\nb|", "a\nb|")
	does(down, "a|\nb\nc|\nd\n", "b\na|\nd\nc|\n")
	does(down, "a|\r\nb", "b\r\na|")
end

function T.changing_lines()
	does(line_edits.duplicate, "a|b\nc", "ab\na|b\nc")
	does(line_edits.duplicate, "a\n[b]", "a\nb\n[b]")
	does(line_edits.remove, "a\nb|b\nc", "a\n|c")
	does(line_edits.remove, "a\nb|", "a|")
	does(line_edits.remove, "[a\nb]\nc|\nd", "|d")
	does(line_edits.join, "a|\n\t b\nc", "a| b\nc")
	does(line_edits.join, "[a\nb\nc]\nd", "[a b c]\nd")
	does(line_edits.break_line, "\ta|b", "\ta\n\t|b")
	does(function(on) line_edits.indent(on, "\t") end, "[a\n\nb\n]c", "[\ta\n\n\tb\n]c")
	does(function(on) line_edits.outdent(on, 4) end, "\t|a\n      [b\n c]", "|a\n  [b\nc]")
	does(function(on) line_edits.insert_tab(on, "    ") end, "é|b", "é   |b")
end

function T.commenting()
	local function line(on) line_edits.comment(on, { line = "--" }) end
	local function around(on) line_edits.comment(on, { block_comment_markers = { "/*", "*/" } }) end
	does(line, "\ta|\n", "\t-- a|\n")
	does(line, "\t-- a|\n", "\ta|\n")
	does(line, "[  a\n\n    b]", "[  -- a\n\n  --   b]")
	does(line, "[  -- a\n\n  --   b]", "[  a\n\n    b]")
	does(line, "[--a\nb]", "[-- --a\n-- b]")
	does(around, "  a|\n", "  /* a| */\n")
	does(around, "  /* a| */\n", "  a|\n")
end

function T.many_lines_at_once()
	local text = ("  a\n"):rep(5000)
	local on = edits.new({ text = text, multiline = true, now_ms = function() return 0 end })
	on:select_all()
	line_edits.comment(on, { line = "#" })
	eq(on:text(), ("  # a\n"):rep(5000)) eq(on:selected_text(), on:text())
	on:undo() eq(on:text(), text)
end

function T.indentation_of_a_text()
	local function of(text) return line_edits.indentation(pieces.from_text(text)) end
	eq(of("a\n\tb\n"), "\t") eq(of("a\n  b\n    c\n  d\n"), "  ") eq(of("a\n    b\nc"), "    ") eq(of("a\nb"), nil)
end

function T.brackets_that_belong_together()
	local function other(text, at) return brackets.partner(pieces.from_text(text), at, nil, 1000000) end
	eq(other("(a(b)c)", 0), 6) eq(other("(a(b)c)", 6), 0) eq(other("(a(b)c)", 2), 4) eq(other("(a", 0), nil) eq(other("([)]", 1), 3)
	local long = "{" .. ("(x)"):rep(20000) .. "}"
	eq(other(long, 0), #long - 1) eq(other(long, #long - 1), 0)
	eq(brackets.find_adjacent(pieces.from_text("a)"), 2), 1) eq(brackets.find_adjacent(pieces.from_text("a)"), 0), nil)
end

return T
