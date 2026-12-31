-- Keyboard input: keymap, modifier state, compose and a window's `key`
-- events (see window.window).
--
--   keyboard.from_text(keymap_text, load_compose) -> kb, or nil and why
--     (wl_keyboard.keymap); load_compose() -> input.compose table or nil,
--     called on the first press
--   kb:set_state(depressed, latched, locked, group) (wl_keyboard.modifiers)
--   kb:press(keycode) -> event or nil: { key, text, shift, ctrl, alt, super,
--     keysym } (keysym before compose); nil when the press does nothing
--     (no keysym, a modifier, or a key taken into or canceling a
--     compose/dead-key sequence)
--   kb:repeats(keycode) -> boolean
--   kb:keysym(keycode) -> keysym (0 when none) and kb:mods_mask() -> the
--     effective real modifiers, for forwarding a key to an input method
--   kb:modifiers() -> shift, ctrl, alt, super
--   kb:keysym_event(keysym, state) -> event or nil: the event for a keysym
--     with X-style real modifiers (an input method's forwarded key), with
--     no keycode and no compose
--
-- Keycodes are the keymap's own (evdev + 8). Dead keys compose by
-- input.compose's dead-key rules where the compose table has no sequence,
-- or when there is none.
local bit = require("bit")
local compose = require("input.compose")
local keysyms = require("input.keysyms")
local utf8 = require("unicode.utf8")
local data_exchange = require("window.data_exchange")
local xkb = require("input.xkb_keymap")

local band, bnot, bor = bit.band, bit.bnot, bit.bor

local M = {}
local Keyboard = {}
Keyboard.__index = Keyboard

local SHIFT, LOCK, CONTROL, MOD1, MOD4 = 1, 2, 4, 8, 64

-- Names of keys that type no character, by keysym; keypad keysyms name
-- their main-keyboard equivalents.
local KEY_NAMES_BY_KEYSYM = {
	[0xff09] = "tab", [0xfe20] = "tab", [0xff89] = "tab",
	[0xff0d] = "enter", [0xff8d] = "enter",
	[0x20] = "space", [0xff80] = "space",
	[0xff1b] = "escape", [0xff08] = "backspace",
	[0xffff] = "delete", [0xff9f] = "delete", [0xff63] = "insert", [0xff9e] = "insert",
	[0xff51] = "left", [0xff52] = "up", [0xff53] = "right", [0xff54] = "down",
	[0xff96] = "left", [0xff97] = "up", [0xff98] = "right", [0xff99] = "down",
	[0xff55] = "page_up", [0xff9a] = "page_up", [0xff56] = "page_down", [0xff9b] = "page_down",
	[0xff50] = "home", [0xff95] = "home", [0xff57] = "end", [0xff9c] = "end",
	[0xff67] = "menu",
	-- XF86AudioPlay, XF86AudioPause, XF86AudioPrev and XF86AudioNext. A window gets them only while it has the keyboard and the desktop has no use of its own for them.
	[0x1008ff14] = "media_play", [0x1008ff31] = "media_play", [0x1008ff16] = "media_previous", [0x1008ff17] = "media_next",
}
for i = 1, 24 do KEY_NAMES_BY_KEYSYM[0xffbd + i] = "f" .. i end -- F1..F24
for i = 1, 4 do KEY_NAMES_BY_KEYSYM[0xff90 + i] = "f" .. i end -- KP_F1..KP_F4

local function is_control_character(code_point)
	return code_point < 0x20 or (code_point >= 0x7f and code_point <= 0x9f)
end

-- The text of keysyms, or nil when one has none or it holds a control
-- character.
local function text_from_keysyms(pressed_keysyms)
	local parts = {}
	for position, keysym in ipairs(pressed_keysyms) do
		local code_point = keysyms.code_point_from_keysym(keysym)
		if not code_point or code_point == 0 or is_control_character(code_point) then return nil end
		parts[position] = utf8.encode_code_point(code_point)
	end
	return table.concat(parts)
end

-- s, or nil when it holds a control character.
local function get_text_without_controls(text)
	--: is(text, String)
	--: returns(Optional(String))
	if text:find("[%z\1-\31\127]") or text:find("\194[\128-\159]") then return nil end
	return text
end

-- The printable ASCII character of a keysym, lowercased, or nil.
local function find_ascii_character(keysym)
	local code_point = keysym and keysyms.code_point_from_keysym(keysym)
	if code_point and code_point > 0x20 and code_point < 0x7f then return string.char(code_point):lower() end
end

-- The bits of a virtual modifier, and `real` as well unless the keymap ties it to a real one. In a keymap that Hyprland writes for a virtual keyboard, such as wtype's, it only stands for itself.
local function compute_modifier_mask(keymap, modifier_name, real_modifier_mask)
	--: is(keymap, xkb.Keymap); is(modifier_name, String); is(real_modifier_mask, Number)
	--: returns(Number)
	local mask = keymap:find_virtual_modifier_mapping(modifier_name) or 0
	return band(mask, 0xff) ~= 0 and mask or bor(mask, real_modifier_mask)
end

local function create_keyboard(keymap, load_compose_table)
	--: is(keymap, xkb.Keymap)
	--: is(load_compose_table, Function({}, { Optional(compose.ComposeTable) }))
	--: returns(Keyboard)
	return setmetatable({ keymap = keymap, load_compose_table = load_compose_table, compose_state = nil, effective_modifier_mask = 0, effective_layout_index = 0,
		alt_mask = compute_modifier_mask(keymap, "Alt", MOD1), super_mask = compute_modifier_mask(keymap, "Super", MOD4) }, Keyboard)
end

function M.keyboard_from_keymap_text(keymap_text, load_compose_table)
	local keymap, error_message = xkb.parse_keymap(keymap_text)
	if not keymap then return nil, error_message end
	return create_keyboard(keymap, load_compose_table)
end

function Keyboard:set_modifiers_and_layout(depressed_mask, latched_mask, locked_mask, layout_index)
	self.effective_modifier_mask = self.keymap:compute_effective_modifiers(depressed_mask, latched_mask, locked_mask)
	self.effective_layout_index = self.keymap:compute_effective_layout(layout_index or 0)
end

function Keyboard:get_active_modifiers()
	--: returns(data_exchange.PressedModifiers)
	local modifier_mask = self.effective_modifier_mask
	return { shift = band(modifier_mask, SHIFT) ~= 0, ctrl = band(modifier_mask, CONTROL) ~= 0, alt = band(modifier_mask, self.alt_mask) ~= 0, super = band(modifier_mask, self.super_mask) ~= 0 }
end

function Keyboard:get_real_modifier_mask()
	return band(self.keymap:resolve_virtual_modifiers(self.effective_modifier_mask), 0xff)
end

function Keyboard:can_key_repeat(keycode)
	local key = self.keymap.keys_by_keycode[keycode]
	return key and key.can_repeat or false
end

function Keyboard:get_keysym(keycode)
	local key_keysyms = self.keymap:find_keysyms(keycode, self.effective_modifier_mask, self.effective_layout_index)
	return key_keysyms and key_keysyms[1] or 0
end

function Keyboard:get_compose_state()
	if not self.compose_state then self.compose_state = compose.create_state(self.load_compose_table()) end
	return self.compose_state
end

-- The shortcut character of a key: what it types with the current state
-- but without Shift and Lock, if ASCII, else the same from the first group
-- where it is.
function Keyboard:find_shortcut_character(keycode)
	local keymap = self.keymap
	local modifier_mask = band(self.effective_modifier_mask, bnot(bor(SHIFT, LOCK)))
	local key_keysyms = keymap:find_keysyms(keycode, modifier_mask, self.effective_layout_index)
	local character = key_keysyms and find_ascii_character(key_keysyms[1])
	if character then return character end
	for layout_index = 0, keymap.layout_count - 1 do
		key_keysyms = keymap:find_keysyms(keycode, modifier_mask, layout_index)
		character = key_keysyms and find_ascii_character(key_keysyms[1])
		if character then return character end
	end
end

function Keyboard:create_key_press(key, text, keysym)
	--: is(key, Optional(String)); is(text, Optional(String)); is(keysym, Number)
	--: returns(Optional(InterpretedKeyPress))
	if not key and not text then return nil end
	local modifiers = self:get_active_modifiers()
	return { key = key, text = text, shift = modifiers.shift, ctrl = modifiers.ctrl, alt = modifiers.alt, super = modifiers.super, keysym = keysym }
end
--: InterpretedKeyPress = { key = Optional(String), text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, keysym = Number }
--: extends(InterpretedKeyPress, data_exchange.PressedModifiers)

function Keyboard:process_key_press(keycode)
	local key_keysyms = self.keymap:find_keysyms(keycode, self.effective_modifier_mask, self.effective_layout_index)
	local keysym = key_keysyms and key_keysyms[1]
	if not (key_keysyms and keysym) then return nil end
	local text
	local compose_state = self:get_compose_state()
	if #key_keysyms == 1 then
		local status, composed_text = compose_state:feed(keysym)
		if status == "composing" or status == "canceled" then return nil end
		if status == "composed" then
			text = composed_text and composed_text ~= "" and get_text_without_controls(composed_text) or nil
		else
			text = text_from_keysyms(key_keysyms)
		end
	else
		compose_state:reset()
		text = text_from_keysyms(key_keysyms)
	end
	local key = KEY_NAMES_BY_KEYSYM[keysym]
	if not key and text then key = self:find_shortcut_character(keycode) end
	return self:create_key_press(key, text, keysym)
end

function Keyboard:interpret_keysym(keysym, real_modifier_mask)
	local previous_modifier_mask = self.effective_modifier_mask
	self.effective_modifier_mask = band(real_modifier_mask, 0xff)
	local text = text_from_keysyms({ keysym })
	local key = KEY_NAMES_BY_KEYSYM[keysym] or (text and find_ascii_character(keysyms.convert_to_lowercase(keysym)))
	local key_press = self:create_key_press(key, text, keysym)
	self.effective_modifier_mask = previous_modifier_mask
	return key_press
end

return M
