-- Finds what a person searches for in texts, and computes what it is replaced with.
local pattern = require("text.regular_expression")
local property = require("search.property")

local M = {}

-- About how much work a SearchStep does before it returns.
local MAX_WORK_PER_STEP = 100000

--: extends(pattern.Match, pattern.Span)
-- is_regular_expression: The text is a regular expression (text.regular_expression).
--: SearchQuery = { text = String, is_case_sensitive = Boolean, is_whole_word = Boolean, is_regular_expression = Boolean }
-- Returns nil until the search is finished, and then what find_matches returns.
--: SearchStep = Function({}, { Optional(List(pattern.Match)), Boolean })
-- may_contain_match(text_part): Returns false if no match has text in this part of a longer content.
-- chunk_overlap_bytes: Parts of a text that are searched one after the other have to share this many bytes, so that no match is missed.
-- start_search(content, max_match_count): Does the same as `find` in steps, because a regular expression can take long. A step takes a few
--   ms, but up to about 0.2 s for some expressions.
-- conditions: What is true of everything that has a match (search.property), so that an index can tell where to search. Can be true of
--   texts without a match. Empty if nothing is known.
-- find(content, max_match_count): Returns the matches in order, without empty ones, and whether there are more.
-- replace_match(content, match, replacement): Returns what the match is replaced with. For a regular expression, the replacement can
--   contain $1 to $99 for groups, $& for the whole match, $$ for $, and \n, \t and \\.
--: TextMatcher = { may_contain_match = Function({ String }, { Boolean }), chunk_overlap_bytes = Number, start_search = Function({ String, Number }, { SearchStep }), conditions = List(property.Condition), find = Function({ String, Number }, { List(pattern.Match), Boolean }), replace_match = Function({ String, pattern.Match, String }, { String }) }

-- Returns nil and an error message if the query is empty or not a valid regular expression.
function M.create_matcher(query)
	--: is(query, SearchQuery)
	--: returns(Optional(TextMatcher), Optional(String))
	if query.text == "" then return nil, "Nothing to search for." end
	local ignores_case, searched_text, expression, required_text = not query.is_case_sensitive, pattern.prepare_search_text(query.text, not query.is_case_sensitive), nil, query.text
	--: is(expression, Optional(pattern.RegularExpression)); is(required_text, Optional(String))
	if query.is_regular_expression then
		local new_expression, error_message = pattern.new(query.text, ignores_case)
		if not new_expression then return nil, error_message end
		expression, required_text = new_expression, new_expression.required_text
	end
	-- The index folds white space to one space, so white space can't be told from a line break there.
	local conditions = {} --: is(conditions, List(property.Condition))
	for part in (required_text or ""):gmatch("%S+") do conditions[#conditions + 1] = { discriminator = "text has", name = property.names.text, text = part } end

	local function start_search(content, max_match_count)
		--: is(content, String); is(max_match_count, Number)
		--: returns(SearchStep)
		local matches, offset, searched_content = {}, 0, pattern.prepare_search_text(content, ignores_case) --: is(matches, List(pattern.Match))
		if required_text and not searched_content:find(expression and required_text or searched_text, 1, true) then return function() return matches, false end end
		local function accepts_match(start_byte, end_byte)
			--: is(start_byte, Number); is(end_byte, Number)
			--: returns(Boolean)
			return end_byte > start_byte and (not query.is_whole_word or pattern.is_edge(searched_content, start_byte) and pattern.is_edge(searched_content, end_byte))
		end
		local function find_plain_text(start_byte, max_work)
			--: is(start_byte, Number); is(max_work, Number)
			--: returns(Optional(pattern.Match), Optional(Number), Number)
			local done_work = 0
			while done_work <= max_work do
				local start_position, end_position = searched_content:find(searched_text, start_byte + 1, true)
				if not start_position or not end_position then return nil, nil, done_work end
				-- This is only the cost of a match, without that of searching for it.
				done_work = done_work + 100
				if accepts_match(start_position - 1, end_position) then return { start_byte = start_position - 1, end_byte = end_position, groups = {} }, nil, done_work end
				start_byte = pattern.get_next_character_offset(searched_content, start_position - 1)
			end
			return nil, start_byte, done_work
		end
		local find_next_match = expression and expression.search_text(searched_content, accepts_match) or find_plain_text
		return function()
			local done_work = 0
			while done_work < MAX_WORK_PER_STEP do
				local search_match, resume_offset, match_work = find_next_match(offset, MAX_WORK_PER_STEP)
				done_work = done_work + match_work + 100
				if resume_offset then
					offset = resume_offset
					return nil, false
				end
				if not search_match then return matches, false end
				if #matches >= max_match_count then return matches, true end
				matches[#matches + 1] = search_match
				offset = search_match.end_byte
			end
			return nil, false
		end
	end
	local function find_matches(content, max_match_count)
		--: is(content, String); is(max_match_count, Number)
		--: returns(List(pattern.Match), Boolean)
		local step = start_search(content, max_match_count)
		while true do
			local matches, has_more = step()
			if matches then return matches, has_more end
		end
	end
	local function replace_match(content, match, replacement)
		--: is(content, String); is(match, pattern.Match); is(replacement, String)
		--: returns(String)
		local group_count = expression and expression.group_count
		if not group_count then return replacement end
		local function get_span_text(match_span)
			--: is(match_span, Optional(pattern.Span))
			--: returns(String)
			return match_span and content:sub(match_span.start_byte + 1, match_span.end_byte) or ""
		end
		local parts, position = {}, 1 --: is(parts, List(String))
		while position <= #replacement do
			local sign_position = replacement:find("[$\\]", position)
			if not sign_position then break end
			parts[#parts + 1] = replacement:sub(position, sign_position - 1)
			local escape, group_digits = replacement:sub(sign_position, sign_position + 1), replacement:match("^%$(%d%d?)", sign_position)
			position = sign_position + 2
			-- $12 is the first group and a 2 if there is no twelfth group.
			if type(group_digits) == "string" and (tonumber(group_digits) or 0) > group_count then group_digits = group_digits:sub(1, 1) end
			local group_number = type(group_digits) == "string" and tonumber(group_digits) or 0
			if group_number > 0 and group_number <= group_count then
				parts[#parts + 1] = get_span_text(match.groups[group_number])
				position = sign_position + 1 + #tostring(group_digits)
			elseif escape == "$&" then parts[#parts + 1] = get_span_text(match)
			elseif escape == "$$" then parts[#parts + 1] = "$"
			elseif escape == "\\n" then parts[#parts + 1] = "\n"
			elseif escape == "\\t" then parts[#parts + 1] = "\t"
			elseif escape == "\\\\" then parts[#parts + 1] = "\\"
			else parts[#parts + 1], position = replacement:sub(sign_position, sign_position), sign_position + 1 end
		end
		parts[#parts + 1] = replacement:sub(position)
		return table.concat(parts)
	end
	-- The required text of an expression is compared in the form that text.regular_expression searches as well.
	local folded_required_text = required_text and (expression and required_text or searched_text) or nil
	local function may_contain_match(text_part)
		--: is(text_part, String)
		--: returns(Boolean)
		return not folded_required_text or pattern.prepare_search_text(text_part, ignores_case):find(folded_required_text, 1, true) ~= nil
	end
	-- An uppercase letter can take more bytes than the lowercase one, at most three for one.
	return { may_contain_match = may_contain_match, chunk_overlap_bytes = folded_required_text and 3 * #folded_required_text or 0, start_search = start_search, conditions = conditions, find = find_matches, replace_match = replace_match }, nil
end

return M
