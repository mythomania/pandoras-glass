-- All commands for editing text except typing. ui.text_field_renderer runs them for their keys. Programs also show those with a label in
-- menus and the command palette (typing.actions).
local input_bindings = require("ui.input_bindings")
local brackets = require("text.brackets")
local controls = require("ui.control")
local editor = require("text.editor")
local text_fields = require("ui.text_field")
local field_help = require("ui.field_help")
local text_folding = require("text.folding")
local line_edits = require("text.line_edits")

local M = {}

-- Returns whether it had an effect. If not, the elements around the text field receive the key. The last argument is the key event, nil if
-- the command wasn't run by a key.
--: RunCommandFunction = Function({ editor.TextEditor, text_fields.Field, Optional(controls.Key) }, { Boolean })
-- label: nil if the command is only useful with a key. default_key_inputs: as in ui.input_bindings.
-- requires_editable_text, requires_multiline_text: only for such texts. requires_code: only for fields with CodeOptions.
-- requires_comparison: only while the text is compared with another version. requires_swappable_comparison: only if that version can be
-- edited too (ui.field_comparison). required_help_feature: only if the help of the field supports this at the moment.
-- only_moves_caret: the command only moves the caret. In a multiline text, it's only available if the text is editable. Otherwise, the
-- caret isn't visible, and the key scrolls.
--: Command = {
--:   id = String, label = Optional(String), default_key_inputs = List(String), requires_editable_text = Boolean, only_moves_caret = Optional(Boolean), requires_multiline_text = Boolean,
--:   requires_code = Boolean, requires_comparison = Boolean, requires_swappable_comparison = Boolean, required_help_feature = Optional(field_help.HelpFeature), run = RunCommandFunction,
--: }
--: is_data_type(Command)
--: CommandRequirements = {
--:   requires_editable_text = Optional(Boolean), only_moves_caret = Optional(Boolean), requires_multiline_text = Optional(Boolean), requires_code = Optional(Boolean),
--:   requires_comparison = Optional(Boolean), requires_swappable_comparison = Optional(Boolean), required_help_feature = Optional(field_help.HelpFeature),
--: }

local commands, key_bindings = {}, {}
--: is(commands, List(Command))
--: is(key_bindings, List(input_bindings.Binding))

local function add_command(command_id, label, default_key_inputs, requirements, run)
	--: is(command_id, String); is(label, Optional(String)); is(default_key_inputs, List(String)); is(requirements, CommandRequirements); is(run, RunCommandFunction)
	--: returns()
	commands[#commands + 1] = { id = command_id, label = label, default_key_inputs = default_key_inputs, requires_editable_text = requirements.requires_editable_text == true, only_moves_caret = requirements.only_moves_caret == true, requires_multiline_text = requirements.requires_multiline_text == true, requires_code = requirements.requires_code == true, requires_comparison = requirements.requires_comparison == true, requires_swappable_comparison = requirements.requires_swappable_comparison == true, required_help_feature = requirements.required_help_feature, run = run }
	key_bindings[#key_bindings + 1] = { id = command_id, scope = "text", key_inputs = default_key_inputs, pointer_inputs = nil, applies_in_text = true }
end

-- Moving the carets --------------------------------------------------------------------------

--: MoveCaretFunction = Function({ editor.TextEditor, Boolean, Optional(controls.Key) }, { Boolean })
-- works_in_read_only_text: available even if the caret isn't visible.
local function add_caret_command(movement_name, key_input, move_caret, works_in_read_only_text)
	--: is(works_in_read_only_text, Optional(Boolean))
	--: is(movement_name, String); is(key_input, String); is(move_caret, MoveCaretFunction)
	--: returns()
	local extended = key_input:gsub("([^+]+)$", "shift+%1")
	add_command("move_" .. movement_name, nil, { key_input }, { only_moves_caret = not works_in_read_only_text }, function(text_editor, _, key_event) return move_caret(text_editor, false, key_event) end)
	add_command("select_" .. movement_name, nil, { extended }, {}, function(text_editor, _, key_event) return move_caret(text_editor, true, key_event) end)
end

local function run_and_handle(run)
	--: is(run, Function({ editor.TextEditor, Boolean }, {}))
	--: returns(MoveCaretFunction)
	return function(text_editor, extend)
		run(text_editor, extend)
		return true
	end
end

add_caret_command("left", "left", run_and_handle(function(text_editor, extend) text_editor:move_left(extend) end))
add_caret_command("right", "right", run_and_handle(function(text_editor, extend) text_editor:move_right(extend) end))
add_caret_command("word_left", "ctrl+left", run_and_handle(function(text_editor, extend) text_editor:move_word_left(extend) end))
add_caret_command("word_right", "ctrl+right", run_and_handle(function(text_editor, extend) text_editor:move_word_right(extend) end))
-- Without a visible caret, Home and End move to the ends of the text, as in documents.
local function is_read_only_move(text_editor, should_extend)
	--: is(text_editor, editor.TextEditor); is(should_extend, Boolean)
	--: returns(Boolean)
	return text_editor.edited_text.multiline and not text_editor.edited_text.can_change and not should_extend
end
add_caret_command("line_start", "home", run_and_handle(function(text_editor, extend) if is_read_only_move(text_editor, extend) then text_editor:move_text_start(false) else text_editor:move_line_start(extend) end end), true)
add_caret_command("line_end", "end", run_and_handle(function(text_editor, extend) if is_read_only_move(text_editor, extend) then text_editor:move_text_end(false) else text_editor:move_line_end(extend) end end), true)
add_caret_command("start", "ctrl+home", run_and_handle(function(text_editor, extend) text_editor:move_text_start(extend) end), true)
add_caret_command("end", "ctrl+end", run_and_handle(function(text_editor, extend) text_editor:move_text_end(extend) end), true)
-- e.item_delta: the number of lines for Page Up and Page Down, which only the enclosing view knows.
local function move_by_lines(text_editor, extend, key_event)
	--: is(text_editor, editor.TextEditor); is(extend, Boolean); is(key_event, Optional(controls.Key))
	local item_delta = key_event and key_event.item_delta
	if not item_delta or not text_editor.edited_text.multiline then return false end
	text_editor:move_lines(item_delta, extend)
	return true
end
--: is(move_by_lines, MoveCaretFunction)
for _, movement_name in ipairs({ "up", "down", "page_up", "page_down" }) do add_caret_command(movement_name, movement_name, move_by_lines) end

-- Selecting ----------------------------------------------------------------------------------

add_command("select_text", nil, { "ctrl+a" }, {}, function(text_editor)
	text_editor.edited_text:select_all()
	return true
end)
add_command("select_match", "Select next match", { "ctrl+d" }, { requires_multiline_text = true }, function(text_editor)
	text_editor:add_next_occurrence()
	return true
end)
add_command("select_matches", "Select all matches", { "ctrl+shift+l" }, { requires_multiline_text = true }, function(text_editor)
	text_editor:select_all_occurrences()
	return true
end)
add_command("cursor_above", "Add cursor above", { "ctrl+alt+up" }, { requires_multiline_text = true }, function(text_editor)
	text_editor:add_caret(-1)
	return true
end)
add_command("cursor_below", "Add cursor below", { "ctrl+alt+down" }, { requires_multiline_text = true, only_moves_caret = true }, function(text_editor)
	text_editor:add_caret(1)
	return true
end)
add_command("one_cursor", nil, { "escape" }, { requires_multiline_text = true }, function(text_editor)
	local edited_text = text_editor.edited_text
	if #edited_text.selected < 2 then return false end
	edited_text:select(edited_text.anchor, edited_text.caret, edited_text.affinity)
	return true
end)

-- Searching ----------------------------------------------------------------------------------

local function add_search_command(id, label, key, mode, requires_editable_text)
	--: is(id, String); is(label, String); is(key, String); is(mode, text_fields.SearchMode); is(requires_editable_text, Boolean)
	--: returns()
	add_command(id, label, { key }, { requires_multiline_text = true, requires_editable_text = requires_editable_text }, function(_, text_field)
		local open_search = text_field.open_search
		if not open_search then return false end
		open_search(mode)
		return true
	end)
end
add_search_command("find_text", "Find…", "ctrl+f", "find", false)
add_search_command("replace_text", "Replace…", "ctrl+h", "replace", true)
add_search_command("go_to_line", "Go to line…", "ctrl+g", "line", false)

-- The maximum distance at which a matching bracket is found.
local MAX_BRACKET_DISTANCE_BYTES = 4194304
add_command("go_to_bracket", "Go to matching bracket", { "ctrl+shift+\\" }, { requires_code = true }, function(text_editor, field)
	local content, caret = text_editor.edited_text.content, text_editor.edited_text.caret
	local bracket_offset = brackets.find_adjacent_bracket(content, caret)
	local matching_offset = bracket_offset and brackets.find_partner(content, bracket_offset, field.live_highlighting, MAX_BRACKET_DISTANCE_BYTES)
	-- Stay on the same side of the bracket, so that running the command twice returns to the start.
	if bracket_offset and matching_offset then text_editor.edited_text:select(matching_offset + caret - bracket_offset, matching_offset + caret - bracket_offset) end
	return true
end)

-- Folding ------------------------------------------------------------------------------------

local function add_folding_command(id, label, key, run)
	--: is(id, String); is(label, String); is(key, String); is(run, Function({ text_folding.Folding, Number }, { Boolean }))
	--: returns()
	add_command(id, label, { key }, { requires_code = true, requires_multiline_text = true }, function(text_editor, field)
		local folding = field.folding
		-- During a comparison, unchanged lines are folded instead.
		if folding and not field.comparison then run(folding, text_editor.edited_text.caret) end
		return true
	end)
end
add_folding_command("fold", "Fold", "ctrl+shift+[", function(folding, byte_offset) return folding:fold(byte_offset) end)
add_folding_command("unfold", "Unfold", "ctrl+shift+]", function(folding, byte_offset) return folding:unfold(byte_offset) end)
add_folding_command("fold_all", "Fold all", "ctrl+alt+[", function(folding) return folding:fold_all() end)
add_folding_command("unfold_all", "Unfold all", "ctrl+alt+]", function(folding) return folding:unfold_all() end)

-- Help ---------------------------------------------------------------------------------------

--: local Help = field_help.Help
local function add_help_command(id, label, key, help_feature, run)
	--: is(id, String); is(label, String); is(key, String); is(help_feature, field_help.HelpFeature); is(run, Function({ Help }, {}))
	--: returns()
	add_command(id, label, { key }, { required_help_feature = help_feature, requires_editable_text = help_feature == "complete" or help_feature == "fix" }, function(_, text_field)
		local help = text_field.help
		if help then run(help) end
		return help ~= nil
	end)
end
add_help_command("next_problem", "Next error", "f8", "problems", function(help) help:select_adjacent_problem(1) end)
add_help_command("previous_problem", "Previous error", "shift+f8", "problems", function(help) help:select_adjacent_problem(-1) end)
add_help_command("complete", "Show suggestions", "ctrl+space", "complete", function(help) help:show_completions() end)
add_help_command("fix", "Show fixes", "ctrl+.", "fix", function(help) help:show_fixes() end)
add_help_command("explain", "Explain", "ctrl+shift+space", "explain", function(help) help:show_explanation() end)
add_help_command("go_to_definition", "Go to definition", "f12", "definitions", function(help) help:go_to_definition() end)
add_help_command("find_uses", "Find uses", "shift+f12", "uses", function(help) help:list_uses() end)

-- Comparing ----------------------------------------------------------------------------------

local function select_adjacent_change(text_editor, text_field, direction)
	--: is(text_editor, editor.TextEditor); is(text_field, text_fields.Field); is(direction, Number)
	--: returns()
	local comparison, edited_text = text_field.comparison, text_editor.edited_text
	-- Wraps around at both ends.
	local region = comparison and (comparison:get_adjacent_region(edited_text.caret, direction) or comparison:get_adjacent_region(direction > 0 and -1 or edited_text:length() + 1, direction))
	if region then edited_text:select(region.after_start_byte, region.after_start_byte) end
end

add_command("next_change", "Next change", { "f7" }, { requires_comparison = true }, function(text_editor, field)
	select_adjacent_change(text_editor, field, 1)
	return true
end)
add_command("previous_change", "Previous change", { "shift+f7" }, { requires_comparison = true }, function(text_editor, field)
	select_adjacent_change(text_editor, field, -1)
	return true
end)
add_command("whitespace_changes", "Show or hide whitespace changes", {}, { requires_comparison = true }, function(_, field)
	local comparison = field.comparison
	if comparison then comparison:set_difference_options({ ignores_space = not comparison.difference_options.ignores_space }) end
	return comparison ~= nil
end)

add_command("swap_sides", "Swap sides", {}, { requires_comparison = true, requires_swappable_comparison = true }, function(_, field)
	local comparison = field.comparison
	local swap = comparison and comparison.swap_texts
	if swap then swap() end
	return swap ~= nil
end)

add_command("revert_change", "Revert change", { "ctrl+alt+z" }, { requires_comparison = true, requires_editable_text = true }, function(text_editor, field)
	local comparison, caret = field.comparison, text_editor.edited_text.caret
	local region = comparison and comparison.regions[comparison:get_first_region_index(caret)]
	if comparison and region and region.after_start_byte <= caret then comparison:revert_region(region) end
	return true
end)

-- Changing -----------------------------------------------------------------------------------

add_command("undo_edit", nil, { "ctrl+z" }, { requires_editable_text = true }, function(text_editor)
	-- In an empty text, the key is for the elements around the field.
	if #text_editor.edited_text.undo_stack == 0 then return false end
	text_editor.edited_text:undo()
	return true
end)
add_command("redo_edit", nil, { "ctrl+shift+z", "ctrl+y" }, { requires_editable_text = true }, function(text_editor)
	if #text_editor.edited_text.redo_stack == 0 then return false end
	text_editor.edited_text:redo()
	return true
end)
local function add_delete_command(id, keys, direction, unit)
	--: is(id, String); is(keys, List(String)); is(direction, Number); is(unit, String)
	--: returns()
	add_command(id, nil, keys, { requires_editable_text = true }, function(text_editor)
		text_editor:delete_text(direction, unit)
		return true
	end)
end
add_delete_command("delete_before", { "backspace", "shift+backspace" }, -1, "char")
add_delete_command("delete_after", { "delete" }, 1, "char")
add_delete_command("delete_word_before", { "ctrl+backspace" }, -1, "word")
add_delete_command("delete_word_after", { "ctrl+delete" }, 1, "word")

-- Returns one level of indentation as found in the text, or the default of its language.
local function get_indentation(text_editor, text_field)
	--: is(text_editor, editor.TextEditor); is(text_field, text_fields.Field)
	--: returns(String)
	local code = text_field.code_options
	return line_edits.detect_indentation_unit(text_editor.edited_text.content) or code and code.default_indentation or "\t"
end

local function find_code_lines(text_editor, text_field)
	--: is(text_editor, editor.TextEditor); is(text_field, text_fields.Field)
	--: returns(Optional(line_edits.CodeLines))
	local code = text_field.code_options
	return code and { indentation_unit = get_indentation(text_editor, text_field), line_comment_marker = code.line_comment_marker, block_words = code.block_words } or nil
end

-- Must be called after the user has typed something. If it was a closing bracket at the start of a line, corrects the indentation.
function M.format_on_type(text_editor, text_field, typed_text)
	--: is(text_editor, editor.TextEditor); is(text_field, text_fields.Field); is(typed_text, String)
	--: returns()
	if not typed_text:find("^[%]%)}]$") then return end
	local code = find_code_lines(text_editor, text_field)
	if code then line_edits.outdent_closing_line(text_editor.edited_text, code) end
end

add_command("new_line", nil, { "enter", "shift+enter" }, { requires_editable_text = true, requires_multiline_text = true }, function(text_editor, field)
	if field.code_options then line_edits.insert_line_break(text_editor.edited_text, find_code_lines(text_editor, field)) else text_editor.edited_text:type_text("\n") end
	return true
end)

local function add_line_command(id, label, keys, requirements, run)
	--: is(id, String); is(label, String); is(keys, List(String)); is(requirements, CommandRequirements); is(run, Function({ editor.TextEditor, text_fields.Field }, {}))
	--: returns()
	requirements.requires_editable_text, requirements.requires_multiline_text = true, true
	add_command(id, label, keys, requirements, function(text_editor, field)
		text_editor:drop_preedit()
		run(text_editor, field)
		return true
	end)
end

add_line_command("move_lines_up", "Move lines up", { "alt+up" }, {}, function(text_editor) line_edits.move_lines(text_editor.edited_text, -1) end)
add_line_command("move_lines_down", "Move lines down", { "alt+down" }, {}, function(text_editor) line_edits.move_lines(text_editor.edited_text, 1) end)
add_line_command("duplicate_lines", "Duplicate lines", { "alt+shift+down" }, {}, function(text_editor) line_edits.duplicate_lines(text_editor.edited_text) end)
add_line_command("delete_lines", "Delete lines", { "ctrl+shift+k" }, {}, function(text_editor) line_edits.delete_lines(text_editor.edited_text) end)
add_line_command("join_lines", "Join lines", { "ctrl+j" }, {}, function(text_editor) line_edits.join_lines(text_editor.edited_text) end)

local function outdent(text_editor, field)
	--: is(text_editor, editor.TextEditor); is(field, text_fields.Field)
	--: returns()
	local unit = get_indentation(text_editor, field)
	line_edits.outdent_lines(text_editor.edited_text, unit == "\t" and 4 or #unit)
end

add_line_command("indent", "Indent", { "ctrl+]" }, {}, function(text_editor, field) line_edits.indent_lines(text_editor.edited_text, get_indentation(text_editor, field)) end)
add_line_command("unindent", "Unindent", { "ctrl+[" }, {}, outdent)
-- In texts that aren't code, Tab moves to the next control.
add_command("insert_tab", nil, { "tab" }, { requires_editable_text = true, requires_multiline_text = true, requires_code = true }, function(text_editor, field)
	local edited_text, unit = text_editor.edited_text, get_indentation(text_editor, field)
	for _, selection in ipairs(edited_text.selected) do
		if selection.anchor ~= selection.caret then
			line_edits.indent_lines(edited_text, unit)
			return true
		end
	end
	line_edits.insert_tab(edited_text, unit)
	return true
end)
add_command("remove_tab", nil, { "shift+tab" }, { requires_editable_text = true, requires_multiline_text = true, requires_code = true }, function(text_editor, field)
	outdent(text_editor, field)
	return true
end)
add_line_command("toggle_comment", "Toggle comment", { "ctrl+/" }, { requires_code = true }, function(text_editor, field)
	local code = field.code_options
	if code then line_edits.toggle_comment(text_editor.edited_text, { line_comment_marker = code.line_comment_marker, block_comment_markers = code.block_comment_markers }) end
end)

M.commands, M.key_bindings = commands, key_bindings

return M
