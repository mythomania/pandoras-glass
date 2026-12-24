-- in_order(map) -> an iterator like that of `pairs`, but always in the same order, so that the errors are always the same.
-- The keys are numbers, strings, or nodes of a syntax tree, which are taken in the order of the source.
local function before(first, second)
	local one, other = type(first), type(second)
	if one ~= other then
		return one < other
	elseif one == "table" then
		return first.from < second.from
	end
	return first < second
end

return function(map)
	local first = next(map)
	if first == nil or next(map, first) == nil then
		return pairs(map)
	end
	local keys, index = {}, 0
	for key in pairs(map) do
		keys[#keys + 1] = key
	end
	table.sort(keys, before)
	return function()
		index = index + 1
		return keys[index], map[keys[index]]
	end
end
