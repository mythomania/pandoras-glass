-- Overlapping windows within an area, such as a web page: their positions, sizes, stacking order, and which one is active. It doesn't draw anything or handle input.
--
--   stack.new(w, h) -> a Stack for an area of this size (all lengths are logical pixels)
--     stack:add(id, w, h): adds a window of this size and makes it active. It's placed beside the active one if there is enough space, otherwise slightly offset from it. stack:remove(id): the window below it becomes active
--     stack:raise(id): brings it to the front and makes it active. stack:active() -> its id, or nil
--     stack:move(id, x, y), stack:resize(id, x, y, w, h), stack:fill(id, is_filling): maximizes it, until it's moved
--     stack:fit(w, h): the size of the area has changed. stack:is_single(): two windows don't fit beside each other, so only the active one is shown, and fills the area
--     stack:placed(id) -> its Placed, or nil. order: 1 is the lowest
--   A window can be partly outside, but enough of its top edge stays inside to drag it. If the area shrinks and grows again, windows return to their previous positions.
local M = {}

--: WindowGeometry = { x = Number, y = Number, w = Number, h = Number, order = Number, is_filling = Boolean, is_visible = Boolean }
--: StackedWindow = { id = String, x = Number, y = Number, w = Number, h = Number, is_filling = Boolean }

-- The minimum size of a window, and how much of it stays inside.
local MIN_WIDTH, MIN_HEIGHT, MIN_VISIBLE_LENGTH = 320, 160, 64
M.MIN_WIDTH, M.MIN_HEIGHT = MIN_WIDTH, MIN_HEIGHT
-- The distance of new windows from the edges and from each other.
local GAP, CASCADE_OFFSET = 16, 32

local function clamp(value, min_value, max_value)
	--: is(value, Number); is(min_value, Number); is(max_value, Number)
	--: returns(Number)
	return math.max(min_value, math.min(value, max_value))
end

local WindowStack = {}
WindowStack.__index = WindowStack

function M.create_window_stack(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(WindowStack)
	local windows = {} --: is(windows, List(StackedWindow))
	return setmetatable({ w = w, h = h, windows = windows }, WindowStack)
end

function WindowStack:find_window(id)
	--: is(id, String)
	--: returns(Optional(StackedWindow), Number)
	for index, stacked_window in ipairs(self.windows) do if stacked_window.id == id then return stacked_window, index end end
	return nil, 0
end

function WindowStack:get_active_id()
	--: returns(Optional(String))
	local active_window = self.windows[#self.windows]
	return active_window and active_window.id or nil
end

function WindowStack:add_window(id, w, h)
	--: is(id, String); is(w, Number); is(h, Number)
	--: returns()
	local active_window = self.windows[#self.windows]
	w, h = clamp(w, MIN_WIDTH, math.max(MIN_WIDTH, self.w - 2 * GAP)), clamp(h, MIN_HEIGHT, math.max(MIN_HEIGHT, self.h - 2 * GAP))
	local x, y = (self.w - w) / 2, (self.h - h) / 2
	if active_window then
		if active_window.x + active_window.w + GAP + w + GAP <= self.w then x, y = active_window.x + active_window.w + GAP, active_window.y
		elseif active_window.x - GAP - w >= GAP then x, y = active_window.x - GAP - w, active_window.y
		else x, y = active_window.x + CASCADE_OFFSET, active_window.y + CASCADE_OFFSET end
		if x + w > self.w then x = GAP end
		if y + h > self.h then y = GAP end
	end
	local stacked_window = { id = id, x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h), is_filling = false } --: is(stacked_window, StackedWindow)
	self.windows[#self.windows + 1] = stacked_window
end

function WindowStack:remove_window(id)
	--: is(id, String)
	--: returns()
	local _, index = self:find_window(id)
	if index > 0 then table.remove(self.windows, index) end
end

function WindowStack:raise_window(id)
	--: is(id, String)
	--: returns()
	local stacked_window, index = self:find_window(id)
	if not stacked_window then return end
	table.remove(self.windows, index)
	self.windows[#self.windows + 1] = stacked_window
end

function WindowStack:move_window(id, x, y)
	--: is(id, String); is(x, Number); is(y, Number)
	--: returns()
	local stacked_window = self:find_window(id)
	if stacked_window then stacked_window.x, stacked_window.y, stacked_window.is_filling = x, y, false end
end

function WindowStack:resize_window(id, x, y, w, h)
	--: is(id, String); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns()
	local stacked_window = self:find_window(id)
	if not stacked_window then return end
	-- When the minimum size is reached, the opposite edge stays in place.
	if w < MIN_WIDTH and x ~= stacked_window.x then x = x - (MIN_WIDTH - w) end
	if h < MIN_HEIGHT and y ~= stacked_window.y then y = y - (MIN_HEIGHT - h) end
	stacked_window.x, stacked_window.y, stacked_window.w, stacked_window.h, stacked_window.is_filling = x, y, math.max(MIN_WIDTH, w), math.max(MIN_HEIGHT, h), false
end

function WindowStack:set_filling(id, is_filling)
	--: is(id, String); is(is_filling, Boolean)
	--: returns()
	local stacked_window = self:find_window(id)
	if stacked_window then stacked_window.is_filling = is_filling end
end

function WindowStack:set_area_size(w, h)
	--: is(w, Number); is(h, Number)
	--: returns()
	self.w, self.h = w, h
end

function WindowStack:shows_single_window()
	--: returns(Boolean)
	return self.w < 2 * MIN_WIDTH + 3 * GAP
end

function WindowStack:get_window_geometry(id)
	--: is(id, String)
	--: returns(Optional(WindowGeometry))
	local stacked_window, index = self:find_window(id)
	if not stacked_window then return nil end
	local is_single = self:shows_single_window()
	if is_single or stacked_window.is_filling then return { x = 0, y = 0, w = self.w, h = self.h, order = index, is_filling = true, is_visible = not is_single or index == #self.windows } end
	return { x = clamp(stacked_window.x, MIN_VISIBLE_LENGTH - stacked_window.w, self.w - MIN_VISIBLE_LENGTH), y = clamp(stacked_window.y, 0, math.max(0, self.h - MIN_VISIBLE_LENGTH)), w = stacked_window.w, h = stacked_window.h, order = index, is_filling = false, is_visible = true }
end

return M
