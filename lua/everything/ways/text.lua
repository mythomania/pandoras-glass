-- A text is what is written in it (everything.open_text).
--
--   text() -> a Way
local changes = require("things.changes")
local open_text = require("everything.open_text")
local text_files = require("everything.text_files")
local texts = require("unicode.texts")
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
		local text = text_files.whole_letters(begins, way.BEGINS)
		if text == "" or not text_files.is_text(text) then return told(nil) end
		local short = texts.first(text, SMALL_LETTERS)
		told({ text = short == text and text or short .. "…" })
	end
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		open_text.open(around, function(text)
			if not text then return told(nil) end
			local scale, noted, field = 1, changes.new(), text.field
			local kept_scale = text.saved.scale
			if type(kept_scale) == "number" then scale = kept_scale end
			local lines = 0
			for line in (text.begun .. "\n"):gmatch("(.-)\n") do
				lines = lines + math.max(1, math.ceil(texts.size(line) / LETTERS))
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
			end, close = text.close, unsaved = text.unsaved, out = function() return text.out({ scale = scale }) end, actions = text.actions, history = text.history, zoom = function(by)
				scale = math.max(0.5, math.min(4, scale * by))
				noted:wrote("scale")
				around.keep()
			end, is_paper = true, looked = text.looked, reload = text.reload })
		end)
	end
	local own = { id = "text", shows = "files.file.File", open = open, small = small } --: is(own, way.Way)
	return own
end
