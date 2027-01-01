-- Highlights keywords where the syntax is invalid. Tree-sitter puts what it can't parse into an ERROR node. Most highlight queries only
-- match a keyword within a complete statement, and in an ERROR node it's often parsed as an identifier.
local M = {}

-- The first parts of capture names for keywords.
local KEYWORDS = { keyword = true, conditional = true, ["repeat"] = true, include = true, import = true, exception = true, storageclass = true, storage = true, preproc = true } --: is(KEYWORDS, Set(String))

--: QueryGroup = { keywords = List(String) }

-- Returns the names of the captures for keywords, and the keywords of each. Strings in predicates (#...) aren't nodes and are ignored.
local function list_keywords(query)
	--: is(query, String)
	--: returns(List(String), Map(String, List(String)))
	local seen, names, keywords_by_name = {}, {}, {} --: is(seen, Set(String)); is(names, List(String)); is(keywords_by_name, Map(String, List(String)))
	-- groups: The brackets that are open at this position. last_keywords: The keywords that a capture at this position refers to.
	local groups, last_keywords, position = { { keywords = {} } }, {}, 1 --: is(groups, List(QueryGroup)); is(last_keywords, List(String)); is(position, Number)
	while position <= #query do
		local character = query:sub(position, position)
		local group = groups[#groups]
		if character == ";" then position = (query:find("\n", position, true) or #query) + 1
		elseif character == '"' then
			local end_position = position + 1
			while end_position <= #query and query:sub(end_position, end_position) ~= '"' do end_position = end_position + (query:sub(end_position, end_position) == "\\" and 2 or 1) end
			local keyword = query:sub(position + 1, end_position - 1)
			last_keywords = {}
			if #keyword > 1 and keyword:find("^[%a_][%w_]*$") then
				last_keywords[1] = keyword
				if group then group.keywords[#group.keywords + 1] = keyword end
			end
			position = end_position + 1
		elseif query:find("^%(%s*#", position) then
			-- Skip the predicate. None of the queries has parentheses in one.
			local end_position = position
			repeat
				end_position = end_position + 1
				if query:sub(end_position, end_position) == '"' then
					repeat end_position = end_position + (query:sub(end_position, end_position) == "\\" and 2 or 1) until end_position > #query or query:sub(end_position, end_position) == '"'
				end
			until end_position > #query or query:sub(end_position, end_position) == ")"
			position = end_position + 1
		elseif character == "(" or character == "[" then
			groups[#groups + 1], last_keywords, position = { keywords = {} }, {}, position + 1
		elseif character == ")" or character == "]" then
			last_keywords = character == "]" and group and group.keywords or {}
			if #groups > 1 then table.remove(groups) end
			position = position + 1
		elseif character == "@" then
			local name = query:match("^[%w_.%-]+", position + 1) or ""
			if KEYWORDS[name:match("^[^.]*") or ""] then
				for _, keyword in ipairs(last_keywords) do
					if not seen[keyword] then
						local keywords = keywords_by_name[name] or {}
						seen[keyword], keywords[#keywords + 1] = true, keyword
						if not keywords_by_name[name] then keywords_by_name[name], names[#names + 1] = keywords, name end
					end
				end
			end
			position = position + 1 + #name
		else
			-- A name of a node or a field ends what a capture can be about; "*", "+", "?" and "." don't.
			local name = query:match("^[%w_%-:!/]+", position)
			if name then last_keywords = {} end
			position = position + (name and #name or 1)
		end
	end
	return names, keywords_by_name
end

-- Returns the query with patterns that highlight its keywords in ERROR nodes, too. first_pattern_wins: As in
-- languages.Grammar.
function M.add_error_patterns(query, first_pattern_wins)
	--: is(query, String); is(first_pattern_wins, Boolean)
	--: returns(String)
	local patterns = {} --: is(patterns, List(String))
	local names, keywords_by_name = list_keywords(query)
	for _, name in ipairs(names) do
		local quoted_keywords = '"' .. table.concat(keywords_by_name[name] or {}, '" "') .. '"'
		patterns[#patterns + 1] = ("(ERROR [%s] @%s)\n((ERROR (_) @%s) (#any-of? @%s %s))\n"):format(quoted_keywords, name, name, name, quoted_keywords)
	end
	local error_patterns = table.concat(patterns)
	return first_pattern_wins and error_patterns .. query or query .. "\n" .. error_patterns
end

return M
