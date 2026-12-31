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
--: SamplingBounds = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- x, y: its first pixel on the grid; w, h: how many it has
--: FilterImageArea = { x = Number, y = Number, width = Number, height = Number }
-- by: how many pixels of the picture before one of this is wide. taps: dx, dy, weight of each sample, in pixels of the picture before. edge: samples stay in there, in the same
--: FilterPass = { output_area = FilterImageArea, source_pixels_per_pixel = Number, samples = List(Number), sampling_bounds = SamplingBounds }
-- by: the scale of the first picture, which shows the content. The last pass draws the result, and its color is changed after it
--: FilterPlan = { content_scale = Number, content_area = FilterImageArea, passes = List(FilterPass), color = Optional(ColorFilter), noise = Optional(NoiseFilter), noise_origin_x = Number, noise_origin_y = Number }

-- As many samples as a pass has at most, as gpu.interface has it.
M.MAX_SAMPLES = 64
-- Weights less than this are left out.
local MIN_WEIGHT = 1 / 1024

local function calculate_gaussian_weights(deviation)
	--: is(deviation, Number)
	--: returns(List(Number))
	local reach, weights, sum = ceil(deviation * 3), {}, 0 --: is(weights, List(Number))
	for offset = -reach, reach do
		local weight = math.exp(-offset * offset / (2 * deviation * deviation))
		weights[#weights + 1], sum = weight, sum + weight
	end
	for index, weight in ipairs(weights) do weights[index] = weight / sum end
	return weights
end

-- `count` box filters after each other, together as wide as a Gaussian with this deviation.
local function calculate_repeated_box_weights(deviation, count)
	--: is(deviation, Number); is(count, Number)
	--: returns(List(Number))
	local half_width = (sqrt(12 * deviation * deviation / count + 1) - 1) / 2
	local whole_half_width, weights = floor(half_width), { 1 } --: is(weights, List(Number))
	for _ = 1, count do
		local next_weights = {} --: is(next_weights, List(Number))
		for index = 1, #weights + 2 * whole_half_width + 2 do
			local sum = 0
			for offset = 0, 2 * whole_half_width + 2 do sum = sum + (weights[index - offset] or 0) * ((offset == 0 or offset == 2 * whole_half_width + 2) and half_width - whole_half_width or 1) end
			next_weights[#next_weights + 1] = sum / (2 * half_width + 1)
		end
		weights = next_weights
	end
	return weights
end

-- The same on both sides, along x or along y.
local function create_samples(weights, is_horizontal)
	--: is(weights, List(Number)); is(is_horizontal, Boolean)
	--: returns(List(Number))
	local samples, middle, first_index, sum = {}, (#weights + 1) / 2, 1, 0 --: is(samples, List(Number))
	while (weights[first_index] or 1) < MIN_WEIGHT or #weights - 2 * (first_index - 1) > M.MAX_SAMPLES do first_index = first_index + 1 end
	for index = first_index, #weights + 1 - first_index do sum = sum + (weights[index] or 0) end
	for index = first_index, #weights + 1 - first_index do
		samples[#samples + 1] = is_horizontal and index - middle or 0
		samples[#samples + 1] = is_horizontal and 0 or index - middle
		samples[#samples + 1] = (weights[index] or 0) / sum
	end
	return samples
end

local SINGLE_SAMPLE = { 0, 0, 1 } --: is(SINGLE_SAMPLE, List(Number))

local function expand_area(area, margin_x, margin_y)
	--: is(area, FilterImageArea); is(margin_x, Number); is(margin_y, Number)
	--: returns(FilterImageArea)
	return { x = area.x - margin_x, y = area.y - margin_y, width = area.width + 2 * margin_x, height = area.height + 2 * margin_y }
end

-- What is needed of a picture for one with pixels `by` times as wide, and `more` around it.
local function calculate_source_area(area, source_pixels_per_pixel, margin)
	--: is(area, FilterImageArea); is(source_pixels_per_pixel, Number); is(margin, Number)
	--: returns(FilterImageArea)
	local x, y = floor(area.x * source_pixels_per_pixel - margin), floor(area.y * source_pixels_per_pixel - margin)
	return { x = x, y = y, width = ceil((area.x + area.width) * source_pixels_per_pixel + margin) - x, height = ceil((area.y + area.height) * source_pixels_per_pixel + margin) - y }
end

local function scale_bounds(bounds, factor)
	--: is(bounds, SamplingBounds); is(factor, Number)
	--: returns(SamplingBounds)
	return { x0 = bounds.x0 * factor, y0 = bounds.y0 * factor, x1 = bounds.x1 * factor, y1 = bounds.y1 * factor }
end

-- How often it's halved, and how far apart the samples are, so that the deviation is the wanted one: halving to level i adds offset^2 * 4^i / 2, and enlarging from there offset^2 * 4^i * 4 / 3.
local function calculate_dual_blur(deviation, pass_count)
	--: is(deviation, Number); is(pass_count, Optional(Number))
	--: returns(Number, Number)
	local function get_sample_offset(count)
		--: is(count, Number)
		--: returns(Number)
		return deviation / sqrt(11 / 18 * (4 ^ count - 1))
	end
	local halving_count = pass_count or 1
	if not pass_count then while halving_count < 8 and get_sample_offset(halving_count + 1) >= 1 do halving_count = halving_count + 1 end end
	return halving_count, get_sample_offset(halving_count)
end

function M.calculate_reach(filter)
	--: is(filter, ImageFilter)
	--: returns(Number)
	if filter.discriminator ~= "blur" then return 0 end
	if filter.method == "box" then return filter.standard_deviation * sqrt(3 * (filter.pass_count or 3)) end
	if filter.method ~= "dual" then return filter.standard_deviation * 3 end
	local halving_count, sample_offset = calculate_dual_blur(filter.standard_deviation, filter.pass_count)
	return 3 * sample_offset * (2 ^ halving_count - 1)
end

local function plan_dual_blur(plan, target, deviation, pass_count, content_bounds)
	--: is(plan, FilterPlan); is(target, FilterImageArea); is(deviation, Number); is(pass_count, Optional(Number)); is(content_bounds, SamplingBounds)
	--: returns()
	local halving_count, sample_offset = calculate_dual_blur(deviation, pass_count)
	local enlarged_areas, halved_areas = { [0] = target }, {} --: is(enlarged_areas, Map(Number, FilterImageArea)); is(halved_areas, Map(Number, FilterImageArea))
	for level = 1, halving_count do enlarged_areas[level] = calculate_source_area(enlarged_areas[level - 1] or target, 0.5, sample_offset + 1) end
	halved_areas[halving_count] = enlarged_areas[halving_count]
	for level = halving_count, 1, -1 do halved_areas[level - 1] = calculate_source_area(halved_areas[level] or target, 2, sample_offset + 1) end
	plan.content_area = halved_areas[0] or target
	for level = 1, halving_count do
		plan.passes[#plan.passes + 1] = { output_area = halved_areas[level] or target, source_pixels_per_pixel = 2, sampling_bounds = scale_bounds(content_bounds, 0.5 ^ (level - 1)), samples = { 0, 0, 0.5, -sample_offset, -sample_offset, 0.125, sample_offset, -sample_offset, 0.125, -sample_offset, sample_offset, 0.125, sample_offset, sample_offset, 0.125 } }
	end
	local half_offset, side_weight, corner_weight = sample_offset / 2, 1 / 12, 1 / 6
	for level = halving_count, 1, -1 do
		plan.passes[#plan.passes + 1] = { output_area = enlarged_areas[level - 1] or target, source_pixels_per_pixel = 0.5, sampling_bounds = scale_bounds(content_bounds, 0.5 ^ level), samples = { -sample_offset, 0, side_weight, sample_offset, 0, side_weight, 0, -sample_offset, side_weight, 0, sample_offset, side_weight, -half_offset, -half_offset, corner_weight, half_offset, -half_offset, corner_weight, -half_offset, half_offset, corner_weight, half_offset, half_offset, corner_weight } }
	end
end

function M.create_filter_plan(filter, scale, x0, y0, x1, y1, content_bounds, left, top)
	--: is(filter, ImageFilter); is(scale, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(content_bounds, SamplingBounds); is(left, Number); is(top, Number)
	--: returns(FilterPlan)
	local target = { x = x0, y = y0, width = x1 - x0, height = y1 - y0 } --: is(target, FilterImageArea)
	local plan = { content_scale = 1, content_area = target, passes = {}, color = nil, noise = nil, noise_origin_x = left, noise_origin_y = top } --: is(plan, FilterPlan)
	local deviation = filter.discriminator == "blur" and filter.standard_deviation * scale or 0
	if filter.discriminator == "color" then plan.color = filter
	elseif filter.discriminator == "noise" then plan.noise = filter
	else plan.noise = nil end
	if filter.discriminator ~= "blur" or deviation < 0.2 then
		plan.passes[#plan.passes + 1] = { output_area = target, source_pixels_per_pixel = 1, samples = SINGLE_SAMPLE, sampling_bounds = content_bounds }
		return plan
	end
	if filter.method == "dual" then
		plan_dual_blur(plan, target, deviation, filter.pass_count, content_bounds)
		return plan
	end
	local halving_count = max(0, floor(math.log(deviation / 2) / math.log(2)))
	local content_scale = 0.5 ^ halving_count
	-- Making it smaller and interpolating blurs a little as well.
	local scaled_deviation = halving_count > 0 and sqrt(deviation * deviation * content_scale * content_scale - 0.25) or deviation
	local weights = filter.method == "box" and calculate_repeated_box_weights(scaled_deviation, filter.pass_count or 3) or calculate_gaussian_weights(scaled_deviation)
	local horizontal_samples, vertical_samples = create_samples(weights, true), create_samples(weights, false)
	local reach = -(horizontal_samples[1] or 0)
	local scaled_area, scaled_bounds = halving_count > 0 and calculate_source_area(target, content_scale, 1) or target, scale_bounds(content_bounds, content_scale)
	plan.content_scale, plan.content_area = content_scale, expand_area(scaled_area, reach, reach)
	plan.passes[#plan.passes + 1] = { output_area = expand_area(scaled_area, 0, reach), source_pixels_per_pixel = 1, samples = horizontal_samples, sampling_bounds = scaled_bounds }
	plan.passes[#plan.passes + 1] = { output_area = scaled_area, source_pixels_per_pixel = 1, samples = vertical_samples, sampling_bounds = scaled_bounds }
	if halving_count > 0 then plan.passes[#plan.passes + 1] = { output_area = target, source_pixels_per_pixel = content_scale, samples = SINGLE_SAMPLE, sampling_bounds = scaled_bounds } end
	return plan
end

return M
