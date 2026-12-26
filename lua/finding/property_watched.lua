-- From lua/finding/property.lua. Made by tools/watched/write.lua: don't change it here.
local property = require("finding.property")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Text.text", "TextHasWords.words", "TextIs.text", "Wanted.words")
--: Text = { is = "text", name = String, text = watching.Content }
--: Property = OneOf(Text, property.OwnNumber, property.Time, property.YesOrNo)
--: TextIs = { is = "text is", name = String, text = watching.Content }
--: TextHasWords = { is = "text has words", name = String, words = watching.Content }
--: Not = { is = "not", condition = Condition }
--: AnyOf = { is = "any of", conditions = List(Condition) }
--: Condition = OneOf(property.Has, TextIs, TextHasWords, property.NumberFromTo, property.TimeFromBefore, property.IsSo, Not, AnyOf)
--: Wanted = { words = watching.Content, conditions = List(Condition) }
--: Watcher = { keeps_content = Optional(Function({ Place }, { Boolean })) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.Text)
		local own = { is = "text", name = value.name, text = watching.content(keeps(watcher, "Text.text")).note(value.text) } --: is(own, Text)
		return own
	end
	--: is_function(note, { property.Text }, { Text })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Text, { Watcher }, { watching.Kind(property.Text, Text) })
function texts.Text(value)
	--: is(value, Text)
	return watching.fields("Text", watching.field("name", watching.quoted(value.name)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.OwnNumber(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.OwnNumber, { Watcher }, { watching.Kind(property.OwnNumber, property.OwnNumber) })
function texts.OwnNumber(value)
	--: is(value, property.OwnNumber)
	return watching.fields("OwnNumber", watching.field("name", watching.quoted(value.name)) .. watching.field("number", watching.number_text(value.number)))
end

function kinds.Time(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Time, { Watcher }, { watching.Kind(property.Time, property.Time) })
function texts.Time(value)
	--: is(value, property.Time)
	return watching.fields("Time", watching.field("name", watching.quoted(value.name)) .. watching.field("unix_seconds", watching.number_text(value.unix_seconds)))
end

function kinds.YesOrNo(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.YesOrNo, { Watcher }, { watching.Kind(property.YesOrNo, property.YesOrNo) })
function texts.YesOrNo(value)
	--: is(value, property.YesOrNo)
	return watching.fields("YesOrNo", watching.field("name", watching.quoted(value.name)) .. watching.field("is_so", watching.boolean_text(value.is_so)))
end

function kinds.Property(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.Property)
		if value.is == "text" then return kinds.Text(watcher).note(value)
		elseif value.is == "number" then return kinds.OwnNumber(watcher).note(value)
		elseif value.is == "time" then return kinds.Time(watcher).note(value)
		else return kinds.YesOrNo(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Property, { Watcher }, { watching.Kind(property.Property, Property) })
function texts.Property(value)
	--: is(value, Property)
		if value.is == "text" then return texts.Text(value)
		elseif value.is == "number" then return texts.OwnNumber(value)
		elseif value.is == "time" then return texts.Time(value)
		else return texts.YesOrNo(value) end
end

function kinds.Has(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Has, { Watcher }, { watching.Kind(property.Has, property.Has) })
function texts.Has(value)
	--: is(value, property.Has)
	return watching.fields("Has", watching.field("name", watching.quoted(value.name)))
end

function kinds.TextIs(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.TextIs)
		local own = { is = "text is", name = value.name, text = watching.content(keeps(watcher, "TextIs.text")).note(value.text) } --: is(own, TextIs)
		return own
	end
	--: is_function(note, { property.TextIs }, { TextIs })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextIs, { Watcher }, { watching.Kind(property.TextIs, TextIs) })
function texts.TextIs(value)
	--: is(value, TextIs)
	return watching.fields("TextIs", watching.field("name", watching.quoted(value.name)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.TextHasWords(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.TextHasWords)
		local own = { is = "text has words", name = value.name, words = watching.content(keeps(watcher, "TextHasWords.words")).note(value.words) } --: is(own, TextHasWords)
		return own
	end
	--: is_function(note, { property.TextHasWords }, { TextHasWords })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextHasWords, { Watcher }, { watching.Kind(property.TextHasWords, TextHasWords) })
function texts.TextHasWords(value)
	--: is(value, TextHasWords)
	return watching.fields("TextHasWords", watching.field("name", watching.quoted(value.name)) .. watching.field("words", watching.content_text(value.words)))
end

function kinds.NumberFromTo(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NumberFromTo, { Watcher }, { watching.Kind(property.NumberFromTo, property.NumberFromTo) })
function texts.NumberFromTo(value)
	--: is(value, property.NumberFromTo)
	return watching.fields("NumberFromTo", watching.field("name", watching.quoted(value.name)) .. watching.field("from", watching.optional_text(watching.number_text)(value.from)) .. watching.field("to", watching.optional_text(watching.number_text)(value.to)))
end

function kinds.TimeFromBefore(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.TimeFromBefore, { Watcher }, { watching.Kind(property.TimeFromBefore, property.TimeFromBefore) })
function texts.TimeFromBefore(value)
	--: is(value, property.TimeFromBefore)
	return watching.fields("TimeFromBefore", watching.field("name", watching.quoted(value.name)) .. watching.field("from_unix_seconds", watching.optional_text(watching.number_text)(value.from_unix_seconds)) .. watching.field("before_unix_seconds", watching.optional_text(watching.number_text)(value.before_unix_seconds)))
end

function kinds.IsSo(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.IsSo, { Watcher }, { watching.Kind(property.IsSo, property.IsSo) })
function texts.IsSo(value)
	--: is(value, property.IsSo)
	return watching.fields("IsSo", watching.field("name", watching.quoted(value.name)) .. watching.field("is_so", watching.boolean_text(value.is_so)))
end

function kinds.Not(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.Not)
		local own = { is = "not", condition = kinds.Condition(watcher).note(value.condition) } --: is(own, Not)
		return own
	end
	--: is_function(note, { property.Not }, { Not })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Not, { Watcher }, { watching.Kind(property.Not, Not) })
function texts.Not(value)
	--: is(value, Not)
	return watching.fields("Not", watching.field("condition", texts.Condition(value.condition)))
end

function kinds.AnyOf(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.AnyOf)
		local own = { is = "any of", conditions = watching.list(kinds.Condition(watcher)).note(value.conditions) } --: is(own, AnyOf)
		return own
	end
	--: is_function(note, { property.AnyOf }, { AnyOf })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.AnyOf, { Watcher }, { watching.Kind(property.AnyOf, AnyOf) })
function texts.AnyOf(value)
	--: is(value, AnyOf)
	return watching.fields("AnyOf", watching.field("conditions", watching.list_text(texts.Condition)(value.conditions)))
end

function kinds.Condition(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.Condition)
		if value.is == "has" then return kinds.Has(watcher).note(value)
		elseif value.is == "text is" then return kinds.TextIs(watcher).note(value)
		elseif value.is == "text has words" then return kinds.TextHasWords(watcher).note(value)
		elseif value.is == "number from to" then return kinds.NumberFromTo(watcher).note(value)
		elseif value.is == "time from before" then return kinds.TimeFromBefore(watcher).note(value)
		elseif value.is == "is so" then return kinds.IsSo(watcher).note(value)
		elseif value.is == "not" then return kinds.Not(watcher).note(value)
		else return kinds.AnyOf(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Condition, { Watcher }, { watching.Kind(property.Condition, Condition) })
function texts.Condition(value)
	--: is(value, Condition)
		if value.is == "has" then return texts.Has(value)
		elseif value.is == "text is" then return texts.TextIs(value)
		elseif value.is == "text has words" then return texts.TextHasWords(value)
		elseif value.is == "number from to" then return texts.NumberFromTo(value)
		elseif value.is == "time from before" then return texts.TimeFromBefore(value)
		elseif value.is == "is so" then return texts.IsSo(value)
		elseif value.is == "not" then return texts.Not(value)
		else return texts.AnyOf(value) end
end

function kinds.Wanted(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, property.Wanted)
		local own = { words = watching.content(keeps(watcher, "Wanted.words")).note(value.words), conditions = watching.list(kinds.Condition(watcher)).note(value.conditions) } --: is(own, Wanted)
		return own
	end
	--: is_function(note, { property.Wanted }, { Wanted })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Wanted, { Watcher }, { watching.Kind(property.Wanted, Wanted) })
function texts.Wanted(value)
	--: is(value, Wanted)
	return watching.fields("Wanted", watching.field("words", watching.content_text(value.words)) .. watching.field("conditions", watching.list_text(texts.Condition)(value.conditions)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
