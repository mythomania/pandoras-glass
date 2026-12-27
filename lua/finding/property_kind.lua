-- What the values of a property that people set are (finding.settable): a kind, declared for a name. It's written as a type in the program's own type language, the one of
-- the `--:` annotations (docs/types.md), of which a value that a person types can have these:
--   String                     text
--   Number                     a number
--   Boolean                    yes or no
--   times.days.Day             a date
--   OneOf("low", "high")       one of these texts
--   everything.thing.Thing     another thing, by its address or its path
--   List(…)                    several of one of the above
-- A name without a declared kind has texts.
--
--   property_kind.read(text) -> the Kind, or nil and why it isn't one
--   property_kind.write(kind) -> as `read` takes it
--   property_kind.label(kind) -> for people: "Number", "One of: low, high", "List of dates"
--   property_kind.value(kind, name, typed) -> the properties that what a person typed means for this name, several for a list (with commas between them); or nil and why not
--   property_kind.said(one) -> a property's value for people: a time at midnight is a date. property_kind.sorts(all) -> what things with these properties of one name are sorted by
--   Where only texts are kept, such as in the extended attributes of a file:
--     property_kind.to_text(one) -> its value as a text: "4.5", "2026-12-27", "yes"
--     property_kind.from_text(kind, name, text) -> the properties that such a text is; the text itself where it isn't what the kind says, so that nothing is lost
--   property_kind.conditions(kind, name, wanted) -> what the search compares for `name:wanted` (everything.typed_search), or nil if `wanted` isn't of the kind
--     Number: 4, 2..5, >3, <3, >=3, <=3. Date: a year, a month or a day (2026, 2026-12, 2026-12-27), or two with ".." between. Boolean: yes, no
--     Each also fits the text that `to_text` writes, as far as texts can be compared: the same number, a date that begins so, the same word. A range doesn't
local days = require("times.days")
local fold = require("unicode.folding")
local property = require("finding.property")

local M = {}

--: Kind = {
--:   is = OneOf("text", "number", "yes or no", "date", "one of", "thing"),
--:   choices = List(String),
--:   is_list = Boolean,
--: }
--: local Property = property.Property

local DAY = 86400
local NAMES = { String = "text", Number = "number", Boolean = "yes or no", ["times.days.Day"] = "date", ["everything.thing.Thing"] = "thing" } --: is(NAMES, Map(String, String))
local YES = { yes = true, y = true, ["true"] = true, on = true } --: is(YES, Set(String))
local NO = { no = true, n = true, ["false"] = true, off = true } --: is(NO, Set(String))

local function trimmed(text)
	--: is(text, String)
	return text:match("^%s*(.-)%s*$") or ""
end
--: is_function(trimmed, { String }, { String })

local function kind_of(is, choices, is_list)
	--: is(is, String); is(choices, List(String)); is(is_list, Boolean)
	local own = nil --: is(own, Optional(Kind))
	if is == "text" then own = { is = "text", choices = choices, is_list = is_list }
	elseif is == "number" then own = { is = "number", choices = choices, is_list = is_list }
	elseif is == "yes or no" then own = { is = "yes or no", choices = choices, is_list = is_list }
	elseif is == "date" then own = { is = "date", choices = choices, is_list = is_list }
	elseif is == "one of" then own = { is = "one of", choices = choices, is_list = is_list }
	elseif is == "thing" then own = { is = "thing", choices = choices, is_list = is_list } end
	return own
end
--: is_function(kind_of, { String, List(String), Boolean }, { Optional(Kind) })

-- The texts between the parentheses of OneOf("a", "b"), written as Lua writes them in double quotes.
local function literals(text)
	--: is(text, String)
	local out, at = {}, 1 --: is(out, List(String))
	while true do
		local from = text:find("%S", at)
		if not from or text:sub(from, from) ~= '"' then return nil end
		local parts, i = {}, from + 1 --: is(parts, List(String))
		while true do
			local c = text:sub(i, i)
			if c == "" then return nil end
			if c == '"' then break end
			if c == "\\" then
				i = i + 1
				c = text:sub(i, i)
				if c ~= "\\" and c ~= '"' then return nil end
			end
			parts[#parts + 1], i = c, i + 1
		end
		out[#out + 1] = table.concat(parts)
		local next_ = text:find("%S", i + 1)
		if not next_ then return out end
		if text:sub(next_, next_) ~= "," then return nil end
		at = next_ + 1
	end
end
--: is_function(literals, { String }, { Optional(List(String)) })

local function read(text, may_be_list)
	--: is(text, String); is(may_be_list, Boolean)
	text = trimmed(text)
	local inner = text:match("^List%s*%((.*)%)$")
	if inner then
		if not may_be_list then return nil, "a list of lists can't be typed as a value" end
		local of, why = read(inner, false)
		if not of then return nil, why end
		return kind_of(of.is, of.choices, true), nil
	end
	local among = text:match("^OneOf%s*%((.*)%)$")
	if among then
		local choices = literals(among)
		if not choices or #choices == 0 then return nil, "OneOf takes texts in double quotes with commas between them" end
		return kind_of("one of", choices, false), nil
	end
	local is = NAMES[text]
	if not is then return nil, "“" .. text .. "” is none of String, Number, Boolean, times.days.Day, everything.thing.Thing, OneOf(…) and List(…)" end
	return kind_of(is, {}, false), nil
end
--: is_function(read, { String, Boolean }, { Optional(Kind), Optional(String) })

function M.read(text) return read(text, true) end
--: is_function(M.read, { String }, { Optional(Kind), Optional(String) })

function M.write(kind)
	--: is(kind, Kind)
	local own = "String"
	for name, is in pairs(NAMES) do if is == kind.is then own = name end end
	if kind.is == "one of" then
		local quoted = {} --: is(quoted, List(String))
		for i, one in ipairs(kind.choices) do quoted[i] = '"' .. one:gsub('[\\"]', "\\%0") .. '"' end
		own = "OneOf(" .. table.concat(quoted, ", ") .. ")"
	end
	return kind.is_list and "List(" .. own .. ")" or own
end
--: is_function(M.write, { Kind }, { String })

local ONE = { text = "Text", number = "Number", ["yes or no"] = "Yes or no", date = "Date", thing = "Item" } --: is(ONE, Map(String, String))
local MANY = { text = "texts", number = "numbers", ["yes or no"] = "yes or no", date = "dates", thing = "items" } --: is(MANY, Map(String, String))
function M.label(kind)
	--: is(kind, Kind)
	if kind.is == "one of" then return (kind.is_list and "Several of: " or "One of: ") .. table.concat(kind.choices, ", ") end
	return kind.is_list and "List of " .. (MANY[kind.is] or "") or ONE[kind.is] or ""
end
--: is_function(M.label, { Kind }, { String })

-- "2026-12-27" -> the first second of that day, in UTC: a date is the same day everywhere.
local function date_of(text)
	--: is(text, String)
	local year, month, date = text:match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$")
	local day = { year = tonumber(year or "") or 0, month = tonumber(month or "") or 0, day = tonumber(date or "") or 0 } --: is(day, days.Day)
	if not year or not days.is_real(day) then return nil end
	return days.number(day) * DAY
end
--: is_function(date_of, { String }, { Optional(Number) })

local function number_text(number)
	--: is(number, Number)
	return ("%.14g"):format(number)
end
--: is_function(number_text, { Number }, { String })

local function time_text(unix_seconds)
	--: is(unix_seconds, Number)
	local day = days.from_number(math.floor(unix_seconds / DAY))
	local own = ("%04d-%02d-%02d"):format(day.year, day.month, day.day)
	local rest = unix_seconds % DAY
	if rest == 0 then return own end
	return own .. (" %02d:%02d"):format(math.floor(rest / 3600), math.floor(rest / 60) % 60)
end
--: is_function(time_text, { Number }, { String })

local function one_value(kind, name, typed)
	--: is(kind, Kind); is(name, String); is(typed, String)
	local own = nil --: is(own, Optional(Property))
	if typed == "" then return nil, "it has no value" end
	if kind.is == "number" then
		local number = tonumber(typed)
		if not number or number ~= number then return nil, "“" .. typed .. "” isn't a number" end
		own = { is = "number", name = name, number = number }
	elseif kind.is == "yes or no" then
		local word = fold(typed)
		if not YES[word] and not NO[word] then return nil, "“" .. typed .. "” is neither yes nor no" end
		own = { is = "yes or no", name = name, is_so = YES[word] == true }
	elseif kind.is == "date" then
		local at = date_of(typed)
		if not at then return nil, "“" .. typed .. "” isn't a date such as 2026-12-27" end
		own = { is = "time", name = name, unix_seconds = at }
	elseif kind.is == "one of" then
		for _, one in ipairs(kind.choices) do if fold(one) == fold(typed) then own = { is = "text", name = name, text = one } end end
		if not own then return nil, "“" .. typed .. "” is none of " .. table.concat(kind.choices, ", ") end
	else own = { is = "text", name = name, text = typed } end
	return own, nil
end
--: is_function(one_value, { Kind, String, String }, { Optional(Property), Optional(String) })

function M.value(kind, name, typed)
	--: is(kind, Kind); is(name, String); is(typed, String)
	local out = {} --: is(out, List(Property))
	if not kind.is_list then
		local own, why = one_value(kind, name, trimmed(typed))
		if not own then return nil, why end
		return { own }, nil
	end
	for part in typed:gmatch("[^,]+") do
		local text = trimmed(part)
		if text == "" then continue end
		local own, why = one_value(kind, name, text)
		if not own then return nil, why end
		local is_there = false
		for _, other in ipairs(out) do is_there = is_there or M.to_text(other) == M.to_text(own) end
		if not is_there then out[#out + 1] = own end
	end
	if #out == 0 then return nil, "it has no value" end
	return out, nil
end
--: is_function(M.value, { Kind, String, String }, { Optional(List(Property)), Optional(String) })

function M.to_text(one)
	--: is(one, Property)
	if one.is == "text" then return one.text
	elseif one.is == "number" then return number_text(one.number)
	elseif one.is == "time" then return time_text(one.unix_seconds)
	else return one.is_so and "yes" or "no" end
end
--: is_function(M.to_text, { Property }, { String })

function M.said(one)
	--: is(one, Property)
	if one.is == "yes or no" then return one.is_so and "Yes" or "No" end
	return M.to_text(one)
end
--: is_function(M.said, { Property }, { String })

function M.from_text(kind, name, text)
	--: is(kind, Kind); is(name, String); is(text, String)
	local as_it_is = { { is = "text", name = name, text = text } } --: is(as_it_is, List(Property))
	return M.value(kind, name, text) or as_it_is
end
--: is_function(M.from_text, { Kind, String, String }, { List(Property) })

function M.sorts(all)
	--: is(all, List(Property))
	local first, texts = all[1], {} --: is(texts, List(String))
	if not first then return nil end
	if first.is == "number" then return first.number elseif first.is == "time" then return first.unix_seconds elseif first.is == "yes or no" then return first.is_so and 1 or 0 end
	for i, one in ipairs(all) do texts[i] = fold(M.to_text(one)) end
	return table.concat(texts, ", ")
end
--: is_function(M.sorts, { List(Property) }, { Optional(OneOf(String, Number)) })

-- "2026", "2026-12" or "2026-12-27" -> its first second, and the first one after it.
local function span(text)
	--: is(text, String)
	local year, month, date = text:match("^(%d%d%d%d)$"), nil, nil --: is(month, Optional(String)); is(date, Optional(String))
	if not year then year, month = text:match("^(%d%d%d%d)%-(%d%d?)$") end
	if not year then year, month, date = text:match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$") end
	local y, m = tonumber(year or "") or 0, tonumber(month or "") or 1
	local first = { year = y, month = m, day = tonumber(date or "") or 1 } --: is(first, days.Day)
	if not year or not days.is_real(first) then return nil, nil end
	local from = days.number(first) * DAY
	if date then return from, from + DAY end
	local next_ = month and m < 12 and { year = y, month = m + 1, day = 1 } or { year = y + 1, month = 1, day = 1 } --: is(next_, days.Day)
	return from, days.number(next_) * DAY
end
--: is_function(span, { String }, { Optional(Number), Optional(Number) })

function M.conditions(kind, name, wanted)
	--: is(kind, Kind); is(name, String); is(wanted, String)
	local out = {} --: is(out, List(property.Condition))
	local first, last = wanted:match("^(.-)%.%.(.*)$")
	if kind.is == "number" then
		local sign, rest = wanted:match("^([<>]=?)(.+)$")
		if first and last then
			local from, to = tonumber(first), tonumber(last)
			if first ~= "" and not from or last ~= "" and not to or not from and not to then return nil end
			out[1] = { is = "number from to", name = name, from = from, to = to }
		elseif sign and rest then
			local n = tonumber(rest)
			if not n then return nil end
			if sign:sub(1, 1) == ">" then out[1] = { is = "number from to", name = name, from = n, to = nil } else out[1] = { is = "number from to", name = name, from = nil, to = n } end
			-- The ranges of the search have both ends in them.
			if #sign == 1 then out[2] = { is = "not", condition = { is = "number from to", name = name, from = n, to = n } } end
		else
			local n = tonumber(wanted)
			if not n then return nil end
			out[1] = { is = "any of", conditions = { { is = "number from to", name = name, from = n, to = n }, { is = "text is", name = name, text = number_text(n) } } }
		end
	elseif kind.is == "date" then
		if first and last then
			local from, _ = span(first)
			local _, before = span(last)
			if first ~= "" and not from or last ~= "" and not before or not from and not before then return nil end
			out[1] = { is = "time from before", name = name, from_unix_seconds = from, before_unix_seconds = before }
		else
			local from, before = span(wanted)
			if not from then return nil end
			-- A date as a text begins with its year and its month.
			out[1] = { is = "any of", conditions = { { is = "time from before", name = name, from_unix_seconds = from, before_unix_seconds = before }, { is = "text has", name = name, text = time_text(from):sub(1, #wanted == 4 and 4 or #wanted <= 7 and 7 or 10) } } }
		end
	elseif kind.is == "yes or no" then
		local word = fold(wanted)
		if not YES[word] and not NO[word] then return nil end
		out[1] = { is = "any of", conditions = { { is = "is so", name = name, is_so = YES[word] == true }, { is = "text is", name = name, text = YES[word] and "yes" or "no" } } }
	elseif kind.is == "one of" then out[1] = { is = "text is", name = name, text = wanted }
	else out[1] = { is = "text has", name = name, text = wanted } end
	return out
end
--: is_function(M.conditions, { Kind, String, String }, { Optional(List(property.Condition)) })

return M
