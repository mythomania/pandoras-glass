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

local ItemHeightEstimates = {}
ItemHeightEstimates.__index = ItemHeightEstimates

-- at: the height of each known item by its index. sums, knowns: the heights and how many are known, summed over ranges of indexes so that the sum up to any index takes few steps
-- (a binary indexed tree; what isn't there is 0). logs, n: the sum of the logarithms of the known heights, and how many there are.
function M.new()
	return setmetatable({ item_count = 0, heights_by_index = {}, height_sums = {}, known_counts = {}, log_height_sum = 0, known_count = 0 }, ItemHeightEstimates)
end

-- Less than a pixel counts as one: the logarithm of nothing is no number.
local function log_height(height)
	--: is(height, Number)
	--: returns(Number)
	return math.log(max(1, height))
end

-- The largest power of two that divides i: the range of indexes that ends at i is this long.
local function tree_range_length(index)
	--: is(index, Number)
	--: returns(Number)
	local length = 1
	while index % (length * 2) == 0 do length = length * 2 end
	return length
end

function ItemHeightEstimates:set_item_height(item_count, index, height)
	--: is(item_count, Number)
	--: is(index, Number)
	--: is(height, Number)
	--: returns()
	if item_count ~= self.item_count then self.item_count, self.heights_by_index, self.height_sums, self.known_counts, self.log_height_sum, self.known_count = item_count, {}, {}, {}, 0, 0 end
	local previous_height = self.heights_by_index[index]
	if previous_height == height then return end
	local height_delta = height - (previous_height or 0)
	self.heights_by_index[index], self.log_height_sum = height, self.log_height_sum + log_height(height) - (previous_height and log_height(previous_height) or 0)
	if not previous_height then self.known_count = self.known_count + 1 end
	local height_sums, known_counts, tree_index = self.height_sums, self.known_counts, index
	while tree_index <= item_count do
		height_sums[tree_index] = (height_sums[tree_index] or 0) + height_delta
		if not previous_height then known_counts[tree_index] = (known_counts[tree_index] or 0) + 1 end
		tree_index = tree_index + tree_range_length(tree_index)
	end
end

function ItemHeightEstimates:estimate_height_before(index)
	--: is(index, Number)
	--: returns(Optional(Number))
	if self.known_count == 0 then return nil end
	local height_sums, known_counts, height_sum, known_count, tree_index = self.height_sums, self.known_counts, 0, 0, min(index - 1, self.item_count)
	while tree_index > 0 do
		height_sum, known_count = height_sum + (height_sums[tree_index] or 0), known_count + (known_counts[tree_index] or 0)
		tree_index = tree_index - tree_range_length(tree_index)
	end
	return height_sum + (max(0, min(index - 1, self.item_count)) - known_count) * math.exp(self.log_height_sum / self.known_count)
end

function ItemHeightEstimates:estimate_total_height()
	return self:estimate_height_before(self.item_count + 1)
end

function ItemHeightEstimates:find_item_at_height(distance)
	--: is(distance, Number)
	if self.known_count == 0 or self.item_count == 0 then return nil, nil end
	-- before(i) never falls as i grows.
	local low, high = 1, self.item_count
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (self:estimate_height_before(middle) or 0) <= distance then low = middle else high = middle - 1 end
	end
	return low, max(0, distance - (self:estimate_height_before(low) or 0))
end

M.Heights = ItemHeightEstimates

return M
