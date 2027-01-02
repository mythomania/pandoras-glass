-- Displays text fields (ui.text_field) in windows: the layout of their text and the keyboard behavior. It requires fonts, so pages use the
-- fields of the browser instead.
local input_bindings = require("ui.input_bindings")
local field_accessibility = require("ui.field_accessibility")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local text_edit = require("text.edit")
local folding = require("text.folding")
local editor = require("text.editor")
local text_fields = require("ui.text_field")
local field_help = require("ui.field_help")
local text_layout = require("text.layout")
local text_commands = require("ui.text_commands")

local M = {}

--: extends(controls.Key, field_help.Key)
--: extends(field_help.Help, editor.ProblemProvider)

-- Requires that prepare_editor() was called for this field.
function M.get_editor(text_field)
	--: is(text_field, text_fields.Field)
	--: returns(editor.TextEditor)
	local styled_editor = text_field.styled_editor
	if not styled_editor then error("nobody has said yet what this field looks like", 0) end
	return styled_editor.editor
end

-- Returns the editor of a field with its text laid out in this style. A field can only be displayed in one window at a time.
function M.prepare_editor(text_field, text_style)
	--: is(text_field, text_fields.Field)
	--: is(text_style, text_layout.TextStyle)
	--: returns(editor.TextEditor)
	local styled_editor = text_field.styled_editor
	if not styled_editor then
		local text_editor = editor.create_editor(text_field.edited_text, text_style)
		text_editor:set_comparison(text_field.comparison)
		text_editor.marked_comparison = text_field.change_marks
		text_editor:set_folding(text_field.folding)
		text_editor.problem_provider, text_editor.highlighting, text_editor.font_style_by_mark_name, text_editor.highlights_brackets, text_editor.token_provider = text_field.help, text_field.live_highlighting, code_colors.EMPHASIS_BY_NAME, text_field.code_options ~= nil and text_field.edited_text.can_change, text_field.token_provider
		text_field.styled_editor, text_editor.should_scroll_to_caret, text_field.is_caret_reveal_requested = { text_style = text_style, editor = text_editor }, text_field.is_caret_reveal_requested, false
		local initial_scroll_position, parts = text_field.initial_scroll_position, text_editor.virtualized_layout
		if initial_scroll_position and parts then parts:request_scroll_position(initial_scroll_position) end
		return text_editor
	elseif styled_editor.text_style ~= text_style then
		styled_editor.text_style = text_style
		styled_editor.editor:set_style(text_style)
		text_field:record_change()
	end
	styled_editor.editor:set_comparison(text_field.comparison)
	styled_editor.editor.marked_comparison = text_field.change_marks
	styled_editor.editor:set_folding(text_field.folding)
	styled_editor.editor.problem_provider, styled_editor.editor.highlighting, styled_editor.editor.font_style_by_mark_name, styled_editor.editor.highlights_brackets, styled_editor.editor.token_provider = text_field.help, text_field.live_highlighting, code_colors.EMPHASIS_BY_NAME, text_field.code_options ~= nil and text_field.edited_text.can_change, text_field.token_provider
	return styled_editor.editor
end

-- Keys -----------------------------------------------------------------------------------

local commands_by_id = {}
--: is(commands_by_id, Map(String, text_commands.Command))
for _, command in ipairs(text_commands.commands) do commands_by_id[command.id] = command end
local binding_index = input_bindings.create_binding_index(text_commands.key_bindings, {})

-- user_key_bindings: the keys of the user for ui.text_commands by command id, which replace the defaults.
function M.set_key_bindings(user_key_bindings)
	--: is(user_key_bindings, Map(String, List(String)))
	--: returns()
	binding_index = input_bindings.create_binding_index(text_commands.key_bindings, user_key_bindings)
end

-- Returns the key of a command as shown to users, or nil.
function M.find_command_key_label(command_id)
	--: is(command_id, String)
	--: returns(Optional(String))
	return input_bindings.find_command_key_label(binding_index, command_id)
end

local function is_command_available(command, text_field)
	--: is(command, text_commands.Command); is(text_field, text_fields.Field)
	--: returns(Boolean)
	local edited_text, comparison, help = text_field.edited_text, text_field.comparison, text_field.help
	local helps = command.required_help_feature
	if helps and not (help and help:is_feature_available(helps)) then return false end
	return (not command.requires_swappable_comparison or comparison ~= nil and comparison.swap_texts ~= nil) and (not command.requires_editable_text or edited_text.can_change) and (not command.only_moves_caret or edited_text.can_change or not edited_text.multiline) and (not command.requires_multiline_text or edited_text.multiline) and (not command.requires_code or text_field.code_options ~= nil) and (not command.requires_comparison or text_field.comparison ~= nil)
end

local function run_command_for_key(text_editor, text_field, event)
	--: is(text_editor, editor.TextEditor); is(text_field, text_fields.Field); is(event, controls.Key)
	--: returns(Boolean)
	local press = input_bindings.input_from_key_event(event)
	for _, binding in ipairs(press and binding_index.bindings_by_input["text " .. press] or {}) do
		local command = commands_by_id[binding.id]
		if command and is_command_available(command, text_field) and command.run(text_editor, text_field, event) then return true end
	end
	return false
end

-- Returns whether a key is for the help of the field, before anything else in the window receives it.
function M.is_field_help_key(text_field, event)
	--: is(text_field, text_fields.Field); is(event, controls.Key)
	--: returns(Boolean)
	local help, press = text_field.help, input_bindings.input_from_key_event(event)
	if not help then return false end
	if help:should_capture_key(event) then return true end
	for _, binding in ipairs(press and binding_index.bindings_by_input["text " .. press] or {}) do
		local command = commands_by_id[binding.id]
		if command and command.required_help_feature and is_command_available(command, text_field) then return true end
	end
	return false
end

--: AvailableCommand = { id = String, label = String, run = Function({}, {}) }
function M.list_available_commands(text_field)
	--: is(text_field, text_fields.Field)
	--: returns(List(AvailableCommand))
	local actions = {}
	--: is(actions, List(AvailableCommand))
	for _, command in ipairs(text_commands.commands) do
		local label = command.label
		if label and is_command_available(command, text_field) then
			actions[#actions + 1] = { id = command.id, label = label, run = function()
				local styled_editor = text_field.styled_editor
				if styled_editor and is_command_available(command, text_field) and command.run(styled_editor.editor, text_field, nil) then text_field:record_change() end
			end }
		end
	end
	return actions
end

-- on_editing_ended(how): called once, with "enter" (only for a single-line field), "escape", or "left" when the field loses the focus. nil:
-- the elements around the field receive these keys.
--: TextFieldControlOptions = { accessible_name = String, text_field = text_fields.Field, on_editing_ended = Optional(Function({ text_fields.EditingEndReason }, {})) }
--: is_data_type(TextFieldControlOptions)

local function type_text_from_key(edited_text, event)
	--: is(edited_text, text_edit.Text)
	--: is(event, controls.Key)
	--: returns(Boolean)
	if not edited_text.can_change or not event.text or event.key_name == "enter" or event.key_name == "tab" or event.key_name == "escape" or event.is_ctrl_pressed or event.is_alt_pressed or event.is_super_pressed then return false end
	edited_text:type_text(event.text)
	return true
end

-- Returns the first folded lines as Markdown, without their common indentation.
local MAX_FOLD_PREVIEW_LINES, MAX_FOLD_PREVIEW_BYTES = 12, 1000
local function format_fold_preview(edited_text, fold)
	--: is(edited_text, text_edit.Text); is(fold, folding.Fold)
	--: returns(String)
	local text, lines, common_indent = edited_text:get_text_range(fold.start_byte, math.min(fold.end_byte, fold.start_byte + MAX_FOLD_PREVIEW_BYTES)), {}, nil --: is(lines, List(String)); is(common_indent, Optional(String))
	for line in (text:gsub("\r\n?", "\n") .. "\n"):gmatch("([^\n]*)\n") do
		local indent = line:match("^([ \t]*)%S")
		if indent and (not common_indent or #indent < #common_indent) then common_indent = indent end
		if #lines < MAX_FOLD_PREVIEW_LINES then lines[#lines + 1] = line end
	end
	while lines[#lines] and not (lines[#lines] or ""):find("%S") do lines[#lines] = nil end
	for i, line in ipairs(lines) do lines[i] = line:sub(#(common_indent or "") + 1) end
	if fold.hidden_line_count > #lines then lines[#lines + 1] = "…" end
	return "~~~~~~\n" .. table.concat(lines, "\n") .. "\n~~~~~~"
end

-- Returns the control for the element of a field. Requires that prepare_editor() was called for this field.
function M.create_text_field_control(options)
	--: is(options, TextFieldControlOptions)
	--: returns(controls.ControlProperties)
	local text_field, on_editing_ended = options.text_field, options.on_editing_ended
	local text_editor, edited_text, has_ended = M.get_editor(text_field), text_field.edited_text, false
	text_field:get_edit_revision()
	local function finish(reason)
		--: is(reason, text_fields.EditingEndReason)
		--: returns()
		if on_editing_ended and not has_ended then
			has_ended = true
			on_editing_ended(reason)
		end
	end
	return {
		role = "textbox", name = options.accessible_name, value_text = (edited_text.password or edited_text.multiline) and "" or edited_text:text(), is_focusable = true, text_field = text_field, is_focus_requested = text_field.is_focus_requested,
		on_focus_change = function(focus_change)
			text_field.is_focus_requested = false
			local help = text_field.help
			if not focus_change.is_focused and help then help:close_popup() end
			if not focus_change.is_focused then
				text_editor:drop_preedit()
				finish("left")
			end
			text_field:record_change()
		end,
		on_key = function(key_event)
			local help = text_field.help
			if help and help:handle_key(key_event) then return true end
			if run_command_for_key(text_editor, text_field, key_event) then text_field:record_change() return true end
			if on_editing_ended and key_event.key_name == "enter" and not edited_text.multiline and not key_event.is_repeat then finish("enter")
			elseif on_editing_ended and key_event.key_name == "escape" then finish("escape")
			elseif not type_text_from_key(edited_text, key_event) then return false end
			local typed = key_event.text
			if typed then text_commands.format_on_type(text_editor, text_field, typed) end
			local is_replaced = typed ~= nil and text_field:apply_typed_text_replacers()
			text_field:record_change()
			if help and typed and not is_replaced then help:handle_typed_text(typed) end
			return true
		end,
		list_inner_controls = (text_field.comparison or text_field.folding) and function() return field_accessibility.list_inner_controls(text_editor, text_editor.width or 0) end or nil,
		find_cursor_shape_at = (text_field.comparison or text_field.folding) and function(x, y) return text_editor:is_control_at(x, y) and "pointer" or nil end or nil,
		should_capture_key = (text_field.code_options or text_field.help) and function(key_event)
			local help = text_field.help
			return help ~= nil and help:should_capture_key(key_event) or text_field.code_options ~= nil and key_event.key_name == "tab" and not key_event.is_ctrl_pressed and edited_text.can_change
		end or nil,
		announcement = text_field.help and text_field.help:get_announcement() or nil,
		on_pointer_enter = (text_field.help or text_field.folding) and function(pointer_position)
			local help, is_new, fold = text_field.help, text_editor:set_pointer_position(pointer_position.element_x, pointer_position.element_y)
			if is_new then text_field:record_change() end
			-- Folded text has no position, so use the end of the line above.
			if help and fold then help:handle_pointer_hover(fold.start_byte - (edited_text:get_text_range(fold.start_byte - 2, fold.start_byte) == "\r\n" and 2 or 1), format_fold_preview(edited_text, fold))
			elseif help then help:handle_pointer_hover(text_editor:get_character_offset_at(pointer_position.element_x, pointer_position.element_y), nil) end
		end or nil,
		on_pointer_leave = (text_field.help or text_field.folding) and function()
			local help = text_field.help
			if text_editor:set_pointer_position(nil, nil) then text_field:record_change() end
			if help then help:handle_pointer_hover(nil, nil) end
		end or nil,
		get_copied_text = function(should_cut)
			if should_cut and not edited_text.can_change then return nil end
			local text, is_in_base = text_editor:get_selected_text()
			if text and should_cut and not is_in_base then
				edited_text:replace_selections({ "" }, "delete")
				text_field:record_change()
			end
			return text
		end,
		paste_text = function(text)
			edited_text:paste(text)
			text_field:record_change()
		end,
	}
end

return M
