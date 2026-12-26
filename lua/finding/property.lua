-- Properties of things of any type, and conditions for searching by them. docs/finding.md explains the design.
--
--   Property.is: "text", "number", "time", "yes or no". Names are free-form and case-sensitive. The unit is part of a number's name, as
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
--   property.fits(properties, conditions, unread) -> whether they match; or nil and the one of `unread` (UnreadTexts or nil) that has to be read to decide. finding.finding does that
--   property.folded(properties), property.folded_conditions(conditions) -> the same with folded texts, for property.fits_folded, which needs both in this form: faster when comparing the same ones repeatedly
--   property.depends_on(condition, name) -> whether the text property with this name can affect the result
--   property.typed(text) -> the conditions for a search typed by the user: each word has to occur in some text
--   property.tag(text), title(text), note(text), person(name): common properties, with the names in property.names
--   property.texts(properties, name) -> the values of all text properties with this name
local fold = require("unicode.folding")
local results = require("results")

local M = {}

--: Text = { is = "text", name = String, text = results.Content(String) }
--: UnreadText = { name = String, read = results.ReadOnly(Function({ results.Told(Optional(results.Content(String))) }, { results.Running })) }
--: OwnNumber = { is = "number", name = String, number = Number }
--: Time = { is = "time", name = String, unix_seconds = Number }
--: YesOrNo = { is = "yes or no", name = String, is_so = Boolean }
--: Property = OneOf(Text, OwnNumber, Time, YesOrNo)
--: Has = { is = "has", name = String }
--: TextHas = { is = "text has", name = Optional(String), text = results.Content(String) }
--: TextIs = { is = "text is", name = Optional(String), text = results.Content(String) }
--: NumberFromTo = { is = "number from to", name = Optional(String), from = Optional(Number), to = Optional(Number) }
--: TimeFromBefore = { is = "time from before", name = Optional(String), from_unix_seconds = Optional(Number), before_unix_seconds = Optional(Number) }
--: IsSo = { is = "is so", name = Optional(String), is_so = Boolean }
--: Not = { is = "not", condition = Condition }
--: AnyOf = { is = "any of", conditions = List(Condition) }
--: Condition = OneOf(Has, TextHas, TextIs, NumberFromTo, TimeFromBefore, IsSo, Not, AnyOf)

M.names = { tag = "tag", title = "title", note = "note", person = "person", text = "text" }

function M.tag(text) return { is = "text", name = M.names.tag, text = text } end
--: is_function(M.tag, { String }, { Text })
function M.title(text) return { is = "text", name = M.names.title, text = text } end
--: is_function(M.title, { String }, { Text })
function M.note(text) return { is = "text", name = M.names.note, text = text } end
--: is_function(M.note, { String }, { Text })
function M.person(name) return { is = "text", name = M.names.person, text = name } end
--: is_function(M.person, { String }, { Text })

function M.typed(text)
	--: is(text, String)
	local all = {}
	--: is(all, List(Condition))
	for word in text:gmatch("%S+") do all[#all + 1] = { is = "text has", name = nil, text = word } end
	return all
end
--: is_function(M.typed, { String }, { List(Condition) })

local function as_it_is(text) return text end

-- Like fits, for one condition. seen(text): converts a text for the comparison.
local function holds(properties, wanted, unread, seen)
	--: is(properties, List(Property))
	--: is(wanted, Condition)
	--: is(unread, List(UnreadText)); is(seen, Function({ String }, { String }))
	if wanted.is == "not" then
		local is_so, open = holds(properties, wanted.condition, unread, seen)
		if open then return nil, open end
		return not is_so, nil
	end
	if wanted.is == "any of" then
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
		if wanted.is == "has" then return true, nil end
		if own.is == "text" then
			if wanted.is == "text is" and seen(own.text) == seen(wanted.text) then return true, nil end
			if wanted.is == "text has" and seen(own.text):find(seen(wanted.text), 1, true) then return true, nil end
		elseif own.is == "number" then
			if wanted.is == "number from to" and own.number >= (wanted.from or -math.huge) and own.number <= (wanted.to or math.huge) then return true, nil end
		elseif own.is == "time" then
			if wanted.is == "time from before" and own.unix_seconds >= (wanted.from_unix_seconds or -math.huge) and own.unix_seconds < (wanted.before_unix_seconds or math.huge) then return true, nil end
		else
			if wanted.is == "is so" and own.is_so == wanted.is_so then return true, nil end
		end
	end
	for _, one in ipairs(unread) do
		if name and one.name ~= name then continue end
		if wanted.is == "has" then return nil, one
		elseif wanted.is == "text has" then return nil, one
		elseif wanted.is == "text is" then return nil, one
		else continue end
	end
	return false, nil
end
--: is_function(holds, { List(Property), Condition, List(UnreadText), Function({ String }, { String }) }, { Optional(Boolean), Optional(UnreadText) })

local function all_hold(properties, conditions, unread, seen)
	--: is(properties, List(Property))
	--: is(conditions, List(Condition))
	--: is(unread, Optional(List(UnreadText))); is(seen, Function({ String }, { String }))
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
--: is_function(all_hold, { List(Property), List(Condition), Optional(List(UnreadText)), Function({ String }, { String }) }, { Optional(Boolean), Optional(UnreadText) })
function M.fits(properties, conditions, unread) return all_hold(properties, conditions, unread, fold) end
--: is_function(M.fits, { List(Property), List(Condition), Optional(List(UnreadText)) }, { Optional(Boolean), Optional(UnreadText) })
function M.fits_folded(properties, conditions, unread) return all_hold(properties, conditions, unread, as_it_is) end
--: is_function(M.fits_folded, { List(Property), List(Condition), Optional(List(UnreadText)) }, { Optional(Boolean), Optional(UnreadText) })

function M.folded(properties)
	--: is(properties, List(Property))
	local all = {}
	--: is(all, List(Property))
	for _, one in ipairs(properties) do
		if one.is == "text" then all[#all + 1] = { is = "text", name = one.name, text = fold(one.text) } else all[#all + 1] = one end
	end
	return all
end
--: is_function(M.folded, { List(Property) }, { List(Property) })
function M.folded_conditions(conditions)
	--: is(conditions, List(Condition))
	local all = {}
	--: is(all, List(Condition))
	for _, one in ipairs(conditions) do
		if one.is == "text has" then all[#all + 1] = { is = "text has", name = one.name, text = fold(one.text) }
		elseif one.is == "text is" then all[#all + 1] = { is = "text is", name = one.name, text = fold(one.text) }
		elseif one.is == "not" then
			local only = {} --: is(only, List(Condition))
			local inner_one = one.condition --: is(inner_one, Optional(Condition))
			if inner_one then only[1] = inner_one end
			local inner = M.folded_conditions(only)[1]
			if inner then all[#all + 1] = { is = "not", condition = inner } end
		elseif one.is == "any of" then all[#all + 1] = { is = "any of", conditions = M.folded_conditions(one.conditions) }
		else all[#all + 1] = one end
	end
	return all
end
--: is_function(M.folded_conditions, { List(Condition) }, { List(Condition) })

function M.depends_on(condition, name)
	--: is(condition, Condition); is(name, String)
	if condition.is == "not" then return M.depends_on(condition.condition, name) end
	if condition.is == "any of" then
		for _, one in ipairs(condition.conditions) do if M.depends_on(one, name) then return true end end
		return false
	end
	if condition.is == "text has" then return condition.name == nil or condition.name == name end
	if condition.is == "text is" then return condition.name == nil or condition.name == name end
	return condition.name == name
end
--: is_function(M.depends_on, { Condition, String }, { Boolean })

function M.texts(properties, name)
	--: is(properties, List(Property))
	--: is(name, String)
	local all = {}
	--: is(all, List(String))
	for _, own in ipairs(properties) do if own.is == "text" then if own.name == name then all[#all + 1] = own.text end else continue end end
	return all
end
--: is_function(M.texts, { List(Property), String }, { List(String) })

return M
