-- How a picture is resampled when it's shown larger, smaller or turned. Both
-- painters (draw.painter) get the weights of the source pixels from here, as a
-- table.
--
--   scaling.nearest, linear, bicubic, lanczos: Scalings. linear, the default, interpolates
--     when enlarging and averages the covered area when shrinking
--   scaling.taps(memory, scaling, ratio) -> Taps; ratio: source pixels per screen pixel
--   scaling.HALF: the maximum number of source pixels used on each side
--
-- A custom Scaling is a table like these.
local memories = require("bind.memory")

local abs, ceil, floor, max, min, pi, sin = math.abs, math.ceil, math.floor, math.max, math.min, math.pi, math.sin

-- weight(distance, ratio): the weight of a source pixel. distance: from the sampled point, between -reach and reach. When shrinking,
-- the kernel is stretched by ratio, which is at least 1. The weights are normalized, so they needn't add up to 1.
--: Kernel = { support_radius = Number, weight = Function({ Number, Number }, { Number }) }
-- moving: a faster replacement while the size or angle changes; nil: none. The processor also shows it until the actual one is
-- finished, so slow Scalings should have one. finer: how many halvings above the needed size the source for shrinking is
-- quick: what the processor shows of a large picture until it has calculated the pixels as requested; nil: `moving`. narrow: takes the same source pixels when shrinking as when enlarging,
-- which is faster but leaves some out, and repeats every other row
--: Scaling = { enlarging_kernel = Kernel, shrinking_kernel = Kernel, scaling_while_resizing = Optional(Scaling), preview_scaling = Optional(Scaling), skips_source_pixels = Optional(Boolean), source_oversampling_log2 = Number }
-- For a point `phase` / PHASES pixels after the center of pixel i, the weight of pixel i + first + k is weights[phase * count + k], for 0 <= k < count.
-- shares: the same weights as whole numbers that add up to SHARES; nil if some are negative. This is for integer arithmetic: two channels of a pixel times SHARES fit into 31 bits.
--: Taps = { weights = memories.Floats, tap_count = Number, first_tap_offset = Number, integer_weights = Optional(memories.Int32s) }

local M = {}

local PHASES = 256
M.PHASES = PHASES
M.MAX_TAPS_PER_SIDE = 12
local INTEGER_WEIGHT_SUM = 128
M.INTEGER_WEIGHT_SUM = INTEGER_WEIGHT_SUM

local function sinc(x)
	--: is(x, Number)
	--: returns(Number)
	return x == 0 and 1 or sin(pi * x) / (pi * x)
end

-- If two pixels are equally far away, the later one. Also takes a single pixel when shrinking.
local nearest_kernel = { support_radius = 0.5, weight = function(distance, ratio) return distance * ratio > -0.5 and distance * ratio <= 0.5 and 1 or 0 end }
--: is(nearest_kernel, Kernel)
local linear_kernel = { support_radius = 1, weight = function(distance) return max(0, 1 - abs(distance)) end }
--: is(linear_kernel, Kernel)
-- The fraction of the source pixel that lies within the area of the screen pixel.
local area_average_kernel = { support_radius = 1, weight = function(distance, ratio) return max(0, min(1, (0.5 - abs(distance)) * ratio + 0.5)) end }
--: is(area_average_kernel, Kernel)
-- Keys, "Cubic convolution interpolation for digital image processing" (1981), a = -1/2, also known as Catmull-Rom.
local catmull_rom_kernel = { support_radius = 2, weight = function(distance)
	distance = abs(distance)
	if distance < 1 then return (1.5 * distance - 2.5) * distance * distance + 1 end
	return distance < 2 and ((-0.5 * distance + 2.5) * distance - 4) * distance + 2 or 0
end }
--: is(catmull_rom_kernel, Kernel)
local lanczos3_kernel = { support_radius = 3, weight = function(distance) return abs(distance) < 3 and sinc(distance) * sinc(distance / 3) or 0 end }
--: is(lanczos3_kernel, Kernel)

local nearest_scaling = { enlarging_kernel = nearest_kernel, shrinking_kernel = nearest_kernel, scaling_while_resizing = nil, source_oversampling_log2 = 0 }
--: is(nearest_scaling, Scaling)
local fast_linear_scaling = { enlarging_kernel = linear_kernel, shrinking_kernel = linear_kernel, scaling_while_resizing = nil, preview_scaling = nil, skips_source_pixels = true, source_oversampling_log2 = 0 }
--: is(fast_linear_scaling, Scaling)
local linear_scaling = { enlarging_kernel = linear_kernel, shrinking_kernel = area_average_kernel, scaling_while_resizing = nil, preview_scaling = fast_linear_scaling, source_oversampling_log2 = 0 }
--: is(linear_scaling, Scaling)
local bicubic_scaling = { enlarging_kernel = catmull_rom_kernel, shrinking_kernel = catmull_rom_kernel, scaling_while_resizing = linear_scaling, source_oversampling_log2 = 1 }
--: is(bicubic_scaling, Scaling)
local lanczos_scaling = { enlarging_kernel = lanczos3_kernel, shrinking_kernel = lanczos3_kernel, scaling_while_resizing = linear_scaling, source_oversampling_log2 = 1 }
--: is(lanczos_scaling, Scaling)
M.nearest, M.linear, M.bicubic, M.lanczos = nearest_scaling, linear_scaling, bicubic_scaling, lanczos_scaling

-- How many tables are cached per kernel.
local MAX_CACHED_TAPS_PER_KERNEL = 8
--: CachedTaps = { ratio = Number, memory = memories.Memory, taps = Taps }
local cached_taps_by_kernel = weak_map() --: is(cached_taps_by_kernel, Map(Kernel, List(CachedTaps)))

-- The rounding error goes to the largest weight, so that a plain color stays exactly as it is.
local function calculate_integer_weights(memory, weights, tap_count)
	--: is(memory, memories.Memory); is(weights, memories.Floats); is(tap_count, Number)
	--: returns(Optional(memories.Int32s))
	local integer_weights = memory.Int32s(PHASES * tap_count)
	for phase = 0, PHASES - 1 do
		local remaining_weight, largest_tap = INTEGER_WEIGHT_SUM, 0
		for tap = 0, tap_count - 1 do
			local weight = weights:get(phase * tap_count + tap)
			if weight < 0 then return nil end
			local integer_weight = floor(weight * INTEGER_WEIGHT_SUM + 0.5)
			integer_weights:set(phase * tap_count + tap, integer_weight)
			remaining_weight = remaining_weight - integer_weight
			if weight > weights:get(phase * tap_count + largest_tap) then largest_tap = tap end
		end
		integer_weights:set(phase * tap_count + largest_tap, integer_weights:get(phase * tap_count + largest_tap) + remaining_weight)
	end
	return integer_weights
end

function M.get_taps(memory, scaling, source_pixels_per_pixel)
	--: is(memory, memories.Memory)
	--: is(scaling, Scaling)
	--: is(source_pixels_per_pixel, Number)
	--: returns(Taps)
	local is_shrinking = source_pixels_per_pixel > 1 + 1e-6 and not scaling.skips_source_pixels
	local kernel, stretch = is_shrinking and scaling.shrinking_kernel or scaling.enlarging_kernel, is_shrinking and source_pixels_per_pixel or 1
	local cached_taps_of_kernel = cached_taps_by_kernel[kernel] or {}
	--: is(cached_taps_of_kernel, List(CachedTaps))
	for _, cached_taps in ipairs(cached_taps_of_kernel) do
		if cached_taps.memory == memory and abs(cached_taps.ratio - stretch) < 1e-6 * stretch then return cached_taps.taps end
	end
	local taps_per_side = max(1, min(M.MAX_TAPS_PER_SIDE, ceil(kernel.support_radius * stretch - 1e-6)))
	local tap_count, first_tap_offset = 2 * taps_per_side, 1 - taps_per_side
	local weights = memory.Floats(PHASES * tap_count)
	for phase = 0, PHASES - 1 do
		local sum = 0
		for tap = 0, tap_count - 1 do sum = sum + kernel.weight((first_tap_offset + tap - phase / PHASES) / stretch, stretch) end
		for tap = 0, tap_count - 1 do weights:set(phase * tap_count + tap, kernel.weight((first_tap_offset + tap - phase / PHASES) / stretch, stretch) / sum) end
	end
	local taps = { weights = weights, tap_count = tap_count, first_tap_offset = first_tap_offset, integer_weights = calculate_integer_weights(memory, weights, tap_count) }
	--: is(taps, Taps)
	table.insert(cached_taps_of_kernel, 1, { ratio = stretch, memory = memory, taps = taps })
	cached_taps_of_kernel[MAX_CACHED_TAPS_PER_KERNEL + 1] = nil
	cached_taps_by_kernel[kernel] = cached_taps_of_kernel
	return taps
end

return M
