-- A text, which is written in where it is.
--
--   text_view(options) -> view (loose.view); options:
--     text() -> the text; it's asked again when something that it read has changed
--     write(text): it was written in, and there was a pause
--     label: what it is called
local fields = require("ui.field")
local look = require("loose.look")
local things = require("ui.things")
local timers = require("ui.timer")
local views = require("loose.view")

--: Options = { around = views.Around, text = Function({}, { String }), write = Function({ String }, {}), label = String }

-- How long the pause is (ms).
local PAUSE = 400
-- Logical pixels, and how many letters a line of that width has about.
local WIDE, MOST_HIGH, LINE, LETTERS = 348, 480, 24, 38

local function text_view(o)
	--: is(o, Options)
	local kept, timer, given = o.around.kept, nil, o.text()
	--: is(timer, Optional(timers.Timer))
	local function stop()
		local old = timer
		timer = nil
		if old then kept:timers():stop(old) end
	end
	local field = nil
	--: is(field, Optional(fields.Field))
	local function keep()
		stop()
		local text = field and field:text() or given
		if text == given then return end
		given = text
		o.write(text)
	end
	local on = kept:field("text", { text = given, multiline = true, now_ms = o.around.now_ms, changed = function()
		stop()
		timer = kept:timers():after(PAUSE, keep)
	end })
	field = on
	-- Its size is only for the beginning: it isn't to jump while somebody writes.
	local lines = 0
	for line in (given .. "\n"):gmatch("(.-)\n") do lines = lines + math.max(1, math.ceil(#line / LETTERS)) end
	local high = math.min(MOST_HIGH, lines * LINE + 36)
	-- One reads a long text from its beginning, and goes on writing a short one.
	if high == MOST_HIGH then on.on:select(0, 0) end
	return { page = function()
			local now = o.text()
			-- Somewhere else it was written in, too, or something was taken back.
			if now ~= given and not timer then
				given = now
				on.on:set_text(now)
				on:touched()
			end
			local page = { title = o.label, look = look.text, top = {}, main = { kind = "field", key = "text", label = o.label, field = on } }
			--: is(page, things.Page)
			return page
		end, size = function() return WIDE, high end, items = function() return {} end, over = views.nothing, close = keep }
end
--: is_function(text_view, { Options }, { views.View })

return text_view
