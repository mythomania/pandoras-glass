-- What the keys and the pointer do, as data: which presses run which command. Neither whoever has a command nor whoever shows one names a press. After ~/git/interact, packages/keybinds, with
-- what a window needs of it so far: no releases, holds, sequences or gamepads.
--
--   Binding: id: of the command. scope: where it holds, a word of whoever asks. keys: such as "ctrl+shift+z", with the modifiers in this order: ctrl, alt, shift, super; the names are those of
--     window.window's keys. pointer: words of whoever asks, such as "right:down" or "handle:drag", with a colon, as no key has one. in_text: also while a text is being typed, before the text gets the key
--   Command: run(event) -> whether it took the press; false leaves it to others. when(): whether it can be done now
--   Event: where the pointer is in the window, in logical pixels, and whether its button is still down; nil for both: it was a key. on: which control it was
--
--   bindings.of_key(key) -> how that key is written here, or nil
--   bindings.run(list, commands, scope, press, is_in_text, event) -> whether a command took it. press: a key as written, or a word for the pointer
--   bindings.shown(list, id) -> how to call the command by a key, for people, or nil
--   bindings.with(list, own) -> list: own: a person's, by id: the keys that hold instead
local controls = require("ui.control")

local M = {}

--: Binding = { id = String, scope = String, keys = Optional(List(String)), pointer = Optional(List(String)), in_text = Optional(Boolean) }
--: Event = { x = Optional(Number), y = Optional(Number), is_held = Boolean, on = Optional(String) }
--: Command = { run = Function({ Event }, { Boolean }), when = Optional(Function({}, { Boolean })) }
--: Commands = Map(String, Command)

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

local function has(all, one)
	--: is(all, Optional(List(String)))
	--: is(one, String)
	for _, each in ipairs(all or {}) do if each == one then return true end end
	return false
end
--: is_function(has, { Optional(List(String)), String }, { Boolean })

function M.run(list, commands, scope, press, is_in_text, event)
	--: is(list, List(Binding))
	--: is(commands, Commands)
	--: is(scope, String)
	--: is(press, String)
	--: is(is_in_text, Boolean)
	--: is(event, Event)
	for _, one in ipairs(list) do
		if one.scope == scope and (not is_in_text or one.in_text) and (has(one.keys, press) or has(one.pointer, press)) then
			local command = commands[one.id]
			local when = command and command.when
			if command and (not when or when()) and command.run(event) then return true end
		end
	end
	return false
end
--: is_function(M.run, { List(Binding), Commands, String, String, Boolean, Event }, { Boolean })

-- As keyboards have them.
local NAMES = { ctrl = "Ctrl", alt = "Alt", shift = "Shift", super = "Super", escape = "Esc", enter = "Enter", delete = "Delete", space = "Space", menu = "Menu", up = "↑", down = "↓", left = "←", right = "→" }
--: is(NAMES, Map(String, String))

function M.shown(list, id)
	--: is(list, List(Binding))
	--: is(id, String)
	for _, one in ipairs(list) do
		local key = one.id == id and one.keys and one.keys[1]
		if key then
			local parts = {} --: is(parts, List(String))
			for part in key:gmatch("[^+]+") do parts[#parts + 1] = NAMES[part] or part:upper() end
			return table.concat(parts, "+")
		end
	end
	return nil
end
--: is_function(M.shown, { List(Binding), String }, { Optional(String) })

function M.with(list, own)
	--: is(list, List(Binding))
	--: is(own, Map(String, List(String)))
	local out = {} --: is(out, List(Binding))
	for i, one in ipairs(list) do
		out[i] = own[one.id] and { id = one.id, scope = one.scope, keys = own[one.id], pointer = one.pointer, in_text = one.in_text } or one
	end
	return out
end
--: is_function(M.with, { List(Binding), Map(String, List(String)) }, { List(Binding) })

return M
