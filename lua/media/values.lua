-- Numbers that may change with time, such as how loud something is or where it is.
--
--   Value: a Number, or "moving": points in the order of their times. Before the first it's the first's, after the last the last's.
--     to_next: how it gets from a point to the next: "straight"; "smooth": slowly at first and at the end, 3s^2 - 2s^3; or "held": it stays, and jumps
--
--   values.at(value, seconds) -> what it is then
--   values.shifted(value, seconds): the same, as much later
--   values.only(from_seconds, to_seconds): 1 from then to then, and 0 otherwise
--   values.problem_of(value) -> why it makes no sense, or nil
local M = {}

--: Point = { at_seconds = Number, value = Number, to_next = OneOf("straight", "smooth", "held") }
--: Moving = { discriminator = "moving", points = List(Point) }
--: Value = OneOf(Number, Moving)

function M.evaluate_at(value, seconds)
	--: is(value, Value)
	--: is(seconds, Number)
	--: returns(Number)
	if type(value) == "number" then return value end
	local before = nil
	--: is(before, Optional(Point))
	for _, point in ipairs(value.points) do
		if seconds < point.at_seconds then
			if not before then return point.value end
			if before.to_next == "held" then return before.value end
			local share = (seconds - before.at_seconds) / (point.at_seconds - before.at_seconds)
			if before.to_next == "smooth" then share = share * share * (3 - 2 * share) end
			return before.value + (point.value - before.value) * share
		end
		before = point
	end
	return before and before.value or 0
end

function M.shifted(value, seconds)
	--: is(value, Value)
	--: is(seconds, Number)
	--: returns(Value)
	if type(value) == "number" then return value end
	local points = {} --: is(points, List(Point))
	for i, point in ipairs(value.points) do points[i] = { at_seconds = point.at_seconds + seconds, value = point.value, to_next = point.to_next } end
	return { discriminator = "moving", points = points }
end

function M.create_rectangular_pulse(from_seconds, to_seconds)
	--: is(from_seconds, Number)
	--: is(to_seconds, Number)
	--: returns(Value)
	return { discriminator = "moving", points = { { at_seconds = from_seconds - 1, value = 0, to_next = "held" }, { at_seconds = from_seconds, value = 1, to_next = "held" }, { at_seconds = to_seconds, value = 0, to_next = "held" } } }
end

function M.problem_of(value)
	--: is(value, Value)
	--: returns(Optional(String))
	if type(value) == "number" then return (value ~= value or value == math.huge or value == -math.huge) and "a value has to be a number that can be written" or nil end
	local last = nil
	--: is(last, Optional(Number))
	for _, point in ipairs(value.points) do
		if last and point.at_seconds <= last then return "the points of a value have to be in the order of their times" end
		if point.value ~= point.value or math.abs(point.value) == math.huge then return "a value has to be a number that can be written" end
		last = point.at_seconds
	end
	if not last then return "a value that moves needs a point" end
	return nil
end

return M
