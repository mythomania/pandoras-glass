-- Type-ahead: moves to an item when the user types the start of its name, in lists, menus and selects.
--
--   type_ahead.new() -> ahead
--   ahead:add(text, time) -> the prefix to search for, which is everything typed without a pause; and whether the active item
--     should be tried last, since typing the same letter repeatedly cycles through matches. Both are for `next` of ui.asking.
--   ahead:going(time) -> whether the user is typing a name, so that a space is part of it
--   time: when the key was pressed, as in events
local controls = require("ui.control")
local texts = require("unicode.texts")

local M = {}

-- After a pause of this length, a letter starts a new name, as in Chromium's lists.
local PAUSE_MS = 1000

local Ahead = {}
Ahead.__index = Ahead

function M.new() return setmetatable({ typed = "", at = -math.huge }, Ahead) end

function Ahead:going(time)
	--: is(time, Number)
	return self.typed ~= "" and time >= self.at and time - self.at < PAUSE_MS
end

function Ahead:add(text, time)
	--: is(text, String)
	--: is(time, Number)
	local before, letters = self:going(time) and self.typed or "", texts.fold(text)
	local typed = before .. letters
	self.typed, self.at = typed, time
	if before == "" then return typed, true end
	if texts.repeats(typed, letters) then return letters, true end
	-- With a longer prefix, the active item may still match.
	return typed, false
end
--: is_function(Ahead.add, { Ahead, String, Number }, { String, Boolean })

-- The text that a key types, or nil.
function M.typed(e)
	--: is(e, controls.Key)
	local text = e.text
	if not text or not text:find("^[^%c]") or e.ctrl or e.alt or e.super then return nil end
	return text
end
--: is_function(M.typed, { controls.Key }, { Optional(String) })

M.Ahead = Ahead

return M
