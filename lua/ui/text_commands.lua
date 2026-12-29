-- All commands for editing text, except typing itself. ui.typing runs them by their shortcuts, and programs offer those with a label in menus and the command palette (typing.actions).
--
--   text_commands.list: Command:
--     id. label: for users; without it, the command is only useful with a shortcut. keys: as in ui.bindings
--     changes: only for editable texts. moves: only moves the caret, so with several lines also only for editable ones: elsewhere no caret is seen, and the key scrolls lines: only for texts with several lines. code: only for texts with a ui.field Code. compares: only while the text is compared with another version
--     swaps: only if that other version can be edited too (ui.compared)
--     helps: only where the field's help can do this now (ui.field_help's can)
--     run(ed, field, e): returns whether it did something; if not, the key is passed to the elements around the text. e: the event, nil if it wasn't run by a key
--   text_commands.bindings: the shortcuts, for bindings.bind, with the scope "text"
local bindings = require("ui.bindings")
local brackets = require("text.brackets")
local controls = require("ui.control")
local editor = require("text.editor")
local field = require("ui.field")
local field_help = require("ui.field_help")
local foldings = require("text.folding")
local line_edits = require("text.line_edits")

local M = {}

--: Run = Function({ editor.Editor, field.Field, Optional(controls.Key) }, { Boolean })
--: Command = { id = String, label = Optional(String), keys = List(String), changes = Boolean, moves = Optional(Boolean), lines = Boolean, code = Boolean, compares = Boolean, swaps = Boolean, helps = Optional(String), run = Run }
--: Needs = { changes = Optional(Boolean), moves = Optional(Boolean), lines = Optional(Boolean), code = Optional(Boolean), compares = Optional(Boolean), swaps = Optional(Boolean), helps = Optional(String) }

local list, keys_of = {}, {}
--: is(list, List(Command))
--: is(keys_of, List(bindings.Binding))

local function add(id, label, keys, needs, run)
	--: is(id, String); is(label, Optional(String)); is(keys, List(String)); is(needs, Needs); is(run, Run)
	list[#list + 1] = { id = id, label = label, keys = keys, changes = needs.changes == true, moves = needs.moves == true, lines = needs.lines == true, code = needs.code == true, compares = needs.compares == true, swaps = needs.swaps == true, helps = needs.helps, run = run }
	keys_of[#keys_of + 1] = { id = id, scope = "text", keys = keys, pointer = nil, in_text = true }
end
--: is_function(add, { String, Optional(String), List(String), Needs, Run }, {})

-- Moving the carets --------------------------------------------------------------------------

--: Move = Function({ editor.Editor, Boolean, Optional(controls.Key) }, { Boolean })
-- in_all: also where no caret is seen.
local function moves(name, key, move, in_all)
	--: is(in_all, Optional(Boolean))
	--: is(name, String); is(key, String); is(move, Move)
	local extended = key:gsub("([^+]+)$", "shift+%1")
	add("move_" .. name, nil, { key }, { moves = not in_all }, function(ed, _, e) return move(ed, false, e) end)
	add("select_" .. name, nil, { extended }, {}, function(ed, _, e) return move(ed, true, e) end)
end
--: is_function(moves, { String, String, Move, Optional(Boolean) }, {})

local function always(run)
	--: is(run, Function({ editor.Editor, Boolean }, {}))
	return function(ed, extend)
		run(ed, extend)
		return true
	end
end
--: is_function(always, { Function({ editor.Editor, Boolean }, {}) }, { Move })

moves("left", "left", always(function(ed, extend) ed:move_left(extend) end))
moves("right", "right", always(function(ed, extend) ed:move_right(extend) end))
moves("word_left", "ctrl+left", always(function(ed, extend) ed:move_word_left(extend) end))
moves("word_right", "ctrl+right", always(function(ed, extend) ed:move_word_right(extend) end))
-- Without a caret, Home and End go to the ends of the text, as in documents.
local function is_read(ed, extend) return ed.on.multiline and not ed.on.can_change and not extend end
--: is_function(is_read, { editor.Editor, Boolean }, { Boolean })
moves("line_start", "home", always(function(ed, extend) if is_read(ed, extend) then ed:move_start(false) else ed:move_line_start(extend) end end), true)
moves("line_end", "end", always(function(ed, extend) if is_read(ed, extend) then ed:move_end(false) else ed:move_line_end(extend) end end), true)
moves("start", "ctrl+home", always(function(ed, extend) ed:move_start(extend) end), true)
moves("end", "ctrl+end", always(function(ed, extend) ed:move_end(extend) end), true)
-- e.by: the number of lines for page up and down, which only the view around it knows.
local function by_lines(ed, extend, e)
	--: is(ed, editor.Editor); is(extend, Boolean); is(e, Optional(controls.Key))
	local by = e and e.by
	if not by or not ed.on.multiline then return false end
	ed:move_lines(by, extend)
	return true
end
--: is(by_lines, Move)
for _, one in ipairs({ "up", "down", "page_up", "page_down" }) do moves(one, one, by_lines) end

-- Selecting ----------------------------------------------------------------------------------

add("select_text", nil, { "ctrl+a" }, {}, function(ed)
	ed.on:select_all()
	return true
end)
add("select_match", "Select next match", { "ctrl+d" }, { lines = true }, function(ed)
	ed:select_same()
	return true
end)
add("select_matches", "Select all matches", { "ctrl+shift+l" }, { lines = true }, function(ed)
	ed:select_all_same()
	return true
end)
add("cursor_above", "Add cursor above", { "ctrl+alt+up" }, { lines = true }, function(ed)
	ed:add_caret(-1)
	return true
end)
add("cursor_below", "Add cursor below", { "ctrl+alt+down" }, { lines = true, moves = true }, function(ed)
	ed:add_caret(1)
	return true
end)
add("one_cursor", nil, { "escape" }, { lines = true }, function(ed)
	local on = ed.on
	if #on.selected < 2 then return false end
	on:select(on.anchor, on.caret, on.affinity)
	return true
end)

-- Searching ----------------------------------------------------------------------------------

local function finds(id, label, key, how, changes)
	--: is(id, String); is(label, String); is(key, String); is(how, String); is(changes, Boolean)
	add(id, label, { key }, { lines = true, changes = changes }, function(_, one)
		local open = one.finds
		if not open then return false end
		open(how)
		return true
	end)
end
--: is_function(finds, { String, String, String, String, Boolean }, {})
finds("find_text", "Find…", "ctrl+f", "find", false)
finds("replace_text", "Replace…", "ctrl+h", "replace", true)
finds("go_to_line", "Go to line…", "ctrl+g", "line", false)

-- The maximum distance at which a matching bracket is searched.
local FAR = 4194304
add("go_to_bracket", "Go to matching bracket", { "ctrl+shift+\\" }, { code = true }, function(ed, one)
	local content, caret = ed.on.content, ed.on.caret
	local at = brackets.beside(content, caret)
	local other = at and brackets.partner(content, at, one.coloring, FAR)
	-- On the same side of the bracket, so that running it twice returns to the start.
	if at and other then ed.on:select(other + caret - at, other + caret - at) end
	return true
end)

-- Folding ------------------------------------------------------------------------------------

local function folds(id, label, key, run)
	--: is(id, String); is(label, String); is(key, String); is(run, Function({ foldings.Folding, Number }, { Boolean }))
	add(id, label, { key }, { code = true, lines = true }, function(ed, one)
		local folding = one.folding
		-- While it's compared, what is folded are the unchanged lines.
		if folding and not one.comparison then run(folding, ed.on.caret) end
		return true
	end)
end
--: is_function(folds, { String, String, String, Function({ foldings.Folding, Number }, { Boolean }) }, {})
folds("fold", "Fold", "ctrl+shift+[", function(folding, at) return folding:fold(at) end)
folds("unfold", "Unfold", "ctrl+shift+]", function(folding, at) return folding:unfold(at) end)
folds("fold_all", "Fold all", "ctrl+alt+[", function(folding) return folding:fold_all() end)
folds("unfold_all", "Unfold all", "ctrl+alt+]", function(folding) return folding:unfold_all() end)

-- Help ---------------------------------------------------------------------------------------

--: local Help = field_help.Help
local function helps(id, label, key, what, run)
	--: is(id, String); is(label, String); is(key, String); is(what, String); is(run, Function({ Help }, {}))
	add(id, label, { key }, { helps = what, changes = what == "complete" or what == "fix" }, function(_, one)
		local help = one.help
		if help then run(help) end
		return help ~= nil
	end)
end
--: is_function(helps, { String, String, String, String, Function({ Help }, {}) }, {})
helps("next_problem", "Next error", "f8", "problems", function(help) help:next_problem(1) end)
helps("previous_problem", "Previous error", "shift+f8", "problems", function(help) help:next_problem(-1) end)
helps("complete", "Show suggestions", "ctrl+space", "complete", function(help) help:complete() end)
helps("fix", "Show fixes", "ctrl+.", "fix", function(help) help:fix() end)
helps("explain", "Explain", "ctrl+shift+space", "explain", function(help) help:explain() end)
helps("go_to_definition", "Go to definition", "f12", "definitions", function(help) help:go_to_definition() end)
helps("find_uses", "Find uses", "shift+f12", "uses", function(help) help:list_uses() end)

-- Comparing ----------------------------------------------------------------------------------

local function to_change(ed, one, dir)
	--: is(ed, editor.Editor); is(one, field.Field); is(dir, Number)
	local comparison, on = one.comparison, ed.on
	-- Wraps around at both ends.
	local found = comparison and (comparison:next(on.caret, dir) or comparison:next(dir > 0 and -1 or on:length() + 1, dir))
	if found then on:select(found.from_after, found.from_after) end
end
--: is_function(to_change, { editor.Editor, field.Field, Number }, {})

add("next_change", "Next change", { "f7" }, { compares = true }, function(ed, one)
	to_change(ed, one, 1)
	return true
end)
add("previous_change", "Previous change", { "shift+f7" }, { compares = true }, function(ed, one)
	to_change(ed, one, -1)
	return true
end)
add("whitespace_changes", "Show or hide whitespace changes", {}, { compares = true }, function(_, one)
	local comparison = one.comparison
	if comparison then comparison:set_how({ ignores_space = not comparison.how.ignores_space }) end
	return comparison ~= nil
end)

add("swap_sides", "Swap sides", {}, { compares = true, swaps = true }, function(_, one)
	local comparison = one.comparison
	local swap = comparison and comparison.swap
	if swap then swap() end
	return swap ~= nil
end)

add("revert_change", "Revert change", { "ctrl+alt+z" }, { compares = true, changes = true }, function(ed, one)
	local comparison, at = one.comparison, ed.on.caret
	local region = comparison and comparison.regions[comparison:first(at)]
	if comparison and region and region.from_after <= at then comparison:revert(region) end
	return true
end)

-- Changing -----------------------------------------------------------------------------------

add("undo_edit", nil, { "ctrl+z" }, { changes = true }, function(ed)
	-- In an empty text, the key applies to what is around the field.
	if #ed.on.done == 0 then return false end
	ed.on:undo()
	return true
end)
add("redo_edit", nil, { "ctrl+shift+z", "ctrl+y" }, { changes = true }, function(ed)
	if #ed.on.undone == 0 then return false end
	ed.on:redo()
	return true
end)
local function deletes(id, keys, direction, unit)
	--: is(id, String); is(keys, List(String)); is(direction, Number); is(unit, String)
	add(id, nil, keys, { changes = true }, function(ed)
		ed:delete(direction, unit)
		return true
	end)
end
--: is_function(deletes, { String, List(String), Number, String }, {})
deletes("delete_before", { "backspace", "shift+backspace" }, -1, "char")
deletes("delete_after", { "delete" }, 1, "char")
deletes("delete_word_before", { "ctrl+backspace" }, -1, "word")
deletes("delete_word_after", { "ctrl+delete" }, 1, "word")

-- One level of indentation: detected from the text, or else the default for its language.
local function unit_of(ed, one)
	--: is(ed, editor.Editor); is(one, field.Field)
	local code = one.code
	return line_edits.indentation(ed.on.content) or code and code.indent or "\t"
end
--: is_function(unit_of, { editor.Editor, field.Field }, { String })

local function code_of(ed, one)
	--: is(ed, editor.Editor); is(one, field.Field)
	local code = one.code
	return code and { unit = unit_of(ed, one), line = code.line, blocks = code.blocks } or nil
end
--: is_function(code_of, { editor.Editor, field.Field }, { Optional(line_edits.CodeLines) })

-- After a letter was typed.
function M.typed(ed, one, text)
	--: is(ed, editor.Editor); is(one, field.Field); is(text, String)
	if not text:find("^[%]%)}]$") then return end
	local code = code_of(ed, one)
	if code then line_edits.type_closing(ed.on, code) end
end
--: is_function(M.typed, { editor.Editor, field.Field, String }, {})

add("new_line", nil, { "enter", "shift+enter" }, { changes = true, lines = true }, function(ed, one)
	if one.code then line_edits.break_line(ed.on, code_of(ed, one)) else ed.on:type("\n") end
	return true
end)

local function on_lines(id, label, keys, needs, run)
	--: is(id, String); is(label, String); is(keys, List(String)); is(needs, Needs); is(run, Function({ editor.Editor, field.Field }, {}))
	needs.changes, needs.lines = true, true
	add(id, label, keys, needs, function(ed, one)
		ed:drop_preedit()
		run(ed, one)
		return true
	end)
end
--: is_function(on_lines, { String, String, List(String), Needs, Function({ editor.Editor, field.Field }, {}) }, {})

on_lines("move_lines_up", "Move lines up", { "alt+up" }, {}, function(ed) line_edits.move(ed.on, -1) end)
on_lines("move_lines_down", "Move lines down", { "alt+down" }, {}, function(ed) line_edits.move(ed.on, 1) end)
on_lines("duplicate_lines", "Duplicate lines", { "alt+shift+down" }, {}, function(ed) line_edits.duplicate(ed.on) end)
on_lines("delete_lines", "Delete lines", { "ctrl+shift+k" }, {}, function(ed) line_edits.remove(ed.on) end)
on_lines("join_lines", "Join lines", { "ctrl+j" }, {}, function(ed) line_edits.join(ed.on) end)

local function outdent(ed, one)
	--: is(ed, editor.Editor); is(one, field.Field)
	local unit = unit_of(ed, one)
	line_edits.outdent(ed.on, unit == "\t" and 4 or #unit)
end
--: is_function(outdent, { editor.Editor, field.Field }, {})

on_lines("indent", "Indent", { "ctrl+]" }, {}, function(ed, one) line_edits.indent(ed.on, unit_of(ed, one)) end)
on_lines("unindent", "Unindent", { "ctrl+[" }, {}, outdent)
-- In texts that aren't code, Tab moves to the next control.
add("insert_tab", nil, { "tab" }, { changes = true, lines = true, code = true }, function(ed, one)
	local on, unit = ed.on, unit_of(ed, one)
	for _, selection in ipairs(on.selected) do
		if selection.anchor ~= selection.caret then
			line_edits.indent(on, unit)
			return true
		end
	end
	line_edits.insert_tab(on, unit)
	return true
end)
add("remove_tab", nil, { "shift+tab" }, { changes = true, lines = true, code = true }, function(ed, one)
	outdent(ed, one)
	return true
end)
on_lines("toggle_comment", "Toggle comment", { "ctrl+/" }, { code = true }, function(ed, one)
	local code = one.code
	if code then line_edits.comment(ed.on, { line = code.line, around = code.around }) end
end)

M.list, M.bindings = list, keys_of

return M
