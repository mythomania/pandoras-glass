-- Type-ahead: moves to an item when the user types the start of its name, in lists, menus and selects.
--
--   type_ahead.new() -> ahead
--   ahead:add(text, time) -> the prefix to search for, which is everything typed without a pause; and whether the active item
--     should be tried last, since typing the same letter repeatedly cycles through matches. Both are for `next` of ui.item_queries.
--   ahead:going(time) -> whether the user is typing a name, so that a space is part of it
--   time: when the key was pressed, as in events
local controls = require("ui.control")
local text_operations = require("unicode.text_operations")

local M = {}

-- After a pause of this length, a letter starts a new name, as in Chromium's lists.
local PAUSE_MS = 1000

local TypeAhead = {}
TypeAhead.__index = TypeAhead

function M.new() return setmetatable({ typed_prefix = "", last_typed_at_ms = -math.huge }, TypeAhead) end

function TypeAhead:is_typing(time_ms)
	--: is(time_ms, Number)
	--: returns(Boolean)
	return self.typed_prefix ~= "" and time_ms >= self.last_typed_at_ms and time_ms - self.last_typed_at_ms < PAUSE_MS
end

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

-- The text that a key types, or nil.
function M.typed_text_from_key_event(key_event)
	--: is(key_event, controls.Key)
	--: returns(Optional(String))
	local text = key_event.text
	if not text or not text:find("^[^%c]") or key_event.ctrl or key_event.alt or key_event.super then return nil end
	return text
end

M.Ahead = TypeAhead

return M
