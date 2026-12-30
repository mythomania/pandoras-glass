-- Texts kept in order, to ask which of them begin with something without looking at the others: paths below a folder, keys below a key.
--
--   sorted_texts.new() -> Sorted
--     put(text), take(text): it's among them from now on, or no longer. put_all(texts): many at once, which is sorted once
--     has(text). from(text, below) -> `text` itself if it's among them, and all that begin with `below`, in order
local M = {}

--: SortedTexts = {
--:   insert = Function({ String }, {}),
--:   remove = Function({ String }, {}),
--:   insert_all = Function({ List(String) }, {}),
--:   has_text = Function({ String }, { Boolean }),
--:   find_exact_and_prefix_matches = Function({ String, String }, { List(String) }),
--: }

function M.new()
	--: returns(SortedTexts)
	local sorted = {} --: is(sorted, List(String))
	-- The place of the first one that isn't before `text`.
	local function find_index(text)
		--: is(text, String)
		--: returns(Number)
		local low_index, high_index = 1, #sorted + 1
		while low_index < high_index do
			local middle_index = math.floor((low_index + high_index) / 2)
			if (sorted[middle_index] or "") < text then low_index = middle_index + 1 else high_index = middle_index end
		end
		return low_index
	end
	local sorted_texts = { insert = function(text)
		local index = find_index(text)
		if sorted[index] ~= text then table.insert(sorted, index, text) end
	end, remove = function(text)
		local index = find_index(text)
		if sorted[index] == text then table.remove(sorted, index) end
	end, insert_all = function(texts)
		for _, text in ipairs(texts) do sorted[#sorted + 1] = text end
		table.sort(sorted)
		local unique_texts = {} --: is(unique_texts, List(String))
		for _, text in ipairs(sorted) do if unique_texts[#unique_texts] ~= text then unique_texts[#unique_texts + 1] = text end end
		sorted = unique_texts
	end, has_text = function(text) return sorted[find_index(text)] == text end, find_exact_and_prefix_matches = function(text, prefix)
		local matches = {} --: is(matches, List(String))
		if sorted[find_index(text)] == text then matches[1] = text end
		local index = find_index(prefix)
		while true do
			local candidate = sorted[index]
			if not candidate or candidate:sub(1, #prefix) ~= prefix then return matches end
			if candidate ~= text then matches[#matches + 1] = candidate end
			index = index + 1
		end
	end } --: is(sorted_texts, SortedTexts)
	return sorted_texts
end

return M
