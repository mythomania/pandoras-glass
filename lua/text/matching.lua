-- What somebody looks for in texts, as they typed it, and what it's replaced by.
--
--   matching.new(sought) -> Matching, or nil and why not. sought:
--     text; is_case: capitals matter; is_word: only whole words; is_pattern: text is a regular expression (text.pattern)
--   own.conditions: what holds for the text of anything that has a match (finding.property), so that an index can say where to look. {} if nothing is known. It can hold for texts without a match
--   own.may_have(part) -> false if no match has text in this part of a longer content. own.overlap: parts that are looked at one after the other have to share this many bytes, so that none is missed at their ends
--   own.find(content, most) -> the matches, at most that many, in order; and whether there are more. Empty ones are left out
--   own.begin(content, most) -> step: the same in parts of a few ms, as an expression can take long. step() -> nil as long as it isn't finished, and then what find returns
--   own.replaced(content, match, by) -> what the match becomes. In a regular expression, `by` can have $1 to $99 for groups, $& for the whole match, $$ for $, and \n and \t
local pattern = require("text.pattern")
local property = require("finding.property")

local M = {}

-- How much an expression does in one part (text.pattern).
local STEPS = 100000

--: extends(pattern.Match, pattern.Span)
--: Sought = { text = String, is_case = Boolean, is_word = Boolean, is_pattern = Boolean }
--: Step = Function({}, { Optional(List(pattern.Match)), Boolean })
--: Matching = { may_have = Function({ String }, { Boolean }), overlap = Number, begin = Function({ String, Number }, { Step }), conditions = List(property.Condition), find = Function({ String, Number }, { List(pattern.Match), Boolean }), replaced = Function({ String, pattern.Match, String }, { String }) }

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
		if expression then return expression.find(text, from, STEPS) end
		local a, b = text:find(seen_text, from + 1, true)
		return a and b and { from = a - 1, to = b, groups = {} } or nil, nil, 0
	end
	--: is_function(next_match, { String, Number }, { Optional(pattern.Match), Optional(Number), Number })
	local function begin(content, most)
		--: is(content, String); is(most, Number)
		local out, at, text = {}, 0, pattern.seen(content, ignores_case) --: is(out, List(pattern.Match))
		if needs and not text:find(expression and needs or seen_text, 1, true) then return function() return out, false end end
		return function()
			local work = 0
			while work < STEPS do
				if at > #text then return out, false end
				local one, goes_on, took = next_match(text, at)
				-- Of a plain text this is only what a match costs besides looking for it.
				work = work + took + 100
				if goes_on then
					at = goes_on
					return nil, false
				end
				if not one then return out, false end
				local is_whole = not sought.is_word or pattern.is_edge(text, one.from) and pattern.is_edge(text, one.to)
				if one.to > one.from and is_whole then
					if #out >= most then return out, true end
					out[#out + 1] = one
					at = one.to
				else at = pattern.after(text, one.from) end
			end
			return nil, false
		end
	end
	--: is_function(begin, { String, Number }, { Step })
	local function find(content, most)
		--: is(content, String); is(most, Number)
		local step = begin(content, most)
		while true do
			local all, has_more = step()
			if all then return all, has_more end
		end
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
	-- What an expression needs is compared as text.pattern sees it, too.
	local required = needs and (expression and needs or seen_text) or nil
	local function may_have(part)
		--: is(part, String)
		return not required or pattern.seen(part, ignores_case):find(required, 1, true) ~= nil
	end
	--: is_function(may_have, { String }, { Boolean })
	-- A capital can take more bytes than the small letter, at most three for one.
	return { may_have = may_have, overlap = required and 3 * #required or 0, begin = begin, conditions = conditions, find = find, replaced = replaced }, nil
end
--: is_function(M.new, { Sought }, { Optional(Matching), Optional(String) })

return M
