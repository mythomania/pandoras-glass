-- Timers for a UI. The caller provides the time, so timers work the same in a window, in a page and in tests.
local M = {}

local floor, max = math.floor, math.max

-- All times are in ms, by the clock of run_due_timers.
-- requested_time_ms: the time that schedule_at was given. nil: the timer runs delay_ms after the next call of run_due_timers.
-- creation_number: of two timers that are due at the same time, the one with the lower number runs first.
-- heap_index: the index in the heap, 0 if the timer isn't in it. is_finished: it has run or was canceled.
--: Timer = { delay_ms = Number, requested_time_ms = Optional(Number), due_at_ms = Number, creation_number = Number, heap_index = Number, is_finished = Boolean, callback = Function({}, {}) }

local TimerQueue = {}
TimerQueue.__index = TimerQueue

-- heap: a binary heap ordered by due time, with indexes from 1 to heap_size. It's a Map because the compiler to JavaScript can't prove that an index is
-- within a list. unscheduled_timers: timers that get their due time at the next call of run_due_timers.
-- last_run_at_ms: the time of the last call of run_due_timers, 0 before the first. In a callback, it's the current time.
-- on_timer_added: called for each new timer, also during run_due_timers. A caller sets it if it can't call run_due_timers after everything that could add
-- a timer.
function M.new()
	--: returns(TimerQueue)
	local heap, unscheduled_timers = {}, {}
	--: is(heap, Map(Number, Timer)); is(unscheduled_timers, List(Timer))
	local timer_queue = setmetatable({ heap = heap, heap_size = 0, unscheduled_timers = unscheduled_timers, created_timer_count = 0, last_run_at_ms = 0, on_timer_added = nil }, TimerQueue)
	--: is(timer_queue.on_timer_added, Optional(Function({}, {})))
	return timer_queue
end

local function is_before(timer, other_timer)
	--: is(timer, Timer); is(other_timer, Timer)
	--: returns(Boolean)
	return timer.due_at_ms < other_timer.due_at_ms or timer.due_at_ms == other_timer.due_at_ms and timer.creation_number < other_timer.creation_number
end

-- Inserts a timer at a free index and restores the heap order.
local function place_in_heap(heap, timer, heap_index)
	--: is(heap, Map(Number, Timer)); is(timer, Timer); is(heap_index, Number)
	--: returns()
	while heap_index > 1 do
		local parent_index = floor(heap_index / 2)
		local parent = heap[parent_index]
		if not parent or not is_before(timer, parent) then break end
		heap[heap_index], parent.heap_index, heap_index = parent, heap_index, parent_index
	end
	while true do
		local child_index = heap_index * 2
		local first_child, second_child = heap[child_index], heap[child_index + 1]
		if second_child and first_child and is_before(second_child, first_child) then first_child, child_index = second_child, child_index + 1 end
		if not first_child or not is_before(first_child, timer) then break end
		heap[heap_index], first_child.heap_index, heap_index = first_child, heap_index, child_index
	end
	heap[heap_index], timer.heap_index = timer, heap_index
end

local function remove_from_heap(self, timer)
	--: is(self, TimerQueue); is(timer, Timer)
	--: returns()
	local heap_index, last_timer = timer.heap_index, self.heap[self.heap_size]
	self.heap[self.heap_size] = nil
	self.heap_size = self.heap_size - 1
	timer.heap_index = 0
	if last_timer and last_timer ~= timer then place_in_heap(self.heap, last_timer, heap_index) end
end

local function add_timer(self, delay_ms, requested_time_ms, callback)
	--: is(self, TimerQueue); is(delay_ms, Number); is(requested_time_ms, Optional(Number)); is(callback, Function({}, {}))
	--: returns(Timer)
	self.created_timer_count = self.created_timer_count + 1
	local timer = { delay_ms = delay_ms, requested_time_ms = requested_time_ms, due_at_ms = 0, creation_number = self.created_timer_count, heap_index = 0, is_finished = false, callback = callback }
	--: is(timer, Timer)
	self.unscheduled_timers[#self.unscheduled_timers + 1] = timer
	local on_timer_added = self.on_timer_added
	if on_timer_added then on_timer_added() end
	return timer
end

-- Runs the callback once, delay_ms after the next call of run_due_timers.
function TimerQueue:schedule_after(delay_ms, callback)
	--: is(delay_ms, Number); is(callback, Function({}, {}))
	--: returns(Timer)
	return add_timer(self, delay_ms, nil, callback)
end

-- Runs the callback once, at time_ms. If that has passed, the next call of run_due_timers runs it.
function TimerQueue:schedule_at(time_ms, callback)
	--: is(time_ms, Number); is(callback, Function({}, {}))
	--: returns(Timer)
	return add_timer(self, 0, time_ms, callback)
end

function TimerQueue:cancel_timer(timer)
	--: is(timer, Timer)
	--: returns()
	timer.is_finished = true
	if timer.heap_index > 0 then remove_from_heap(self, timer) end
end

local function schedule_new_timers(self, now_ms)
	--: is(self, TimerQueue); is(now_ms, Number)
	--: returns()
	local new_timers, no_timers = self.unscheduled_timers, {}
	--: is(no_timers, List(Timer))
	self.unscheduled_timers = no_timers
	for _, timer in ipairs(new_timers) do
		if not timer.is_finished then
			timer.due_at_ms = timer.requested_time_ms or now_ms + timer.delay_ms
			self.heap_size = self.heap_size + 1
			place_in_heap(self.heap, timer, self.heap_size)
		end
	end
end

-- Runs the timers that are due, in the order of their due times. Returns the time in ms after which it has to be called again, or nil if there is no
-- timer. The caller also has to call it after each event. now_ms can be of any clock, as only differences matter.
function TimerQueue:run_due_timers(now_ms)
	--: is(now_ms, Number)
	--: returns(Optional(Number))
	self.last_run_at_ms = now_ms
	schedule_new_timers(self, now_ms)
	local due_timers, heap = {}, self.heap
	--: is(due_timers, List(Timer))
	while true do
		local first_timer = heap[1]
		if not first_timer or first_timer.due_at_ms > now_ms then break end
		remove_from_heap(self, first_timer)
		due_timers[#due_timers + 1] = first_timer
	end
	for _, timer in ipairs(due_timers) do
		-- The callback of an earlier timer may have canceled this one.
		if not timer.is_finished then
			timer.is_finished = true
			timer.callback()
		end
	end
	schedule_new_timers(self, now_ms)
	local next_timer = heap[1]
	return next_timer and max(0, next_timer.due_at_ms - now_ms)
end

M.TimerQueue = TimerQueue

return M
