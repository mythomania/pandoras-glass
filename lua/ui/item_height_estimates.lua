-- Estimates the height of a long list from the items that have been visible, to compute which part of the list is visible without measuring
-- all of it.
--
-- An item with an unknown height counts with the geometric mean of the known heights. Compared to the arithmetic mean, one item that is a
-- hundred times as high as the others, such as a long text among short ones, changes the estimate little. The estimates change slightly as
-- more items become visible.
local M = {}

local floor, max, min = math.floor, math.max, math.min

local ItemHeightEstimates = {}
ItemHeightEstimates.__index = ItemHeightEstimates

-- height_sums, known_counts: binary indexed trees of the known heights and of their number, so that a sum up to any index takes few steps.
-- A missing entry is 0. log_height_sum: the sum of the logarithms of the known heights.
function M.new()
	--: returns(ItemHeightEstimates)
	return setmetatable({ item_count = 0, heights_by_index = {}, height_sums = {}, known_counts = {}, log_height_sum = 0, known_count = 0 }, ItemHeightEstimates)
end

-- A height below one pixel counts as one, because the logarithm of 0 isn't finite.
local function log_height(height)
	--: is(height, Number)
	--: returns(Number)
	return math.log(max(1, height))
end

-- Returns the length of the range that the entry of a binary indexed tree covers, which ends at the index: the largest power of two that
-- divides it.
local function tree_range_length(index)
	--: is(index, Number)
	--: returns(Number)
	local length = 1
	while index % (length * 2) == 0 do length = length * 2 end
	return length
end

-- Stores the measured height of an item. If the number of items has changed, forgets all other heights, because the indexes now refer to
-- other items.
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

-- Returns the total height of the items before the index, or nil if no height is known.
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

-- Returns nil if no height is known.
function ItemHeightEstimates:estimate_total_height()
	--: returns(Optional(Number))
	return self:estimate_height_before(self.item_count + 1)
end

-- Returns the index of the item at this distance from the start of the list, and the distance from the start of that item; nil if no height
-- is known.
function ItemHeightEstimates:find_item_at_height(distance)
	--: is(distance, Number)
	--: returns(Optional(Number), Optional(Number))
	if self.known_count == 0 or self.item_count == 0 then return nil, nil end
	-- The height before an index never decreases as the index grows.
	local low, item_count = 1, self.item_count
	while low < item_count do
		local middle = floor((low + item_count + 1) / 2)
		if (self:estimate_height_before(middle) or 0) <= distance then low = middle else item_count = middle - 1 end
	end
	return low, max(0, distance - (self:estimate_height_before(low) or 0))
end

M.ItemHeightEstimates = ItemHeightEstimates

return M
