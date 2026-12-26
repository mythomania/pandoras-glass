-- What is known about a thing, whatever it is, and what somebody wants of the things that they look for. docs/finding.md has why.
--
--   Property.is: "text", "unread text", "number", "time", "yes or no". The name is free, and small and capital letters in it are different. A unit is part of a number's name, as
--     in "size_bytes". A thing can have several with one name
--     "unread text": a text that isn't at hand, as it's large or somewhere else. read(told): what it is. Nobody reads it unless a condition depends on it
--   Condition: which property, how it has to fit, and the value. name: of the property, or nil for any. It holds if one with this name fits
--     is: "has": there is one. "text has": the value is somewhere in the text. "text is": the text is the value. Both as whoever looks for it means it (unicode.folding), and for
--       every text, whatever its name is
--     "number from to": both included. "time from before": before isn't. nil: no limit. "is so": of a yes or no
--     "not": the condition doesn't hold. "any of": at least one does
--   Of a list of conditions, all have to hold. {}: everything fits
--
--   property.fits(properties, conditions) -> whether they hold; or nil and the unread text that has to be read to know. finding.finding reads it
--   property.typed(text) -> the conditions of somebody who typed this to look for something: each word is in some text
--   property.tag(text), title(text), note(text), person(name): what many things have, by the names in property.names
--   property.unread(name, read), property.texts(properties, name) -> all of these that are at hand
local fold = require("unicode.folding")
local results = require("results")

local M = {}

--: Text = { is = "text", name = String, text = results.Content(String) }
--: UnreadText = { is = "unread text", name = String, read = Function({ results.Told(results.Content(String)) }, { results.Running }) }
--: OwnNumber = { is = "number", name = String, number = Number }
--: Time = { is = "time", name = String, unix_seconds = Number }
--: YesOrNo = { is = "yes or no", name = String, is_so = Boolean }
--: Property = OneOf(Text, UnreadText, OwnNumber, Time, YesOrNo)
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
function M.unread(name, read) return { is = "unread text", name = name, read = read } end
--: is_function(M.unread, { String, Function({ results.Told(results.Content(String)) }, { results.Running }) }, { UnreadText })

function M.typed(text)
	--: is(text, String)
	local all = {}
	--: is(all, List(Condition))
	for word in text:gmatch("%S+") do all[#all + 1] = { is = "text has", name = nil, text = word } end
	return all
end
--: is_function(M.typed, { String }, { List(Condition) })

-- As fits, for one.
local function holds(properties, wanted)
	--: is(properties, List(Property))
	--: is(wanted, Condition)
	local unread = nil
	--: is(unread, Optional(UnreadText))
	if wanted.is == "not" then
		local is_so, open = holds(properties, wanted.condition)
		if open then return nil, open end
		return not is_so, nil
	end
	if wanted.is == "any of" then
		for _, one in ipairs(wanted.conditions) do
			local is_so, open = holds(properties, one)
			if is_so then return true, nil end
			unread = unread or open
		end
		if unread then return nil, unread end
		return false, nil
	end
	local name = wanted.name
	for _, own in ipairs(properties) do
		if name and own.name ~= name then continue end
		if wanted.is == "has" then return true, nil end
		if own.is == "text" then
			if wanted.is == "text is" and fold(own.text) == fold(wanted.text) then return true, nil end
			if wanted.is == "text has" and fold(own.text):find(fold(wanted.text), 1, true) then return true, nil end
		elseif own.is == "unread text" then
			if wanted.is == "text is" then unread = unread or own
			elseif wanted.is == "text has" then unread = unread or own
			else continue end
		elseif own.is == "number" then
			if wanted.is == "number from to" and own.number >= (wanted.from or -math.huge) and own.number <= (wanted.to or math.huge) then return true, nil end
		elseif own.is == "time" then
			if wanted.is == "time from before" and own.unix_seconds >= (wanted.from_unix_seconds or -math.huge) and own.unix_seconds < (wanted.before_unix_seconds or math.huge) then return true, nil end
		else
			if wanted.is == "is so" and own.is_so == wanted.is_so then return true, nil end
		end
	end
	if unread then return nil, unread end
	return false, nil
end
--: is_function(holds, { List(Property), Condition }, { Optional(Boolean), Optional(UnreadText) })

function M.fits(properties, conditions)
	--: is(properties, List(Property))
	--: is(conditions, List(Condition))
	local unread = nil
	--: is(unread, Optional(UnreadText))
	for _, one in ipairs(conditions) do
		local is_so, open = holds(properties, one)
		if is_so == false then return false, nil end
		unread = unread or open
	end
	if unread then return nil, unread end
	return true, nil
end
--: is_function(M.fits, { List(Property), List(Condition) }, { Optional(Boolean), Optional(UnreadText) })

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
