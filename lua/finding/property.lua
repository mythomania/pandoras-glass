-- What is said about a thing, whatever it is, and what somebody wants of the things that they look for. docs/finding.md has why.
--
--   Property.is: "text", "number", "time", "yes or no". The name is free, and small and capital letters in it are different. A unit is part of a number's name, as in
--     "size_bytes". A thing can have several with one name
--   Wanted: words: each has to be somewhere in a text of it. conditions: all have to hold. Without any of these, everything fits
--   Condition.is: of any property with this name:
--     "has": there is one. "text is": as whoever looks for it means it (unicode.folding). "text has words"
--     "number from to": both included. "time from before": before isn't. nil: no limit
--     "is so": of a yes or no. "not": the condition doesn't hold. "any of": at least one does
--
--   property.fits(properties, wanted) -> whether it's one of these
--   property.tag(text), title(text), note(text), person(name), changed_at(unix_seconds): what many things have, by the names in property.names
--   property.texts(properties, name) -> all of these
--   property.anything: the Wanted that all fit
local fold = require("unicode.folding")
local has_words = require("finding.words")
local results = require("results")

local M = {}

--: Text = { is = "text", name = String, text = results.Content(String) }
--: OwnNumber = { is = "number", name = String, number = Number }
--: Time = { is = "time", name = String, unix_seconds = Number }
--: YesOrNo = { is = "yes or no", name = String, is_so = Boolean }
--: Property = OneOf(Text, OwnNumber, Time, YesOrNo)
--: Has = { is = "has", name = String }
--: TextIs = { is = "text is", name = String, text = results.Content(String) }
--: TextHasWords = { is = "text has words", name = String, words = results.Content(String) }
--: NumberFromTo = { is = "number from to", name = String, from = Optional(Number), to = Optional(Number) }
--: TimeFromBefore = { is = "time from before", name = String, from_unix_seconds = Optional(Number), before_unix_seconds = Optional(Number) }
--: IsSo = { is = "is so", name = String, is_so = Boolean }
--: Not = { is = "not", condition = Condition }
--: AnyOf = { is = "any of", conditions = List(Condition) }
--: Condition = OneOf(Has, TextIs, TextHasWords, NumberFromTo, TimeFromBefore, IsSo, Not, AnyOf)
--: Wanted = { words = results.Content(String), conditions = List(Condition) }

M.names = { tag = "tag", title = "title", note = "note", person = "person", changed_at = "changed_at" }
M.anything = { words = "", conditions = {} }
--: is(M.anything, Wanted)

function M.tag(text) return { is = "text", name = M.names.tag, text = text } end
--: is_function(M.tag, { String }, { Text })
function M.title(text) return { is = "text", name = M.names.title, text = text } end
--: is_function(M.title, { String }, { Text })
function M.note(text) return { is = "text", name = M.names.note, text = text } end
--: is_function(M.note, { String }, { Text })
function M.person(name) return { is = "text", name = M.names.person, text = name } end
--: is_function(M.person, { String }, { Text })
function M.changed_at(unix_seconds) return { is = "time", name = M.names.changed_at, unix_seconds = unix_seconds } end
--: is_function(M.changed_at, { Number }, { Time })

local function holds(properties, wanted)
	--: is(properties, List(Property))
	--: is(wanted, Condition)
	if wanted.is == "not" then return not holds(properties, wanted.condition) end
	if wanted.is == "any of" then
		for _, one in ipairs(wanted.conditions) do if holds(properties, one) then return true end end
		return false
	end
	for _, own in ipairs(properties) do
		if own.name ~= wanted.name then continue end
		if wanted.is == "has" then return true end
		if own.is == "text" then
			if wanted.is == "text is" and fold(own.text) == fold(wanted.text) then return true end
			if wanted.is == "text has words" and has_words(own.text, wanted.words) then return true end
		elseif own.is == "number" then
			if wanted.is == "number from to" and own.number >= (wanted.from or -math.huge) and own.number <= (wanted.to or math.huge) then return true end
		elseif own.is == "time" then
			if wanted.is == "time from before" and own.unix_seconds >= (wanted.from_unix_seconds or -math.huge) and own.unix_seconds < (wanted.before_unix_seconds or math.huge) then return true end
		else
			if wanted.is == "is so" and own.is_so == wanted.is_so then return true end
		end
	end
	return false
end
--: is_function(holds, { List(Property), Condition }, { Boolean })

function M.fits(properties, wanted)
	--: is(properties, List(Property))
	--: is(wanted, Wanted)
	for _, one in ipairs(wanted.conditions) do if not holds(properties, one) then return false end end
	if wanted.words == "" then return true end
	local texts = {}
	--: is(texts, List(String))
	for _, own in ipairs(properties) do if own.is == "text" then texts[#texts + 1] = own.text else continue end end
	return has_words(table.concat(texts, "\n"), wanted.words)
end
--: is_function(M.fits, { List(Property), Wanted }, { Boolean })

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
