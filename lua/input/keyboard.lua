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
local NAMES = {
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
for i = 1, 24 do NAMES[0xffbd + i] = "f" .. i end -- F1..F24
for i = 1, 4 do NAMES[0xff90 + i] = "f" .. i end -- KP_F1..KP_F4

local function control(cp)
	return cp < 0x20 or (cp >= 0x7f and cp <= 0x9f)
end

-- The text of keysyms, or nil when one has none or it holds a control
-- character.
local function text_of(syms)
	local parts = {}
	for i, s in ipairs(syms) do
		local cp = keysyms.code_point_from_keysym(s)
		if not cp or cp == 0 or control(cp) then return nil end
		parts[i] = utf8.encode_code_point(cp)
	end
	return table.concat(parts)
end

-- s, or nil when it holds a control character.
local function without_controls(s)
	--: is(s, String)
	--: returns(Optional(String))
	if s:find("[%z\1-\31\127]") or s:find("\194[\128-\159]") then return nil end
	return s
end

-- The printable ASCII character of a keysym, lowercased, or nil.
local function ascii(sym)
	local cp = sym and keysyms.code_point_from_keysym(sym)
	if cp and cp > 0x20 and cp < 0x7f then return string.char(cp):lower() end
end

-- The bits of a virtual modifier, and `real` as well unless the keymap ties it to a real one. In a keymap that Hyprland writes for a virtual keyboard, such as wtype's, it only stands for itself.
local function mask_of(keymap, name, real)
	--: is(keymap, xkb.Keymap); is(name, String); is(real, Number)
	--: returns(Number)
	local mask = keymap:find_virtual_modifier_mapping(name) or 0
	return band(mask, 0xff) ~= 0 and mask or bor(mask, real)
end

local function new(keymap, load_compose)
	--: is(keymap, xkb.Keymap)
	--: is(load_compose, Function({}, { Optional(compose.ComposeTable) }))
	--: returns(Keyboard)
	return setmetatable({ keymap = keymap, load_compose = load_compose, compose = nil, mods = 0, group = 0,
		alt_mask = mask_of(keymap, "Alt", MOD1), super_mask = mask_of(keymap, "Super", MOD4) }, Keyboard)
end

function M.keyboard_from_keymap_text(text, load_compose)
	local keymap, err = xkb.parse_keymap(text)
	if not keymap then return nil, err end
	return new(keymap, load_compose)
end

function Keyboard:set_modifiers_and_layout(depressed, latched, locked, group)
	self.mods = self.keymap:compute_effective_modifiers(depressed, latched, locked)
	self.group = self.keymap:compute_effective_layout(group or 0)
end

function Keyboard:get_active_modifiers()
	--: returns(data_exchange.PressedModifiers)
	local m = self.mods
	return { is_shift_pressed = band(m, SHIFT) ~= 0, is_ctrl_pressed = band(m, CONTROL) ~= 0, is_alt_pressed = band(m, self.alt_mask) ~= 0, is_super_pressed = band(m, self.super_mask) ~= 0 }
end

function Keyboard:get_real_modifier_mask()
	return band(self.keymap:resolve_virtual_modifiers(self.mods), 0xff)
end

function Keyboard:can_key_repeat(code)
	local key = self.keymap.keys_by_keycode[code]
	return key and key.repeats or false
end

function Keyboard:get_keysym(code)
	local syms = self.keymap:find_keysyms(code, self.mods, self.group)
	return syms and syms[1] or 0
end

function Keyboard:compose_state()
	if not self.compose then self.compose = compose.create_state(self.load_compose()) end
	return self.compose
end

-- The shortcut character of a key: what it types with the current state
-- but without Shift and Lock, if ASCII, else the same from the first group
-- where it is.
function Keyboard:shortcut(code)
	local keymap = self.keymap
	local mods = band(self.mods, bnot(bor(SHIFT, LOCK)))
	local syms = keymap:find_keysyms(code, mods, self.group)
	local c = syms and ascii(syms[1])
	if c then return c end
	for g = 0, keymap.layout_count - 1 do
		syms = keymap:find_keysyms(code, mods, g)
		c = syms and ascii(syms[1])
		if c then return c end
	end
end

function Keyboard:event(key, text, keysym)
	--: is(key, Optional(String)); is(text, Optional(String)); is(keysym, Number)
	--: returns(Optional(InterpretedKeyPress))
	if not key and not text then return nil end
	local modifiers = self:get_active_modifiers()
	return { key_name = key, text = text, is_shift_pressed = modifiers.is_shift_pressed, is_ctrl_pressed = modifiers.is_ctrl_pressed, is_alt_pressed = modifiers.is_alt_pressed, is_super_pressed = modifiers.is_super_pressed, keysym = keysym }
end
--: InterpretedKeyPress = { key_name = Optional(String), text = Optional(String), is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean, is_super_pressed = Boolean, keysym = Number }
--: extends(InterpretedKeyPress, data_exchange.PressedModifiers)

function Keyboard:process_key_press(code)
	local syms = self.keymap:find_keysyms(code, self.mods, self.group)
	local sym = syms and syms[1]
	if not (syms and sym) then return nil end
	local text
	local state = self:compose_state()
	if #syms == 1 then
		local status, ctext = state:feed(sym)
		if status == "composing" or status == "canceled" then return nil end
		if status == "composed" then
			text = ctext and ctext ~= "" and without_controls(ctext) or nil
		else
			text = text_of(syms)
		end
	else
		state:reset()
		text = text_of(syms)
	end
	local key = NAMES[sym]
	if not key and text then key = self:shortcut(code) end
	return self:event(key, text, sym)
end

function Keyboard:interpret_keysym(sym, state)
	local saved = self.mods
	self.mods = band(state, 0xff)
	local text = text_of({ sym })
	local key = NAMES[sym] or (text and ascii(keysyms.convert_to_lowercase(sym)))
	local ev = self:event(key, text, sym)
	self.mods = saved
	return ev
end

return M
