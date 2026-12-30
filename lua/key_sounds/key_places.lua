-- The physical keys of a keyboard, independent of the layout: their codes in sound packs and operating systems, and their positions for drawing.
--
--   key_places.ALL_KEYS: list of PhysicalKey, in reading order
--   key_places.by_w3c_code[w3c_code], key_places.by_linux_code[linux_code], key_places.by_iohook_code[iohook_code] -> PhysicalKey or nil
--   key_places.find_by_key_name(key_name) -> PhysicalKey or nil. key_name: the `key` of a key event of window.window. Assumes the US layout; for platforms that don't report key codes
--   key_places.KEYBOARD_WIDTH, key_places.KEYBOARD_HEIGHT: size of all keys that have a position. Unit: width of a letter key
--
--   PhysicalKey:
--     w3c_code: KeyboardEvent.code as defined by the W3C (UI Events KeyboardEvent code Values); for mouse buttons the names that Mechvibes uses
--     key_legend: the text on the key of a US keyboard
--     key_x, key_y, key_width, key_height: unit: width of a letter key. key_x and key_y are nil for keys that most keyboards don't have
--
-- Sources: Linux key codes: include/uapi/linux/input-event-codes.h of Linux 6.12. iohook codes, which the first format of Mechvibes uses, and their W3C codes:
-- create_iohook_to_web_key_mapping in src/utils/config_converter.rs of https://github.com/hainguyents13/mechvibes at a39e0b8a (MIT).
local M = {}

--: PhysicalKey = {
--:   w3c_code = String,
--:   key_legend = String,
--:   key_x = Optional(Number),
--:   key_y = Optional(Number),
--:   key_width = Number,
--:   key_height = Number,
--: }

M.KEYBOARD_WIDTH, M.KEYBOARD_HEIGHT = 22.5, 6.5

-- Each row: its y position, then for each key: W3C code, legend, x position, width, Linux key code, iohook codes, and the height if it isn't 1.
local KEYBOARD_ROWS = {
	{ 0, { { "Escape", "Esc", 0, 1, 1, { 1 } }, { "F1", "F1", 2, 1, 59, { 59 } }, { "F2", "F2", 3, 1, 60, { 60 } }, { "F3", "F3", 4, 1, 61, { 61 } }, { "F4", "F4", 5, 1, 62, { 62 } },
		{ "F5", "F5", 6.5, 1, 63, { 63 } }, { "F6", "F6", 7.5, 1, 64, { 64 } }, { "F7", "F7", 8.5, 1, 65, { 65 } }, { "F8", "F8", 9.5, 1, 66, { 66 } },
		{ "F9", "F9", 11, 1, 67, { 67 } }, { "F10", "F10", 12, 1, 68, { 68 } }, { "F11", "F11", 13, 1, 87, { 87 } }, { "F12", "F12", 14, 1, 88, { 88 } },
		{ "PrintScreen", "Prt", 15.25, 1, 99, { 3639, 57399 } }, { "ScrollLock", "Scr", 16.25, 1, 70, { 70 } }, { "Pause", "Pse", 17.25, 1, 119, { 3653, 58437 } } } },
	{ 1.5, { { "Backquote", "`", 0, 1, 41, { 41 } }, { "Digit1", "1", 1, 1, 2, { 2 } }, { "Digit2", "2", 2, 1, 3, { 3 } }, { "Digit3", "3", 3, 1, 4, { 4 } }, { "Digit4", "4", 4, 1, 5, { 5 } },
		{ "Digit5", "5", 5, 1, 6, { 6 } }, { "Digit6", "6", 6, 1, 7, { 7 } }, { "Digit7", "7", 7, 1, 8, { 8 } }, { "Digit8", "8", 8, 1, 9, { 9 } }, { "Digit9", "9", 9, 1, 10, { 10 } },
		{ "Digit0", "0", 10, 1, 11, { 11 } }, { "Minus", "-", 11, 1, 12, { 12 } }, { "Equal", "=", 12, 1, 13, { 13 } }, { "Backspace", "Back", 13, 2, 14, { 14 } },
		{ "Insert", "Ins", 15.25, 1, 110, { 3666, 57426, 61010 } }, { "Home", "Hom", 16.25, 1, 102, { 3655, 57415, 60999 } }, { "PageUp", "PgU", 17.25, 1, 104, { 3657, 57417, 61001 } },
		{ "NumLock", "Num", 18.5, 1, 69, { 69 } }, { "NumpadDivide", "/", 19.5, 1, 98, { 3637 } }, { "NumpadMultiply", "*", 20.5, 1, 55, { 55 } }, { "NumpadSubtract", "-", 21.5, 1, 74, { 74 } } } },
	{ 2.5, { { "Tab", "Tab", 0, 1.5, 15, { 15 } }, { "KeyQ", "Q", 1.5, 1, 16, { 16 } }, { "KeyW", "W", 2.5, 1, 17, { 17 } }, { "KeyE", "E", 3.5, 1, 18, { 18 } }, { "KeyR", "R", 4.5, 1, 19, { 19 } },
		{ "KeyT", "T", 5.5, 1, 20, { 20 } }, { "KeyY", "Y", 6.5, 1, 21, { 21 } }, { "KeyU", "U", 7.5, 1, 22, { 22 } }, { "KeyI", "I", 8.5, 1, 23, { 23 } }, { "KeyO", "O", 9.5, 1, 24, { 24 } },
		{ "KeyP", "P", 10.5, 1, 25, { 25 } }, { "BracketLeft", "[", 11.5, 1, 26, { 26 } }, { "BracketRight", "]", 12.5, 1, 27, { 27 } }, { "Backslash", "\\", 13.5, 1.5, 43, { 43 } },
		{ "Delete", "Del", 15.25, 1, 111, { 3667, 57427, 61011 } }, { "End", "End", 16.25, 1, 107, { 3663, 57423, 61007 } }, { "PageDown", "PgD", 17.25, 1, 109, { 3665, 57425, 61009 } },
		{ "Numpad7", "7", 18.5, 1, 71, { 71 } }, { "Numpad8", "8", 19.5, 1, 72, { 72 } }, { "Numpad9", "9", 20.5, 1, 73, { 73 } }, { "NumpadAdd", "+", 21.5, 1, 78, { 78 }, 2 } } },
	{ 3.5, { { "CapsLock", "Caps", 0, 1.75, 58, { 58 } }, { "KeyA", "A", 1.75, 1, 30, { 30 } }, { "KeyS", "S", 2.75, 1, 31, { 31 } }, { "KeyD", "D", 3.75, 1, 32, { 32 } }, { "KeyF", "F", 4.75, 1, 33, { 33 } },
		{ "KeyG", "G", 5.75, 1, 34, { 34 } }, { "KeyH", "H", 6.75, 1, 35, { 35 } }, { "KeyJ", "J", 7.75, 1, 36, { 36 } }, { "KeyK", "K", 8.75, 1, 37, { 37 } }, { "KeyL", "L", 9.75, 1, 38, { 38 } },
		{ "Semicolon", ";", 10.75, 1, 39, { 39 } }, { "Quote", "'", 11.75, 1, 40, { 40 } }, { "Enter", "Enter", 12.75, 2.25, 28, { 28 } },
		{ "Numpad4", "4", 18.5, 1, 75, { 75 } }, { "Numpad5", "5", 19.5, 1, 76, { 76 } }, { "Numpad6", "6", 20.5, 1, 77, { 77 } } } },
	{ 4.5, { { "ShiftLeft", "Shift", 0, 2.25, 42, { 42 } }, { "KeyZ", "Z", 2.25, 1, 44, { 44 } }, { "KeyX", "X", 3.25, 1, 45, { 45 } }, { "KeyC", "C", 4.25, 1, 46, { 46 } }, { "KeyV", "V", 5.25, 1, 47, { 47 } },
		{ "KeyB", "B", 6.25, 1, 48, { 48 } }, { "KeyN", "N", 7.25, 1, 49, { 49 } }, { "KeyM", "M", 8.25, 1, 50, { 50 } }, { "Comma", ",", 9.25, 1, 51, { 51 } }, { "Period", ".", 10.25, 1, 52, { 52 } },
		{ "Slash", "/", 11.25, 1, 53, { 53 } }, { "ShiftRight", "Shift", 12.25, 2.75, 54, { 54 } }, { "ArrowUp", "↑", 16.25, 1, 103, { 57416, 61000 } },
		{ "Numpad1", "1", 18.5, 1, 79, { 79 } }, { "Numpad2", "2", 19.5, 1, 80, { 80 } }, { "Numpad3", "3", 20.5, 1, 81, { 81 } }, { "NumpadEnter", "Ent", 21.5, 1, 96, { 3612 }, 2 } } },
	{ 5.5, { { "ControlLeft", "Ctrl", 0, 1.25, 29, { 29 } }, { "MetaLeft", "Super", 1.25, 1.25, 125, { 3675, 57435 } }, { "AltLeft", "Alt", 2.5, 1.25, 56, { 56 } }, { "Space", "Space", 3.75, 6.25, 57, { 57 } },
		{ "AltRight", "Alt", 10, 1.25, 100, { 3640, 57400 } }, { "MetaRight", "Super", 11.25, 1.25, 126, { 3676, 57436 } }, { "ContextMenu", "Menu", 12.5, 1.25, 127, { 3677, 57437 } }, { "ControlRight", "Ctrl", 13.75, 1.25, 97, { 3613 } },
		{ "ArrowLeft", "←", 15.25, 1, 105, { 57419, 61003 } }, { "ArrowDown", "↓", 16.25, 1, 108, { 57424, 61008 } }, { "ArrowRight", "→", 17.25, 1, 106, { 57421, 61005 } },
		{ "Numpad0", "0", 18.5, 2, 82, { 82 } }, { "NumpadDecimal", ".", 20.5, 1, 83, { 83 } } } },
}
--: is(KEYBOARD_ROWS, List({ Number, List({ String, String, Number, Number, Number, List(Number), Optional(Number) }) }))

-- Keys without a position: W3C code, legend, width, Linux key code, iohook codes. Mouse buttons have no codes.
local KEYS_OUTSIDE_LAYOUT = {
	{ "IntlBackslash", "< >", 1, 86, { 94, 58470 } }, { "IntlYen", "¥", 1, 124, { 125 } }, { "NumpadEqual", "Num =", 1.5, 117, { 3597 } }, { "NumpadComma", "Num ,", 1.5, 121, { 126 } },
	{ "F13", "F13", 1, 183, { 91 } }, { "F14", "F14", 1, 184, { 92 } }, { "F15", "F15", 1, 185, { 93 } }, { "F16", "F16", 1, 186, { 99 } }, { "F17", "F17", 1, 187, { 100 } }, { "F18", "F18", 1, 188, { 101 } },
	{ "F19", "F19", 1, 189, { 102 } }, { "F20", "F20", 1, 190, { 103 } }, { "F21", "F21", 1, 191, { 104 } }, { "F22", "F22", 1, 192, { 105 } }, { "F23", "F23", 1, 193, { 106 } }, { "F24", "F24", 1, 194, { 107 } },
	{ "MouseLeft", "Left button", 2.5, nil, {} }, { "MouseRight", "Right button", 2.75, nil, {} }, { "MouseMiddle", "Middle button", 3, nil, {} }, { "MouseWheelUp", "Wheel up", 2.25, nil, {} }, { "MouseWheelDown", "Wheel down", 2.5, nil, {} },
	{ "Mouse4", "Button 4", 2.25, nil, {} }, { "Mouse5", "Button 5", 2.25, nil, {} }, { "Mouse6", "Button 6", 2.25, nil, {} }, { "Mouse7", "Button 7", 2.25, nil, {} }, { "Mouse8", "Button 8", 2.25, nil, {} },
}
--: is(KEYS_OUTSIDE_LAYOUT, List({ String, String, Number, Optional(Number), List(Number) }))

local all_keys, keys_by_w3c_code, keys_by_linux_code, keys_by_iohook_code = {}, {}, {}, {} --: is(all_keys, List(PhysicalKey)); is(keys_by_w3c_code, Map(String, PhysicalKey)); is(keys_by_linux_code, Map(Number, PhysicalKey)); is(keys_by_iohook_code, Map(Number, PhysicalKey))
M.ALL_KEYS, M.by_w3c_code, M.by_linux_code, M.by_iohook_code = all_keys, keys_by_w3c_code, keys_by_linux_code, keys_by_iohook_code

local function add_key(key, linux_code, iohook_codes)
	--: is(key, PhysicalKey); is(linux_code, Optional(Number)); is(iohook_codes, List(Number))
	--: returns()
	all_keys[#all_keys + 1], keys_by_w3c_code[key.w3c_code] = key, key
	if linux_code then keys_by_linux_code[linux_code] = key end
	for _, iohook_code in ipairs(iohook_codes) do keys_by_iohook_code[iohook_code] = key end
end
for _, row in ipairs(KEYBOARD_ROWS) do
	for _, key_row in ipairs(row[2]) do add_key({ w3c_code = key_row[1], key_legend = key_row[2], key_x = key_row[3], key_y = row[1], key_width = key_row[4], key_height = key_row[7] or 1 }, key_row[5], key_row[6]) end
end
for _, key_row in ipairs(KEYS_OUTSIDE_LAYOUT) do add_key({ w3c_code = key_row[1], key_legend = key_row[2], key_x = nil, key_y = nil, key_width = key_row[3], key_height = 1 }, key_row[4], key_row[5]) end

local W3C_CODES_BY_KEY_NAME = { tab = "Tab", enter = "Enter", space = "Space", escape = "Escape", backspace = "Backspace", delete = "Delete", insert = "Insert", left = "ArrowLeft", right = "ArrowRight", up = "ArrowUp", down = "ArrowDown",
	page_up = "PageUp", page_down = "PageDown", home = "Home", ["end"] = "End", menu = "ContextMenu", ["`"] = "Backquote", ["-"] = "Minus", ["="] = "Equal", ["["] = "BracketLeft", ["]"] = "BracketRight",
	["\\"] = "Backslash", [";"] = "Semicolon", ["'"] = "Quote", [","] = "Comma", ["."] = "Period", ["/"] = "Slash" } --: is(W3C_CODES_BY_KEY_NAME, Map(String, String))

function M.find_by_key_name(key_name)
	--: is(key_name, String)
	--: returns(Optional(PhysicalKey))
	local w3c_code = W3C_CODES_BY_KEY_NAME[key_name] or key_name:find("^%l$") and "Key" .. key_name:upper() or key_name:find("^%d$") and "Digit" .. key_name or key_name:find("^f%d+$") and key_name:upper()
	return w3c_code and keys_by_w3c_code[w3c_code] or nil
end

return M
