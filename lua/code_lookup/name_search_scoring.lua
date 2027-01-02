-- How well a name and its documentation fit the words that somebody searches for.
--
-- create_name_match_scorer(synonym_groups) -> score_name_match(query_words, candidate_name, candidate_documentation) -> a score, or nil if a word fits neither.
--   synonym_groups: words that mean the same. A match by a synonym scores lower than one by the word itself.
local function split_into_lowercase_words(text)
	--: is(text, String)
	--: returns(List(String))
	local words = {} --: is(words, List(String))
	local spaced = text:gsub("(%l)(%u)", "%1 %2"):lower()
	for word in spaced:gmatch("[%l%d]+") do words[#words + 1] = tostring(word) end
	return words
end

-- "files" and "file", "entries" and "entry", "moved" and "move", "moving" and "move"
local function word_stem(word)
	--: is(word, String)
	--: returns(String)
	if #word > 4 and word:sub(-3) == "ies" then return word:sub(1, -4) .. "y" end
	if #word > 5 and word:sub(-3) == "ing" then return (word:sub(1, -4):gsub("e$", "")) end
	if #word > 4 and word:sub(-2) == "ed" then return (word:sub(1, -3):gsub("e$", "")) end
	if #word > 3 and word:sub(-1) == "s" and word:sub(-2) ~= "ss" then return (word:sub(1, -2):gsub("e$", "")) end
	return (#word > 3 and word:gsub("e$", "") or word)
end

local function create_name_match_scorer(synonym_groups)
	--: is(synonym_groups, List(List(String)))
	--: returns(Function({ List(String), String, String }, { Optional(Number) }))
	local synonyms_by_stem = {} --: is(synonyms_by_stem, Map(String, Set(String)))
	for _, synonym_group in ipairs(synonym_groups) do
		for _, word in ipairs(synonym_group) do
			local stem = word_stem(word)
			local synonyms_of_word = synonyms_by_stem[stem] or {} --: is(synonyms_of_word, Set(String))
			for _, synonym_word in ipairs(synonym_group) do
				if synonym_word ~= word then synonyms_of_word[word_stem(synonym_word)] = true end
			end
			synonyms_by_stem[stem] = synonyms_of_word
		end
	end

	local function score_name_match(query_words, candidate_name, candidate_documentation)
		--: is(query_words, List(String)); is(candidate_name, String); is(candidate_documentation, String)
		--: returns(Optional(Number))
		local name_words = split_into_lowercase_words(candidate_name)
		local name_stems = {} --: is(name_stems, Set(String))
		for _, word in ipairs(name_words) do name_stems[word_stem(word)] = true end
		local documentation_stems = {} --: is(documentation_stems, Set(String))
		for _, word in ipairs(split_into_lowercase_words(candidate_documentation)) do documentation_stems[word_stem(word)] = true end
		local score, matched_in_name = 0, 0
		for _, query_word in ipairs(query_words) do
			local stem = word_stem(query_word)
			local synonyms = synonyms_by_stem[stem] or {} --: is(synonyms, Set(String))
			local best = 0
			if name_stems[stem] then
				best, matched_in_name = 100, matched_in_name + 1
			else
				for synonym in pairs(synonyms) do
					if name_stems[synonym] then best = 60 end
				end
				if best == 0 and #query_word >= 3 and candidate_name:lower():find(query_word, 1, true) then best = 40 end
				if best == 0 and documentation_stems[stem] then best = 20 end
				if best == 0 then
					for synonym in pairs(synonyms) do
						if documentation_stems[synonym] then best = 10 end
					end
				end
			end
			if best == 0 then return nil end
			score = score + best
		end
		if table.concat(split_into_lowercase_words(candidate_name), " ") == table.concat(query_words, " ") then score = score + 500 end
		-- Of two names with the same words found, the one with fewer synonym_word words first.
		return score - (#name_words - matched_in_name)
	end
	return score_name_match
end

return { create_name_match_scorer = create_name_match_scorer, split_into_lowercase_words = split_into_lowercase_words }
