-- How the pixels of a picture become those of the screen where it's shown
-- larger, smaller or turned. Both painters (draw.painter) take what a pixel
-- is made of from here, as a table of weights.
--
--   scaling.nearest, linear, bicubic, lanczos: Scalings. linear, as it is without one: between
--     two pixels, and shrunk the mean of the area
--   scaling.taps(memory, scaling, ratio) -> Taps; ratio: how many of the picture's pixels go
--     into one of the screen's
--   scaling.HALF: how many pixels on each side go into one at most
--
-- One of your own is a table like these.
local memories = require("bind.memory")

local abs, ceil, floor, max, min, pi, sin = math.abs, math.ceil, math.floor, math.max, math.min, math.pi, math.sin

-- weight: of a pixel, by how far it is from the place that is asked for, which is from -reach to
-- reach, and by the ratio, at least 1. Shrunk, it's stretched by that ratio. They needn't add up to 1.
--: Kernel = { reach = Number, weight = Function({ Number, Number }, { Number }) }
-- moving: what stands in while the size or the angle changes; nil: it stays. That one is also seen on the processor until this
-- one is done, so whoever takes long has one. finer: by how many halvings larger than needed what it's shrunk from is
--: Scaling = { larger = Kernel, smaller = Kernel, moving = Optional(Scaling), finer = Number }
-- For a place that is `phase` / PHASES pixels beyond the middle of pixel i, the weight of i + first + k is weights[phase * count + k], for k from 0 up to count.
--: Taps = { weights = memories.Floats, count = Number, first = Number }

local M = {}

local PHASES = 256
M.PHASES = PHASES
M.HALF = 12

local function sinc(x) return x == 0 and 1 or sin(pi * x) / (pi * x) end
--: is_function(sinc, { Number }, { Number })

-- Of two that are equally far, the one after it. Shrunk, too, it's a single pixel.
local nearest = { reach = 0.5, weight = function(x, ratio) return x * ratio > -0.5 and x * ratio <= 0.5 and 1 or 0 end }
--: is(nearest, Kernel)
local linear = { reach = 1, weight = function(x) return max(0, 1 - abs(x)) end }
--: is(linear, Kernel)
-- How much of the pixel lies in the area that one of the screen covers.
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
local by_linear = { larger = linear, smaller = mean, moving = nil, finer = 0 }
--: is(by_linear, Scaling)
local by_cubic = { larger = cubic, smaller = cubic, moving = by_linear, finer = 1 }
--: is(by_cubic, Scaling)
local by_sincs = { larger = sincs, smaller = sincs, moving = by_linear, finer = 1 }
--: is(by_sincs, Scaling)
M.nearest, M.linear, M.bicubic, M.lanczos = by_nearest, by_linear, by_cubic, by_sincs

-- How many of a kernel are kept.
local KEPT = 8
--: Known = { ratio = Number, memory = memories.Memory, taps = Taps }
local known = weak_map() --: is(known, Map(Kernel, List(Known)))

function M.taps(memory, scaling, ratio)
	--: is(memory, memories.Memory)
	--: is(scaling, Scaling)
	--: is(ratio, Number)
	local is_smaller = ratio > 1 + 1e-6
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
	local taps = { weights = weights, count = count, first = first }
	--: is(taps, Taps)
	table.insert(list, 1, { ratio = stretch, memory = memory, taps = taps })
	list[KEPT + 1] = nil
	return taps
end
--: is_function(M.taps, { memories.Memory, Scaling, Number }, { Taps })

return M
