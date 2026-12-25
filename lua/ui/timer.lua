-- What happens after some time in a UI. It has no clock: whoever runs it says how late it is, so it's the same in a window,
-- in a page and in a test.
--
--   timer.new() -> timers; get the one of a UI from ui.kept
--   timers:after(ms, f) -> timer: runs f once, that long after the next run
--   timers:stop(timer): f isn't run any more
--   timers:run(now) -> in how many ms it has to be run again, or nil. now: ms of a clock of which only differences count.
--     To be called after each event, and when that time is over.
local M = {}

local max, min = math.max, math.min

-- at: when it is due; nil: it hasn't seen a clock yet.
--: Timer = { ms = Number, at = Optional(Number), run = Function({}, {}) }

local Timers = {}
Timers.__index = Timers

function M.new()
	local all = {}
	--: is(all, List(Timer))
	return setmetatable({ all = all }, Timers)
end

function Timers:after(ms, f)
	--: is(ms, Number)
	--: is(f, Function({}, {}))
	local timer = { ms = ms, at = nil, run = f }
	--: is(timer, Timer)
	self.all[#self.all + 1] = timer
	return timer
end
--: is_function(Timers.after, { Timers, Number, Function({}, {}) }, { Timer })

function Timers:stop(timer)
	--: is(timer, Timer)
	local left = {}
	--: is(left, List(Timer))
	for _, one in ipairs(self.all) do
		if one ~= timer then left[#left + 1] = one end
	end
	self.all = left
end

function Timers:run(now)
	--: is(now, Number)
	local due = {}
	--: is(due, List(Timer))
	for _, timer in ipairs(self.all) do
		local at = timer.at or now + timer.ms
		timer.at = at
		if at <= now then due[#due + 1] = timer end
	end
	for _, timer in ipairs(due) do
		-- One that ran before it can have stopped it.
		local there = false
		for _, one in ipairs(self.all) do there = there or one == timer end
		if there then
			self:stop(timer)
			timer.run()
		end
	end
	local soonest = nil
	--: is(soonest, Optional(Number))
	for _, timer in ipairs(self.all) do
		local at = timer.at or now + timer.ms
		timer.at = at
		soonest = min(soonest or at, at)
	end
	return soonest and max(0, soonest - now)
end
--: is_function(Timers.run, { Timers, Number }, { Optional(Number) })

M.Timers = Timers

return M
