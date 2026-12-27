-- Timers for a UI. The caller provides the time, so it works the same in a window,
-- in a page and in tests.
--
--   timer.new() -> timers; get the one of a UI from ui.kept
--   timers:after(ms, f) -> timer: runs f once, this long after the next call of run
--   timers:at(time, f) -> timer: runs f once at this time of the clock of run, or with the next call of run if that has passed
--   timers.added: nil, or a function that is called whenever there is a new timer, also from within run: for whoever isn't sure to call run after everything that could add one
--   timers.now: the time that run was last called with, 0 before that. Inside f, it's the current time
--   timers:stop(timer): cancels it
--   timers:run(now) -> the time in ms after which it has to be called again, or nil. now: ms of any clock; only differences matter.
--     Has to be called after each event, and after the returned time. Timers run in the order in which they were due
local M = {}

local floor, max = math.floor, math.max

-- due: when it was told to run, nil: ms after the next call of run. at: when it's due. place: its index in `waiting`, 0 if it isn't in there. order: if two are due at the same time, the one created first runs first
--: Timer = { ms = Number, due = Optional(Number), at = Number, order = Number, place = Number, is_over = Boolean, run = Function({}, {}) }

local Timers = {}
Timers.__index = Timers

-- waiting: a binary heap ordered by due time, with indexes 1 to count. It's a Map because JavaScript code can't prove that a heap index is within a list.
-- new: timers that don't have a due time yet
function M.new()
	local waiting, new = {}, {}
	--: is(waiting, Map(Number, Timer)); is(new, List(Timer))
	local timers = setmetatable({ waiting = waiting, count = 0, new = new, made = 0, now = 0, added = nil }, Timers)
	--: is(timers.added, Optional(Function({}, {})))
	return timers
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

local function add(self, ms, due, f)
	--: is(self, Timers); is(ms, Number); is(due, Optional(Number)); is(f, Function({}, {}))
	self.made = self.made + 1
	local timer = { ms = ms, due = due, at = 0, order = self.made, place = 0, is_over = false, run = f }
	--: is(timer, Timer)
	self.new[#self.new + 1] = timer
	local added = self.added
	if added then added() end
	return timer
end
--: is_function(add, { Timers, Number, Optional(Number), Function({}, {}) }, { Timer })

function Timers:after(ms, f) return add(self, ms, nil, f) end
--: is_function(Timers.after, { Timers, Number, Function({}, {}) }, { Timer })

function Timers:at(time, f) return add(self, 0, time, f) end
--: is_function(Timers.at, { Timers, Number, Function({}, {}) }, { Timer })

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
			timer.at = timer.due or now + timer.ms
			self.count = self.count + 1
			settle(self.waiting, timer, self.count)
		end
	end
end

function Timers:run(now)
	--: is(now, Number)
	self.now = now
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
		-- An earlier timer may have stopped this one.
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
