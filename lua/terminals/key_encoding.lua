-- What a terminal sends its program for keys, the pointer and what is pasted, as the program has asked for it: xterm's ways, and the keyboard protocol of
-- Kitty (https://sw.kovidgoyal.net/kitty/keyboard-protocol/), except that a key let go isn't told, nor what it would type on another keyboard (its flags 1, 8 and 16).
--
--   keys.pressed(press, input) -> bytes; input: what terminals.screen's input() gives
--   keys.pointed(point, input, cell_width, cell_height) -> bytes, "" for nothing
--   keys.pasted(text, input) -> bytes, and whether each line does what the program does with one that is typed: a shell runs it. Without control
--     characters, so that nothing in the text can be a key or an end of what is pasted
--   keys.focused(is_focused, input) -> bytes
local screens = require("terminals.screen")
local terminal = require("terminals.terminal")
local utf8 = require("unicode.utf8")

local M = {}

local char, floor, max = string.char, math.floor, math.max

--: local Press = terminal.Press
--: local Button = terminal.Button
--: local Point = terminal.Point
--: local Input = screens.Input


-- The last letter of the sequence, and its first number; "~" with a number of its own.
local LETTERS = { up = "A", down = "B", right = "C", left = "D", home = "H", ["end"] = "F", f1 = "P", f2 = "Q", f3 = "R", f4 = "S" }
--: is(LETTERS, Map(String, String))
local NUMBERS = { insert = 2, delete = 3, page_up = 5, page_down = 6, f5 = 15, f6 = 17, f7 = 18, f8 = 19, f9 = 20, f10 = 21, f11 = 23, f12 = 24, menu = 29 }
--: is(NUMBERS, Map(String, Number))
local CODES = { enter = 13, tab = 9, escape = 27, backspace = 127, menu = 57363 }
--: is(CODES, Map(String, Number))
-- What Ctrl makes of characters that aren't letters.
local WITH_CTRL = { [" "] = 0, ["@"] = 0, ["2"] = 0, ["["] = 27, ["3"] = 27, ["\\"] = 28, ["4"] = 28, ["]"] = 29, ["5"] = 29, ["^"] = 30, ["6"] = 30, ["_"] = 31, ["7"] = 31, ["/"] = 31, ["?"] = 127, ["8"] = 127 }
--: is(WITH_CTRL, Map(String, Number))

local function modifiers(press)
	--: is(press, Press)
	--: returns(Number)
	return 1 + (press.has_shift and 1 or 0) + (press.has_alt and 2 or 0) + (press.has_ctrl and 4 or 0) + (press.has_super and 8 or 0)
end

local function has(flags, one)
	--: is(flags, Number)
	--: is(one, Number)
	--: returns(Boolean)
	return floor(flags / one) % 2 == 1
end

-- A character by the protocol of Kitty, or a key that sends one: its number, that of the modifiers, and what it types.
local function numbered(code, how, text, flags)
	--: is(code, Number)
	--: is(how, Number)
	--: is(text, String)
	--: is(flags, Number)
	--: returns(String)
	local typed = ""
	if has(flags, 8) and has(flags, 16) and text ~= "" then typed = ";" .. table.concat(utf8.decode_lossy(text), ":") end
	return "\27[" .. code .. ((how > 1 or typed ~= "") and ";" .. (how > 1 and how or "") or "") .. typed .. "u"
end

local function named(name, press, input)
	--: is(name, String)
	--: is(press, Press)
	--: is(input, Input)
	--: returns(String)
	local how, flags = modifiers(press), input.kitty_flags
	local letter, number, code = LETTERS[name], NUMBERS[name], CODES[name]
	if flags > 0 and name == "f3" then letter, number = nil, 13 end
	if letter then
		if how > 1 then return "\27[1;" .. how .. letter end
		local is_function = letter >= "P" and letter <= "S"
		return ((is_function and flags == 0 or not is_function and input.has_application_keys) and "\27O" or "\27[") .. letter
	end
	if number and (flags == 0 or name ~= "menu") then return "\27[" .. number .. (how > 1 and ";" .. how or "") .. "~" end
	if not code then return "" end
	-- These three stay what they were, so that one can type `reset` after a program that left the mode on.
	if flags > 0 and (has(flags, 8) or name == "escape" or name == "menu" or how > 1) then return numbered(code, how, "", flags) end
	if input.other_keys > 0 and how > 1 and name ~= "escape" and not (name == "tab" and how == 2 and input.other_keys < 2) and not (name == "backspace" and input.other_keys < 2) then
		return "\27[27;" .. how .. ";" .. code .. "~"
	end
	local before = press.has_alt and "\27" or ""
	if name == "tab" then return press.has_shift and "\27[Z" or before .. "\t" end
	if name == "enter" then return before .. (input.return_has_line_feed and "\r\n" or "\r") end
	if name == "backspace" then return before .. ((press.has_ctrl ~= input.backspace_is_bs) and "\8" or "\127") end
	return before .. "\27"
end

function M.encode_key_press(press, input)
	--: is(press, Press)
	--: is(input, Input)
	--: returns(String)
	local key = press.key
	if key.discriminator == "named" then return named(key.name, press, input) end
	local text, flags = key.text, input.kitty_flags
	local code = utf8.decode_lossy(text)[1] or 0
	-- Nobody types a control character by a key of its own: they have names.
	if code < 32 or code == 127 or code >= 128 and code < 160 then return "" end
	local how = modifiers(press)
	local lower = #text == 1 and text:lower():byte(1) or code
	if flags > 0 and (has(flags, 8) or press.has_ctrl or press.has_alt or press.has_super) then
		return numbered(lower, how, (press.has_ctrl or press.has_alt or press.has_super) and "" or text, flags)
	end
	if not press.has_ctrl and not press.has_alt then return text end
	if input.other_keys == 2 then return "\27[27;" .. how .. ";" .. code .. "~" end
	local out = text
	if press.has_ctrl then
		if lower >= 97 and lower <= 122 then out = char(lower - 96)
		elseif WITH_CTRL[text] then out = char(WITH_CTRL[text] or 0)
		elseif input.other_keys == 1 then return "\27[27;" .. how .. ";" .. code .. "~" end
	end
	return (press.has_alt and "\27" or "") .. out
end

local BUTTONS = { left = 0, middle = 1, right = 2 }
--: is(BUTTONS, Map(String, Number))
local WHEEL = { wheel_up = 64, wheel_down = 65, wheel_left = 66, wheel_right = 67 }
--: is(WHEEL, Map(String, Number))

function M.pointed(point, input, cell_width, cell_height)
	--: is(point, Point)
	--: is(input, Input)
	--: is(cell_width, Number)
	--: is(cell_height, Number)
	--: returns(String)
	local wish, wheel = input.pointer, WHEEL[point.discriminator]
	if wish == "none" then
		-- Where nothing scrolls, as in a pager, the wheel is for the arrow keys.
		if input.wheel_is_arrows and (point.discriminator == "wheel_up" or point.discriminator == "wheel_down") then
			return (input.has_application_keys and "\27O" or "\27[") .. (point.discriminator == "wheel_up" and "A" or "B")
		end
		return ""
	end
	local button = point.button and BUTTONS[point.button]
	if point.discriminator == "release" and wish == "presses" or point.discriminator == "move" and not (wish == "moves" or wish == "drags" and button) then return "" end
	local code = wheel or button or 3
	if point.discriminator == "move" then code = code + 32 end
	if wish ~= "presses" then code = code + (point.has_shift and 4 or 0) + (point.has_alt and 8 or 0) + (point.has_ctrl and 16 or 0) end
	if input.pointer_form == "sgr" or input.pointer_form == "pixels" then
		local x, y = point.column, point.row
		if input.pointer_form == "pixels" then
			x, y = floor((point.column - 1 + point.x) * cell_width) + 1, floor((point.row - 1 + point.y) * cell_height) + 1
		end
		return ("\27[<%d;%d;%d%s"):format(code, max(1, x), max(1, y), point.discriminator == "release" and "m" or "M")
	end
	-- Which button was let go can't be said here.
	if point.discriminator == "release" then code = code - (button or 3) + 3 end
	if input.pointer_form == "utf8" then
		if point.column > 2015 or point.row > 2015 then return "" end
		return "\27[M" .. char(32 + code) .. utf8.encode_code_point(32 + point.column) .. utf8.encode_code_point(32 + point.row)
	end
	if point.column > 223 or point.row > 223 then return "" end
	return "\27[M" .. char(32 + code) .. char(32 + point.column) .. char(32 + point.row)
end

function M.pasted(text, input)
	--: is(text, String)
	--: is(input, Input)
	--: returns(String, Boolean)
	local clean = text:gsub("\r\n", "\r"):gsub("\n", "\r"):gsub("[%z\1-\8\11\12\14-\31\127]", ""):gsub("\194[\128-\159]", "")
	if input.marks_pasted then return "\27[200~" .. clean .. "\27[201~", false end
	return clean, clean:find("\r", 1, true) ~= nil
end

function M.focused(is_focused, input)
	--: is(is_focused, Boolean)
	--: is(input, Input)
	return input.wants_focus and (is_focused and "\27[I" or "\27[O") or ""
end

return M
