-- A text is what is written in it (everything.open_text).
--
--   text() -> a Way
local changes = require("things.changes")
local open_text = require("everything.open_text")
local way = require("everything.way")

-- Logical pixels, and about how many letters are in a line of that width.
local WIDE, LEAST_HIGH, MOST_HIGH, LETTERS, AROUND = 520, 96, 640, 62, 40
local SMALL_LETTERS = 220
-- How much higher it is while it says what is wrong.
local TROUBLE = 96

return function()
	local function small(begins, _, _, told)
		--: is(begins, String)
		--: is(told, Function({ Optional(way.Small) }, {}))
		local text = open_text.whole_letters(begins)
		if text == "" or not open_text.is_text(text) then return told(nil) end
		told({ text = #text > SMALL_LETTERS and text:sub(1, SMALL_LETTERS):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" or text })
	end
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		open_text.open(around, nil, function(text)
			if not text then return told(nil) end
			local scale, noted, field = 1, changes.new(), text.field
			local kept_scale = text.saved.scale
			if type(kept_scale) == "number" then scale = kept_scale end
			local lines = 0
			for line in (text.begun .. "\n"):gmatch("(.-)\n") do
				lines = lines + math.max(1, math.ceil(#line / LETTERS))
				if lines > 40 then break end
			end
			field:ask()
			told({ page = function()
				noted:read("scale")
				local sheet = around.seen("text", around.thing).text(scale)
				return { title = around.thing.name, look = sheet, top = text.top(sheet), main = { kind = "field", key = "text", label = around.thing.name, field = field } }
			end, size = function()
				local high = lines * around.person.style(16).size * 1.5 + AROUND + (text.is_troubled() and TROUBLE or 0)
				return WIDE, math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, high)))
			end, close = text.close, closing = text.closing, unsaved = text.unsaved, out = function() return text.out({ scale = scale }) end, actions = text.actions, history = text.history, zoom = function(by)
				scale = math.max(0.5, math.min(4, scale * by))
				noted:wrote("scale")
				around.keep()
			end, is_paper = true, looked = text.looked, reload = text.reload })
		end)
	end
	local own = { id = "text", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
