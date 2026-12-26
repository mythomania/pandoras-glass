-- Which of many positions is the nearest, without looking at all of them: a k-d tree (https://en.wikipedia.org/wiki/K-d_tree) of the points in space, so that neither the poles nor
-- the line of the date are special. A straight line through the Earth is the shorter one whenever the way over it is.
--
--   nearest(positions) -> find(position): which one it is, by its number, or nil if there are none. Of several equally far away, the first
local places = require("places.place")

--: local Position = places.Position
--: Point = { number = Number, x = Number, y = Number, z = Number }

local function point(number, position)
	--: is(number, Number); is(position, Position)
	local north, east = math.rad(position.latitude), math.rad(position.longitude)
	return { number = number, x = math.cos(north) * math.cos(east), y = math.cos(north) * math.sin(east), z = math.sin(north) }
end
--: is_function(point, { Number, Position }, { Point })

local function along(one, axis)
	--: is(one, Point); is(axis, Number)
	if axis == 1 then return one.x elseif axis == 2 then return one.y else return one.z end
end
--: is_function(along, { Point, Number }, { Number })

return function(positions)
	--: is(positions, List(Position))
	-- Of each part from first to last, the one in the middle parts it: none before it is further along the axis, none after it less far.
	local points = {}
	--: is(points, List(Point))
	for i, one in ipairs(positions) do points[i] = point(i, one) end
	local function sort(first, last, axis)
		--: is(first, Number); is(last, Number); is(axis, Number)
		if first >= last then return end
		local middle, low, high = math.floor((first + last) / 2), first, last
		while low < high do
			local pivot, i, k = points[math.floor((low + high) / 2)], low, high
			if not pivot then return end
			local at = along(pivot, axis)
			while i <= k do
				local a, b = points[i], points[k]
				while a and along(a, axis) < at do i = i + 1; a = points[i] end
				while b and along(b, axis) > at do k = k - 1; b = points[k] end
				if i <= k and a and b then
					points[i], points[k] = b, a
					i, k = i + 1, k - 1
				end
			end
			if middle <= k then high = k elseif middle >= i then low = i else break end
		end
		sort(first, middle - 1, axis % 3 + 1)
		sort(middle + 1, last, axis % 3 + 1)
	end
	--: is_function(sort, { Number, Number, Number }, {})
	sort(1, #points, 1)

	return function(position)
		--: is(position, Position)
		local goal, best, least = point(0, position), nil, math.huge
		--: is(best, Optional(Number))
		local function look(first, last, axis)
			--: is(first, Number); is(last, Number); is(axis, Number)
			local middle = math.floor((first + last) / 2)
			local one = points[middle]
			if first > last or not one then return end
			local x, y, z = one.x - goal.x, one.y - goal.y, one.z - goal.z
			local distance, beyond = x * x + y * y + z * z, along(goal, axis) - along(one, axis)
			if distance < least or distance == least and one.number < (best or math.huge) then best, least = one.number, distance end
			local following = axis % 3 + 1
			if beyond <= 0 then look(first, middle - 1, following) else look(middle + 1, last, following) end
			if beyond * beyond > least then return end
			if beyond <= 0 then look(middle + 1, last, following) else look(first, middle - 1, following) end
		end
		--: is_function(look, { Number, Number, Number }, {})
		look(1, #points, 1)
		return best
	end
end
