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

--: Placed = { x = Number, y = Number, w = Number, h = Number, order = Number, is_filling = Boolean, is_shown = Boolean }
--: One = { id = String, x = Number, y = Number, w = Number, h = Number, is_filling = Boolean }

-- The minimum size of a window, and how much of it stays inside.
local LEAST_W, LEAST_H, REACH = 320, 160, 64
M.LEAST_W, M.LEAST_H = LEAST_W, LEAST_H
-- The distance of new windows from the edges and from each other.
local GAP, STEP = 16, 32

local function clamp(value, least, most)
	--: is(value, Number); is(least, Number); is(most, Number)
	return math.max(least, math.min(value, most))
end
--: is_function(clamp, { Number, Number, Number }, { Number })

local Stack = {}
Stack.__index = Stack

function M.new(w, h)
	--: is(w, Number); is(h, Number)
	local all = {} --: is(all, List(One))
	return setmetatable({ w = w, h = h, all = all }, Stack)
end
--: is_function(M.new, { Number, Number }, { Stack })

function Stack:find(id)
	--: is(id, String)
	for i, one in ipairs(self.all) do if one.id == id then return one, i end end
	return nil, 0
end
--: is_function(Stack.find, { Stack, String }, { Optional(One), Number })

function Stack:active()
	local last = self.all[#self.all]
	return last and last.id or nil
end
--: is_function(Stack.active, { Stack }, { Optional(String) })

function Stack:add(id, w, h)
	--: is(id, String); is(w, Number); is(h, Number)
	local last = self.all[#self.all]
	w, h = clamp(w, LEAST_W, math.max(LEAST_W, self.w - 2 * GAP)), clamp(h, LEAST_H, math.max(LEAST_H, self.h - 2 * GAP))
	local x, y = (self.w - w) / 2, (self.h - h) / 2
	if last then
		if last.x + last.w + GAP + w + GAP <= self.w then x, y = last.x + last.w + GAP, last.y
		elseif last.x - GAP - w >= GAP then x, y = last.x - GAP - w, last.y
		else x, y = last.x + STEP, last.y + STEP end
		if x + w > self.w then x = GAP end
		if y + h > self.h then y = GAP end
	end
	local one = { id = id, x = math.floor(x), y = math.floor(y), w = math.floor(w), h = math.floor(h), is_filling = false } --: is(one, One)
	self.all[#self.all + 1] = one
end
--: is_function(Stack.add, { Stack, String, Number, Number }, {})

function Stack:remove(id)
	--: is(id, String)
	local _, i = self:find(id)
	if i > 0 then table.remove(self.all, i) end
end
--: is_function(Stack.remove, { Stack, String }, {})

function Stack:raise(id)
	--: is(id, String)
	local one, i = self:find(id)
	if not one then return end
	table.remove(self.all, i)
	self.all[#self.all + 1] = one
end
--: is_function(Stack.raise, { Stack, String }, {})

function Stack:move(id, x, y)
	--: is(id, String); is(x, Number); is(y, Number)
	local one = self:find(id)
	if one then one.x, one.y, one.is_filling = x, y, false end
end
--: is_function(Stack.move, { Stack, String, Number, Number }, {})

function Stack:resize(id, x, y, w, h)
	--: is(id, String); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	local one = self:find(id)
	if not one then return end
	-- When the minimum size is reached, the opposite edge stays in place.
	if w < LEAST_W and x ~= one.x then x = x - (LEAST_W - w) end
	if h < LEAST_H and y ~= one.y then y = y - (LEAST_H - h) end
	one.x, one.y, one.w, one.h, one.is_filling = x, y, math.max(LEAST_W, w), math.max(LEAST_H, h), false
end
--: is_function(Stack.resize, { Stack, String, Number, Number, Number, Number }, {})

function Stack:fill(id, is_filling)
	--: is(id, String); is(is_filling, Boolean)
	local one = self:find(id)
	if one then one.is_filling = is_filling end
end
--: is_function(Stack.fill, { Stack, String, Boolean }, {})

function Stack:fit(w, h)
	--: is(w, Number); is(h, Number)
	self.w, self.h = w, h
end
--: is_function(Stack.fit, { Stack, Number, Number }, {})

function Stack:is_single() return self.w < 2 * LEAST_W + 3 * GAP end
--: is_function(Stack.is_single, { Stack }, { Boolean })

function Stack:placed(id)
	--: is(id, String)
	local one, i = self:find(id)
	if not one then return nil end
	local is_single = self:is_single()
	if is_single or one.is_filling then return { x = 0, y = 0, w = self.w, h = self.h, order = i, is_filling = true, is_shown = not is_single or i == #self.all } end
	return { x = clamp(one.x, REACH - one.w, self.w - REACH), y = clamp(one.y, 0, math.max(0, self.h - REACH)), w = one.w, h = one.h, order = i, is_filling = false, is_shown = true }
end
--: is_function(Stack.placed, { Stack, String }, { Optional(Placed) })

return M
