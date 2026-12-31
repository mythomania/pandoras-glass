-- Key and pointer bindings, as data: which inputs run which command. Neither the code that defines a command nor the code that displays one refers to specific keys. Based on ~/git/interact, packages/keybinds, with
-- the features that windows need so far: no sequences or gamepads.
--
--   Binding: id: of the command. scope: where it applies, defined by the caller. keys: such as "ctrl+shift+z", with the modifiers in this order: ctrl, alt, shift, super; key names are those of
--     window.window. pointer: inputs named by the caller, such as "right:down" or "handle:drag"; they contain a colon, which no key does.
--     runs, args: the binding runs the command with this id, with these arguments, which the caller gives it; nil: its own, without any
--     The key "character" stands for each that types one, except a space and with Ctrl, Alt or Super held. if_unused: only applies if neither what has the focus nor another binding has a use for the key. in_text: also applies while typing in a text, and takes precedence over the text
--     held: the command isn't run once but told when the key goes down and when it comes up (event.is_down), as for moving while it's held. Its repeats do nothing. It applies with Shift held too,
--     so that Shift can be bound as a held key of its own ("shift", "ctrl", "alt", "super")
--     A pointer input can name a key that is held for it, after the colon and before what the pointer does: "content:space+drag". In its scope the binding is then a held one of that key
--     (event.input says for which input), and whoever makes the names of pointer inputs puts the key in while a command holds it. What the key is bound to otherwise waits while it's held:
--     it runs when the key comes up, and not at all if a command says at the release that it used the hold, or if the focus was lost. If no command takes the hold, the key is as without it.
--     Ctrl, Alt, Shift and Super in such a name aren't held keys: pointer events say themselves whether they're down. A part that is no key's name, such as a button, is never pressed
--   Holding: the keys of held bindings that are down in one window. The caller keeps one, gives it with each key (event.holding, event.key, event.again), and says when a key came up
--   Command: run(event) -> whether it handled the input; if false, others get it. when(): whether it's currently available. For a held one: at is_down true, whether it has a use for the
--     key, and only then it's told the release; at is_down false, whether it used the hold, which only matters to what waited for the key
--   Event: the position of the pointer in the window, in logical pixels, and whether its button is still down; both are nil for keys. on: the control. text: what the key types. press: what was bound, set by run
--     is_unused: nobody else had a use for the key: only the bindings with if_unused are asked
--
--   bindings.of_key(key) -> the key in this notation, or nil
--   bindings.of_text(key) -> the key by the character it types, without Shift, or nil if that isn't different: "ctrl++" for Ctrl+Shift+1 where that types +. nil for letters, since bindings for those
--     include Shift. Look it up after of_key
--   bindings.presses(key) -> all that it can be bound as, in the order in which they are to be tried. bindings.is_modifier(key): it's only held for others
--   bindings.bind(list, own, own_pointer) -> bound, for lookups. own: the user's keys, by id, which replace the defaults; none if the list is empty. own_pointer: the same for pointer inputs, or nil
--   bindings.run(bound, commands, scope, press, is_in_text, event) -> whether a command handled it. press: a key in this notation, or a pointer input
--   bindings.has(bound, id, scope, press): whether this input is bound to this command
--   bindings.holding() -> a Holding. bindings.is_down(holding, key): whether a held binding has this key now
--   bindings.release(holding, key): the key came up: each command that it holds is told (is_down false), and then the press that waited for it is run, unless one of them used the hold.
--     key nil: all of them, as when the focus is lost or the window closes; no press is run then
--   bindings.of_press(press) -> the notation of a press on something, such as "mouse:double" or "mouse:ctrl+double"
--   A key of the user's that types or edits doesn't apply in a text, also if the default keys of its command do
--   bindings.name_of(key) -> a key of this notation as shown to users: "Ctrl+Shift+Z"
--   bindings.shown(bound, id, is_in_text) -> the key of the command as shown to users, or nil. is_in_text: while a text is typed; a key that belongs to the text then, such as Delete, isn't shown
local text_operations = require("unicode.text_operations")
local controls = require("ui.control")
local json = require("web.json")

local M = {}

--: Binding = {
--:   id = String, scope = String, key_inputs = Optional(List(String)), pointer_inputs = Optional(List(String)), applies_in_text = Optional(Boolean),
--:   is_fallback = Optional(Boolean), is_active_while_pressed = Optional(Boolean), command_id = Optional(String),
--:   arguments = Optional(Map(String, json.Json)),
--: }
-- key: without modifiers, as the release names it. again: a repeat. is_down: only for a held binding. input: only for the key of a pointer input: that input.
--: CommandEvent = { pointer_x = Optional(Number), pointer_y = Optional(Number), is_button_pressed = Boolean, control_id = Optional(String), text = Optional(String), input = Optional(String), is_fallback_pass = Optional(Boolean),
--:     held_keys = Optional(HeldKeys), key_name = Optional(String), is_repeat = Optional(Boolean), is_down = Optional(Boolean), pointer_input = Optional(String) }
--: Command = { run = Function({ CommandEvent }, { Boolean }), is_available = Optional(Function({}, { Boolean })) }
-- late: by key, what runs the press that waits for its release. replayed: the key whose press is run now, after its release.
--: HeldKeys = { commands_by_key = Map(String, List(Command)), deferred_presses = Map(String, Function({}, {})), replayed_key = Optional(String) }
--: PointerInputBinding = { command_id = String, pointer_input = String }
--: Commands = Map(String, Command)
-- by_press: by scope and input, in the order of the list. by_id: the keys of each command. in_text: whether they apply in a text. held: the ids of held bindings, also of those that
-- hold a key for a pointer input. with_key: by scope and key, the pointer inputs that the key is held for.
--: BindingIndex = {
--:   bindings_by_input = Map(String, List(Binding)), first_key_by_command_id = Map(String, String), applies_in_text_by_command_id = Map(String, Boolean),
--:   active_while_pressed_command_ids = Set(String), pointer_inputs_by_key = Map(String, List(PointerInputBinding)),
--: }

-- A command that always handles its input.
function M.command_from_function(run)
	--: is(run, Function({}, {}))
	--: returns(Command)
	return { run = function()
		run()
		return true
	end }
end

function M.input_from_key_event(key_event)
	--: is(key_event, controls.Key)
	--: returns(Optional(String))
	local key = key_event.key_name
	if not key then return nil end
	return (key_event.is_ctrl_pressed and "ctrl+" or "") .. (key_event.is_alt_pressed and "alt+" or "") .. (key_event.is_shift_pressed and "shift+" or "") .. (key_event.is_super_pressed and "super+" or "") .. key
end

function M.input_from_press_event(press_event)
	--: is(press_event, controls.PressEvent)
	--: returns(String)
	return press_event.device .. ":" .. (press_event.is_ctrl_pressed and "ctrl+" or "") .. (press_event.is_shift_pressed and "shift+" or "") .. (press_event.press_count == 2 and "double" or "click")
end

function M.input_from_typed_character(key_event)
	--: is(key_event, controls.Key)
	--: returns(Optional(String))
	local text = key_event.text
	if not text or text == "" or text == key_event.key_name or text_operations.first_characters(text, 1) ~= text or text:find("^[%a%c ]$") then return nil end
	return (key_event.is_ctrl_pressed and "ctrl+" or "") .. (key_event.is_alt_pressed and "alt+" or "") .. (key_event.is_super_pressed and "super+" or "") .. text
end

-- In the name of a pointer input, these are what the pointer event says of itself.
local POINTER_MODIFIERS = { ctrl = true, alt = true, shift = true, super = true } --: is(POINTER_MODIFIERS, Set(String))
local MODIFIER_KEYS = { shift = true, ctrl = true, control = true, alt = true, altgraph = true, super = true, meta = true, os = true, capslock = true, caps_lock = true } --: is(MODIFIER_KEYS, Set(String))
function M.is_modifier(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	local key = key_event.key_name
	return not key_event.text and (not key or MODIFIER_KEYS[key] == true)
end

function M.list_inputs_from_key_event(key_event)
	--: is(key_event, controls.Key)
	--: returns(List(String))
	local out, text = {}, key_event.text --: is(out, List(String))
	local by_key, by_text = M.input_from_key_event(key_event), M.input_from_typed_character(key_event)
	if by_key then out[1] = by_key end
	if by_text then out[#out + 1] = by_text end
	if text and text:find("^[^%c ]") and not key_event.is_ctrl_pressed and not key_event.is_alt_pressed and not key_event.is_super_pressed then out[#out + 1] = "character" end
	return out
end

local EDITING_KEYS = { enter = true, backspace = true, delete = true, tab = true, left = true, right = true, up = true, down = true, home = true, ["end"] = true, pageup = true, pagedown = true, space = true } --: is(EDITING_KEYS, Set(String))
local function get_text_key_use(key)
	--: is(key, String)
	--: returns(Boolean, Boolean)
	if key:find("ctrl+", 1, true) or key:find("alt+", 1, true) or key:find("super+", 1, true) then return false, false end
	local last = key:match("^shift%+(.+)$") or key
	local types = last == "space" or text_operations.first_characters(last, 1) == last
	return types, types or EDITING_KEYS[last] == true
end

function M.create_binding_index(list, user_keys, user_pointer_inputs)
	--: is(list, List(Binding))
	--: is(user_keys, Map(String, List(String)))
	--: is(user_pointer_inputs, Optional(Map(String, List(String))))
	--: returns(BindingIndex)
	local by_press, by_id, in_text, active_while_pressed_command_ids, with_key = {}, {}, {}, {}, {}
	--: is(by_press, Map(String, List(Binding))); is(by_id, Map(String, String)); is(in_text, Map(String, Boolean)); is(active_while_pressed_command_ids, Set(String))
	--: is(with_key, Map(String, List(PointerInputBinding)))
	for _, binding in ipairs(list) do
		local keys = user_keys[binding.id] or binding.key_inputs or {}
		local pointer = user_pointer_inputs and user_pointer_inputs[binding.id] or binding.pointer_inputs or {}
		local one = { id = binding.id, scope = binding.scope, key_inputs = keys, pointer_inputs = pointer, applies_in_text = binding.applies_in_text, is_fallback = binding.is_fallback, is_active_while_pressed = binding.is_active_while_pressed, command_id = binding.command_id, arguments = binding.arguments } --: is(one, Binding)
		local outside = { id = binding.id, scope = binding.scope, key_inputs = keys, pointer_inputs = pointer, applies_in_text = false, is_fallback = binding.is_fallback, is_active_while_pressed = binding.is_active_while_pressed, command_id = binding.command_id, arguments = binding.arguments } --: is(outside, Binding)
		if one.is_active_while_pressed then active_while_pressed_command_ids[one.id] = true end
		if not by_id[one.id] and keys[1] then by_id[one.id], in_text[one.id] = keys[1], one.applies_in_text == true end
		for _, presses in ipairs({ keys, pointer }) do
			for _, press in ipairs(presses) do
				local at = one.scope .. " " .. press
				local bindings = by_press[at] or {} --: is(bindings, List(Binding))
				local types, edits = get_text_key_use(press)
				-- The search field's own commands can be put on Tab and the like.
				local is_outside = presses == keys and user_keys[one.id] ~= nil and one.scope ~= "text" and (types or edits and one.scope ~= "palette")
				bindings[#bindings + 1], by_press[at] = is_outside and outside or one, bindings
				if one.is_active_while_pressed and presses == keys and not press:find("shift+", 1, true) and press ~= "shift" then
					local with = by_press[one.scope .. " shift+" .. press] or {} --: is(with, List(Binding))
					with[#with + 1], by_press[one.scope .. " shift+" .. press] = one, with
				end
				local before = presses == pointer and press:match("^[^:]*:(.*)%+[^+]+$") or nil
				for key in (before or ""):gmatch("[^+]+") do
					if not POINTER_MODIFIERS[key] then
						local inputs = with_key[one.scope .. " " .. key] or {} --: is(inputs, List(PointerInputBinding))
						inputs[#inputs + 1], with_key[one.scope .. " " .. key], active_while_pressed_command_ids[one.id] = { command_id = one.id, pointer_input = press }, inputs, true
					end
				end
			end
		end
	end
		return { bindings_by_input = by_press, first_key_by_command_id = by_id, applies_in_text_by_command_id = in_text, active_while_pressed_command_ids = active_while_pressed_command_ids, pointer_inputs_by_key = with_key }
end

function M.is_bound(binding_index, command_id, scope, input)
	--: is(binding_index, BindingIndex); is(command_id, String); is(scope, String); is(input, String)
	--: returns(Boolean)
	for _, binding in ipairs(binding_index.bindings_by_input[scope .. " " .. input] or {}) do if binding.id == command_id then return true end end
	return false
end

function M.run_bound_command(bound, commands, scope, press, is_in_text, event)
	--: is(bound, BindingIndex)
	--: is(commands, Commands)
	--: is(scope, String)
	--: is(press, String)
	--: is(is_in_text, Boolean)
	--: is(event, CommandEvent)
	--: returns(Boolean)
	event.input = press
	local held_in, pressed = event.held_keys, event.key_name
	-- The key of a pointer input: whoever has a use for it holds it, and the press waits.
	local inputs = pressed == press and not is_in_text and event.is_fallback_pass ~= true and bound.pointer_inputs_by_key[scope .. " " .. press] or nil
	if held_in and pressed and inputs and held_in.replayed_key ~= pressed then
		if held_in.deferred_presses[pressed] then return true end
		local held, is_taken = held_in.commands_by_key[pressed] or {}, false --: is(held, List(Command))
		for _, one in ipairs(event.is_repeat and {} or inputs) do
			local command = commands[one.command_id]
			local when = command and command.is_available
			if command and (not when or when()) and command.run({ pointer_x = nil, pointer_y = nil, is_button_pressed = false, control_id = nil, input = press, held_keys = held_in, key_name = pressed, is_down = true, pointer_input = one.pointer_input }) then
				held[#held + 1], is_taken = command, true
			end
		end
		if is_taken then
			held_in.commands_by_key[pressed], held_in.deferred_presses[pressed] = held, function() M.run_bound_command(bound, commands, scope, press, is_in_text, event) end
			return true
		end
	end
	for _, binding in ipairs(bound.bindings_by_input[scope .. " " .. press] or {}) do
		if (not is_in_text or binding.applies_in_text) and (binding.is_fallback == true) == (event.is_fallback_pass == true) then
			local command = commands[binding.id]
			local when = command and command.is_available
			if not binding.is_active_while_pressed then
				if command and (not when or when()) and command.run(event) then return true end
			-- A press that is run after its release holds nothing.
			elseif not held_in or held_in.replayed_key ~= pressed then
				local holding, key = event.held_keys, event.key_name
				if holding and key then
					local held = holding.commands_by_key[key] or {} --: is(held, List(Command))
					local is_held = false
					for _, each in ipairs(held) do is_held = is_held or each == command end
					if is_held then return true end
					if command and not event.is_repeat and (not when or when()) then
						event.is_down = true
						local took = command.run(event)
						event.is_down = nil
						if took then
							held[#held + 1], holding.commands_by_key[key] = command, held
							return true
						end
					end
				end
			end
		end
	end
	return false
end

function M.create_held_keys()
	--: returns(HeldKeys)
	return { commands_by_key = {}, deferred_presses = {}, replayed_key = nil }
end

function M.is_key_held(held_keys, key_name)
	--: is(held_keys, HeldKeys); is(key_name, String)
	--: returns(Boolean)
	return held_keys.commands_by_key[key_name] ~= nil
end

function M.release_keys(held_keys, key_name)
	--: is(held_keys, HeldKeys); is(key_name, Optional(String))
	--: returns()
	local keys = {} --: is(keys, List(String))
	if key_name then keys[1] = key_name else for one in pairs(held_keys.commands_by_key) do keys[#keys + 1] = one end end
	for _, one in ipairs(keys) do
		local commands, late = held_keys.commands_by_key[one], held_keys.deferred_presses[one]
		held_keys.commands_by_key[one], held_keys.deferred_presses[one] = nil, nil
		local is_used = false
		for _, command in ipairs(commands or {}) do is_used = command.run({ pointer_x = nil, pointer_y = nil, is_button_pressed = false, control_id = nil, key_name = one, is_down = false }) or is_used end
		if late and key_name and not is_used then
			held_keys.replayed_key = one
			late()
			held_keys.replayed_key = nil
		end
	end
end

-- As labeled on keyboards. A key without a name here is shown in capitals, which is right for letters and F keys only.
local KEY_LABELS = { ctrl = "Ctrl", alt = "Alt", shift = "Shift", super = "Super", escape = "Esc", enter = "Enter", delete = "Delete", space = "Space", menu = "Menu", up = "↑", down = "↓", left = "←", right = "→",
	page_up = "Page Up", page_down = "Page Down", home = "Home", ["end"] = "End", tab = "Tab", backspace = "Backspace" }
--: is(KEY_LABELS, Map(String, String))

function M.get_key_label(key)
	--: is(key, String)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	-- The key itself can be +.
	local before, last = key:match("^(.*%+)(.+)$")
	for part in (before or ""):gmatch("[^+]+") do parts[#parts + 1] = KEY_LABELS[part] or text_operations.capital(part) end
	last = last or key
	parts[#parts + 1] = KEY_LABELS[last] or text_operations.capital(last)
	return table.concat(parts, "+")
end

function M.find_command_key_label(binding_index, command_id, is_in_text)
	--: is(binding_index, BindingIndex)
	--: is(command_id, String)
	--: is(is_in_text, Optional(Boolean))
	--: returns(Optional(String))
	local key = binding_index.first_key_by_command_id[command_id]
	if not key then return nil end
	-- What a text does with other keys, such as Ctrl+Z, is what the command does, too.
	if is_in_text and not binding_index.applies_in_text_by_command_id[command_id] and not key:match("ctrl%+") and not key:match("alt%+") and not key:match("super%+") then return nil end
	return M.get_key_label(key)
end

return M
