-- Texts kept in order, to ask which of them begin with something without looking at the others: paths below a folder, keys below a key.
--
--   sorted_texts.new() -> Sorted
--     put(text), take(text): it's among them from now on, or no longer. put_all(texts): many at once, which is sorted once
--     has(text). from(text, below) -> `text` itself if it's among them, and all that begin with `below`, in order
local M = {}

--: Sorted = {
--:   insert = Function({ String }, {}),
--:   remove = Function({ String }, {}),
--:   put_all = Function({ List(String) }, {}),
--:   has = Function({ String }, { Boolean }),
--:   find_exact_and_prefix_matches = Function({ String, String }, { List(String) }),
--: }

function M.new()
	--: returns(Sorted)
	local all = {} --: is(all, List(String))
	-- The place of the first one that isn't before `text`.
	local function place(text)
		--: is(text, String)
		--: returns(Number)
		local low, high = 1, #all + 1
		while low < high do
			local middle = math.floor((low + high) / 2)
			if (all[middle] or "") < text then low = middle + 1 else high = middle end
		end
		return low
	end
	local own = { insert = function(text)
		local at = place(text)
		if all[at] ~= text then table.insert(all, at, text) end
	end, remove = function(text)
		local at = place(text)
		if all[at] == text then table.remove(all, at) end
	end, put_all = function(texts)
		for _, text in ipairs(texts) do all[#all + 1] = text end
		table.sort(all)
		local out = {} --: is(out, List(String))
		for _, text in ipairs(all) do if out[#out] ~= text then out[#out + 1] = text end end
		all = out
	end, has = function(text) return all[place(text)] == text end, find_exact_and_prefix_matches = function(text, below)
		local out = {} --: is(out, List(String))
		if all[place(text)] == text then out[1] = text end
		local at = place(below)
		while true do
			local one = all[at]
			if not one or one:sub(1, #below) ~= below then return out end
			if one ~= text then out[#out + 1] = one end
			at = at + 1
		end
	end } --: is(own, Sorted)
	return own
end

return M
