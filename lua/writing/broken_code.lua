-- Colors for the words of a language where its syntax is broken. Tree-sitter puts what it can't read into an ERROR node. The queries of most grammars only know a word such as "function" inside of a complete
-- statement, and in an ERROR node it's also often taken for a name.
--
--   broken_code.with(query, first_wins) -> the query with patterns for these places, made from the words that it colors as keywords itself. first_wins: as in writing.languages
local M = {}

-- What captures of keywords begin with.
local KEYWORDS = { keyword = true, conditional = true, ["repeat"] = true, include = true, import = true, exception = true, storageclass = true, storage = true, preproc = true } --: is(KEYWORDS, Set(String))

--: Group = { words = List(String) }

-- The words that a query captures as keywords, by the name of the capture. Those in conditions (#…) aren't nodes and don't count.
local function words_of(query)
	--: is(query, String)
	local known, names, by_name = {}, {}, {} --: is(known, Set(String)); is(names, List(String)); is(by_name, Map(String, List(String)))
	-- groups: the brackets around `at`. last: the words that a capture there is about.
	local groups, last, at = { { words = {} } }, {}, 1 --: is(groups, List(Group)); is(last, List(String)); is(at, Number)
	while at <= #query do
		local sign = query:sub(at, at)
		local group = groups[#groups]
		if sign == ";" then at = (query:find("\n", at, true) or #query) + 1
		elseif sign == '"' then
			local to = at + 1
			while to <= #query and query:sub(to, to) ~= '"' do to = to + (query:sub(to, to) == "\\" and 2 or 1) end
			local word = query:sub(at + 1, to - 1)
			last = {}
			if #word > 1 and word:find("^[%a_][%w_]*$") then
				last[1] = word
				if group then group.words[#group.words + 1] = word end
			end
			at = to + 1
		elseif query:find("^%(%s*#", at) then
			-- A condition: none of them has brackets inside.
			local to = at
			repeat
				to = to + 1
				if query:sub(to, to) == '"' then
					repeat to = to + (query:sub(to, to) == "\\" and 2 or 1) until to > #query or query:sub(to, to) == '"'
				end
			until to > #query or query:sub(to, to) == ")"
			at = to + 1
		elseif sign == "(" or sign == "[" then
			groups[#groups + 1], last, at = { words = {} }, {}, at + 1
		elseif sign == ")" or sign == "]" then
			last = sign == "]" and group and group.words or {}
			if #groups > 1 then table.remove(groups) end
			at = at + 1
		elseif sign == "@" then
			local name = query:match("^[%w_.%-]+", at + 1) or ""
			if KEYWORDS[name:match("^[^.]*") or ""] then
				for _, word in ipairs(last) do
					if not known[word] then
						local list = by_name[name] or {}
						if not by_name[name] then by_name[name], names[#names + 1] = list, name end
						known[word], list[#list + 1] = true, word
					end
				end
			end
			at = at + 1 + #name
		else
			-- A name of a node or a field ends what a capture can be about; "*", "+", "?" and "." don't.
			local name = query:match("^[%w_%-:!/]+", at)
			if name then last = {} end
			at = at + (name and #name or 1)
		end
	end
	return names, by_name
end
--: is_function(words_of, { String }, { List(String), Map(String, List(String)) })

function M.with(query, first_wins)
	--: is(query, String); is(first_wins, Boolean)
	local out = {} --: is(out, List(String))
	local names, by_name = words_of(query)
	for _, name in ipairs(names) do
		local all = '"' .. table.concat(by_name[name] or {}, '" "') .. '"'
		out[#out + 1] = ("(ERROR [%s] @%s)\n((ERROR (_) @%s) (#any-of? @%s %s))\n"):format(all, name, name, name, all)
	end
	local more = table.concat(out)
	return first_wins and more .. query or query .. "\n" .. more
end
--: is_function(M.with, { String, Boolean }, { String })

return M
