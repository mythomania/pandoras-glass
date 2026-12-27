-- Key and pointer bindings, as data: which inputs run which command. Neither the code that defines a command nor the code that displays one refers to specific keys. Based on ~/git/interact, packages/keybinds, with
-- the features that windows need so far: no sequences or gamepads.
--
--   Binding: id: of the command. scope: where it applies, defined by the caller. keys: such as "ctrl+shift+z", with the modifiers in this order: ctrl, alt, shift, super; key names are those of
--     window.window. pointer: inputs named by the caller, such as "right:down" or "handle:drag"; they contain a colon, which no key does.
--     The key "character" stands for each that types one, except a space and with Ctrl, Alt or Super held. if_unused: only applies if neither what has the focus nor another binding has a use for the key. in_text: also applies while typing in a text, and takes precedence over the text
--     held: the command isn't run once but told when the key goes down and when it comes up (event.is_down), as for moving while it's held. Its repeats do nothing. It applies with Shift held too,
--     so that Shift can be bound as a held key of its own ("shift", "ctrl", "alt", "super")
--   Holding: the keys of held bindings that are down in one window. The caller keeps one, gives it with each key (event.holding, event.key, event.again), and says when a key came up
--   Command: run(event) -> whether it handled the input; if false, others get it. when(): whether it's currently available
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
--   bindings.release(holding, key): the key came up: each command that it holds is told (is_down false). key nil: all of them, as when the focus is lost or the window closes
--   bindings.of_press(press) -> the notation of a press on something, such as "mouse:double"
--   bindings.shown(bound, id, is_in_text) -> the key of the command as shown to users, or nil. is_in_text: while a text is typed; a key that belongs to the text then, such as Delete, isn't shown
local texts = require("unicode.texts")
local controls = require("ui.control")

local M = {}

--: Binding = { id = String, scope = String, keys = Optional(List(String)), pointer = Optional(List(String)), in_text = Optional(Boolean), if_unused = Optional(Boolean), held = Optional(Boolean) }
-- key: without modifiers, as the release names it. again: a repeat. is_down: only for a held binding.
--: Event = { x = Optional(Number), y = Optional(Number), is_held = Boolean, on = Optional(String), text = Optional(String), press = Optional(String), is_unused = Optional(Boolean),
--:     holding = Optional(Holding), key = Optional(String), again = Optional(Boolean), is_down = Optional(Boolean) }
--: Command = { run = Function({ Event }, { Boolean }), when = Optional(Function({}, { Boolean })) }
--: Holding = { down = Map(String, List(Command)) }
--: Commands = Map(String, Command)
-- by_press: by scope and input, in the order of the list. by_id: the keys of each command. in_text: whether they apply in a text. held: the ids of held bindings.
--: Bound = { by_press = Map(String, List(Binding)), by_id = Map(String, String), in_text = Map(String, Boolean), held = Set(String) }

-- A command that always handles its input.
function M.does(run)
	--: is(run, Function({}, {}))
	return { run = function()
		run()
		return true
	end }
end
--: is_function(M.does, { Function({}, {}) }, { Command })

function M.of_key(e)
	--: is(e, controls.Key)
	local key = e.key
	if not key then return nil end
	return (e.ctrl and "ctrl+" or "") .. (e.alt and "alt+" or "") .. (e.shift and "shift+" or "") .. (e.super and "super+" or "") .. key
end
--: is_function(M.of_key, { controls.Key }, { Optional(String) })

function M.of_press(p)
	--: is(p, controls.Press)
	return p.device .. (p.count == 2 and ":double" or ":click")
end
--: is_function(M.of_press, { controls.Press }, { String })

function M.of_text(e)
	--: is(e, controls.Key)
	local text = e.text
	if not text or text == "" or text == e.key or texts.first(text, 1) ~= text or text:find("^[%a%c ]$") then return nil end
	return (e.ctrl and "ctrl+" or "") .. (e.alt and "alt+" or "") .. (e.super and "super+" or "") .. text
end
--: is_function(M.of_text, { controls.Key }, { Optional(String) })

local HELD = { shift = true, ctrl = true, control = true, alt = true, altgraph = true, super = true, meta = true, os = true, capslock = true, caps_lock = true } --: is(HELD, Set(String))
function M.is_modifier(e)
	--: is(e, controls.Key)
	local key = e.key
	return not e.text and (not key or HELD[key] == true)
end
--: is_function(M.is_modifier, { controls.Key }, { Boolean })

function M.presses(e)
	--: is(e, controls.Key)
	local out, text = {}, e.text --: is(out, List(String))
	local by_key, by_text = M.of_key(e), M.of_text(e)
	if by_key then out[1] = by_key end
	if by_text then out[#out + 1] = by_text end
	if text and text:find("^[^%c ]") and not e.ctrl and not e.alt and not e.super then out[#out + 1] = "character" end
	return out
end
--: is_function(M.presses, { controls.Key }, { List(String) })

function M.bind(list, own, own_pointer)
	--: is(list, List(Binding))
	--: is(own, Map(String, List(String)))
	--: is(own_pointer, Optional(Map(String, List(String))))
	local by_press, by_id, in_text, held = {}, {}, {}, {}
	--: is(by_press, Map(String, List(Binding))); is(by_id, Map(String, String)); is(in_text, Map(String, Boolean)); is(held, Set(String))
	for _, given in ipairs(list) do
		local keys = own[given.id] or given.keys or {}
		local pointer = own_pointer and own_pointer[given.id] or given.pointer or {}
		local one = { id = given.id, scope = given.scope, keys = keys, pointer = pointer, in_text = given.in_text, if_unused = given.if_unused, held = given.held } --: is(one, Binding)
		if one.held then held[one.id] = true end
		if not by_id[one.id] and keys[1] then by_id[one.id], in_text[one.id] = keys[1], one.in_text == true end
		for _, presses in ipairs({ keys, pointer }) do
			for _, press in ipairs(presses) do
				local at = one.scope .. " " .. press
				local there = by_press[at] or {} --: is(there, List(Binding))
				there[#there + 1], by_press[at] = one, there
				if one.held and presses == keys and not press:find("shift+", 1, true) and press ~= "shift" then
					local with = by_press[one.scope .. " shift+" .. press] or {} --: is(with, List(Binding))
					with[#with + 1], by_press[one.scope .. " shift+" .. press] = one, with
				end
			end
		end
	end
	return { by_press = by_press, by_id = by_id, in_text = in_text, held = held }
end
--: is_function(M.bind, { List(Binding), Map(String, List(String)), Optional(Map(String, List(String))) }, { Bound })

function M.has(bound, id, scope, press)
	--: is(bound, Bound); is(id, String); is(scope, String); is(press, String)
	for _, one in ipairs(bound.by_press[scope .. " " .. press] or {}) do if one.id == id then return true end end
	return false
end
--: is_function(M.has, { Bound, String, String, String }, { Boolean })

function M.run(bound, commands, scope, press, is_in_text, event)
	--: is(bound, Bound)
	--: is(commands, Commands)
	--: is(scope, String)
	--: is(press, String)
	--: is(is_in_text, Boolean)
	--: is(event, Event)
	event.press = press
	for _, one in ipairs(bound.by_press[scope .. " " .. press] or {}) do
		if (not is_in_text or one.in_text) and (one.if_unused == true) == (event.is_unused == true) then
			local command = commands[one.id]
			local when = command and command.when
			if not one.held then
				if command and (not when or when()) and command.run(event) then return true end
			else
				local holding, key = event.holding, event.key
				if holding and key then
					local held = holding.down[key] or {} --: is(held, List(Command))
					local is_held = false
					for _, each in ipairs(held) do is_held = is_held or each == command end
					if is_held then return true end
					if command and not event.again and (not when or when()) then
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
--: is_function(M.run, { Bound, Commands, String, String, Boolean, Event }, { Boolean })

function M.holding() return { down = {} } end
--: is_function(M.holding, {}, { Holding })

function M.is_down(holding, key)
	--: is(holding, Holding); is(key, String)
	return holding.down[key] ~= nil
end
--: is_function(M.is_down, { Holding, String }, { Boolean })

function M.release(holding, key)
	--: is(holding, Holding); is(key, Optional(String))
	local keys = {} --: is(keys, List(String))
	if key then keys[1] = key else for one in pairs(holding.down) do keys[#keys + 1] = one end end
	for _, one in ipairs(keys) do
		local held = holding.down[one]
		holding.down[one] = nil
		for _, command in ipairs(held or {}) do command.run({ x = nil, y = nil, is_held = false, on = nil, key = one, is_down = false }) end
	end
end
--: is_function(M.release, { Holding, Optional(String) }, {})

-- As labeled on keyboards.
local NAMES = { ctrl = "Ctrl", alt = "Alt", shift = "Shift", super = "Super", escape = "Esc", enter = "Enter", delete = "Delete", space = "Space", menu = "Menu", up = "↑", down = "↓", left = "←", right = "→" }
--: is(NAMES, Map(String, String))

function M.shown(bound, id, is_in_text)
	--: is(bound, Bound)
	--: is(id, String)
	--: is(is_in_text, Optional(Boolean))
	local key, parts = bound.by_id[id], {}
	--: is(parts, List(String))
	if not key then return nil end
	-- What a text does with other keys, such as Ctrl+Z, is what the command does, too.
	if is_in_text and not bound.in_text[id] and not key:match("ctrl%+") and not key:match("alt%+") and not key:match("super%+") then return nil end
	-- The key itself can be +.
	local before, last = key:match("^(.*%+)(.+)$")
	for part in (before or ""):gmatch("[^+]+") do parts[#parts + 1] = NAMES[part] or texts.capital(part) end
	last = last or key
	parts[#parts + 1] = NAMES[last] or texts.capital(last)
	return table.concat(parts, "+")
end
--: is_function(M.shown, { Bound, String, Optional(Boolean) }, { Optional(String) })

return M
