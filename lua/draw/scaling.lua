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
--: Kernel = { reach = Number, weight = Function({ Number, Number }, { Number }) }
-- moving: a faster replacement while the size or angle changes; nil: none. The processor also shows it until the actual one is
-- finished, so slow Scalings should have one. finer: how many halvings above the needed size the source for shrinking is
-- quick: what the processor shows of a large picture until it has calculated the pixels as requested; nil: `moving`. narrow: takes the same source pixels when shrinking as when enlarging,
-- which is faster but leaves some out, and repeats every other row
--: Scaling = { larger = Kernel, smaller = Kernel, moving = Optional(Scaling), quick = Optional(Scaling), narrow = Optional(Boolean), finer = Number }
-- For a point `phase` / PHASES pixels after the center of pixel i, the weight of pixel i + first + k is weights[phase * count + k], for 0 <= k < count.
-- shares: the same weights as whole numbers that add up to SHARES; nil if some are negative. This is for integer arithmetic: two channels of a pixel times SHARES fit into 31 bits.
--: Taps = { weights = memories.Floats, count = Number, first = Number, shares = Optional(memories.Int32s) }

local M = {}

local PHASES = 256
M.PHASES = PHASES
M.HALF = 12
local SHARES = 128
M.SHARES = SHARES

local function sinc(x) return x == 0 and 1 or sin(pi * x) / (pi * x) end
--: is_function(sinc, { Number }, { Number })

-- If two pixels are equally far away, the later one. Also takes a single pixel when shrinking.
local nearest = { reach = 0.5, weight = function(x, ratio) return x * ratio > -0.5 and x * ratio <= 0.5 and 1 or 0 end }
--: is(nearest, Kernel)
local linear = { reach = 1, weight = function(x) return max(0, 1 - abs(x)) end }
--: is(linear, Kernel)
-- The fraction of the source pixel that lies within the area of the screen pixel.
local mean = { reach = 1, weight = function(x, ratio) return max(0, min(1, (0.5 - abs(x)) * ratio + 0.5)) end }
--: is(mean, Kernel)
-- Keys, "Cubic convolution interpolation for digital image processing" (1981), a = -1/2, also known as Catmull-Rom.
local cubic = { reach = 2, weight = function(x)
	x = abs(x)
	if x < 1 then return (1.5 * x - 2.5) * x * x + 1 end
	return x < 2 and ((-0.5 * x + 2.5) * x - 4) * x + 2 or 0
end }
--: is(cubic, Kernel)
local sincs = { reach = 3, weight = function(x) return abs(x) < 3 and sinc(x) * sinc(x / 3) or 0 end }
--: is(sincs, Kernel)

local by_nearest = { larger = nearest, smaller = nearest, moving = nil, finer = 0 }
--: is(by_nearest, Scaling)
local by_two = { larger = linear, smaller = linear, moving = nil, quick = nil, narrow = true, finer = 0 }
--: is(by_two, Scaling)
local by_linear = { larger = linear, smaller = mean, moving = nil, quick = by_two, finer = 0 }
--: is(by_linear, Scaling)
local by_cubic = { larger = cubic, smaller = cubic, moving = by_linear, finer = 1 }
--: is(by_cubic, Scaling)
local by_sincs = { larger = sincs, smaller = sincs, moving = by_linear, finer = 1 }
--: is(by_sincs, Scaling)
M.nearest, M.linear, M.bicubic, M.lanczos = by_nearest, by_linear, by_cubic, by_sincs

-- How many tables are cached per kernel.
local KEPT = 8
--: Known = { ratio = Number, memory = memories.Memory, taps = Taps }
local known = weak_map() --: is(known, Map(Kernel, List(Known)))

-- The rounding error goes to the largest weight, so that a plain color stays exactly as it is.
local function shares_of(memory, weights, count)
	--: is(memory, memories.Memory); is(weights, memories.Floats); is(count, Number)
	local shares = memory.Int32s(PHASES * count)
	for phase = 0, PHASES - 1 do
		local left, most = SHARES, 0
		for k = 0, count - 1 do
			local weight = weights:get(phase * count + k)
			if weight < 0 then return nil end
			local share = floor(weight * SHARES + 0.5)
			shares:set(phase * count + k, share)
			left = left - share
			if weight > weights:get(phase * count + most) then most = k end
		end
		shares:set(phase * count + most, shares:get(phase * count + most) + left)
	end
	return shares
end
--: is_function(shares_of, { memories.Memory, memories.Floats, Number }, { Optional(memories.Int32s) })

function M.taps(memory, scaling, ratio)
	--: is(memory, memories.Memory)
	--: is(scaling, Scaling)
	--: is(ratio, Number)
	local is_smaller = ratio > 1 + 1e-6 and not scaling.narrow
	local kernel, stretch = is_smaller and scaling.smaller or scaling.larger, is_smaller and ratio or 1
	local list = known[kernel] or {}
	--: is(list, List(Known))
	known[kernel] = list
	for _, one in ipairs(list) do
		if one.memory == memory and abs(one.ratio - stretch) < 1e-6 * stretch then return one.taps end
	end
	local half = max(1, min(M.HALF, ceil(kernel.reach * stretch - 1e-6)))
	local count, first = 2 * half, 1 - half
	local weights = memory.Floats(PHASES * count)
	for phase = 0, PHASES - 1 do
		local sum = 0
		for k = 0, count - 1 do sum = sum + kernel.weight((first + k - phase / PHASES) / stretch, stretch) end
		for k = 0, count - 1 do weights:set(phase * count + k, kernel.weight((first + k - phase / PHASES) / stretch, stretch) / sum) end
	end
	local taps = { weights = weights, count = count, first = first, shares = shares_of(memory, weights, count) }
	--: is(taps, Taps)
	table.insert(list, 1, { ratio = stretch, memory = memory, taps = taps })
	list[KEPT + 1] = nil
	return taps
end
--: is_function(M.taps, { memories.Memory, Scaling, Number }, { Taps })

return M
