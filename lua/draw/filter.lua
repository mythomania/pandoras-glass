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
--: BlurFilter = { discriminator = "blur", standard_deviation = Number, method = String, pass_count = Optional(Number) }
-- 1: unchanged, as CSS's functions of these names, in this order
--: ColorFilter = { discriminator = "color", brightness = Number, contrast = Number, saturation = Number }
-- amount: how far apart the lightest and the darkest change are
--: NoiseFilter = { discriminator = "noise", peak_to_peak_amplitude = Number }
--: ImageFilter = OneOf(BlurFilter, ColorFilter, NoiseFilter)
--: Edge = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- x, y: its first pixel on the grid; w, h: how many it has
--: FilterImageArea = { x = Number, y = Number, width = Number, height = Number }
-- by: how many pixels of the picture before one of this is wide. taps: dx, dy, weight of each sample, in pixels of the picture before. edge: samples stay in there, in the same
--: FilterPass = { output_area = FilterImageArea, source_pixels_per_pixel = Number, samples = List(Number), sampling_bounds = Edge }
-- by: the scale of the first picture, which shows the content. The last pass draws the result, and its color is changed after it
--: FilterPlan = { content_scale = Number, content_area = FilterImageArea, passes = List(FilterPass), color = Optional(ColorFilter), noise = Optional(NoiseFilter), noise_origin_x = Number, noise_origin_y = Number }

-- As many samples as a pass has at most, as gpu.interface has it.
M.MAX_SAMPLES = 64
-- Weights less than this are left out.
local MIN_WEIGHT = 1 / 1024

local function calculate_gaussian_weights(deviation)
	--: is(deviation, Number)
	--: returns(List(Number))
	local far, out, sum = ceil(deviation * 3), {}, 0 --: is(out, List(Number))
	for i = -far, far do
		local one = math.exp(-i * i / (2 * deviation * deviation))
		out[#out + 1], sum = one, sum + one
	end
	for i, one in ipairs(out) do out[i] = one / sum end
	return out
end

-- `count` box filters after each other, together as wide as a Gaussian with this deviation.
local function calculate_repeated_box_weights(deviation, count)
	--: is(deviation, Number); is(count, Number)
	--: returns(List(Number))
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

-- The same on both sides, along x or along y.
local function create_samples(weights, is_across)
	--: is(weights, List(Number)); is(is_across, Boolean)
	--: returns(List(Number))
	local out, middle, first, sum = {}, (#weights + 1) / 2, 1, 0 --: is(out, List(Number))
	while (weights[first] or 1) < MIN_WEIGHT or #weights - 2 * (first - 1) > M.MAX_SAMPLES do first = first + 1 end
	for i = first, #weights + 1 - first do sum = sum + (weights[i] or 0) end
	for i = first, #weights + 1 - first do
		out[#out + 1] = is_across and i - middle or 0
		out[#out + 1] = is_across and 0 or i - middle
		out[#out + 1] = (weights[i] or 0) / sum
	end
	return out
end

local SINGLE_SAMPLE = { 0, 0, 1 } --: is(SINGLE_SAMPLE, List(Number))

local function expand_area(of, x, y)
	--: is(of, FilterImageArea); is(x, Number); is(y, Number)
	--: returns(FilterImageArea)
	return { x = of.x - x, y = of.y - y, width = of.width + 2 * x, height = of.height + 2 * y }
end

-- What is needed of a picture for one with pixels `by` times as wide, and `more` around it.
local function calculate_source_area(of, by, more)
	--: is(of, FilterImageArea); is(by, Number); is(more, Number)
	--: returns(FilterImageArea)
	local x, y = floor(of.x * by - more), floor(of.y * by - more)
	return { x = x, y = y, width = ceil((of.x + of.width) * by + more) - x, height = ceil((of.y + of.height) * by + more) - y }
end

local function scale_bounds(edge, by)
	--: is(edge, Edge); is(by, Number)
	--: returns(Edge)
	return { x0 = edge.x0 * by, y0 = edge.y0 * by, x1 = edge.x1 * by, y1 = edge.y1 * by }
end

-- How often it's halved, and how far apart the samples are, so that the deviation is the wanted one: halving to level i adds offset^2 * 4^i / 2, and enlarging from there offset^2 * 4^i * 4 / 3.
local function calculate_dual_blur(deviation, passes)
	--: is(deviation, Number); is(passes, Optional(Number))
	--: returns(Number, Number)
	local function offset(count)
		--: is(count, Number)
		--: returns(Number)
		return deviation / sqrt(11 / 18 * (4 ^ count - 1))
	end
	local count = passes or 1
	if not passes then while count < 8 and offset(count + 1) >= 1 do count = count + 1 end end
	return count, offset(count)
end

function M.calculate_reach(what)
	--: is(what, ImageFilter)
	--: returns(Number)
	if what.discriminator ~= "blur" then return 0 end
	if what.method == "box" then return what.standard_deviation * sqrt(3 * (what.pass_count or 3)) end
	if what.method ~= "dual" then return what.standard_deviation * 3 end
	local count, offset = calculate_dual_blur(what.standard_deviation, what.pass_count)
	return 3 * offset * (2 ^ count - 1)
end

local function plan_dual_blur(plan, target, deviation, passes, edge)
	--: is(plan, FilterPlan); is(target, FilterImageArea); is(deviation, Number); is(passes, Optional(Number)); is(edge, Edge)
	--: returns()
	local count, o = calculate_dual_blur(deviation, passes)
	local up, down = { [0] = target }, {} --: is(up, Map(Number, FilterImageArea)); is(down, Map(Number, FilterImageArea))
	for i = 1, count do up[i] = calculate_source_area(up[i - 1] or target, 0.5, o + 1) end
	down[count] = up[count]
	for i = count, 1, -1 do down[i - 1] = calculate_source_area(down[i] or target, 2, o + 1) end
	plan.content_area = down[0] or target
	for i = 1, count do
		plan.passes[#plan.passes + 1] = { output_area = down[i] or target, source_pixels_per_pixel = 2, sampling_bounds = scale_bounds(edge, 0.5 ^ (i - 1)), samples = { 0, 0, 0.5, -o, -o, 0.125, o, -o, 0.125, -o, o, 0.125, o, o, 0.125 } }
	end
	local h, one, two = o / 2, 1 / 12, 1 / 6
	for i = count, 1, -1 do
		plan.passes[#plan.passes + 1] = { output_area = up[i - 1] or target, source_pixels_per_pixel = 0.5, sampling_bounds = scale_bounds(edge, 0.5 ^ i), samples = { -o, 0, one, o, 0, one, 0, -o, one, 0, o, one, -h, -h, two, h, -h, two, -h, h, two, h, h, two } }
	end
end

function M.create_filter_plan(what, scale, x0, y0, x1, y1, content_bounds, left, top)
	--: is(what, ImageFilter); is(scale, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(content_bounds, Edge); is(left, Number); is(top, Number)
	--: returns(FilterPlan)
	local target = { x = x0, y = y0, width = x1 - x0, height = y1 - y0 } --: is(target, FilterImageArea)
	local plan = { content_scale = 1, content_area = target, passes = {}, color = nil, noise = nil, noise_origin_x = left, noise_origin_y = top } --: is(plan, FilterPlan)
	local deviation = what.discriminator == "blur" and what.standard_deviation * scale or 0
	if what.discriminator == "color" then plan.color = what
	elseif what.discriminator == "noise" then plan.noise = what
	else plan.noise = nil end
	if what.discriminator ~= "blur" or deviation < 0.2 then
		plan.passes[#plan.passes + 1] = { output_area = target, source_pixels_per_pixel = 1, samples = SINGLE_SAMPLE, sampling_bounds = content_bounds }
		return plan
	end
	if what.method == "dual" then
		plan_dual_blur(plan, target, deviation, what.pass_count, content_bounds)
		return plan
	end
	local halved = max(0, floor(math.log(deviation / 2) / math.log(2)))
	local by = 0.5 ^ halved
	-- Making it smaller and interpolating blurs a little as well.
	local own = halved > 0 and sqrt(deviation * deviation * by * by - 0.25) or deviation
	local weights = what.method == "box" and calculate_repeated_box_weights(own, what.pass_count or 3) or calculate_gaussian_weights(own)
	local across, down = create_samples(weights, true), create_samples(weights, false)
	local more = -(across[1] or 0)
	local inner, there = halved > 0 and calculate_source_area(target, by, 1) or target, scale_bounds(content_bounds, by)
	plan.content_scale, plan.content_area = by, expand_area(inner, more, more)
	plan.passes[#plan.passes + 1] = { output_area = expand_area(inner, 0, more), source_pixels_per_pixel = 1, samples = across, sampling_bounds = there }
	plan.passes[#plan.passes + 1] = { output_area = inner, source_pixels_per_pixel = 1, samples = down, sampling_bounds = there }
	if halved > 0 then plan.passes[#plan.passes + 1] = { output_area = target, source_pixels_per_pixel = by, samples = SINGLE_SAMPLE, sampling_bounds = there } end
	return plan
end

return M
