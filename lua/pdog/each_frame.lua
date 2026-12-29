-- Says that something that moves by itself should be drawn again, once for each frame of the screen and no more: whoever draws it calls pace() each time, and
-- changed() follows a few milliseconds later. A surface draws again when its screen has shown the last frame, so this runs at the screen's refresh rate while
-- it's drawn, and nothing is scheduled for what nobody draws.
--
--   each_frame.new(timers, changed) -> pace
--   pace(after_ms): after_ms (optional): changed() may come this much later, for what moves too slowly to be seen sooner
local timers = require("ui.timer")

local M = {}

-- The screen's next frame is later than that (ms), up to 250 a second.
local FRAME = 4

function M.new(all, changed)
	--: is(all, timers.Timers); is(changed, Function({}, {}))
	local is_waiting = false
	local function tick()
		is_waiting = false
		changed()
	end
	local function pace(after_ms)
		--: is(after_ms, Optional(Number))
		if is_waiting then return end
		is_waiting = true
		all:after(math.max(FRAME, after_ms or 0), tick)
	end
	--: is_function(pace, { Optional(Number) }, {})
	return pace
end
--: is_function(M.new, { timers.Timers, Function({}, {}) }, { Function({ Optional(Number) }, {}) })

return M
