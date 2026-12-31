-- Editing a field in a window: the layout of its text (ui.text_field) and the keyboard behavior. Only needed for drawing text, since it
-- requires fonts; a page uses the browser's fields.
--
--   typing.wear(field, style) -> its text.editor, laid out in this style. A field can only be shown in one window at a time.
--   typing.of(field) -> its text.editor; wear must have been called
--   typing.bind(own): the user's key bindings for ui.text_commands, by id, which replace the defaults. typing.key_of(id) -> a readable name, or nil
--   typing.actions(field) -> the commands with a label that are available in this field: id, label, run()
--   typing.claims(field, e) -> whether this key is for the field's help, before anything else in the window gets it
--   typing.edit(options): the `is` of the field's element; wear must have been called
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

function M.get_editor(text_field)
	--: is(text_field, text_fields.Field)
	--: returns(editor.Editor)
	local known = text_field.styled_editor
	if not known then error("nobody has said yet what this field looks like", 0) end
	return known.editor
end

function M.prepare_editor(text_field, text_style)
	--: is(text_field, text_fields.Field)
	--: is(text_style, text_layout.TextStyle)
	--: returns(editor.Editor)
	local known = text_field.styled_editor
	if not known then
		local ed = editor.new(text_field.edited_text, text_style)
		ed:compare(text_field.comparison)
		ed.differs = text_field.change_marks
		ed:fold_with(text_field.folding)
		ed.help, ed.coloring, ed.emphasis, ed.pairs, ed.tokens = text_field.help, text_field.live_highlighting, code_colors.EMPHASIS_BY_NAME, text_field.code_options ~= nil and text_field.edited_text.can_change, text_field.token_provider
		text_field.styled_editor, ed.wants_sight, text_field.is_caret_reveal_requested = { text_style = text_style, editor = ed }, text_field.is_caret_reveal_requested, false
		local begins, parts = text_field.initial_scroll_position, ed.virtualized_layout
		if begins and parts then parts:begin_at(begins) end
		return ed
	elseif known.text_style ~= text_style then
		known.text_style = text_style
		known.editor:restyle(text_style)
		text_field:record_change()
	end
	known.editor:compare(text_field.comparison)
	known.editor.differs = text_field.change_marks
	known.editor:fold_with(text_field.folding)
	known.editor.help, known.editor.coloring, known.editor.emphasis, known.editor.pairs, known.editor.tokens = text_field.help, text_field.live_highlighting, code_colors.EMPHASIS_BY_NAME, text_field.code_options ~= nil and text_field.edited_text.can_change, text_field.token_provider
	return known.editor
end

-- Keys -----------------------------------------------------------------------------------

local commands_by_id = {}
--: is(commands_by_id, Map(String, text_commands.Command))
for _, command in ipairs(text_commands.commands) do commands_by_id[command.id] = command end
local binding_index = input_bindings.create_binding_index(text_commands.key_bindings, {})

function M.set_key_bindings(user_key_bindings)
	--: is(user_key_bindings, Map(String, List(String)))
	--: returns()
	binding_index = input_bindings.create_binding_index(text_commands.key_bindings, user_key_bindings)
end

function M.find_command_key_label(command_id)
	--: is(command_id, String)
	--: returns(Optional(String))
	return input_bindings.find_command_key_label(binding_index, command_id)
end

local function is_command_available(command, text_field)
	--: is(command, text_commands.Command); is(text_field, text_fields.Field)
	--: returns(Boolean)
	local on, comparison, help = text_field.edited_text, text_field.comparison, text_field.help
	local helps = command.required_help_feature
	if helps and not (help and help:is_feature_available(helps)) then return false end
	return (not command.requires_swappable_comparison or comparison ~= nil and comparison.swap ~= nil) and (not command.requires_editable_text or on.can_change) and (not command.only_moves_caret or on.can_change or not on.multiline) and (not command.requires_multiline_text or on.multiline) and (not command.requires_code or text_field.code_options ~= nil) and (not command.requires_comparison or text_field.comparison ~= nil)
end

local function run_command_for_key(text_editor, text_field, event)
	--: is(text_editor, editor.Editor); is(text_field, text_fields.Field); is(event, controls.Key)
	--: returns(Boolean)
	local press = input_bindings.input_from_key_event(event)
	for _, binding in ipairs(press and binding_index.bindings_by_input["text " .. press] or {}) do
		local command = commands_by_id[binding.id]
		if command and is_command_available(command, text_field) and command.run(text_editor, text_field, event) then return true end
	end
	return false
end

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
				local known = text_field.styled_editor
				if known and is_command_available(command, text_field) and command.run(known.editor, text_field, nil) then text_field:record_change() end
			end }
		end
	end
	return actions
end

-- The behavior of a text field with one or several lines. done(how): called once, with "enter" (only with one line), "escape", or "left" when it loses the focus.
-- Without it, the elements around the field handle those keys.
--: TextFieldControlOptions = { accessible_name = String, text_field = text_fields.Field, on_editing_ended = Optional(Function({ String }, {})) }

local function type_text_from_key(edited_text, event)
	--: is(edited_text, text_edit.Text)
	--: is(event, controls.Key)
	--: returns(Boolean)
	if not edited_text.can_change or not event.text or event.key_name == "enter" or event.key_name == "tab" or event.key_name == "escape" or event.is_ctrl_pressed or event.is_alt_pressed or event.is_super_pressed then return false end
	edited_text:type_text(event.text)
	return true
end

-- The first of the lines that are folded, as Markdown, without the indentation that all of them have.
local MAX_FOLD_PREVIEW_LINES, MAX_FOLD_PREVIEW_BYTES = 12, 1000
local function format_fold_preview(edited_text, fold)
	--: is(edited_text, text_edit.Text); is(fold, folding.Fold)
	--: returns(String)
	local text, lines, least = edited_text:get_text_range(fold.start_byte, math.min(fold.end_byte, fold.start_byte + MAX_FOLD_PREVIEW_BYTES)), {}, nil --: is(lines, List(String)); is(least, Optional(String))
	for line in (text:gsub("\r\n?", "\n") .. "\n"):gmatch("([^\n]*)\n") do
		local indent = line:match("^([ \t]*)%S")
		if indent and (not least or #indent < #least) then least = indent end
		if #lines < MAX_FOLD_PREVIEW_LINES then lines[#lines + 1] = line end
	end
	while lines[#lines] and not (lines[#lines] or ""):find("%S") do lines[#lines] = nil end
	for i, line in ipairs(lines) do lines[i] = line:sub(#(least or "") + 1) end
	if fold.lines > #lines then lines[#lines + 1] = "…" end
	return "~~~~~~\n" .. table.concat(lines, "\n") .. "\n~~~~~~"
end

function M.create_text_field_control(options)
	--: is(options, TextFieldControlOptions)
	--: returns(controls.ControlProperties)
	local of, done = options.text_field, options.on_editing_ended
	local ed, on, over = M.get_editor(of), of.edited_text, false
	of:get_edit_revision()
	local function finish(how)
		--: is(how, String)
		--: returns()
		if done and not over then
			over = true
			done(how)
		end
	end
	return {
		role = "textbox", name = options.accessible_name, value_text = (on.password or on.multiline) and "" or on:text(), is_focusable = true, text_field = of, is_focus_requested = of.is_focus_requested,
		on_focus_change = function(got)
			of.is_focus_requested = false
			local help = of.help
			if not got and help then help:close_popup() end
			if not got then
				ed:drop_preedit()
				finish("left")
			end
			of:record_change()
		end,
		on_key = function(e)
			local help = of.help
			if help and help:handle_key(e) then return true end
			if run_command_for_key(ed, of, e) then of:record_change() return true end
			if done and e.key_name == "enter" and not on.multiline and not e.is_repeat then finish("enter")
			elseif done and e.key_name == "escape" then finish("escape")
			elseif not type_text_from_key(on, e) then return false end
			local typed = e.text
			if typed then text_commands.format_on_type(ed, of, typed) end
			of:record_change()
			if help and typed then help:handle_typed_text(typed) end
			return true
		end,
		list_inner_controls = (of.comparison or of.folding) and function() return field_accessibility.list_inner_controls(ed, ed.width or 0) end or nil,
		find_cursor_shape_at = (of.comparison or of.folding) and function(x, y) return ed:is_on_control(x, y) and "pointer" or nil end or nil,
		should_capture_key = (of.code_options or of.help) and function(e)
			local help = of.help
			return help ~= nil and help:should_capture_key(e) or of.code_options ~= nil and e.key_name == "tab" and not e.is_ctrl_pressed and on.can_change
		end or nil,
		announcement = of.help and of.help:get_announcement() or nil,
		on_pointer_enter = (of.help or of.folding) and function(at)
			local help, is_new, fold = of.help, ed:set_pointer_position(at.element_x, at.element_y)
			if is_new then of:record_change() end
			-- What is hidden has no place, so it is told of the end of the line above.
			if help and fold then help:handle_pointer_hover(fold.start_byte - (on:get_text_range(fold.start_byte - 2, fold.start_byte) == "\r\n" and 2 or 1), format_fold_preview(on, fold))
			elseif help then help:handle_pointer_hover(ed:byte_under(at.element_x, at.element_y), nil) end
		end or nil,
		on_pointer_leave = (of.help or of.folding) and function()
			local help = of.help
			if ed:set_pointer_position(nil, nil) then of:record_change() end
			if help then help:handle_pointer_hover(nil, nil) end
		end or nil,
		get_copied_text = function(cut)
			if cut and not on.can_change then return nil end
			local text, is_in_base = ed:selected_text()
			if text and cut and not is_in_base then
				on:replace_selections({ "" }, "delete")
				of:record_change()
			end
			return text
		end,
		paste_text = function(text)
			on:paste(text)
			of:record_change()
		end,
	}
end

return M
