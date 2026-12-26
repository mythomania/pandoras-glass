-- CSS as it is written: its words, rules and declarations, by CSS Syntax 3. What they mean is in pages.properties, whom they are about in pages.selectors.
--
--   css.words(text, from) -> List(Word): the tokens of a text; from: what is added to where they are. Comments aren't among them
--   css.sheet(text, from) -> a Sheet. Nothing is an error: what CSS says is left out, is
--   css.declarations(text, from) -> List(Declaration): of a style attribute
--   css.written(words) -> as text, for people
--   css.trimmed(words) -> without spaces at both ends. css.split(words, ",") -> the lists between them that aren't in brackets
--   css.group(words, at) -> what is in the brackets that open at that word, and where the word after them is
local utf8 = require("unicode.utf8")

local M = {}

-- kind: "ident", "function" (its "(" belongs to it), "at", "hash", "string", "url", "bad" (a string or address that isn't closed), "number", "percent", "dimension", "space", or a sign of its own
-- such as ":", ";", ",", "(", "{", ">". text: what it says, without what marks it; of names as it's written. number, unit: of the three with a number. from, to: bytes in the source; the
-- first is 0. is_whole: a number without a point or exponent.
--: Word = { kind = String, text = String, number = Number, unit = String, from = Number, to = Number, is_whole = Boolean }
--: Declaration = { name = String, words = List(Word), is_important = Boolean, from = Number, to = Number }
--: StyleRule = { is = "style", prelude = List(Word), declarations = List(Declaration), rules = List(Rule), from = Number }
-- name: such as "media". rules: nil if it has no block, or one in which there are no rules. declarations: of one such as @font-face.
--: AtRule = { is = "at", name = String, prelude = List(Word), rules = List(Rule), declarations = List(Declaration), has_block = Boolean, from = Number, to = Number }
--: Rule = OneOf(StyleRule, AtRule)
--: Sheet = { rules = List(Rule), text = String, from = Number }

-- What an escape at a place (of the "\") stands for, and what comes after it.
local function escaped(text, at)
	--: is(text, String); is(at, Number)
	local code, after = text:match("^\\(%x%x?%x?%x?%x?%x?)()", at)
	if type(code) == "string" and type(after) == "number" then
		local value = tonumber(code, 16) or 0
		if value == 0 or value > 0x10FFFF or value >= 0xD800 and value < 0xE000 then value = 0xFFFD end
		local space = text:match("^\r\n()", after) or text:match("^%s()", after)
		return utf8.char(value), type(space) == "number" and space or after
	end
	local one = text:match("^[%z\1-\127\194-\244][\128-\191]*", at + 1) or "\239\191\189"
	return one, at + 1 + math.max(1, #one)
end

-- The name that begins at a place, and what comes after it; nil if none does.
local function name_at(text, at)
	--: is(text, String); is(at, Number)
	local out, i = {}, at
	--: is(out, List(String))
	while true do
		local plain, after = text:match("^([%w_%-\128-\255]+)()", i)
		if type(plain) == "string" and type(after) == "number" then
			out[#out + 1], i = plain, after
		elseif text:find("^\\[^\n\r\f]", i) then
			local one, next_at = escaped(text, i)
			out[#out + 1], i = one, next_at
		else break end
	end
	if i == at then return nil, at end
	return table.concat(out), i
end
--: is_function(name_at, { String, Number }, { Optional(String), Number })

local function starts_name(text, at)
	--: is(text, String); is(at, Number)
	return text:find("^%-?[%a_\128-\255]", at) ~= nil or text:find("^%-%-", at) ~= nil or text:find("^%-?\\[^\n\r\f]", at) ~= nil
end

local SPACES = "^[ \t\r\n\f]+()"

function M.words(text, from)
	--: is(text, String); is(from, Number)
	local words, i, size = {}, 1, #text
	--: is(words, List(Word))
	local function add(kind, said, after, number, unit, is_whole)
		--: is(kind, String); is(said, String); is(after, Number); is(number, Optional(Number)); is(unit, Optional(String)); is(is_whole, Optional(Boolean))
		words[#words + 1] = { kind = kind, text = said, number = number or 0, unit = unit or "", from = from + i - 1, to = from + after - 1, is_whole = is_whole or false }
		i = after
	end
	while i <= size do
		local c = text:sub(i, i)
		local space = text:match(SPACES, i)
		if type(space) == "number" then add("space", " ", space)
		elseif c == "/" and text:sub(i + 1, i + 1) == "*" then
			local _, ends = text:find("*/", i + 2, true)
			i = (ends or size) + 1
		elseif c == '"' or c == "'" then
			local out, at, kind = {}, i + 1, "string"
			--: is(out, List(String))
			while true do
				local plain, after = text:match("^([^\"'\\\n\r\f]+)()", at)
				if type(plain) == "string" and type(after) == "number" then out[#out + 1], at = plain, after end
				local sign = text:sub(at, at)
				if sign == "" then break
				elseif sign == c then at = at + 1 break
				elseif sign == "\\" then
					local line = text:match("^\\\r\n()", at) or text:match("^\\[\n\r\f]()", at)
					if type(line) == "number" then at = line
					elseif at == size then at = at + 1
					else
						local one, next_at = escaped(text, at)
						out[#out + 1], at = one, next_at
					end
				elseif sign == '"' or sign == "'" then out[#out + 1], at = sign, at + 1
				else kind = "bad" break end
			end
			add(kind, table.concat(out), at)
		elseif text:find("^[+-]?%.?%d", i) then
			local number, after = text:match("^([+-]?%d*%.%d+[eE][+-]?%d+)()", i)
			if not number then number, after = text:match("^([+-]?%d+[eE][+-]?%d+)()", i) end
			if not number then number, after = text:match("^([+-]?%d*%.%d+)()", i) end
			if not number then number, after = text:match("^([+-]?%d+)()", i) end
			local said, ends = type(number) == "string" and number or "0", type(after) == "number" and after or i + 1
			local value, whole = tonumber((said:gsub("^%+", ""))) or 0, not said:find("[%.eE]")
			if text:sub(ends, ends) == "%" then add("percent", said, ends + 1, value, "%", whole)
			elseif starts_name(text, ends) then
				local unit, past = name_at(text, ends)
				add("dimension", said, past, value, (unit or ""):lower(), whole)
			else add("number", said, ends, value, "", whole) end
		elseif c == "#" and (text:find("^[%w_%-\128-\255]", i + 1) or text:find("^\\[^\n\r\f]", i + 1)) then
			local name, after = name_at(text, i + 1)
			add("hash", name or "", after)
		elseif c == "@" and starts_name(text, i + 1) then
			local name, after = name_at(text, i + 1)
			add("at", (name or ""):lower(), after)
		elseif text:sub(i, i + 3) == "<!--" then add("cdo", "", i + 4)
		elseif text:sub(i, i + 2) == "-->" then add("cdc", "", i + 3)
		elseif starts_name(text, i) then
			local name, after = name_at(text, i)
			local said = name or ""
			if text:sub(after, after) ~= "(" then add("ident", said, after)
			elseif said:lower() == "url" and not text:find("^[ \t\r\n\f]*[\"']", after + 1) then
				local out, at, kind = {}, after + 1, "url"
				--: is(out, List(String))
				local first = text:match(SPACES, at)
				if type(first) == "number" then at = first end
				while true do
					local plain, past = text:match("^([^ \t\r\n\f\"'%(%)\\%c]+)()", at)
					if type(plain) == "string" and type(past) == "number" then out[#out + 1], at = plain, past end
					local sign = text:sub(at, at)
					local ends = text:match("^[ \t\r\n\f]*%)()", at)
					if type(ends) == "number" then at = ends break
					elseif sign == "" or text:find("^[ \t\r\n\f]*$", at) then at = size + 1 break
					elseif sign == "\\" and text:find("^\\[^\n\r\f]", at) then
						local one, next_at = escaped(text, at)
						out[#out + 1], at = one, next_at
					else
						kind = "bad"
						-- What is left of it, up to its end.
						while at <= size and text:sub(at, at) ~= ")" do at = at + (text:sub(at, at) == "\\" and 2 or 1) end
						at = math.min(at, size) + 1
						break
					end
				end
				add(kind, table.concat(out), at)
			else add("function", said:lower(), after + 1) end
		else add(c, c, i + 1) end
	end
	return words
end
--: is_function(M.words, { String, Number }, { List(Word) })

local CLOSES = { ["("] = ")", ["function"] = ")", ["["] = "]", ["{"] = "}" }
--: is(CLOSES, Map(String, String))

-- Where the word is that closes the one at a place, or past the end.
local function closing(words, at)
	--: is(words, List(Word)); is(at, Number)
	local open, i = {}, at
	--: is(open, List(String))
	while i <= #words do
		local word = words[i]
		local kind = word and word.kind or ""
		if CLOSES[kind] then open[#open + 1] = CLOSES[kind] or ""
		elseif kind == open[#open] then
			open[#open] = nil
			if #open == 0 then return i end
		end
		i = i + 1
	end
	return i
end

local function part(words, first, last)
	--: is(words, List(Word)); is(first, Number); is(last, Number)
	local out = {}
	--: is(out, List(Word))
	for i = first, last do
		local word = words[i]
		if word then out[#out + 1] = word end
	end
	return out
end
--: is_function(part, { List(Word), Number, Number }, { List(Word) })

function M.group(words, at)
	--: is(words, List(Word)); is(at, Number)
	local ends = closing(words, at)
	return part(words, at + 1, ends - 1), ends + 1
end
--: is_function(M.group, { List(Word), Number }, { List(Word), Number })

function M.trimmed(words)
	--: is(words, List(Word))
	local first, last = 1, #words
	local function is_space(i)
		local word = words[i]
		return word ~= nil and word.kind == "space"
	end
	while is_space(first) do first = first + 1 end
	while last >= first and is_space(last) do last = last - 1 end
	if first == 1 and last == #words then return words end
	return part(words, first, last)
end
--: is_function(M.trimmed, { List(Word) }, { List(Word) })

function M.split(words, sign)
	--: is(words, List(Word)); is(sign, String)
	local all, from, i = {}, 1, 1
	--: is(all, List(List(Word)))
	while i <= #words do
		local word = words[i]
		local kind = word and word.kind or ""
		if CLOSES[kind] then i = closing(words, i)
		elseif kind == sign then
			all[#all + 1] = M.trimmed(part(words, from, i - 1))
			from = i + 1
		end
		i = i + 1
	end
	all[#all + 1] = M.trimmed(part(words, from, #words))
	return all
end
--: is_function(M.split, { List(Word), String }, { List(List(Word)) })

function M.written(words)
	--: is(words, List(Word))
	local out = {}
	--: is(out, List(String))
	for i, word in ipairs(words) do
		local kind = word.kind
		out[i] = kind == "function" and word.text .. "(" or kind == "at" and "@" .. word.text or kind == "hash" and "#" .. word.text or kind == "string" and '"' .. word.text .. '"'
			or kind == "url" and "url(" .. word.text .. ")" or kind == "percent" and word.text .. "%" or kind == "dimension" and word.text .. word.unit or word.text
	end
	return table.concat(out)
end
--: is_function(M.written, { List(Word) }, { String })

-- One declaration out of the words between two ";", or nil if it isn't one (Syntax 3, 5.4.4).
local function declaration(words)
	--: is(words, List(Word))
	words = M.trimmed(words)
	local first = words[1]
	if not first or first.kind ~= "ident" then return nil end
	local at = 2
	local second = words[2]
	if second and second.kind == "space" then at = 3 end
	local colon = words[at]
	if not colon or colon.kind ~= ":" then return nil end
	local value, is_important = M.trimmed(part(words, at + 1, #words)), false
	local last = value[#value]
	if last and last.kind == "ident" and last.text:lower() == "important" then
		local before = #value - 1
		local sign = value[before]
		if sign and sign.kind == "space" then
			before = before - 1
			sign = value[before]
		end
		if sign and sign.kind == "!" then value, is_important = M.trimmed(part(value, 1, before - 1)), true end
	end
	local name = first.text
	if name:sub(1, 2) ~= "--" then name = name:lower() end
	return { name = name, words = value, is_important = is_important, from = first.from, to = (words[#words] or first).to }
end
--: is_function(declaration, { List(Word) }, { Optional(Declaration) })

-- What is in the braces of a rule: declarations, and rules within it.
local function block(words)
	--: is(words, List(Word))
	local declarations, rules, i = {}, {}, 1
	--: is(declarations, List(Declaration)); is(rules, List(Rule))
	while i <= #words do
		local word = words[i]
		local kind = word and word.kind or ""
		if kind == "space" or kind == ";" then i = i + 1
		else
			local from, brace = i, nil
			--: is(brace, Optional(Number))
			local is_at = kind == "at"
			while i <= #words do
				local one = words[i]
				local what = one and one.kind or ""
				if what == ";" then break end
				if what == "{" then brace = brace or i end
				if CLOSES[what] then i = closing(words, i) end
				i = i + 1
				-- A rule ends with its block, a declaration only with ";".
				if what == "{" and (is_at or not declaration(part(words, from, (brace or i) - 1))) then break end
			end
			local own = not is_at and declaration(part(words, from, i - 1)) or nil
			if own and brace then
				-- "a:hover { ... }" looks like a declaration up to its brace. A value with braces is only one if it is nothing else.
				local value = own.words[1]
				if own.name:sub(1, 2) ~= "--" and not (value and value.kind == "{") then own = nil end
			end
			if own then declarations[#declarations + 1] = own
			elseif brace and word then
				local prelude, inside = M.trimmed(part(words, is_at and from + 1 or from, brace - 1)), (M.group(words, brace))
				i = closing(words, brace) + 1
				local inner, below = block(inside)
				if is_at then rules[#rules + 1] = { is = "at", name = word.text, prelude = prelude, rules = below, declarations = inner, has_block = true, from = word.from, to = word.to }
				else rules[#rules + 1] = { is = "style", prelude = prelude, declarations = inner, rules = below, from = word.from } end
			end
		end
	end
	return declarations, rules
end
--: is_function(block, { List(Word) }, { List(Declaration), List(Rule) })

function M.declarations(text, from)
	--: is(text, String); is(from, Number)
	local declarations = block(M.words(text, from))
	return declarations
end
--: is_function(M.declarations, { String, Number }, { List(Declaration) })

-- At rules whose block has rules in it, and not declarations.
local HAS_RULES = { media = true, supports = true, layer = true, container = true, scope = true, ["starting-style"] = true, document = true, ["-moz-document"] = true }
--: is(HAS_RULES, Map(String, Boolean))

local function rules_of(words, is_outermost)
	--: is(words, List(Word)); is(is_outermost, Boolean)
	local rules, i = {}, 1
	--: is(rules, List(Rule))
	while i <= #words do
		local word = words[i]
		local kind = word and word.kind or ""
		if kind == "space" or is_outermost and (kind == "cdo" or kind == "cdc") then i = i + 1
		else
			local from, brace, is_at = i, nil, kind == "at"
			--: is(brace, Optional(Number))
			while i <= #words and not brace do
				local one = words[i]
				local what = one and one.kind or ""
				if what == "{" then brace = i
				elseif what == ";" and is_at then break
				elseif CLOSES[what] then i = closing(words, i) + 1
				else i = i + 1 end
			end
			if word and is_at then
				local prelude = M.trimmed(part(words, from + 1, i - 1))
				local inside = {}
				--: is(inside, List(Word))
				if brace then inside, i = M.group(words, brace) else i = i + 1 end
				local inner, below = {}, {}
				--: is(inner, List(Declaration)); is(below, List(Rule))
				if brace and HAS_RULES[word.text] then below = rules_of(inside, false) elseif brace then inner, below = block(inside) end
				rules[#rules + 1] = { is = "at", name = word.text, prelude = prelude, rules = below, declarations = inner, has_block = brace ~= nil, from = word.from, to = (words[i - 1] or word).to }
			elseif word and brace then
				local prelude = M.trimmed(part(words, from, brace - 1))
				local inside, after = M.group(words, brace)
				i = after
				local inner, below = block(inside)
				rules[#rules + 1] = { is = "style", prelude = prelude, declarations = inner, rules = below, from = word.from }
			end
		end
	end
	return rules
end
--: is_function(rules_of, { List(Word), Boolean }, { List(Rule) })

function M.sheet(text, from)
	--: is(text, String); is(from, Number)
	return { rules = rules_of(M.words(text, from), true), text = text, from = from }
end
--: is_function(M.sheet, { String, Number }, { Sheet })

return M
