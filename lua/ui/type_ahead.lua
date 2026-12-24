-- Going to an item by typing how its name begins, in lists, menus and selects.
--
--   type_ahead.new(now_ms) -> ahead
--   ahead:find(source, text, active) -> the key of the next item whose name starts with what was typed without a pause; nil
--     if there is none. One letter again and again goes from one to the next.
--   ahead:going() -> whether somebody is typing a name, so that a space belongs to it
local elements = require("ui.elements")
local texts = require("unicode.texts")

local M = {}

-- After such a pause a letter begins a new name; as in Chromium's lists.
local PAUSE_MS = 1000

local Ahead = {}
Ahead.__index = Ahead

function M.new(now_ms)
	--: is(now_ms, Function({}, { Number }))
	return setmetatable({ now_ms = now_ms, typed = "", at = -math.huge }, Ahead)
end

function Ahead:going() return self.typed ~= "" and self.now_ms() - self.at < PAUSE_MS end

function Ahead:find(source, text, active)
	--: is(source, elements.Source)
	--: is(text, String)
	--: is(active, Optional(String))
	local before = self:going() and self.typed or ""
	local letters = texts.fold(text)
	local typed, count = before .. letters, source.count()
	self.typed, self.at = typed, self.now_ms()
	local again = before ~= "" and texts.repeats(typed, letters)
	if again then typed = letters end
	local at = active and source.index_of(active) or 0
	-- With more letters the active item may still be the one.
	if before ~= "" and not again then at = at - 1 end
	for i = 1, count do
		local key = source.key_at((at + i - 1) % count + 1)
		if key and texts.starts(texts.fold(source.name(key)), typed) then return key end
	end
	return nil
end
--: is_function(Ahead.find, { Ahead, elements.Source, String, Optional(String) }, { Optional(String) })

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
