-- How the blur, colors and noise of draw.list's `filter` are calculated: as a chain of passes, each of which makes a picture from the one before. For draw.list; the painters do the rest.
--
--   filter.plan(what, scale, x0, y0, x1, y1, edge, left, top) -> Plan
--     x0 to y1: what is drawn, whole device pixels. edge: the content's box; beyond it, its outermost pixels go on. left, top: where the pattern of noise begins
--   filter.reach(what) -> up to how far around a point its result depends on the content, in the unit of what.radius
--
-- A Gaussian is calculated at a scale where its deviation is 2 to 4 pixels, since nothing smaller is left in the result anyway. All pictures lie on grids that begin at 0, so that a part that is drawn again fits the rest.
local ceil, floor, max, min, sqrt = math.ceil, math.floor, math.max, math.min, math.sqrt

local M = {}

-- radius: the deviation, as in CSS's blur(). method: "gaussian", "box" (`passes` box filters after each other) or "dual" (halved `passes` times and enlarged again); passes nil: as many as fit the radius
--: Blur = { kind = "blur", radius = Number, method = String, passes = Optional(Number) }
-- 1: unchanged, as CSS's functions of these names, in this order
--: Color = { kind = "color", brightness = Number, contrast = Number, saturation = Number }
-- amount: how far apart the lightest and the darkest change are
--: Noise = { kind = "noise", amount = Number }
--: Filter = OneOf(Blur, Color, Noise)
--: Edge = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- x, y: its first pixel on the grid; w, h: how many it has
--: Picture = { x = Number, y = Number, w = Number, h = Number }
-- by: how many pixels of the picture before one of this is wide. taps: dx, dy, weight of each sample, in pixels of the picture before. edge: samples stay in there, in the same
--: Pass = { to = Picture, by = Number, taps = List(Number), edge = Edge }
-- by: the scale of the first picture, which shows the content. The last pass draws the result, and its color is changed after it
--: Plan = { by = Number, first = Picture, passes = List(Pass), color = Optional(Color), noise = Optional(Noise), left = Number, top = Number }

-- As many samples as a pass has at most, as gpu.interface has it.
M.MOST = 64
-- Weights less than this are left out.
local LEAST = 1 / 1024

local function weights_of(deviation)
	--: is(deviation, Number)
	local far, out, sum = ceil(deviation * 3), {}, 0 --: is(out, List(Number))
	for i = -far, far do
		local one = math.exp(-i * i / (2 * deviation * deviation))
		out[#out + 1], sum = one, sum + one
	end
	for i, one in ipairs(out) do out[i] = one / sum end
	return out
end
--: is_function(weights_of, { Number }, { List(Number) })

-- `count` box filters after each other, together as wide as a Gaussian with this deviation.
local function boxes_of(deviation, count)
	--: is(deviation, Number); is(count, Number)
	local half = (sqrt(12 * deviation * deviation / count + 1) - 1) / 2
	local whole, all = floor(half), { 1 } --: is(all, List(Number))
	for _ = 1, count do
		local new = {} --: is(new, List(Number))
		for i = 1, #all + 2 * whole + 2 do
			local sum = 0
			for k = 0, 2 * whole + 2 do sum = sum + (all[i - k] or 0) * ((k == 0 or k == 2 * whole + 2) and half - whole or 1) end
			new[#new + 1] = sum / (2 * half + 1)
		end
		all = new
	end
	return all
end
--: is_function(boxes_of, { Number, Number }, { List(Number) })

-- The same on both sides, along x or along y.
local function taps_of(weights, is_across)
	--: is(weights, List(Number)); is(is_across, Boolean)
	local out, middle, first, sum = {}, (#weights + 1) / 2, 1, 0 --: is(out, List(Number))
	while (weights[first] or 1) < LEAST or #weights - 2 * (first - 1) > M.MOST do first = first + 1 end
	for i = first, #weights + 1 - first do sum = sum + (weights[i] or 0) end
	for i = first, #weights + 1 - first do
		out[#out + 1] = is_across and i - middle or 0
		out[#out + 1] = is_across and 0 or i - middle
		out[#out + 1] = (weights[i] or 0) / sum
	end
	return out
end
--: is_function(taps_of, { List(Number), Boolean }, { List(Number) })

local ONE = { 0, 0, 1 } --: is(ONE, List(Number))

local function grown(of, x, y)
	--: is(of, Picture); is(x, Number); is(y, Number)
	return { x = of.x - x, y = of.y - y, w = of.w + 2 * x, h = of.h + 2 * y }
end
--: is_function(grown, { Picture, Number, Number }, { Picture })

-- What is needed of a picture for one with pixels `by` times as wide, and `more` around it.
local function before(of, by, more)
	--: is(of, Picture); is(by, Number); is(more, Number)
	local x, y = floor(of.x * by - more), floor(of.y * by - more)
	return { x = x, y = y, w = ceil((of.x + of.w) * by + more) - x, h = ceil((of.y + of.h) * by + more) - y }
end
--: is_function(before, { Picture, Number, Number }, { Picture })

local function scaled(edge, by)
	--: is(edge, Edge); is(by, Number)
	return { x0 = edge.x0 * by, y0 = edge.y0 * by, x1 = edge.x1 * by, y1 = edge.y1 * by }
end
--: is_function(scaled, { Edge, Number }, { Edge })

-- How often it's halved, and how far apart the samples are, so that the deviation is the wanted one: halving to level i adds offset^2 * 4^i / 2, and enlarging from there offset^2 * 4^i * 4 / 3.
local function dual_of(deviation, passes)
	--: is(deviation, Number); is(passes, Optional(Number))
	local function offset(count)
		--: is(count, Number)
		return deviation / sqrt(11 / 18 * (4 ^ count - 1))
	end
	--: is_function(offset, { Number }, { Number })
	local count = passes or 1
	if not passes then while count < 8 and offset(count + 1) >= 1 do count = count + 1 end end
	return count, offset(count)
end
--: is_function(dual_of, { Number, Optional(Number) }, { Number, Number })

function M.reach(what)
	--: is(what, Filter)
	if what.kind ~= "blur" then return 0 end
	if what.method == "box" then return what.radius * sqrt(3 * (what.passes or 3)) end
	if what.method ~= "dual" then return what.radius * 3 end
	local count, offset = dual_of(what.radius, what.passes)
	return 3 * offset * (2 ^ count - 1)
end
--: is_function(M.reach, { Filter }, { Number })

local function dual(plan, target, deviation, passes, edge)
	--: is(plan, Plan); is(target, Picture); is(deviation, Number); is(passes, Optional(Number)); is(edge, Edge)
	local count, o = dual_of(deviation, passes)
	local up, down = { [0] = target }, {} --: is(up, Map(Number, Picture)); is(down, Map(Number, Picture))
	for i = 1, count do up[i] = before(up[i - 1] or target, 0.5, o + 1) end
	down[count] = up[count]
	for i = count, 1, -1 do down[i - 1] = before(down[i] or target, 2, o + 1) end
	plan.first = down[0] or target
	for i = 1, count do
		plan.passes[#plan.passes + 1] = { to = down[i] or target, by = 2, edge = scaled(edge, 0.5 ^ (i - 1)), taps = { 0, 0, 0.5, -o, -o, 0.125, o, -o, 0.125, -o, o, 0.125, o, o, 0.125 } }
	end
	local h, one, two = o / 2, 1 / 12, 1 / 6
	for i = count, 1, -1 do
		plan.passes[#plan.passes + 1] = { to = up[i - 1] or target, by = 0.5, edge = scaled(edge, 0.5 ^ i), taps = { -o, 0, one, o, 0, one, 0, -o, one, 0, o, one, -h, -h, two, h, -h, two, -h, h, two, h, h, two } }
	end
end
--: is_function(dual, { Plan, Picture, Number, Optional(Number), Edge }, {})

function M.plan(what, scale, x0, y0, x1, y1, edge, left, top)
	--: is(what, Filter); is(scale, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(edge, Edge); is(left, Number); is(top, Number)
	local target = { x = x0, y = y0, w = x1 - x0, h = y1 - y0 } --: is(target, Picture)
	local plan = { by = 1, first = target, passes = {}, color = nil, noise = nil, left = left, top = top } --: is(plan, Plan)
	local deviation = what.kind == "blur" and what.radius * scale or 0
	if what.kind == "color" then plan.color = what
	elseif what.kind == "noise" then plan.noise = what
	else plan.noise = nil end
	if what.kind ~= "blur" or deviation < 0.2 then
		plan.passes[#plan.passes + 1] = { to = target, by = 1, taps = ONE, edge = edge }
		return plan
	end
	if what.method == "dual" then
		dual(plan, target, deviation, what.passes, edge)
		return plan
	end
	local halved = max(0, floor(math.log(deviation / 2) / math.log(2)))
	local by = 0.5 ^ halved
	-- Making it smaller and interpolating blurs a little as well.
	local own = halved > 0 and sqrt(deviation * deviation * by * by - 0.25) or deviation
	local weights = what.method == "box" and boxes_of(own, what.passes or 3) or weights_of(own)
	local across, down = taps_of(weights, true), taps_of(weights, false)
	local more = -(across[1] or 0)
	local inner, there = halved > 0 and before(target, by, 1) or target, scaled(edge, by)
	plan.by, plan.first = by, grown(inner, more, more)
	plan.passes[#plan.passes + 1] = { to = grown(inner, 0, more), by = 1, taps = across, edge = there }
	plan.passes[#plan.passes + 1] = { to = inner, by = 1, taps = down, edge = there }
	if halved > 0 then plan.passes[#plan.passes + 1] = { to = target, by = by, taps = ONE, edge = there } end
	return plan
end
--: is_function(M.plan, { Filter, Number, Number, Number, Number, Number, Edge, Number, Number }, { Plan })

return M
