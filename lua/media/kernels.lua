-- Weights for blurring and resizing, as docs/making.md defines them. Renderers that accept weights use these.
local M = {}

-- By the distance in pixels, from -radius to radius. Their sum is 1.
--: KernelWeights = Map(Number, Number)
-- first_pixel: the pixel that the first weight is for. It can be outside of the image: then the color at the edge is used. The sum of the
-- weights is 1.
--: WeightedRange = { first_pixel = Number, weights = List(Number) }

local abs, ceil, floor, exp, pi, sin = math.abs, math.ceil, math.floor, math.exp, math.pi, math.sin

-- Beyond 5 standard deviations, all weights together are less than 1e-6.
local MAX_DEVIATIONS = 5

local function normalize(weights, radius)
	--: is(weights, KernelWeights)
	--: is(radius, Number)
	--: returns(KernelWeights, Number)
	local sum = 0
	for pixel = -radius, radius do sum = sum + (weights[pixel] or 0) end
	for pixel = -radius, radius do weights[pixel] = (weights[pixel] or 0) / sum end
	return weights, radius
end

-- Returns the weights and the radius. Each weight is the integral of the Gaussian over the pixel.
function M.create_integrated_gaussian(standard_deviation)
	--: is(standard_deviation, Number)
	--: returns(KernelWeights, Number)
	local radius, weights = ceil(MAX_DEVIATIONS * standard_deviation) + 1, {}
	--: is(weights, KernelWeights)
	-- Simpson's rule. Narrow Gaussians need more intervals.
	local interval_count = 2 * ceil(4 + 4 / standard_deviation)
	if interval_count > 4000 then
		weights[0] = 1
		return weights, 0
	end
	for pixel = -radius, radius do
		local sum = 0
		for interval = 0, interval_count do
			local deviations = (pixel - 0.5 + interval / interval_count) / standard_deviation
			sum = sum + ((interval == 0 or interval == interval_count) and 1 or interval % 2 == 1 and 4 or 2) * exp(-deviations * deviations / 2)
		end
		weights[pixel] = sum
	end
	return normalize(weights, radius)
end

-- Returns the weights and the radius. Each weight is the Gaussian at the center of the pixel, for images that are blurred again with
-- integrated weights.
function M.create_sampled_gaussian(standard_deviation, max_radius)
	--: is(standard_deviation, Number)
	--: is(max_radius, Number)
	--: returns(KernelWeights, Number)
	local radius, weights = math.min(max_radius, ceil(MAX_DEVIATIONS * standard_deviation)), {}
	--: is(weights, KernelWeights)
	for pixel = -radius, radius do weights[pixel] = exp(-pixel * pixel / (2 * standard_deviation * standard_deviation)) end
	return normalize(weights, radius)
end

local function sinc(deviations)
	--: is(deviations, Number)
	--: returns(Number)
	return deviations == 0 and 1 or sin(pi * deviations) / (pi * deviations)
end

-- Returns the weights of the source pixels for each new pixel, from 0.
function M.create_resizing_weights(kernel, source_size, result_size)
	--: is(kernel, OneOf("lanczos3", "triangle"))
	--: is(source_size, Number)
	--: is(result_size, Number)
	--: returns(Map(Number, WeightedRange))
	local source_pixels_per_pixel, weighted_ranges = source_size / result_size, {}
	--: is(weighted_ranges, Map(Number, WeightedRange))
	local support_scale = math.max(1, source_pixels_per_pixel)
	local support = kernel == "triangle" and 1 or 3
	for result_pixel = 0, result_size - 1 do
		local center, weights, sum = (result_pixel + 0.5) * source_pixels_per_pixel, {}, 0
		--: is(weights, List(Number))
		local first_pixel = floor(center - support * support_scale)
		for source_pixel = first_pixel, ceil(center + support * support_scale) do
			local distance = abs((source_pixel + 0.5 - center) / support_scale)
			local weight = distance >= support and 0 or kernel == "triangle" and 1 - distance or sinc(distance) * sinc(distance / 3)
			weights[#weights + 1], sum = weight, sum + weight
		end
		for pixel, weight in ipairs(weights) do weights[pixel] = weight / sum end
		weighted_ranges[result_pixel] = { first_pixel = first_pixel, weights = weights }
	end
	return weighted_ranges
end

-- Returns how many pixels to add at both ends of the source, and how many new pixels these become. With this padding in the color of the
-- edge, the pixels in between don't depend on what the program does beyond the edges.
function M.measure_padding(kernel, source_size, result_size)
	--: is(kernel, OneOf("lanczos3", "triangle"))
	--: is(source_size, Number)
	--: is(result_size, Number)
	--: returns(Number, Number)
	local common_divisor, remainder = source_size, result_size
	while remainder > 0 do common_divisor, remainder = remainder, common_divisor % remainder end
	local smallest_source_padding = source_size / common_divisor
	local factor = ceil(((kernel == "triangle" and 1 or 3) * math.max(1, source_size / result_size) + 1) / smallest_source_padding)
	return smallest_source_padding * factor, result_size / common_divisor * factor
end

return M
