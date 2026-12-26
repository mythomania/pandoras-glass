-- What somebody looks for in texts, as they typed it, and what it's replaced by.
--
--   matching.new(sought) -> Matching, or nil and why not. sought:
--     text; is_case: capitals matter; is_word: only whole words; is_pattern: text is a regular expression (text.pattern)
--   own.conditions: what holds for the text of anything that has a match (finding.property), so that an index can say where to look. {} if nothing is known. It can hold for texts without a match
--   own.find(content, most) -> the matches, at most that many, in order; and whether there are more. Empty ones are left out
--   own.replaced(content, match, by) -> what the match becomes. In a regular expression, `by` can have $1 to $99 for groups, $& for the whole match, $$ for $, and \n and \t
local pattern = require("text.pattern")
local property = require("finding.property")

local M = {}

--: extends(pattern.Match, pattern.Span)
--: Sought = { text = String, is_case = Boolean, is_word = Boolean, is_pattern = Boolean }
--: Matching = { conditions = List(property.Condition), find = Function({ String, Number }, { List(pattern.Match), Boolean }), replaced = Function({ String, pattern.Match, String }, { String }) }

function M.new(sought)
	--: is(sought, Sought)
	if sought.text == "" then return nil, "Nothing to search for." end
	local ignores_case, seen_text, expression, needs = not sought.is_case, pattern.seen(sought.text, not sought.is_case), nil, sought.text
	--: is(expression, Optional(pattern.Pattern)); is(needs, Optional(String))
	if sought.is_pattern then
		local made, why = pattern.new(sought.text, ignores_case)
		if not made then return nil, why end
		expression, needs = made, made.needs
	end
	-- Spaces are folded into one, and those at a line break can't be told from others.
	local conditions = {} --: is(conditions, List(property.Condition))
	for part in (needs or ""):gmatch("%S+") do conditions[#conditions + 1] = { is = "text has", name = property.names.text, text = part } end

	local function next_match(text, from)
		--: is(text, String); is(from, Number)
		if expression then return expression.find(text, from) end
		local a, b = text:find(seen_text, from + 1, true)
		return a and b and { from = a - 1, to = b, groups = {} } or nil
	end
	--: is_function(next_match, { String, Number }, { Optional(pattern.Match) })
	local function find(content, most)
		--: is(content, String); is(most, Number)
		local out, at = {}, 0 --: is(out, List(pattern.Match))
		local text = pattern.seen(content, ignores_case)
		if needs and not text:find(expression and needs or seen_text, 1, true) then return out, false end
		while at <= #text do
			local one = next_match(text, at)
			if not one then break end
			local is_whole = not sought.is_word or pattern.is_edge(text, one.from) and pattern.is_edge(text, one.to)
			if one.to > one.from and is_whole then
				if #out >= most then return out, true end
				out[#out + 1] = one
				at = one.to
			else at = pattern.after(text, one.from) end
		end
		return out, false
	end
	--: is_function(find, { String, Number }, { List(pattern.Match), Boolean })
	local function replaced(content, match, by)
		--: is(content, String); is(match, pattern.Match); is(by, String)
		local groups = expression and expression.groups
		if not groups then return by end
		local function span(one)
			--: is(one, Optional(pattern.Span))
			return one and content:sub(one.from + 1, one.to) or ""
		end
		--: is_function(span, { Optional(pattern.Span) }, { String })
		local out, at = {}, 1 --: is(out, List(String))
		while at <= #by do
			local next_ = by:find("[$\\]", at)
			if not next_ then break end
			out[#out + 1] = by:sub(at, next_ - 1)
			local sign, digits = by:sub(next_, next_ + 1), by:match("^%$(%d%d?)", next_)
			at = next_ + 2
			-- $12 is the first group and a 2 where there is no twelfth.
			if type(digits) == "string" and (tonumber(digits) or 0) > groups then digits = digits:sub(1, 1) end
			local number = type(digits) == "string" and tonumber(digits) or 0
			if number > 0 and number <= groups then
				out[#out + 1] = span(match.groups[number])
				at = next_ + 1 + #tostring(digits)
			elseif sign == "$&" then out[#out + 1] = span(match)
			elseif sign == "$$" then out[#out + 1] = "$"
			elseif sign == "\\n" then out[#out + 1] = "\n"
			elseif sign == "\\t" then out[#out + 1] = "\t"
			elseif sign == "\\\\" then out[#out + 1] = "\\"
			else out[#out + 1], at = by:sub(next_, next_), next_ + 1 end
		end
		out[#out + 1] = by:sub(at)
		return table.concat(out)
	end
	--: is_function(replaced, { String, pattern.Match, String }, { String })
	return { conditions = conditions, find = find, replaced = replaced }, nil
end
--: is_function(M.new, { Sought }, { Optional(Matching), Optional(String) })

return M
