-- All commands for editing text, except typing itself. ui.text_field_renderer runs them by their shortcuts, and programs offer those with a label in menus and the command palette (typing.actions).
--
--   text_commands.list: Command:
--     id. label: for users; without it, the command is only useful with a shortcut. keys: as in ui.input_bindings
--     changes: only for editable texts. moves: only moves the caret, so with several lines also only for editable ones: elsewhere no caret is seen, and the key scrolls lines: only for texts with several lines. code: only for texts with a ui.text_field Code. compares: only while the text is compared with another version
--     swaps: only if that other version can be edited too (ui.compared)
--     helps: only where the field's help can do this now (ui.field_help's can)
--     run(ed, field, e): returns whether it did something; if not, the key is passed to the elements around the text. e: the event, nil if it wasn't run by a key
--   text_commands.bindings: the shortcuts, for bindings.bind, with the scope "text"
local bindings = require("ui.input_bindings")
local brackets = require("text.brackets")
local controls = require("ui.control")
local editor = require("text.editor")
local field = require("ui.text_field")
local field_help = require("ui.field_help")
local foldings = require("text.folding")
local line_edits = require("text.line_edits")

local M = {}

--: Run = Function({ editor.TextEditor, field.Field, Optional(controls.Key) }, { Boolean })
--: Command = { id = String, label = Optional(String), keys = List(String), changes = Boolean, moves = Optional(Boolean), lines = Boolean, code = Boolean, compares = Boolean, swaps = Boolean, helps = Optional(String), run = Run }
--: Needs = { changes = Optional(Boolean), moves = Optional(Boolean), lines = Optional(Boolean), code = Optional(Boolean), compares = Optional(Boolean), swaps = Optional(Boolean), helps = Optional(String) }

local list, keys_of = {}, {}
--: is(list, List(Command))
--: is(keys_of, List(bindings.Binding))

local function add(id, label, keys, needs, run)
	--: is(id, String); is(label, Optional(String)); is(keys, List(String)); is(needs, Needs); is(run, Run)
	--: returns()
	list[#list + 1] = { id = id, label = label, keys = keys, changes = needs.changes == true, moves = needs.moves == true, lines = needs.lines == true, code = needs.code == true, compares = needs.compares == true, swaps = needs.swaps == true, helps = needs.helps, run = run }
	keys_of[#keys_of + 1] = { id = id, scope = "text", keys = keys, pointer = nil, in_text = true }
end

-- Moving the carets --------------------------------------------------------------------------

--: Move = Function({ editor.TextEditor, Boolean, Optional(controls.Key) }, { Boolean })
-- in_all: also where no caret is seen.
local function moves(name, key, move, in_all)
	--: is(in_all, Optional(Boolean))
	--: is(name, String); is(key, String); is(move, Move)
	--: returns()
	local extended = key:gsub("([^+]+)$", "shift+%1")
	add("move_" .. name, nil, { key }, { moves = not in_all }, function(ed, _, e) return move(ed, false, e) end)
	add("select_" .. name, nil, { extended }, {}, function(ed, _, e) return move(ed, true, e) end)
end

local function always(run)
	--: is(run, Function({ editor.TextEditor, Boolean }, {}))
	--: returns(Move)
	return function(ed, extend)
		run(ed, extend)
		return true
	end
end

moves("left", "left", always(function(ed, extend) ed:move_left(extend) end))
moves("right", "right", always(function(ed, extend) ed:move_right(extend) end))
moves("word_left", "ctrl+left", always(function(ed, extend) ed:move_word_left(extend) end))
moves("word_right", "ctrl+right", always(function(ed, extend) ed:move_word_right(extend) end))
-- Without a caret, Home and End go to the ends of the text, as in documents.
local function is_read(ed, extend)
	--: is(ed, editor.TextEditor); is(extend, Boolean)
	--: returns(Boolean)
	return ed.edited_text.multiline and not ed.edited_text.can_change and not extend
end
moves("line_start", "home", always(function(ed, extend) if is_read(ed, extend) then ed:move_text_start(false) else ed:move_line_start(extend) end end), true)
moves("line_end", "end", always(function(ed, extend) if is_read(ed, extend) then ed:move_text_end(false) else ed:move_line_end(extend) end end), true)
moves("start", "ctrl+home", always(function(ed, extend) ed:move_text_start(extend) end), true)
moves("end", "ctrl+end", always(function(ed, extend) ed:move_text_end(extend) end), true)
-- e.by: the number of lines for page up and down, which only the view around it knows.
local function by_lines(ed, extend, e)
	--: is(ed, editor.TextEditor); is(extend, Boolean); is(e, Optional(controls.Key))
	local by = e and e.item_delta
	if not by or not ed.edited_text.multiline then return false end
	ed:move_lines(by, extend)
	return true
end
--: is(by_lines, Move)
for _, one in ipairs({ "up", "down", "page_up", "page_down" }) do moves(one, one, by_lines) end

-- Selecting ----------------------------------------------------------------------------------

add("select_text", nil, { "ctrl+a" }, {}, function(ed)
	ed.edited_text:select_all()
	return true
end)
add("select_match", "Select next match", { "ctrl+d" }, { lines = true }, function(ed)
	ed:add_next_occurrence()
	return true
end)
add("select_matches", "Select all matches", { "ctrl+shift+l" }, { lines = true }, function(ed)
	ed:select_all_occurrences()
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
	local on = ed.edited_text
	if #on.selected < 2 then return false end
	on:select(on.anchor, on.caret, on.affinity)
	return true
end)

-- Searching ----------------------------------------------------------------------------------

local function finds(id, label, key, how, changes)
	--: is(id, String); is(label, String); is(key, String); is(how, String); is(changes, Boolean)
	--: returns()
	add(id, label, { key }, { lines = true, changes = changes }, function(_, one)
		local open = one.finds
		if not open then return false end
		open(how)
		return true
	end)
end
finds("find_text", "Find…", "ctrl+f", "find", false)
finds("replace_text", "Replace…", "ctrl+h", "replace", true)
finds("go_to_line", "Go to line…", "ctrl+g", "line", false)

-- The maximum distance at which a matching bracket is searched.
local FAR = 4194304
add("go_to_bracket", "Go to matching bracket", { "ctrl+shift+\\" }, { code = true }, function(ed, one)
	local content, caret = ed.edited_text.content, ed.edited_text.caret
	local at = brackets.find_adjacent_bracket(content, caret)
	local other = at and brackets.find_partner(content, at, one.coloring, FAR)
	-- On the same side of the bracket, so that running it twice returns to the start.
	if at and other then ed.edited_text:select(other + caret - at, other + caret - at) end
	return true
end)

-- Folding ------------------------------------------------------------------------------------

local function folds(id, label, key, run)
	--: is(id, String); is(label, String); is(key, String); is(run, Function({ foldings.Folding, Number }, { Boolean }))
	--: returns()
	add(id, label, { key }, { code = true, lines = true }, function(ed, one)
		local folding = one.folding
		-- While it's compared, what is folded are the unchanged lines.
		if folding and not one.comparison then run(folding, ed.edited_text.caret) end
		return true
	end)
end
folds("fold", "Fold", "ctrl+shift+[", function(folding, at) return folding:fold(at) end)
folds("unfold", "Unfold", "ctrl+shift+]", function(folding, at) return folding:unfold(at) end)
folds("fold_all", "Fold all", "ctrl+alt+[", function(folding) return folding:fold_all() end)
folds("unfold_all", "Unfold all", "ctrl+alt+]", function(folding) return folding:unfold_all() end)

-- Help ---------------------------------------------------------------------------------------

--: local Help = field_help.Help
local function helps(id, label, key, what, run)
	--: is(id, String); is(label, String); is(key, String); is(what, String); is(run, Function({ Help }, {}))
	--: returns()
	add(id, label, { key }, { helps = what, changes = what == "complete" or what == "fix" }, function(_, one)
		local help = one.help
		if help then run(help) end
		return help ~= nil
	end)
end
helps("next_problem", "Next error", "f8", "problems", function(help) help:next_problem(1) end)
helps("previous_problem", "Previous error", "shift+f8", "problems", function(help) help:next_problem(-1) end)
helps("complete", "Show suggestions", "ctrl+space", "complete", function(help) help:complete() end)
helps("fix", "Show fixes", "ctrl+.", "fix", function(help) help:fix() end)
helps("explain", "Explain", "ctrl+shift+space", "explain", function(help) help:explain() end)
helps("go_to_definition", "Go to definition", "f12", "definitions", function(help) help:go_to_definition() end)
helps("find_uses", "Find uses", "shift+f12", "uses", function(help) help:list_uses() end)

-- Comparing ----------------------------------------------------------------------------------

local function to_change(ed, one, dir)
	--: is(ed, editor.TextEditor); is(one, field.Field); is(dir, Number)
	--: returns()
	local comparison, on = one.comparison, ed.edited_text
	-- Wraps around at both ends.
	local found = comparison and (comparison:get_adjacent_region(on.caret, dir) or comparison:get_adjacent_region(dir > 0 and -1 or on:length() + 1, dir))
	if found then on:select(found.after_start_byte, found.after_start_byte) end
end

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
	if comparison then comparison:set_difference_options({ ignores_space = not comparison.difference_options.ignores_space }) end
	return comparison ~= nil
end)

add("swap_sides", "Swap sides", {}, { compares = true, swaps = true }, function(_, one)
	local comparison = one.comparison
	local swap = comparison and comparison.swap_texts
	if swap then swap() end
	return swap ~= nil
end)

add("revert_change", "Revert change", { "ctrl+alt+z" }, { compares = true, changes = true }, function(ed, one)
	local comparison, at = one.comparison, ed.edited_text.caret
	local region = comparison and comparison.regions[comparison:get_first_region_index(at)]
	if comparison and region and region.after_start_byte <= at then comparison:revert_region(region) end
	return true
end)

-- Changing -----------------------------------------------------------------------------------

add("undo_edit", nil, { "ctrl+z" }, { changes = true }, function(ed)
	-- In an empty text, the key applies to what is around the field.
	if #ed.edited_text.undo_stack == 0 then return false end
	ed.edited_text:undo()
	return true
end)
add("redo_edit", nil, { "ctrl+shift+z", "ctrl+y" }, { changes = true }, function(ed)
	if #ed.edited_text.redo_stack == 0 then return false end
	ed.edited_text:redo()
	return true
end)
local function deletes(id, keys, direction, unit)
	--: is(id, String); is(keys, List(String)); is(direction, Number); is(unit, String)
	--: returns()
	add(id, nil, keys, { changes = true }, function(ed)
		ed:delete_text(direction, unit)
		return true
	end)
end
deletes("delete_before", { "backspace", "shift+backspace" }, -1, "char")
deletes("delete_after", { "delete" }, 1, "char")
deletes("delete_word_before", { "ctrl+backspace" }, -1, "word")
deletes("delete_word_after", { "ctrl+delete" }, 1, "word")

-- One level of indentation: detected from the text, or else the default for its language.
local function unit_of(ed, one)
	--: is(ed, editor.TextEditor); is(one, field.Field)
	--: returns(String)
	local code = one.code
	return line_edits.detect_indentation_unit(ed.edited_text.content) or code and code.indent or "\t"
end

local function code_of(ed, one)
	--: is(ed, editor.TextEditor); is(one, field.Field)
	--: returns(Optional(line_edits.CodeLines))
	local code = one.code
	return code and { indentation_unit = unit_of(ed, one), line_comment_marker = code.line, block_words = code.blocks } or nil
end

-- After a letter was typed.
function M.format_on_type(ed, one, text)
	--: is(ed, editor.TextEditor); is(one, field.Field); is(text, String)
	--: returns()
	if not text:find("^[%]%)}]$") then return end
	local code = code_of(ed, one)
	if code then line_edits.outdent_closing_line(ed.edited_text, code) end
end

add("new_line", nil, { "enter", "shift+enter" }, { changes = true, lines = true }, function(ed, one)
	if one.code then line_edits.insert_line_break(ed.edited_text, code_of(ed, one)) else ed.edited_text:type_text("\n") end
	return true
end)

local function on_lines(id, label, keys, needs, run)
	--: is(id, String); is(label, String); is(keys, List(String)); is(needs, Needs); is(run, Function({ editor.TextEditor, field.Field }, {}))
	--: returns()
	needs.changes, needs.lines = true, true
	add(id, label, keys, needs, function(ed, one)
		ed:drop_preedit()
		run(ed, one)
		return true
	end)
end

on_lines("move_lines_up", "Move lines up", { "alt+up" }, {}, function(ed) line_edits.move_lines(ed.edited_text, -1) end)
on_lines("move_lines_down", "Move lines down", { "alt+down" }, {}, function(ed) line_edits.move_lines(ed.edited_text, 1) end)
on_lines("duplicate_lines", "Duplicate lines", { "alt+shift+down" }, {}, function(ed) line_edits.duplicate_lines(ed.edited_text) end)
on_lines("delete_lines", "Delete lines", { "ctrl+shift+k" }, {}, function(ed) line_edits.delete_lines(ed.edited_text) end)
on_lines("join_lines", "Join lines", { "ctrl+j" }, {}, function(ed) line_edits.join_lines(ed.edited_text) end)

local function outdent(ed, one)
	--: is(ed, editor.TextEditor); is(one, field.Field)
	--: returns()
	local unit = unit_of(ed, one)
	line_edits.outdent_lines(ed.edited_text, unit == "\t" and 4 or #unit)
end

on_lines("indent", "Indent", { "ctrl+]" }, {}, function(ed, one) line_edits.indent_lines(ed.edited_text, unit_of(ed, one)) end)
on_lines("unindent", "Unindent", { "ctrl+[" }, {}, outdent)
-- In texts that aren't code, Tab moves to the next control.
add("insert_tab", nil, { "tab" }, { changes = true, lines = true, code = true }, function(ed, one)
	local on, unit = ed.edited_text, unit_of(ed, one)
	for _, selection in ipairs(on.selected) do
		if selection.anchor ~= selection.caret then
			line_edits.indent_lines(on, unit)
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
	if code then line_edits.toggle_comment(ed.edited_text, { line_comment_marker = code.line, block_comment_markers = code.block_comment_markers }) end
end)

M.list, M.bindings = list, keys_of

return M
