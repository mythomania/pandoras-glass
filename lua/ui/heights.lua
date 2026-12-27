-- How high the items of a long list are, as far as they have been seen: for saying which part of the whole is in view, and where a part of it begins, without measuring all of it.
-- What hasn't been seen counts as high as what has been, by the geometric mean: one item that is a hundred times as high as the others, such as a long text among short ones,
-- then says little about the rest, and with equal heights it is that height. So what this says changes a little as more comes into view.
--
--   heights.new() -> Heights
--   h:note(count, i, high): item i of count is this high. With another count than before, what is known is forgotten: the items aren't the same any more
--   h:before(i) -> how high the items before i are together; nil while nothing is known
--   h:whole() -> all of them together; nil while nothing is known
--   h:index_at(far) -> the item that is this far from the start, and how far into it that is; nil while nothing is known
local M = {}

local floor, max, min = math.floor, math.max, math.min

local Heights = {}
Heights.__index = Heights

-- at: the height of each known item by its index. sums, knowns: the heights and how many are known, summed over ranges of indexes so that the sum up to any index takes few steps
-- (a binary indexed tree; what isn't there is 0). logs, n: the sum of the logarithms of the known heights, and how many there are.
function M.new()
	return setmetatable({ count = 0, at = {}, sums = {}, knowns = {}, logs = 0, n = 0 }, Heights)
end

-- Less than a pixel counts as one: the logarithm of nothing is no number.
local function log_of(high)
	--: is(high, Number)
	return math.log(max(1, high))
end
--: is_function(log_of, { Number }, { Number })

-- The largest power of two that divides i: the range of indexes that ends at i is this long.
local function range_at(i)
	--: is(i, Number)
	local size = 1
	while i % (size * 2) == 0 do size = size * 2 end
	return size
end
--: is_function(range_at, { Number }, { Number })

function Heights:note(count, i, high)
	--: is(count, Number)
	--: is(i, Number)
	--: is(high, Number)
	if count ~= self.count then self.count, self.at, self.sums, self.knowns, self.logs, self.n = count, {}, {}, {}, 0, 0 end
	local before = self.at[i]
	if before == high then return end
	local more = high - (before or 0)
	self.at[i], self.logs = high, self.logs + log_of(high) - (before and log_of(before) or 0)
	if not before then self.n = self.n + 1 end
	local sums, knowns, j = self.sums, self.knowns, i
	while j <= count do
		sums[j] = (sums[j] or 0) + more
		if not before then knowns[j] = (knowns[j] or 0) + 1 end
		j = j + range_at(j)
	end
end

function Heights:before(i)
	--: is(i, Number)
	if self.n == 0 then return nil end
	local sums, knowns, sum, known, j = self.sums, self.knowns, 0, 0, min(i - 1, self.count)
	while j > 0 do
		sum, known = sum + (sums[j] or 0), known + (knowns[j] or 0)
		j = j - range_at(j)
	end
	return sum + (max(0, min(i - 1, self.count)) - known) * math.exp(self.logs / self.n)
end

function Heights:whole()
	return self:before(self.count + 1)
end

function Heights:index_at(far)
	--: is(far, Number)
	if self.n == 0 or self.count == 0 then return nil, nil end
	-- before(i) never falls as i grows.
	local low, high = 1, self.count
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (self:before(middle) or 0) <= far then low = middle else high = middle - 1 end
	end
	return low, max(0, far - (self:before(low) or 0))
end

M.Heights = Heights

return M
