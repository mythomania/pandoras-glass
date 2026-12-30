-- What the values of a property that people set are (search.editable_properties): a kind, declared for a name. It's written as a type in the program's own type language, the one of
-- the `--:` annotations (docs/types.md), of which a value that a person types can have these:
--   String                     text
--   Number                     a number
--   Boolean                    yes or no
--   times.days.Day             a date
--   OneOf("low", "high")       one of these texts
--   pdog.resource.Thing     another thing, by its address or its path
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
--     property_kind.readings(properties) -> these, and behind them what each text among them says when it's read as `to_text` writes: a number, a date, a yes or no, or
--       several of one of these with commas between them. Whoever reads such storage without knowing the kinds (a search in files, an index) gives these, so that what
--       is compared doesn't depend on who read it: the kind that is declared for a name decides what a search asks for, not what a reader finds
--   property_kind.conditions(kind, name, wanted) -> what the search compares for `name:wanted` (pdog.search_query), or nil if `wanted` isn't of the kind
--     Number and Date: one value, or a comparison as `compared` reads it. Boolean: yes, no
--   property_kind.compared(wanted, read) -> the Bounds of what is typed behind a name whose values have an order; nil if it isn't such a comparison. This is the one
--     reading of comparisons, for set properties and for what files have in them (a film's length, when a picture was taken)
--     read(text) -> low, high: what one typed value stands for, as a span with both ends in it: a number alone is low and high; "90s" of a length is 89.5 to 90.5;
--       "2026-12" is the month, from its first second to the first one after it
--     a        the span of a                            a..b     from the beginning of a to the end of b; either can be left out
--     >=a      from the beginning of a                  <=a      to the end of a
--     >a       beyond a: nothing that `a` alone finds   <a       before a, likewise
--     So `>` and `<` never have their bound in them and `>=` and `<=` always do: both can be typed, and if `>` had it there would be no way to ask for more than a
--   property_kind.numbers(name, bounds), property_kind.times(name, bounds) -> the conditions for these Bounds of numbers, or of times
--   property_kind.span(text) -> the first second of a year, a month or a day ("2026", "2026-12", "2026-12-27") and the first one after it; nil: it's none
local days = require("times.days")
local fold = require("unicode.folding")
local property = require("search.property")

local M = {}

--: PropertyType = {
--:   discriminator = OneOf("text", "number", "yes or no", "date", "one of", "thing"),
--:   choices = List(String),
--:   is_list = Boolean,
--: }
--: local Property = property.Property
-- from, to: both in it. above, below: not in it
--: ComparisonBounds = {
--:   inclusive_min = Optional(Number),
--:   inclusive_max = Optional(Number),
--:   exclusive_min = Optional(Number),
--:   exclusive_max = Optional(Number),
--: }

local SECONDS_PER_DAY = 86400
local DISCRIMINATORS_BY_TYPE_NAME = { String = "text", Number = "number", Boolean = "yes or no", ["times.days.Day"] = "date", ["pdog.resource.Thing"] = "thing" } --: is(DISCRIMINATORS_BY_TYPE_NAME, Map(String, String))
local TRUE_WORDS = { yes = true, y = true, ["true"] = true, on = true } --: is(TRUE_WORDS, Set(String))
local FALSE_WORDS = { no = true, n = true, ["false"] = true, off = true } --: is(FALSE_WORDS, Set(String))

local function trim(text)
	--: is(text, String)
	--: returns(String)
	return text:match("^%s*(.-)%s*$") or ""
end

local function create_property_type(discriminator, choices, is_list)
	--: discriminator(discriminator, String); discriminator(choices, List(String)); discriminator(is_list, Boolean)
	--: returns(Optional(PropertyType))
	local property_type = nil --: discriminator(property_type, Optional(PropertyType))
	if discriminator == "text" then property_type = { discriminator = "text", choices = choices, is_list = is_list }
	elseif discriminator == "number" then property_type = { discriminator = "number", choices = choices, is_list = is_list }
	elseif discriminator == "yes or no" then property_type = { discriminator = "yes or no", choices = choices, is_list = is_list }
	elseif discriminator == "date" then property_type = { discriminator = "date", choices = choices, is_list = is_list }
	elseif discriminator == "one of" then property_type = { discriminator = "one of", choices = choices, is_list = is_list }
	elseif discriminator == "thing" then property_type = { discriminator = "thing", choices = choices, is_list = is_list } end
	return property_type
end

-- The texts between the parentheses of OneOf("a", "b"), written as Lua writes them in double quotes.
local function parse_string_literals(text)
	--: is(text, String)
	--: returns(Optional(List(String)))
	local string_literals, position = {}, 1 --: is(string_literals, List(String))
	while true do
		local quote_position = text:find("%S", position)
		if not quote_position or text:sub(quote_position, quote_position) ~= '"' then return nil end
		local parts, character_position = {}, quote_position + 1 --: is(parts, List(String))
		while true do
			local character = text:sub(character_position, character_position)
			if character == "" then return nil end
			if character == '"' then break end
			if character == "\\" then
				character_position = character_position + 1
				character = text:sub(character_position, character_position)
				if character ~= "\\" and character ~= '"' then return nil end
			end
			parts[#parts + 1], character_position = character, character_position + 1
		end
		string_literals[#string_literals + 1] = table.concat(parts)
		local next_position = text:find("%S", character_position + 1)
		if not next_position then return string_literals end
		if text:sub(next_position, next_position) ~= "," then return nil end
		position = next_position + 1
	end
end

local function parse_type(text, may_be_list)
	--: is(text, String); is(may_be_list, Boolean)
	--: returns(Optional(PropertyType), Optional(String))
	text = trim(text)
	local element_type_text = text:match("^List%s*%((.*)%)$")
	if element_type_text then
		if not may_be_list then return nil, "a list of lists can't be typed as a value" end
		local element_type, error_message = parse_type(element_type_text, false)
		if not element_type then return nil, error_message end
		return create_property_type(element_type.discriminator, element_type.choices, true), nil
	end
	local choices_text = text:match("^OneOf%s*%((.*)%)$")
	if choices_text then
		local choices = parse_string_literals(choices_text)
		if not choices or #choices == 0 then return nil, "OneOf takes texts in double quotes with commas between them" end
		return create_property_type("one of", choices, false), nil
	end
	local discriminator = DISCRIMINATORS_BY_TYPE_NAME[text]
	if not discriminator then return nil, "“" .. text .. "” is none of String, Number, Boolean, times.days.Day, pdog.resource.Thing, OneOf(…) and List(…)" end
	return create_property_type(discriminator, {}, false), nil
end

function M.parse(text)
	--: is(text, String)
	--: returns(Optional(PropertyType), Optional(String))
	return parse_type(text, true)
end

function M.serialize(property_type)
	--: is(property_type, PropertyType)
	--: returns(String)
	local type_text = "String"
	for name, discriminator in pairs(DISCRIMINATORS_BY_TYPE_NAME) do if discriminator == property_type.discriminator then type_text = name end end
	if property_type.discriminator == "one of" then
		local quoted = {} --: is(quoted, List(String))
		for i, choice in ipairs(property_type.choices) do quoted[i] = '"' .. choice:gsub('[\\"]', "\\%0") .. '"' end
		type_text = "OneOf(" .. table.concat(quoted, ", ") .. ")"
	end
	return property_type.is_list and "List(" .. type_text .. ")" or type_text
end

local LABELS = { text = "Text", number = "Number", ["yes or no"] = "Yes or no", date = "Date", thing = "Item" } --: is(LABELS, Map(String, String))
local PLURAL_LABELS = { text = "texts", number = "numbers", ["yes or no"] = "yes or no", date = "dates", thing = "items" } --: is(PLURAL_LABELS, Map(String, String))
function M.get_label(property_type)
	--: is(property_type, PropertyType)
	--: returns(String)
	if property_type.discriminator == "one of" then return (property_type.is_list and "Several of: " or "One of: ") .. table.concat(property_type.choices, ", ") end
	return property_type.is_list and "List of " .. (PLURAL_LABELS[property_type.discriminator] or "") or LABELS[property_type.discriminator] or ""
end

-- "2026-12-27" -> the first second of that day, in UTC: a date is the same day everywhere.
local function unix_seconds_from_date(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local year, month, day_text = text:match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$")
	local parsed_day = { year = tonumber(year or "") or 0, month = tonumber(month or "") or 0, day = tonumber(day_text or "") or 0 } --: is(parsed_day, days.Day)
	if not year or not days.is_valid_day(parsed_day) then return nil end
	return days.day_number_from_day(parsed_day) * SECONDS_PER_DAY
end

local function text_from_number(number)
	--: is(number, Number)
	--: returns(String)
	return ("%.14g"):format(number)
end

local function text_from_time(unix_seconds)
	--: is(unix_seconds, Number)
	--: returns(String)
	local day = days.day_from_day_number(math.floor(unix_seconds / SECONDS_PER_DAY))
	local date_text = ("%04d-%02d-%02d"):format(day.year, day.month, day.day)
	local remaining_seconds = unix_seconds % SECONDS_PER_DAY
	if remaining_seconds == 0 then return date_text end
	return date_text .. (" %02d:%02d"):format(math.floor(remaining_seconds / 3600), math.floor(remaining_seconds / 60) % 60)
end

local function parse_value(property_type, name, input)
	--: is(property_type, PropertyType); is(name, String); is(input, String)
	--: returns(Optional(Property), Optional(String))
	local parsed_property = nil --: is(parsed_property, Optional(Property))
	if input == "" then return nil, "it has no value" end
	if property_type.discriminator == "number" then
		local number = tonumber(input)
		if not number or number ~= number then return nil, "“" .. input .. "” isn't a number" end
		parsed_property = { discriminator = "number", name = name, number = number }
	elseif property_type.discriminator == "yes or no" then
		local folded_input = fold(input)
		if not TRUE_WORDS[folded_input] and not FALSE_WORDS[folded_input] then return nil, "“" .. input .. "” is neither yes nor no" end
		parsed_property = { discriminator = "yes or no", name = name, is_true = TRUE_WORDS[folded_input] == true }
	elseif property_type.discriminator == "date" then
		local unix_seconds = unix_seconds_from_date(input)
		if not unix_seconds then return nil, "“" .. input .. "” isn't a date such as 2026-12-27" end
		parsed_property = { discriminator = "time", name = name, unix_seconds = unix_seconds }
	elseif property_type.discriminator == "one of" then
		for _, choice in ipairs(property_type.choices) do if fold(choice) == fold(input) then parsed_property = { discriminator = "text", name = name, text = choice } end end
		if not parsed_property then return nil, "“" .. input .. "” is none of " .. table.concat(property_type.choices, ", ") end
	else parsed_property = { discriminator = "text", name = name, text = input } end
	return parsed_property, nil
end

function M.properties_from_input(property_type, name, input)
	--: is(property_type, PropertyType); is(name, String); is(input, String)
	--: returns(Optional(List(Property)), Optional(String))
	local properties = {} --: is(properties, List(Property))
	if not property_type.is_list then
		local parsed_property, error_message = parse_value(property_type, name, trim(input))
		if not parsed_property then return nil, error_message end
		return { parsed_property }, nil
	end
	for part in input:gmatch("[^,]+") do
		local text = trim(part)
		if text == "" then continue end
		local parsed_property, error_message = parse_value(property_type, name, text)
		if not parsed_property then return nil, error_message end
		local is_present = false
		for _, present_property in ipairs(properties) do is_present = is_present or M.text_from_property(present_property) == M.text_from_property(parsed_property) end
		if not is_present then properties[#properties + 1] = parsed_property end
	end
	if #properties == 0 then return nil, "it has no value" end
	return properties, nil
end

function M.text_from_property(this_property)
	--: is(this_property, Property)
	--: returns(String)
	if this_property.discriminator == "text" then return this_property.text
	elseif this_property.discriminator == "number" then return text_from_number(this_property.number)
	elseif this_property.discriminator == "time" then return text_from_time(this_property.unix_seconds)
	else return this_property.is_true and "yes" or "no" end
end

function M.format_value(this_property)
	--: is(this_property, Property)
	--: returns(String)
	if this_property.discriminator == "yes or no" then return this_property.is_true and "Yes" or "No" end
	return M.text_from_property(this_property)
end

function M.properties_from_stored_text(property_type, name, text)
	--: is(property_type, PropertyType); is(name, String); is(text, String)
	--: returns(List(Property))
	local unparsed_properties = { { discriminator = "text", name = name, text = text } } --: is(unparsed_properties, List(Property))
	return M.properties_from_input(property_type, name, text) or unparsed_properties
end

-- What a text can be written as besides a text, each as a list, as one value is a list of one.
local PARSED_TYPES = { { discriminator = "number", choices = {}, is_list = true }, { discriminator = "date", choices = {}, is_list = true }, { discriminator = "yes or no", choices = {}, is_list = true } } --: is(PARSED_TYPES, List(PropertyType))
function M.with_values_parsed_from_texts(properties)
	--: is(properties, List(Property))
	--: returns(List(Property))
	local all_properties = {} --: is(all_properties, List(Property))
	for i, given_property in ipairs(properties) do all_properties[i] = given_property end
	for _, text_property in ipairs(properties) do
		if text_property.discriminator ~= "text" then continue end
		for _, property_type in ipairs(PARSED_TYPES) do
			local parsed_properties = M.properties_from_input(property_type, text_property.name, text_property.text)
			if parsed_properties then
				for _, parsed_property in ipairs(parsed_properties) do all_properties[#all_properties + 1] = parsed_property end
				break
			end
		end
	end
	return all_properties
end

function M.get_sort_key(properties)
	--: is(properties, List(Property))
	--: returns(Optional(OneOf(String, Number)))
	local first_property, texts = properties[1], {} --: is(texts, List(String))
	if not first_property then return nil end
	if first_property.discriminator == "number" then return first_property.number elseif first_property.discriminator == "time" then return first_property.unix_seconds elseif first_property.discriminator == "yes or no" then return first_property.is_true and 1 or 0 end
	for i, listed_property in ipairs(properties) do texts[i] = fold(M.text_from_property(listed_property)) end
	return table.concat(texts, ", ")
end

function M.parse_date_range(text)
	--: is(text, String)
	--: returns(Optional(Number), Optional(Number))
	local year, month, day_text = text:match("^(%d%d%d%d)$"), nil, nil --: is(month, Optional(String)); is(day_text, Optional(String))
	if not year then year, month = text:match("^(%d%d%d%d)%-(%d%d?)$") end
	if not year then year, month, day_text = text:match("^(%d%d%d%d)%-(%d%d?)%-(%d%d?)$") end
	local year_number, month_number = tonumber(year or "") or 0, tonumber(month or "") or 1
	local first_day = { year = year_number, month = month_number, day = tonumber(day_text or "") or 1 } --: is(first_day, days.Day)
	if not year or not days.is_valid_day(first_day) then return nil, nil end
	local start_unix_seconds = days.day_number_from_day(first_day) * SECONDS_PER_DAY
	if day_text then return start_unix_seconds, start_unix_seconds + SECONDS_PER_DAY end
	local next_day = month and month_number < 12 and { year = year_number, month = month_number + 1, day = 1 } or { year = year_number + 1, month = 1, day = 1 } --: is(next_day, days.Day)
	return start_unix_seconds, days.day_number_from_day(next_day) * SECONDS_PER_DAY
end

function M.parse_comparison(comparison, parse_range)
	--: is(comparison, String); is(parse_range, Function({ String }, { Optional(Number), Optional(Number) }))
	--: returns(Optional(ComparisonBounds))
	local bounds = { inclusive_min = nil, inclusive_max = nil, exclusive_min = nil, exclusive_max = nil } --: is(bounds, ComparisonBounds)
	local start_text, end_text = comparison:match("^(.-)%.%.(.*)$")
	if start_text and end_text then
		local start_number, _ = parse_range(start_text)
		local _, end_number = parse_range(end_text)
		if start_text ~= "" and not start_number or end_text ~= "" and not end_number or not start_number and not end_number then return nil end
		bounds.inclusive_min, bounds.inclusive_max = start_number, end_number
		return bounds
	end
	local operator, operand_text = comparison:match("^([<>]=?)(.+)$")
	local range_start, range_end = parse_range(operand_text or comparison)
	if not range_start or not range_end then return nil end
	if operator == ">=" then bounds.inclusive_min = range_start elseif operator == "<=" then bounds.inclusive_max = range_end elseif operator == ">" then bounds.exclusive_min = range_end elseif operator == "<" then bounds.exclusive_max = range_start else bounds.inclusive_min, bounds.inclusive_max = range_start, range_end end
	return bounds
end

-- "number from to" has both of its ends in it, so an end that isn't to be in it is taken out by a second condition.
function M.number_conditions_from_bounds(name, bounds)
	--: is(name, String); is(bounds, ComparisonBounds)
	--: returns(List(property.Condition))
	local exclusive_min, exclusive_max = bounds.exclusive_min, bounds.exclusive_max
	local conditions = { { discriminator = "number from to", name = name, min_number = bounds.inclusive_min or exclusive_min, max_number = bounds.inclusive_max or exclusive_max } } --: is(conditions, List(property.Condition))
	if exclusive_min then conditions[#conditions + 1] = { discriminator = "not", condition = { discriminator = "number from to", name = name, min_number = exclusive_min, max_number = exclusive_min } } end
	if exclusive_max then conditions[#conditions + 1] = { discriminator = "not", condition = { discriminator = "number from to", name = name, min_number = exclusive_max, max_number = exclusive_max } } end
	return conditions
end

-- A span of time ends with the first second after it, which "time from before" doesn't have in it: so the end of a span is its `before`, and what is beyond a span
-- begins there.
function M.time_conditions_from_bounds(name, bounds)
	--: is(name, String); is(bounds, ComparisonBounds)
	--: returns(List(property.Condition))
	local conditions = { { discriminator = "time from before", name = name, from_unix_seconds = bounds.inclusive_min or bounds.exclusive_min, before_unix_seconds = bounds.inclusive_max or bounds.exclusive_max } } --: is(conditions, List(property.Condition))
	return conditions
end

local function parse_number_range(text)
	--: is(text, String)
	--: returns(Optional(Number), Optional(Number))
	local number = tonumber(text)
	return number, number
end

function M.conditions_from_search_value(property_type, name, input)
	--: is(property_type, PropertyType); is(name, String); is(input, String)
	--: returns(Optional(List(property.Condition)))
	local conditions = {} --: is(conditions, List(property.Condition))
	if property_type.discriminator == "number" then
		local bounds = M.parse_comparison(input, parse_number_range)
		return bounds and M.number_conditions_from_bounds(name, bounds) or nil
	elseif property_type.discriminator == "date" then
		local bounds = M.parse_comparison(input, M.parse_date_range)
		return bounds and M.time_conditions_from_bounds(name, bounds) or nil
	elseif property_type.discriminator == "yes or no" then
		local folded_input = fold(input)
		if not TRUE_WORDS[folded_input] and not FALSE_WORDS[folded_input] then return nil end
		conditions[1] = { discriminator = "is so", name = name, is_true = TRUE_WORDS[folded_input] == true }
	elseif property_type.discriminator == "one of" then conditions[1] = { discriminator = "text is", name = name, text = input }
	else conditions[1] = { discriminator = "text has", name = name, text = input } end
	return conditions
end

return M
