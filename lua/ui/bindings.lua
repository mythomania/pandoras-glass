-- What the keys and the pointer do, as data: which presses run which command. Neither whoever has a command nor whoever shows one names a press. After ~/git/interact, packages/keybinds, with
-- what a window needs of it so far: no releases, holds, sequences or gamepads.
--
--   Binding: id: of the command. scope: where it holds, a word of whoever asks. keys: such as "ctrl+shift+z", with the modifiers in this order: ctrl, alt, shift, super; the names are those of
--     window.window's keys. pointer: words of whoever asks, such as "right:down" or "handle:drag", with a colon, as no key has one. in_text: also while a text is being typed, before the text gets the key
--   Command: run(event) -> whether it took the press; false leaves it to others. when(): whether it can be done now
--   Event: where the pointer is in the window, in logical pixels, and whether its button is still down; nil for both: it was a key. on: which control it was
--
--   bindings.of_key(key) -> how that key is written here, or nil
--   bindings.of_text(key) -> how it's written by the character that it types, without Shift, if that is another one: "ctrl++" for Ctrl+Shift+1 where that types +. Or nil. For letters there is none, as
--     Shift is a part of what is bound there. It is looked up after what of_key gives
--   bindings.bind(list, own) -> bound, in which a press is looked up. own: a person's, by id: the keys that hold instead
--   bindings.run(bound, commands, scope, press, is_in_text, event) -> whether a command took it. press: a key as written, or a word for the pointer
--   bindings.has(bound, id, scope, press): whether that press is one of that command's
--   bindings.of_press(press) -> how a press on something is written, such as "mouse:double"
--   bindings.shown(bound, id) -> how to call the command by a key, for people, or nil
local texts = require("unicode.texts")
local controls = require("ui.control")

local M = {}

--: Binding = { id = String, scope = String, keys = Optional(List(String)), pointer = Optional(List(String)), in_text = Optional(Boolean) }
--: Event = { x = Optional(Number), y = Optional(Number), is_held = Boolean, on = Optional(String) }
--: Command = { run = Function({ Event }, { Boolean }), when = Optional(Function({}, { Boolean })) }
--: Commands = Map(String, Command)
-- by_press: by scope and press, in the order of the list. by_id: the keys of each.
--: Bound = { by_press = Map(String, List(Binding)), by_id = Map(String, String) }

-- For one that always takes it.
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

function M.bind(list, own)
	--: is(list, List(Binding))
	--: is(own, Map(String, List(String)))
	local by_press, by_id = {}, {}
	--: is(by_press, Map(String, List(Binding))); is(by_id, Map(String, String))
	for _, given in ipairs(list) do
		local keys = own[given.id] or given.keys or {}
		local one = { id = given.id, scope = given.scope, keys = keys, pointer = given.pointer, in_text = given.in_text } --: is(one, Binding)
		by_id[one.id] = by_id[one.id] or keys[1]
		for _, presses in ipairs({ keys, given.pointer or {} }) do
			for _, press in ipairs(presses) do
				local at = one.scope .. " " .. press
				local there = by_press[at] or {} --: is(there, List(Binding))
				there[#there + 1], by_press[at] = one, there
			end
		end
	end
	return { by_press = by_press, by_id = by_id }
end
--: is_function(M.bind, { List(Binding), Map(String, List(String)) }, { Bound })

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
	for _, one in ipairs(bound.by_press[scope .. " " .. press] or {}) do
		if not is_in_text or one.in_text then
			local command = commands[one.id]
			local when = command and command.when
			if command and (not when or when()) and command.run(event) then return true end
		end
	end
	return false
end
--: is_function(M.run, { Bound, Commands, String, String, Boolean, Event }, { Boolean })

-- As keyboards have them.
local NAMES = { ctrl = "Ctrl", alt = "Alt", shift = "Shift", super = "Super", escape = "Esc", enter = "Enter", delete = "Delete", space = "Space", menu = "Menu", up = "↑", down = "↓", left = "←", right = "→" }
--: is(NAMES, Map(String, String))

function M.shown(bound, id)
	--: is(bound, Bound)
	--: is(id, String)
	local key, parts = bound.by_id[id], {}
	--: is(parts, List(String))
	if not key then return nil end
	-- The key itself can be +.
	local before, last = key:match("^(.*%+)(.+)$")
	for part in (before or ""):gmatch("[^+]+") do parts[#parts + 1] = NAMES[part] or texts.capital(part) end
	last = last or key
	parts[#parts + 1] = NAMES[last] or texts.capital(last)
	return table.concat(parts, "+")
end
--: is_function(M.shown, { Bound, String }, { Optional(String) })

return M
