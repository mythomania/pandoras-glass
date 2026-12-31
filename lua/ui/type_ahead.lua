-- Type-ahead for lists, menus and selects: finds an item by the start of its name while the user types it. All times are those of the key
-- events.
local controls = require("ui.control")
local text_operations = require("unicode.text_operations")

local M = {}

-- After a pause of this length, a letter starts a new prefix, as in Chromium's lists.
local PAUSE_MS = 1000

local TypeAhead = {}
TypeAhead.__index = TypeAhead

function M.new()
	--: returns(TypeAhead)
	return setmetatable({ typed_prefix = "", last_typed_at_ms = -math.huge }, TypeAhead)
end

-- Returns whether the user is typing a name, so that a space is part of it.
function TypeAhead:is_typing(time_ms)
	--: is(time_ms, Number)
	--: returns(Boolean)
	return self.typed_prefix ~= "" and time_ms >= self.last_typed_at_ms and time_ms - self.last_typed_at_ms < PAUSE_MS
end

-- Returns the case-folded prefix to search for, and whether to try the active item last. A letter that is typed repeatedly is searched for
-- alone, so that it moves through all items that start with it.
function TypeAhead:add_typed_text(text, time_ms)
	--: is(text, String)
	--: is(time_ms, Number)
	--: returns(String, Boolean)
	local previous_prefix, folded_text = self:is_typing(time_ms) and self.typed_prefix or "", text_operations.fold(text)
	local typed_prefix = previous_prefix .. folded_text
	self.typed_prefix, self.last_typed_at_ms = typed_prefix, time_ms
	if previous_prefix == "" then return typed_prefix, true end
	if text_operations.is_repetition_of(typed_prefix, folded_text) then return folded_text, true end
	-- With a longer prefix, the active item may still match.
	return typed_prefix, false
end

-- Returns the text that a key types, or nil if the key types nothing or is a shortcut.
function M.typed_text_from_key_event(key_event)
	--: is(key_event, controls.Key)
	--: returns(Optional(String))
	local text = key_event.text
	if not text or not text:find("^[^%c]") or key_event.is_ctrl_pressed or key_event.is_alt_pressed or key_event.is_super_pressed then return nil end
	return text
end

M.TypeAhead = TypeAhead

return M
