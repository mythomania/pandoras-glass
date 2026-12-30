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

--: Text = { discriminator = "text", name = String, text = results.Content(String) }
--: UnreadText = { name = String, read = results.ReadOnly(Function({ results.ResultCallback(Optional(results.Content(String))) }, { results.Operation })) }
--: NumberProperty = { discriminator = "number", name = String, number = Number }
--: Time = { discriminator = "time", name = String, unix_seconds = Number }
--: YesOrNo = { discriminator = "yes or no", name = String, is_true = Boolean }
--: Property = OneOf(Text, NumberProperty, Time, YesOrNo)
--: Has = { discriminator = "has", name = String }
--: TextContains = { discriminator = "text has", name = Optional(String), text = results.Content(String) }
--: TextEquals = { discriminator = "text is", name = Optional(String), text = results.Content(String) }
--: NumberFromTo = { discriminator = "number from to", name = Optional(String), min_number = Optional(Number), max_number = Optional(Number) }
--: TimeFromBefore = { discriminator = "time from before", name = Optional(String), from_unix_seconds = Optional(Number), before_unix_seconds = Optional(Number) }
--: IsSo = { discriminator = "is so", name = Optional(String), is_true = Boolean }
--: Not = { discriminator = "not", condition = Condition }
--: AnyOf = { discriminator = "any of", conditions = List(Condition) }
--: Condition = OneOf(Has, TextContains, TextEquals, NumberFromTo, TimeFromBefore, IsSo, Not, AnyOf)

M.names = { tag = "tag", title = "title", note = "note", person = "person", text = "text" }

function M.tag(text)
	--: is(text, String)
	--: returns(Text)
	return { discriminator = "text", name = M.names.tag, text = text }
end
function M.title(text)
	--: is(text, String)
	--: returns(Text)
	return { discriminator = "text", name = M.names.title, text = text }
end
function M.create_note_property(text)
	--: is(text, String)
	--: returns(Text)
	return { discriminator = "text", name = M.names.note, text = text }
end
function M.person(name)
	--: is(name, String)
	--: returns(Text)
	return { discriminator = "text", name = M.names.person, text = name }
end

function M.conditions_from_search_text(text)
	--: is(text, String)
	--: returns(List(Condition))
	local all = {}
	--: is(all, List(Condition))
	for word in text:gmatch("%S+") do all[#all + 1] = { discriminator = "text has", name = nil, text = word } end
	return all
end

local function as_it_is(text) return text end

-- Like fits, for one condition. seen(text): converts a text for the comparison.
local function holds(properties, wanted, unread, seen)
	--: is(properties, List(Property))
	--: is(wanted, Condition)
	--: is(unread, List(UnreadText)); is(seen, Function({ String }, { String }))
	--: returns(Optional(Boolean), Optional(UnreadText))
	if wanted.discriminator == "not" then
		local is_so, open = holds(properties, wanted.condition, unread, seen)
		if open then return nil, open end
		return not is_so, nil
	end
	if wanted.discriminator == "any of" then
		local first = nil
		--: is(first, Optional(UnreadText))
		for _, one in ipairs(wanted.conditions) do
			local is_so, open = holds(properties, one, unread, seen)
			if is_so then return true, nil end
			first = first or open
		end
		if first then return nil, first end
		return false, nil
	end
	local name = wanted.name
	for _, own in ipairs(properties) do
		if name and own.name ~= name then continue end
		if wanted.discriminator == "has" then return true, nil end
		if own.discriminator == "text" then
			if wanted.discriminator == "text is" and seen(own.text) == seen(wanted.text) then return true, nil end
			if wanted.discriminator == "text has" and seen(own.text):find(seen(wanted.text), 1, true) then return true, nil end
		elseif own.discriminator == "number" then
			if wanted.discriminator == "number from to" and own.number >= (wanted.min_number or -math.huge) and own.number <= (wanted.max_number or math.huge) then return true, nil end
		elseif own.discriminator == "time" then
			if wanted.discriminator == "time from before" and own.unix_seconds >= (wanted.from_unix_seconds or -math.huge) and own.unix_seconds < (wanted.before_unix_seconds or math.huge) then return true, nil end
		else
			if wanted.discriminator == "is so" and own.is_true == wanted.is_true then return true, nil end
		end
	end
	for _, one in ipairs(unread) do
		if name and one.name ~= name then continue end
		if wanted.discriminator == "has" then return nil, one
		elseif wanted.discriminator == "text has" then return nil, one
		elseif wanted.discriminator == "text is" then return nil, one
		else continue end
	end
	return false, nil
end

local function all_hold(properties, conditions, unread, seen)
	--: is(properties, List(Property))
	--: is(conditions, List(Condition))
	--: is(unread, Optional(List(UnreadText))); is(seen, Function({ String }, { String }))
	--: returns(Optional(Boolean), Optional(UnreadText))
	local first = nil
	--: is(first, Optional(UnreadText))
	for _, one in ipairs(conditions) do
		local is_so, open = holds(properties, one, unread or {}, seen)
		if is_so == false then return false, nil end
		first = first or open
	end
	if first then return nil, first end
	return true, nil
end
function M.fits(properties, conditions, unread)
	--: is(properties, List(Property)); is(conditions, List(Condition)); is(unread, Optional(List(UnreadText)))
	--: returns(Optional(Boolean), Optional(UnreadText))
	return all_hold(properties, conditions, unread, fold)
end
function M.fits_folded(properties, conditions, unread)
	--: is(properties, List(Property)); is(conditions, List(Condition)); is(unread, Optional(List(UnreadText)))
	--: returns(Optional(Boolean), Optional(UnreadText))
	return all_hold(properties, conditions, unread, as_it_is)
end

function M.folded(properties)
	--: is(properties, List(Property))
	--: returns(List(Property))
	local all = {}
	--: is(all, List(Property))
	for _, one in ipairs(properties) do
		if one.discriminator == "text" then all[#all + 1] = { discriminator = "text", name = one.name, text = fold(one.text) } else all[#all + 1] = one end
	end
	return all
end
function M.folded_conditions(conditions)
	--: is(conditions, List(Condition))
	--: returns(List(Condition))
	local all = {}
	--: is(all, List(Condition))
	for _, one in ipairs(conditions) do
		if one.discriminator == "text has" then all[#all + 1] = { discriminator = "text has", name = one.name, text = fold(one.text) }
		elseif one.discriminator == "text is" then all[#all + 1] = { discriminator = "text is", name = one.name, text = fold(one.text) }
		elseif one.discriminator == "not" then
			local only = {} --: is(only, List(Condition))
			local inner_one = one.condition --: is(inner_one, Optional(Condition))
			if inner_one then only[1] = inner_one end
			local inner = M.folded_conditions(only)[1]
			if inner then all[#all + 1] = { discriminator = "not", condition = inner } end
		elseif one.discriminator == "any of" then all[#all + 1] = { discriminator = "any of", conditions = M.folded_conditions(one.conditions) }
		else all[#all + 1] = one end
	end
	return all
end

function M.depends_on(condition, name)
	--: is(condition, Condition); is(name, String)
	--: returns(Boolean)
	if condition.discriminator == "not" then return M.depends_on(condition.condition, name) end
	if condition.discriminator == "any of" then
		for _, one in ipairs(condition.conditions) do if M.depends_on(one, name) then return true end end
		return false
	end
	if condition.discriminator == "text has" then return condition.name == nil or condition.name == name end
	if condition.discriminator == "text is" then return condition.name == nil or condition.name == name end
	return condition.name == name
end

function M.texts(properties, name)
	--: is(properties, List(Property))
	--: is(name, String)
	--: returns(List(String))
	local all = {}
	--: is(all, List(String))
	for _, own in ipairs(properties) do if own.discriminator == "text" then if own.name == name then all[#all + 1] = own.text end else continue end end
	return all
end

return M
