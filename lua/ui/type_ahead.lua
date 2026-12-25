-- Going to an item by typing how its name begins, in lists, menus and selects.
--
--   type_ahead.new() -> ahead
--   ahead:add(text, time) -> what the name has to begin with, all that was typed without a pause; and whether the active item
--     comes last, as one letter again and again goes from one to the next. Both are for `next` of ui.asking.
--   ahead:going(time) -> whether somebody is typing a name, so that a space belongs to it
--   time: when the key was pressed, as events say it
local elements = require("ui.elements")
local texts = require("unicode.texts")

local M = {}

-- After such a pause a letter begins a new name; as in Chromium's lists.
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
	-- With more letters the active item may still be the one.
	return typed, false
end
--: is_function(Ahead.add, { Ahead, String, Number }, { String, Boolean })

-- What a key types, if anything.
function M.typed(e)
	--: is(e, elements.Key)
	local text = e.text
	if not text or not text:find("^[^%c]") or e.ctrl or e.alt or e.super then return nil end
	return text
end
--: is_function(M.typed, { elements.Key }, { Optional(String) })

M.Ahead = Ahead

return M
