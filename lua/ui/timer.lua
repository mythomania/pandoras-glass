-- What happens after some time in a UI. It has no clock: whoever runs it says how late it is, so it's the same in a window,
-- in a page and in a test.
--
--   timer.new() -> timers; get the one of a UI from ui.kept
--   timers:after(ms, f) -> timer: runs f once, that long after the next run
--   timers:stop(timer): f isn't run any more
--   timers:run(now) -> in how many ms it has to be run again, or nil. now: ms of a clock of which only differences count.
--     To be called after each event, and when that time is over. Those that are due run in the order in which they were
local M = {}

local floor, max = math.floor, math.max

-- at: when it is due. place: where it is in `waiting`, 0: in none. order: of two that are due at the same time, the first one that was made comes first
--: Timer = { ms = Number, at = Number, order = Number, place = Number, is_over = Boolean, run = Function({}, {}) }

local Timers = {}
Timers.__index = Timers

-- waiting: a binary heap ordered by due time, with indexes 1 to count. It's a Map because JavaScript code can't prove that a heap index is within a list.
-- new: timers that don't have a due time yet
function M.new()
	local waiting, new = {}, {}
	--: is(waiting, Map(Number, Timer)); is(new, List(Timer))
	return setmetatable({ waiting = waiting, count = 0, new = new, made = 0 }, Timers)
end

local function is_before(a, b)
	--: is(a, Timer); is(b, Timer)
	return a.at < b.at or a.at == b.at and a.order < b.order
end

-- Inserts a timer at a free index and restores the heap order.
local function settle(waiting, timer, place)
	--: is(waiting, Map(Number, Timer)); is(timer, Timer); is(place, Number)
	while place > 1 do
		local above = floor(place / 2)
		local other = waiting[above]
		if not other or not is_before(timer, other) then break end
		waiting[place], other.place, place = other, place, above
	end
	while true do
		local child = place * 2
		local first, second = waiting[child], waiting[child + 1]
		if second and first and is_before(second, first) then first, child = second, child + 1 end
		if not first or not is_before(first, timer) then break end
		waiting[place], first.place, place = first, place, child
	end
	waiting[place], timer.place = timer, place
end
--: is_function(settle, { Map(Number, Timer), Timer, Number }, {})

local function take_out(self, timer)
	--: is(self, Timers); is(timer, Timer)
	local place, last = timer.place, self.waiting[self.count]
	self.waiting[self.count] = nil
	self.count = self.count - 1
	timer.place = 0
	if last and last ~= timer then settle(self.waiting, last, place) end
end
--: is_function(take_out, { Timers, Timer }, {})

function Timers:after(ms, f)
	--: is(ms, Number)
	--: is(f, Function({}, {}))
	self.made = self.made + 1
	local timer = { ms = ms, at = 0, order = self.made, place = 0, is_over = false, run = f }
	--: is(timer, Timer)
	self.new[#self.new + 1] = timer
	return timer
end
--: is_function(Timers.after, { Timers, Number, Function({}, {}) }, { Timer })

function Timers:stop(timer)
	--: is(timer, Timer)
	timer.is_over = true
	if timer.place > 0 then take_out(self, timer) end
end

local function begin_new(self, now)
	--: is(self, Timers); is(now, Number)
	local new, none = self.new, {}
	--: is(none, List(Timer))
	self.new = none
	for _, timer in ipairs(new) do
		if not timer.is_over then
			timer.at = now + timer.ms
			self.count = self.count + 1
			settle(self.waiting, timer, self.count)
		end
	end
end

function Timers:run(now)
	--: is(now, Number)
	begin_new(self, now)
	local due, waiting = {}, self.waiting
	--: is(due, List(Timer))
	while true do
		local first = waiting[1]
		if not first or first.at > now then break end
		take_out(self, first)
		due[#due + 1] = first
	end
	for _, timer in ipairs(due) do
		-- One that ran before it can have stopped it.
		if not timer.is_over then
			timer.is_over = true
			timer.run()
		end
	end
	begin_new(self, now)
	local soonest = waiting[1]
	return soonest and max(0, soonest.at - now)
end
--: is_function(Timers.run, { Timers, Number }, { Optional(Number) })

M.Timers = Timers

return M
