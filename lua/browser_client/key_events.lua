-- The keys of a browser as those of ui.control.
--
--   keys.of(e) -> a Key. keys.is_typing(key, has_lines, can_change): whether a text that is being typed has a use for the key, as in ui.behaviors
local browsers = require("web.browser")
local controls = require("ui.control")
local texts = require("unicode.text_operations")

local M = {}

local NAMES = { ArrowUp = "up", ArrowDown = "down", ArrowLeft = "left", ArrowRight = "right", PageUp = "page_up", MediaPlayPause = "media_play", MediaTrackPrevious = "media_previous", MediaTrackNext = "media_next", PageDown = "page_down", Home = "home", End = "end", Enter = "enter", Escape = "escape", Tab = "tab", Backspace = "backspace",
	Delete = "delete", Insert = "insert", [" "] = "space" } --: is(NAMES, Map(String, String))
local ALONG = { left = true, right = true, home = true, ["end"] = true } --: is(ALONG, Set(String))
local ACROSS = { up = true, down = true, page_up = true, page_down = true } --: is(ACROSS, Set(String))
-- With Ctrl: what a browser does in a text that can't be changed, and in one that can.
local READS, CHANGES = { a = true, c = true, v = true, x = true }, { a = true, c = true, v = true, x = true, y = true, z = true } --: is(READS, Set(String)); is(CHANGES, Set(String))

function M.key_from_event(e)
	--: is(e, browsers.KeyboardEvent)
	--: returns(controls.Key)
	-- AltGr is told as Ctrl and Alt together, but only types.
	local types, text = e.getModifierState("AltGraph"), nil --: is(text, Optional(String))
	if texts.utf8_byte_count(e.key) == 1 then text = e.key end
	return { item_delta = nil, by_then = nil, key = NAMES[e.key] or texts.lowercase_ascii(e.key), text = text, shift = e.shiftKey, ctrl = e.ctrlKey and not types, alt = e.altKey and not types, super = e.metaKey, is_repeat = e["repeat"], time = e.timeStamp }
end

function M.is_typing(key, has_lines, can_change)
	--: is(key, controls.Key); is(has_lines, Boolean); is(can_change, Boolean)
	--: returns(Boolean)
	local name, is_other = key.key or "", key.alt or key.super
	if ALONG[name] then return true end
	if ACROSS[name] then return has_lines and not key.ctrl end
	if not can_change then return key.ctrl and not is_other and READS[name] == true end
	if name == "backspace" or name == "delete" then return true end
	if name == "enter" then return has_lines and not key.ctrl end
	if key.ctrl then return not is_other and CHANGES[name] == true end
	return key.text ~= nil and not is_other
end

return M
