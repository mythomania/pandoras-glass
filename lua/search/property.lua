-- Properties of things of any type, and conditions for searching by them. docs/finding.md explains the design.
--
--   Property.discriminator: "text", "number", "time", "yes or no". Names are free-form and case-sensitive. The unit is part of a number's name, as
--     in "size_bytes". A thing can have several properties with the same name
--   UnreadText: a text that isn't loaded, because it's large or remote. It's listed separately from the loaded properties. read(told): the text, or nil if it turns out
--     that there is none. It's only read if a condition depends on it
--   Condition: a property name, a kind of match, and a value. name: nil for any property. It matches if any property with this name does
--     is: "has": the property exists. "text has": the text contains the value. "text is": the text equals the value. Both are compared with unicode.folding for
--       every property, regardless of its name
--     "number from to": both inclusive. "time from before": `before` is exclusive. nil: no limit. "is so": for a yes or no
--     "not": the condition doesn't match. "any of": at least one matches
--   In a list of conditions, all have to match. {} matches everything
--
--   property.fits(properties, conditions, unread) -> whether they match; or nil and the one of `unread` (UnreadTexts or nil) that has to be read to decide. search.searchable does that
--   property.folded(properties), property.folded_conditions(conditions) -> the same with folded texts, for property.fits_folded, which needs both in this form: faster when comparing the same ones repeatedly
--   property.depends_on(condition, name) -> whether the text property with this name can affect the result
--   property.typed(text) -> the conditions for a search typed by the user: each word has to occur in some text
--   property.tag(text), title(text), note(text), person(name): common properties, with the names in property.names
--   property.texts(properties, name) -> the values of all text properties with this name
local fold = require("unicode.folding")
local results = require("results")

local M = {}

--: TextProperty = { discriminator = "text", name = String, text = results.Content(String) }
--: UnreadText = { name = String, read = results.ReadOnly(Function({ results.ResultCallback(Optional(results.Content(String))) }, { results.Operation })) }
--: NumberProperty = { discriminator = "number", name = String, number = Number }
--: TimeProperty = { discriminator = "time", name = String, unix_seconds = Number }
--: BooleanProperty = { discriminator = "yes or no", name = String, is_true = Boolean }
--: Property = OneOf(TextProperty, NumberProperty, TimeProperty, BooleanProperty)
--: PropertyExists = { discriminator = "has", name = String }
--: TextContains = { discriminator = "text has", name = Optional(String), text = results.Content(String) }
--: TextEquals = { discriminator = "text is", name = Optional(String), text = results.Content(String) }
--: NumberInRange = { discriminator = "number from to", name = Optional(String), min_number = Optional(Number), max_number = Optional(Number) }
--: TimeInRange = { discriminator = "time from before", name = Optional(String), from_unix_seconds = Optional(Number), before_unix_seconds = Optional(Number) }
--: BooleanEquals = { discriminator = "is so", name = Optional(String), is_true = Boolean }
--: Not = { discriminator = "not", condition = Condition }
--: AnyOf = { discriminator = "any of", conditions = List(Condition) }
--: Condition = OneOf(PropertyExists, TextContains, TextEquals, NumberInRange, TimeInRange, BooleanEquals, Not, AnyOf)

M.names = { tag = "tag", title = "title", note = "note", person = "person", text = "text" }

function M.create_tag_property(text)
	--: is(text, String)
	--: returns(TextProperty)
	return { discriminator = "text", name = M.names.tag, text = text }
end
function M.create_title_property(text)
	--: is(text, String)
	--: returns(TextProperty)
	return { discriminator = "text", name = M.names.title, text = text }
end
function M.create_note_property(text)
	--: is(text, String)
	--: returns(TextProperty)
	return { discriminator = "text", name = M.names.note, text = text }
end
function M.create_person_property(name)
	--: is(name, String)
	--: returns(TextProperty)
	return { discriminator = "text", name = M.names.person, text = name }
end

function M.conditions_from_search_text(text)
	--: is(text, String)
	--: returns(List(Condition))
	local conditions = {}
	--: is(conditions, List(Condition))
	for word in text:gmatch("%S+") do conditions[#conditions + 1] = { discriminator = "text has", name = nil, text = word } end
	return conditions
end

local function identity(text) return text end

-- Like fits, for one condition. seen(text): converts a text for the comparison.
local function matches_condition(properties, condition, unread, fold_text)
	--: is(properties, List(Property))
	--: is(condition, Condition)
	--: is(unread, List(UnreadText)); is(fold_text, Function({ String }, { String }))
	--: returns(Optional(Boolean), Optional(UnreadText))
	if condition.discriminator == "not" then
		local is_match, undecided_text = matches_condition(properties, condition.condition, unread, fold_text)
		if undecided_text then return nil, undecided_text end
		return not is_match, nil
	end
	if condition.discriminator == "any of" then
		local first_undecided_text = nil
		--: is(first_undecided_text, Optional(UnreadText))
		for _, inner_condition in ipairs(condition.conditions) do
			local is_match, undecided_text = matches_condition(properties, inner_condition, unread, fold_text)
			if is_match then return true, nil end
			first_undecided_text = first_undecided_text or undecided_text
		end
		if first_undecided_text then return nil, first_undecided_text end
		return false, nil
	end
	local name = condition.name
	for _, property in ipairs(properties) do
		if name and property.name ~= name then continue end
		if condition.discriminator == "has" then return true, nil end
		if property.discriminator == "text" then
			if condition.discriminator == "text is" and fold_text(property.text) == fold_text(condition.text) then return true, nil end
			if condition.discriminator == "text has" and fold_text(property.text):find(fold_text(condition.text), 1, true) then return true, nil end
		elseif property.discriminator == "number" then
			if condition.discriminator == "number from to" and property.number >= (condition.min_number or -math.huge) and property.number <= (condition.max_number or math.huge) then return true, nil end
		elseif property.discriminator == "time" then
			if condition.discriminator == "time from before" and property.unix_seconds >= (condition.from_unix_seconds or -math.huge) and property.unix_seconds < (condition.before_unix_seconds or math.huge) then return true, nil end
		else
			if condition.discriminator == "is so" and property.is_true == condition.is_true then return true, nil end
		end
	end
	for _, unread_text in ipairs(unread) do
		if name and unread_text.name ~= name then continue end
		if condition.discriminator == "has" then return nil, unread_text
		elseif condition.discriminator == "text has" then return nil, unread_text
		elseif condition.discriminator == "text is" then return nil, unread_text
		else continue end
	end
	return false, nil
end

local function matches_all(properties, conditions, unread, fold_text)
	--: is(properties, List(Property))
	--: is(conditions, List(Condition))
	--: is(unread, Optional(List(UnreadText))); is(fold_text, Function({ String }, { String }))
	--: returns(Optional(Boolean), Optional(UnreadText))
	local first_undecided_text = nil
	--: is(first_undecided_text, Optional(UnreadText))
	for _, condition in ipairs(conditions) do
		local is_match, undecided_text = matches_condition(properties, condition, unread or {}, fold_text)
		if is_match == false then return false, nil end
		first_undecided_text = first_undecided_text or undecided_text
	end
	if first_undecided_text then return nil, first_undecided_text end
	return true, nil
end
function M.matches_conditions(properties, conditions, unread)
	--: is(properties, List(Property)); is(conditions, List(Condition)); is(unread, Optional(List(UnreadText)))
	--: returns(Optional(Boolean), Optional(UnreadText))
	return matches_all(properties, conditions, unread, fold)
end
function M.matches_case_folded_conditions(properties, conditions, unread)
	--: is(properties, List(Property)); is(conditions, List(Condition)); is(unread, Optional(List(UnreadText)))
	--: returns(Optional(Boolean), Optional(UnreadText))
	return matches_all(properties, conditions, unread, identity)
end

function M.case_fold_properties(properties)
	--: is(properties, List(Property))
	--: returns(List(Property))
	local folded_properties = {}
	--: is(folded_properties, List(Property))
	for _, property in ipairs(properties) do
		if property.discriminator == "text" then folded_properties[#folded_properties + 1] = { discriminator = "text", name = property.name, text = fold(property.text) } else folded_properties[#folded_properties + 1] = property end
	end
	return folded_properties
end
function M.case_fold_conditions(conditions)
	--: is(conditions, List(Condition))
	--: returns(List(Condition))
	local folded_conditions = {}
	--: is(folded_conditions, List(Condition))
	for _, condition in ipairs(conditions) do
		if condition.discriminator == "text has" then folded_conditions[#folded_conditions + 1] = { discriminator = "text has", name = condition.name, text = fold(condition.text) }
		elseif condition.discriminator == "text is" then folded_conditions[#folded_conditions + 1] = { discriminator = "text is", name = condition.name, text = fold(condition.text) }
		elseif condition.discriminator == "not" then
			local single_condition = {} --: is(single_condition, List(Condition))
			local inner_condition = condition.condition --: is(inner_condition, Optional(Condition))
			if inner_condition then single_condition[1] = inner_condition end
			local folded_inner_condition = M.case_fold_conditions(single_condition)[1]
			if folded_inner_condition then folded_conditions[#folded_conditions + 1] = { discriminator = "not", condition = folded_inner_condition } end
		elseif condition.discriminator == "any of" then folded_conditions[#folded_conditions + 1] = { discriminator = "any of", conditions = M.case_fold_conditions(condition.conditions) }
		else folded_conditions[#folded_conditions + 1] = condition end
	end
	return folded_conditions
end

function M.condition_depends_on_text(condition, name)
	--: is(condition, Condition); is(name, String)
	--: returns(Boolean)
	if condition.discriminator == "not" then return M.condition_depends_on_text(condition.condition, name) end
	if condition.discriminator == "any of" then
		for _, inner_condition in ipairs(condition.conditions) do if M.condition_depends_on_text(inner_condition, name) then return true end end
		return false
	end
	if condition.discriminator == "text has" then return condition.name == nil or condition.name == name end
	if condition.discriminator == "text is" then return condition.name == nil or condition.name == name end
	return condition.name == name
end

function M.list_texts(properties, name)
	--: is(properties, List(Property))
	--: is(name, String)
	--: returns(List(String))
	local texts = {}
	--: is(texts, List(String))
	for _, property in ipairs(properties) do if property.discriminator == "text" then if property.name == name then texts[#texts + 1] = property.text end else continue end end
	return texts
end

return M
