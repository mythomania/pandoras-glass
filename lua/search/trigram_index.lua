-- An in-memory substring index: each text is indexed by all sequences of three bytes in it, and a search only checks the texts that contain
-- the rarest sequence of the search.
local search_folding = require("unicode.search_folding")

local TRIGRAM_LENGTH = 3

local M = {}

-- find(parts): Returns the items for which each part occurs in one of their texts, in the order they were added. Ignores case, as
--   unicode.search_folding does. Parts of one or two bytes can't use the index: if there are only such parts, all texts are checked.
--: function TrigramIndex(T) return { index_item = Function({ T, List(String) }, {}), find_items_containing_all = Function({ List(String) }, { List(T) }) } end

function M.create_trigram_index()
	--: returns(TrigramIndex(T))
	local items, texts_by_number, numbers_by_trigram = {}, {}, {}
	--: is(items, List(T)); is(texts_by_number, List(List(String))); is(numbers_by_trigram, Map(String, List(Number)))
	local function contains_part(texts, part)
		--: is(texts, List(String)); is(part, String)
		--: returns(Boolean)
		for _, text in ipairs(texts) do if text:find(part, 1, true) then return true end end
		return false
	end
	return { index_item = function(item, texts)
		--: is(item, T); is(texts, List(String))
		local item_number, folded_texts, seen = #items + 1, {}, {}
		--: is(folded_texts, List(String)); is(seen, Set(String))
		for i, text in ipairs(texts) do
			local folded_text = search_folding.fold_for_search(text)
			folded_texts[i] = folded_text
			for position = 1, #folded_text - TRIGRAM_LENGTH + 1 do
				local trigram = folded_text:sub(position, position + TRIGRAM_LENGTH - 1)
				if not seen[trigram] then
					local item_numbers = numbers_by_trigram[trigram] or {}
					seen[trigram], item_numbers[#item_numbers + 1], numbers_by_trigram[trigram] = true, item_number, item_numbers
				end
			end
		end
		items[item_number], texts_by_number[item_number] = item, folded_texts
	end, find_items_containing_all = function(parts)
		--: is(parts, List(String))
		local folded_parts, rarest_item_numbers, found_items = {}, nil, {}
		--: is(folded_parts, List(String)); is(rarest_item_numbers, Optional(List(Number))); is(found_items, List(T))
		for i, part in ipairs(parts) do
			local folded_part = search_folding.fold_for_search(part)
			folded_parts[i] = folded_part
			for position = 1, #folded_part - TRIGRAM_LENGTH + 1 do
				local item_numbers = numbers_by_trigram[folded_part:sub(position, position + TRIGRAM_LENGTH - 1)]
				if not item_numbers then return {} end
				if not rarest_item_numbers or #item_numbers < #rarest_item_numbers then rarest_item_numbers = item_numbers end
			end
		end
		local function check_item(item_number)
			--: is(item_number, Number)
			--: returns()
			local item, texts = items[item_number], texts_by_number[item_number] or {}
			for _, part in ipairs(folded_parts) do if not contains_part(texts, part) then return end end
			found_items[#found_items + 1] = item
		end
		if rarest_item_numbers then for _, item_number in ipairs(rarest_item_numbers) do check_item(item_number) end else for item_number = 1, #items do check_item(item_number) end end
		return found_items
	end }
end

return M
