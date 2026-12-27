-- Editing a field in a window: the layout of its text (ui.field) and the keyboard behavior. Only needed for drawing text, since it
-- requires fonts; a page uses the browser's fields.
--
--   typing.wear(field, style) -> its text.editor, laid out in this style. A field can only be shown in one window at a time.
--   typing.of(field) -> its text.editor; wear must have been called
--   typing.bind(own): the user's key bindings for ui.text_commands, by id, which replace the defaults. typing.key_of(id) -> a readable name, or nil
--   typing.actions(field) -> the commands with a label that are available in this field: id, label, run()
--   typing.claims(field, e) -> whether this key is for the field's help, before anything else in the window gets it
--   typing.edit(options): the `is` of the field's element; wear must have been called
local bindings = require("ui.bindings")
local changes_said = require("ui.changes_said")
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local edits = require("text.edit")
local foldings = require("text.folding")
local editor = require("text.editor")
local field = require("ui.field")
local field_help = require("ui.field_help")
local layouts = require("text.layout")
local text_commands = require("ui.text_commands")

local M = {}

--: extends(controls.Key, field_help.Key)
--: extends(field_help.Help, editor.Marking)

function M.of(one)
	--: is(one, field.Field)
	local known = one.worn
	if not known then error("nobody has said yet what this field looks like", 0) end
	return known.editor
end
--: is_function(M.of, { field.Field }, { editor.Editor })

function M.wear(one, style)
	--: is(one, field.Field)
	--: is(style, layouts.Wanted)
	local known = one.worn
	if not known then
		local ed = editor.new(one.on, style)
		ed:compare(one.comparison)
		ed.differs = one.marks
		ed:fold_with(one.folding)
		ed.help, ed.coloring, ed.emphasis, ed.pairs, ed.tokens = one.help, one.coloring, code_colors.emphasis, one.code ~= nil and one.on.can_change, one.tokens
		one.worn, ed.wants_sight, one.sought = { style = style, editor = ed }, one.sought, false
		local begins, parts = one.begins, ed.parts
		if begins and parts then parts:begin_at(begins) end
		return ed
	elseif known.style ~= style then
		known.style = style
		known.editor:restyle(style)
		one:touched()
	end
	known.editor:compare(one.comparison)
	known.editor.differs = one.marks
	known.editor:fold_with(one.folding)
	known.editor.help, known.editor.coloring, known.editor.emphasis, known.editor.pairs, known.editor.tokens = one.help, one.coloring, code_colors.emphasis, one.code ~= nil and one.on.can_change, one.tokens
	return known.editor
end
--: is_function(M.wear, { field.Field, layouts.Wanted }, { editor.Editor })

-- Keys -----------------------------------------------------------------------------------

local by_id = {}
--: is(by_id, Map(String, text_commands.Command))
for _, one in ipairs(text_commands.list) do by_id[one.id] = one end
local bound = bindings.bind(text_commands.bindings, {})

function M.bind(own)
	--: is(own, Map(String, List(String)))
	bound = bindings.bind(text_commands.bindings, own)
end
--: is_function(M.bind, { Map(String, List(String)) }, {})

function M.key_of(id)
	--: is(id, String)
	return bindings.shown(bound, id)
end
--: is_function(M.key_of, { String }, { Optional(String) })

local function applies(command, of)
	--: is(command, text_commands.Command); is(of, field.Field)
	local on, comparison, help = of.on, of.comparison, of.help
	local helps = command.helps
	if helps and not (help and help:can(helps)) then return false end
	return (not command.swaps or comparison ~= nil and comparison.swap ~= nil) and (not command.changes or on.can_change) and (not command.moves or on.can_change or not on.multiline) and (not command.lines or on.multiline) and (not command.code or of.code ~= nil) and (not command.compares or of.comparison ~= nil)
end
--: is_function(applies, { text_commands.Command, field.Field }, { Boolean })

local function command_key(ed, of, e)
	--: is(ed, editor.Editor); is(of, field.Field); is(e, controls.Key)
	local press = bindings.of_key(e)
	for _, one in ipairs(press and bound.by_press["text " .. press] or {}) do
		local command = by_id[one.id]
		if command and applies(command, of) and command.run(ed, of, e) then return true end
	end
	return false
end
--: is_function(command_key, { editor.Editor, field.Field, controls.Key }, { Boolean })

function M.claims(of, e)
	--: is(of, field.Field); is(e, controls.Key)
	local help, press = of.help, bindings.of_key(e)
	if not help then return false end
	if help:takes(e) then return true end
	for _, one in ipairs(press and bound.by_press["text " .. press] or {}) do
		local command = by_id[one.id]
		if command and command.helps and applies(command, of) then return true end
	end
	return false
end
--: is_function(M.claims, { field.Field, controls.Key }, { Boolean })

--: Action = { id = String, label = String, run = Function({}, {}) }
function M.actions(of)
	--: is(of, field.Field)
	local out = {}
	--: is(out, List(Action))
	for _, command in ipairs(text_commands.list) do
		local label = command.label
		if label and applies(command, of) then
			out[#out + 1] = { id = command.id, label = label, run = function()
				local known = of.worn
				if known and applies(command, of) and command.run(known.editor, of, nil) then of:touched() end
			end }
		end
	end
	return out
end
--: is_function(M.actions, { field.Field }, { List(Action) })

-- The behavior of a text field with one or several lines. done(how): called once, with "enter" (only with one line), "escape", or "left" when it loses the focus.
-- Without it, the elements around the field handle those keys.
--: FieldOptions = { name = String, field = field.Field, done = Optional(Function({ String }, {})) }

local function type_key(on, e)
	--: is(on, edits.Text)
	--: is(e, controls.Key)
	if not on.can_change or not e.text or e.key == "enter" or e.key == "tab" or e.key == "escape" or e.ctrl or e.alt or e.super then return false end
	on:type(e.text)
	return true
end
--: is_function(type_key, { edits.Text, controls.Key }, { Boolean })

-- The first of the lines that are folded, as Markdown, without the indentation that all of them have.
local MOST_LINES, MOST_BYTES = 12, 1000
local function hidden_text(on, fold)
	--: is(on, edits.Text); is(fold, foldings.Fold)
	local text, lines, least = on:between(fold.from, math.min(fold.to, fold.from + MOST_BYTES)), {}, nil --: is(lines, List(String)); is(least, Optional(String))
	for line in (text:gsub("\r\n?", "\n") .. "\n"):gmatch("([^\n]*)\n") do
		local indent = line:match("^([ \t]*)%S")
		if indent and (not least or #indent < #least) then least = indent end
		if #lines < MOST_LINES then lines[#lines + 1] = line end
	end
	while lines[#lines] and not (lines[#lines] or ""):find("%S") do lines[#lines] = nil end
	for i, line in ipairs(lines) do lines[i] = line:sub(#(least or "") + 1) end
	if fold.lines > #lines then lines[#lines + 1] = "…" end
	return "~~~~~~\n" .. table.concat(lines, "\n") .. "\n~~~~~~"
end
--: is_function(hidden_text, { edits.Text, foldings.Fold }, { String })

function M.edit(o)
	--: is(o, FieldOptions)
	local of, done = o.field, o.done
	local ed, on, over = M.of(of), of.on, false
	of:shown()
	local function finish(how)
		--: is(how, String)
		if done and not over then
			over = true
			done(how)
		end
	end
	return {
		role = "textbox", name = o.name, value = (on.password or on.multiline) and "" or on:text(), focusable = true, edit = of, asks = of.asks,
		focused = function(got)
			of.asks = false
			local help = of.help
			if not got and help then help:close_popup() end
			if not got then
				ed:drop_preedit()
				finish("left")
			end
			of:touched()
		end,
		key = function(e)
			local help = of.help
			if help and help:key(e) then return true end
			if command_key(ed, of, e) then of:touched() return true end
			if done and e.key == "enter" and not on.multiline and not e.again then finish("enter")
			elseif done and e.key == "escape" then finish("escape")
			elseif not type_key(on, e) then return false end
			local typed = e.text
			if typed then text_commands.typed(ed, of, typed) end
			of:touched()
			if help and typed then help:typed(typed) end
			return true
		end,
		inner = (of.comparison or of.folding) and function() return changes_said.of(ed, ed.width or 0) end or nil,
		cursor_at = (of.comparison or of.folding) and function(x, y) return ed:is_on_control(x, y) and "pointer" or nil end or nil,
		keeps = (of.code or of.help) and function(e)
			local help = of.help
			return help ~= nil and help:takes(e) or of.code ~= nil and e.key == "tab" and not e.ctrl and on.can_change
		end or nil,
		says = of.help and of.help:says() or nil,
		entered = (of.help or of.folding) and function(at)
			local help, is_new, fold = of.help, ed:point(at.in_x, at.in_y)
			if is_new then of:touched() end
			-- What is hidden has no place, so it is told of the end of the line above.
			if help and fold then help:hover(fold.from - (on:between(fold.from - 2, fold.from) == "\r\n" and 2 or 1), hidden_text(on, fold))
			elseif help then help:hover(ed:byte_under(at.in_x, at.in_y), nil) end
		end or nil,
		left = (of.help or of.folding) and function()
			local help = of.help
			if ed:point(nil, nil) then of:touched() end
			if help then help:hover(nil, nil) end
		end or nil,
		copy = function(cut)
			if cut and not on.can_change then return nil end
			local text, is_in_base = ed:selected_text()
			if text and cut and not is_in_base then
				on:put({ "" }, "delete")
				of:touched()
			end
			return text
		end,
		paste = function(text)
			on:paste(text)
			of:touched()
		end,
	}
end
--: is_function(M.edit, { FieldOptions }, { controls.Is })

return M
