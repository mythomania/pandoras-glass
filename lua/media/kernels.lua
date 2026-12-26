-- The weights with which pixels are mixed, as docs/making.md defines them. Painters that can be given weights are given these.
--
--   kernels.gaussian(deviation_px) -> weights, reach: weights[i] of the pixel at distance i, from -reach to reach: the integral over the pixel. Their sum is 1
--   kernels.sampled_gaussian(deviation_px, most_reach): the same, but the value at the middle of each: for what is blurred again with the other
--   kernels.resizing(kernel, from, to) -> for each new pixel from 0: { first, weights }: the weights of the old ones from `first` on, a number that can be below 0 or beyond the last:
--     then it's the color at the edge. Their sum is 1
--   kernels.padding(kernel, from, to) -> old, new: with so many more old pixels at both ends, whose color is that at the edge, there are exactly so many more new ones there, and
--     none in between depends on what is beyond. For programs that do something else at the edges
local M = {}

--: Weights = Map(Number, Number)
--: Span = { first = Number, weights = List(Number) }

local abs, ceil, floor, exp, pi, sin = math.abs, math.ceil, math.floor, math.exp, math.pi, math.sin

-- As far as weights matter: beyond 5 deviations, all together are less than 1e-6.
local FAR = 5

local function normalized(weights, reach)
	--: is(weights, Weights)
	--: is(reach, Number)
	local sum = 0
	for i = -reach, reach do sum = sum + (weights[i] or 0) end
	for i = -reach, reach do weights[i] = (weights[i] or 0) / sum end
	return weights, reach
end
--: is_function(normalized, { Weights, Number }, { Weights, Number })

function M.gaussian(deviation)
	--: is(deviation, Number)
	local reach, weights = ceil(FAR * deviation) + 1, {}
	--: is(weights, Weights)
	-- Simpson's rule. A narrow one needs more pieces.
	local pieces = 2 * ceil(4 + 4 / deviation)
	if pieces > 4000 then
		weights[0] = 1
		return weights, 0
	end
	for i = -reach, reach do
		local sum = 0
		for j = 0, pieces do
			local x = (i - 0.5 + j / pieces) / deviation
			sum = sum + ((j == 0 or j == pieces) and 1 or j % 2 == 1 and 4 or 2) * exp(-x * x / 2)
		end
		weights[i] = sum
	end
	return normalized(weights, reach)
end
--: is_function(M.gaussian, { Number }, { Weights, Number })

function M.sampled_gaussian(deviation, most_reach)
	--: is(deviation, Number)
	--: is(most_reach, Number)
	local reach, weights = math.min(most_reach, ceil(FAR * deviation)), {}
	--: is(weights, Weights)
	for i = -reach, reach do weights[i] = exp(-i * i / (2 * deviation * deviation)) end
	return normalized(weights, reach)
end
--: is_function(M.sampled_gaussian, { Number, Number }, { Weights, Number })

local function sinc(x) return x == 0 and 1 or sin(pi * x) / (pi * x) end
--: is_function(sinc, { Number }, { Number })

function M.resizing(kernel, from, to)
	--: is(kernel, OneOf("lanczos3", "triangle"))
	--: is(from, Number)
	--: is(to, Number)
	local ratio, spans = from / to, {}
	--: is(spans, Map(Number, Span))
	local wide = math.max(1, ratio)
	local lobes = kernel == "triangle" and 1 or 3
	for new = 0, to - 1 do
		local middle, weights, sum = (new + 0.5) * ratio, {}, 0
		--: is(weights, List(Number))
		local first = floor(middle - lobes * wide)
		for old = first, ceil(middle + lobes * wide) do
			local x = abs((old + 0.5 - middle) / wide)
			local weight = x >= lobes and 0 or kernel == "triangle" and 1 - x or sinc(x) * sinc(x / 3)
			weights[#weights + 1], sum = weight, sum + weight
		end
		for i, weight in ipairs(weights) do weights[i] = weight / sum end
		spans[new] = { first = first, weights = weights }
	end
	return spans
end
--: is_function(M.resizing, { OneOf("lanczos3", "triangle"), Number, Number }, { Map(Number, Span) })

function M.padding(kernel, from, to)
	--: is(kernel, OneOf("lanczos3", "triangle"))
	--: is(from, Number)
	--: is(to, Number)
	local a, b = from, to
	while b > 0 do a, b = b, a % b end
	local old = from / a
	local times = ceil(((kernel == "triangle" and 1 or 3) * math.max(1, from / to) + 1) / old)
	return old * times, to / a * times
end
--: is_function(M.padding, { OneOf("lanczos3", "triangle"), Number, Number }, { Number, Number })

return M
