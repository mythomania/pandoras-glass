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
local texts = require("unicode.text_operations")
local controls = require("ui.control")
local json = require("web.json")

local M = {}

--: Binding = {
--:   id = String, scope = String, keys = Optional(List(String)), pointer = Optional(List(String)), in_text = Optional(Boolean),
--:   if_unused = Optional(Boolean), is_active_while_pressed = Optional(Boolean), command_id = Optional(String),
--:   args = Optional(Map(String, json.Json)),
--: }
-- key: without modifiers, as the release names it. again: a repeat. is_down: only for a held binding. input: only for the key of a pointer input: that input.
--: Event = { x = Optional(Number), y = Optional(Number), is_button_pressed = Boolean, control_id = Optional(String), text = Optional(String), press = Optional(String), is_unused = Optional(Boolean),
--:     holding = Optional(Holding), key = Optional(String), is_repeat = Optional(Boolean), is_down = Optional(Boolean), input = Optional(String) }
--: Command = { run = Function({ Event }, { Boolean }), when = Optional(Function({}, { Boolean })) }
-- late: by key, what runs the press that waits for its release. replayed: the key whose press is run now, after its release.
--: Holding = { down = Map(String, List(Command)), late = Map(String, Function({}, {})), replayed = Optional(String) }
--: Keyed = { id = String, input = String }
--: Commands = Map(String, Command)
-- by_press: by scope and input, in the order of the list. by_id: the keys of each command. in_text: whether they apply in a text. held: the ids of held bindings, also of those that
-- hold a key for a pointer input. with_key: by scope and key, the pointer inputs that the key is held for.
--: Bound = {
--:   bindings_by_input = Map(String, List(Binding)), by_id = Map(String, String), in_text = Map(String, Boolean),
--:   active_while_pressed_command_ids = Set(String), with_key = Map(String, List(Keyed)),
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

function M.of_key(e)
	--: is(e, controls.Key)
	--: returns(Optional(String))
	local key = e.key_name
	if not key then return nil end
	return (e.is_ctrl_pressed and "ctrl+" or "") .. (e.is_alt_pressed and "alt+" or "") .. (e.is_shift_pressed and "shift+" or "") .. (e.is_super_pressed and "super+" or "") .. key
end

function M.of_press(p)
	--: is(p, controls.PressEvent)
	--: returns(String)
	return p.device .. ":" .. (p.is_ctrl_pressed and "ctrl+" or "") .. (p.is_shift_pressed and "shift+" or "") .. (p.press_count == 2 and "double" or "click")
end

function M.of_text(e)
	--: is(e, controls.Key)
	--: returns(Optional(String))
	local text = e.text
	if not text or text == "" or text == e.key_name or texts.first_characters(text, 1) ~= text or text:find("^[%a%c ]$") then return nil end
	return (e.is_ctrl_pressed and "ctrl+" or "") .. (e.is_alt_pressed and "alt+" or "") .. (e.is_super_pressed and "super+" or "") .. text
end

-- In the name of a pointer input, these are what the pointer event says of itself.
local WITH_POINTER = { ctrl = true, alt = true, shift = true, super = true } --: is(WITH_POINTER, Set(String))
local HELD = { shift = true, ctrl = true, control = true, alt = true, altgraph = true, super = true, meta = true, os = true, capslock = true, caps_lock = true } --: is(HELD, Set(String))
function M.is_modifier(e)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local key = e.key_name
	return not e.text and (not key or HELD[key] == true)
end

function M.presses(e)
	--: is(e, controls.Key)
	--: returns(List(String))
	local out, text = {}, e.text --: is(out, List(String))
	local by_key, by_text = M.of_key(e), M.of_text(e)
	if by_key then out[1] = by_key end
	if by_text then out[#out + 1] = by_text end
	if text and text:find("^[^%c ]") and not e.is_ctrl_pressed and not e.is_alt_pressed and not e.is_super_pressed then out[#out + 1] = "character" end
	return out
end

local EDITS = { enter = true, backspace = true, delete = true, tab = true, left = true, right = true, up = true, down = true, home = true, ["end"] = true, pageup = true, pagedown = true, space = true } --: is(EDITS, Set(String))
local function is_for_text(key)
	--: is(key, String)
	--: returns(Boolean, Boolean)
	if key:find("ctrl+", 1, true) or key:find("alt+", 1, true) or key:find("super+", 1, true) then return false, false end
	local last = key:match("^shift%+(.+)$") or key
	local types = last == "space" or texts.first_characters(last, 1) == last
	return types, types or EDITS[last] == true
end

function M.bind(list, own, own_pointer)
	--: is(list, List(Binding))
	--: is(own, Map(String, List(String)))
	--: is(own_pointer, Optional(Map(String, List(String))))
	--: returns(Bound)
	local by_press, by_id, in_text, held, with_key = {}, {}, {}, {}, {}
	--: is(by_press, Map(String, List(Binding))); is(by_id, Map(String, String)); is(in_text, Map(String, Boolean)); is(held, Set(String))
	--: is(with_key, Map(String, List(Keyed)))
	for _, binding in ipairs(list) do
		local keys = own[binding.id] or binding.keys or {}
		local pointer = own_pointer and own_pointer[binding.id] or binding.pointer or {}
		local one = { id = binding.id, scope = binding.scope, keys = keys, pointer = pointer, in_text = binding.in_text, if_unused = binding.if_unused, is_active_while_pressed = binding.is_active_while_pressed, command_id = binding.command_id, args = binding.args } --: is(one, Binding)
		local outside = { id = binding.id, scope = binding.scope, keys = keys, pointer = pointer, in_text = false, if_unused = binding.if_unused, is_active_while_pressed = binding.is_active_while_pressed, command_id = binding.command_id, args = binding.args } --: is(outside, Binding)
		if one.is_active_while_pressed then held[one.id] = true end
		if not by_id[one.id] and keys[1] then by_id[one.id], in_text[one.id] = keys[1], one.in_text == true end
		for _, presses in ipairs({ keys, pointer }) do
			for _, press in ipairs(presses) do
				local at = one.scope .. " " .. press
				local bindings = by_press[at] or {} --: is(bindings, List(Binding))
				local types, edits = is_for_text(press)
				-- The search field's own commands can be put on Tab and the like.
				local is_outside = presses == keys and own[one.id] ~= nil and one.scope ~= "text" and (types or edits and one.scope ~= "palette")
				bindings[#bindings + 1], by_press[at] = is_outside and outside or one, bindings
				if one.is_active_while_pressed and presses == keys and not press:find("shift+", 1, true) and press ~= "shift" then
					local with = by_press[one.scope .. " shift+" .. press] or {} --: is(with, List(Binding))
					with[#with + 1], by_press[one.scope .. " shift+" .. press] = one, with
				end
				local before = presses == pointer and press:match("^[^:]*:(.*)%+[^+]+$") or nil
				for key in (before or ""):gmatch("[^+]+") do
					if not WITH_POINTER[key] then
						local inputs = with_key[one.scope .. " " .. key] or {} --: is(inputs, List(Keyed))
						inputs[#inputs + 1], with_key[one.scope .. " " .. key], held[one.id] = { id = one.id, input = press }, inputs, true
					end
				end
			end
		end
	end
		return { bindings_by_input = by_press, by_id = by_id, in_text = in_text, active_while_pressed_command_ids = held, with_key = with_key }
end

function M.is_bound(bound, id, scope, press)
	--: is(bound, Bound); is(id, String); is(scope, String); is(press, String)
	--: returns(Boolean)
	for _, binding in ipairs(bound.bindings_by_input[scope .. " " .. press] or {}) do if binding.id == id then return true end end
	return false
end

function M.run(bound, commands, scope, press, is_in_text, event)
	--: is(bound, Bound)
	--: is(commands, Commands)
	--: is(scope, String)
	--: is(press, String)
	--: is(is_in_text, Boolean)
	--: is(event, Event)
	--: returns(Boolean)
	event.press = press
	local held_in, pressed = event.holding, event.key
	-- The key of a pointer input: whoever has a use for it holds it, and the press waits.
	local inputs = pressed == press and not is_in_text and event.is_unused ~= true and bound.with_key[scope .. " " .. press] or nil
	if held_in and pressed and inputs and held_in.replayed ~= pressed then
		if held_in.late[pressed] then return true end
		local held, is_taken = held_in.down[pressed] or {}, false --: is(held, List(Command))
		for _, one in ipairs(event.is_repeat and {} or inputs) do
			local command = commands[one.id]
			local when = command and command.when
			if command and (not when or when()) and command.run({ x = nil, y = nil, is_button_pressed = false, control_id = nil, press = press, holding = held_in, key = pressed, is_down = true, input = one.input }) then
				held[#held + 1], is_taken = command, true
			end
		end
		if is_taken then
			held_in.down[pressed], held_in.late[pressed] = held, function() M.run(bound, commands, scope, press, is_in_text, event) end
			return true
		end
	end
	for _, binding in ipairs(bound.bindings_by_input[scope .. " " .. press] or {}) do
		if (not is_in_text or binding.in_text) and (binding.if_unused == true) == (event.is_unused == true) then
			local command = commands[binding.id]
			local when = command and command.when
			if not binding.is_active_while_pressed then
				if command and (not when or when()) and command.run(event) then return true end
			-- A press that is run after its release holds nothing.
			elseif not held_in or held_in.replayed ~= pressed then
				local holding, key = event.holding, event.key
				if holding and key then
					local held = holding.down[key] or {} --: is(held, List(Command))
					local is_held = false
					for _, each in ipairs(held) do is_held = is_held or each == command end
					if is_held then return true end
					if command and not event.is_repeat and (not when or when()) then
						event.is_down = true
						local took = command.run(event)
						event.is_down = nil
						if took then
							held[#held + 1], holding.down[key] = command, held
							return true
						end
					end
				end
			end
		end
	end
	return false
end

function M.holding()
	--: returns(Holding)
	return { down = {}, late = {}, replayed = nil }
end

function M.is_down(holding, key)
	--: is(holding, Holding); is(key, String)
	--: returns(Boolean)
	return holding.down[key] ~= nil
end

function M.release(holding, key)
	--: is(holding, Holding); is(key, Optional(String))
	--: returns()
	local keys = {} --: is(keys, List(String))
	if key then keys[1] = key else for one in pairs(holding.down) do keys[#keys + 1] = one end end
	for _, one in ipairs(keys) do
		local commands, late = holding.down[one], holding.late[one]
		holding.down[one], holding.late[one] = nil, nil
		local is_used = false
		for _, command in ipairs(commands or {}) do is_used = command.run({ x = nil, y = nil, is_button_pressed = false, control_id = nil, key = one, is_down = false }) or is_used end
		if late and key and not is_used then
			holding.replayed = one
			late()
			holding.replayed = nil
		end
	end
end

-- As labeled on keyboards. A key without a name here is shown in capitals, which is right for letters and F keys only.
local NAMES = { ctrl = "Ctrl", alt = "Alt", shift = "Shift", super = "Super", escape = "Esc", enter = "Enter", delete = "Delete", space = "Space", menu = "Menu", up = "↑", down = "↓", left = "←", right = "→",
	page_up = "Page Up", page_down = "Page Down", home = "Home", ["end"] = "End", tab = "Tab", backspace = "Backspace" }
--: is(NAMES, Map(String, String))

function M.get_key_label(key)
	--: is(key, String)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	-- The key itself can be +.
	local before, last = key:match("^(.*%+)(.+)$")
	for part in (before or ""):gmatch("[^+]+") do parts[#parts + 1] = NAMES[part] or texts.capital(part) end
	last = last or key
	parts[#parts + 1] = NAMES[last] or texts.capital(last)
	return table.concat(parts, "+")
end

function M.find_command_key_label(bound, id, is_in_text)
	--: is(bound, Bound)
	--: is(id, String)
	--: is(is_in_text, Optional(Boolean))
	--: returns(Optional(String))
	local key = bound.by_id[id]
	if not key then return nil end
	-- What a text does with other keys, such as Ctrl+Z, is what the command does, too.
	if is_in_text and not bound.in_text[id] and not key:match("ctrl%+") and not key:match("alt%+") and not key:match("super%+") then return nil end
	return M.get_key_label(key)
end

return M
