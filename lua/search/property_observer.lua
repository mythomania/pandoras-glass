-- From lua/search/property.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local property = require("search.property")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read")
--: Text = { discriminator = "text", name = String, text = call_observer.Content }
--: Property = OneOf(Text, property.NumberProperty, property.Time, property.YesOrNo)
--: TextContains = { discriminator = "text has", name = Optional(String), text = call_observer.Content }
--: TextEquals = { discriminator = "text is", name = Optional(String), text = call_observer.Content }
--: Not = { discriminator = "not", condition = Condition }
--: AnyOf = { discriminator = "any of", conditions = List(Condition) }
--: Condition = OneOf(property.Has, TextContains, TextEquals, property.NumberFromTo, property.TimeFromBefore, property.IsSo, Not, AnyOf)
--: Call = { does = "property.UnreadText.read", on = property.UnreadText, result = Optional(results.Result(Optional(call_observer.Content))) }
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local UnreadText_originals = weak_map() --: is(UnreadText_originals, Map(property.UnreadText, property.UnreadText))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Text, Text))
	local function create_observed_value(value)
		--: is(value, property.Text)
		--: returns(Text)
		local own = { discriminator = "text", name = value.name, text = call_observer.content(keeps(watcher, "Text.text")).create_observed_value(value.text) } --: is(own, Text)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Text(value)
	--: is(value, Text)
	--: returns(String)
	return call_observer.fields("Text", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("text", call_observer.content_text(value.text)))
end

function kinds.UnreadText(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.UnreadText, property.UnreadText))
	local function unwrap(value)
		--: is(value, property.UnreadText)
		--: returns(property.UnreadText)
		return UnreadText_originals[value] or value
	end
	local function wrap(value)
		--: is(value, property.UnreadText)
		--: returns(property.UnreadText)
		local own_read = value.read
		local kept = {} --: is(kept, List(property.UnreadText))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			read = call_observer.wrap_async_function(own_read, call_observer.optional(call_observer.content(keeps(watcher, "UnreadText.read"))), watcher.began, function(result)
				local call = { does = "property.UnreadText.read", on = on(), result = result } --: is(call, Call)
				return call
			end),
		} --: is(wrapped, property.UnreadText)
		kept[1] = wrapped
		UnreadText_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.UnreadText(value)
	--: is(value, property.UnreadText)
	--: returns(String)
	return call_observer.fields("UnreadText", call_observer.field("name", call_observer.quoted(value.name)))
end
function walks.UnreadText(value, visitor)
	--: is(value, property.UnreadText)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.UnreadText
	if take then take(value) end
end

function kinds.NumberProperty(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.NumberProperty, property.NumberProperty))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NumberProperty(value)
	--: is(value, property.NumberProperty)
	--: returns(String)
	return call_observer.fields("NumberProperty", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("number", call_observer.number_text(value.number)))
end

function kinds.Time(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.Time, property.Time))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Time(value)
	--: is(value, property.Time)
	--: returns(String)
	return call_observer.fields("Time", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("unix_seconds", call_observer.number_text(value.unix_seconds)))
end

function kinds.YesOrNo(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.YesOrNo, property.YesOrNo))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.YesOrNo(value)
	--: is(value, property.YesOrNo)
	--: returns(String)
	return call_observer.fields("YesOrNo", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("is_true", call_observer.boolean_text(value.is_true)))
end

function kinds.Property(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Property, Property))
	local function create_observed_value(value)
		--: is(value, property.Property)
		--: returns(Property)
		if value.discriminator == "text" then return kinds.Text(watcher).create_observed_value(value)
		elseif value.discriminator == "number" then return kinds.NumberProperty(watcher).create_observed_value(value)
		elseif value.discriminator == "time" then return kinds.Time(watcher).create_observed_value(value)
		else return kinds.YesOrNo(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Property(value)
	--: is(value, Property)
	--: returns(String)
		if value.discriminator == "text" then return texts.Text(value)
		elseif value.discriminator == "number" then return texts.NumberProperty(value)
		elseif value.discriminator == "time" then return texts.Time(value)
		else return texts.YesOrNo(value) end
end

function kinds.Has(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.Has, property.Has))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Has(value)
	--: is(value, property.Has)
	--: returns(String)
	return call_observer.fields("Has", call_observer.field("name", call_observer.quoted(value.name)))
end

function kinds.TextContains(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.TextContains, TextContains))
	local function create_observed_value(value)
		--: is(value, property.TextContains)
		--: returns(TextContains)
		local own = { discriminator = "text has", name = value.name, text = call_observer.content(keeps(watcher, "TextContains.text")).create_observed_value(value.text) } --: is(own, TextContains)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextContains(value)
	--: is(value, TextContains)
	--: returns(String)
	return call_observer.fields("TextContains", call_observer.field("name", call_observer.optional_text(call_observer.quoted)(value.name)) .. call_observer.field("text", call_observer.content_text(value.text)))
end

function kinds.TextEquals(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.TextEquals, TextEquals))
	local function create_observed_value(value)
		--: is(value, property.TextEquals)
		--: returns(TextEquals)
		local own = { discriminator = "text is", name = value.name, text = call_observer.content(keeps(watcher, "TextEquals.text")).create_observed_value(value.text) } --: is(own, TextEquals)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextEquals(value)
	--: is(value, TextEquals)
	--: returns(String)
	return call_observer.fields("TextEquals", call_observer.field("name", call_observer.optional_text(call_observer.quoted)(value.name)) .. call_observer.field("text", call_observer.content_text(value.text)))
end

function kinds.NumberFromTo(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.NumberFromTo, property.NumberFromTo))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NumberFromTo(value)
	--: is(value, property.NumberFromTo)
	--: returns(String)
	return call_observer.fields("NumberFromTo", call_observer.field("name", call_observer.optional_text(call_observer.quoted)(value.name)) .. call_observer.field("min_number", call_observer.optional_text(call_observer.number_text)(value.min_number)) .. call_observer.field("max_number", call_observer.optional_text(call_observer.number_text)(value.max_number)))
end

function kinds.TimeFromBefore(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.TimeFromBefore, property.TimeFromBefore))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.TimeFromBefore(value)
	--: is(value, property.TimeFromBefore)
	--: returns(String)
	return call_observer.fields("TimeFromBefore", call_observer.field("name", call_observer.optional_text(call_observer.quoted)(value.name)) .. call_observer.field("from_unix_seconds", call_observer.optional_text(call_observer.number_text)(value.from_unix_seconds)) .. call_observer.field("before_unix_seconds", call_observer.optional_text(call_observer.number_text)(value.before_unix_seconds)))
end

function kinds.IsSo(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.IsSo, property.IsSo))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.IsSo(value)
	--: is(value, property.IsSo)
	--: returns(String)
	return call_observer.fields("IsSo", call_observer.field("name", call_observer.optional_text(call_observer.quoted)(value.name)) .. call_observer.field("is_true", call_observer.boolean_text(value.is_true)))
end

function kinds.Not(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Not, Not))
	local function create_observed_value(value)
		--: is(value, property.Not)
		--: returns(Not)
		local own = { discriminator = "not", condition = kinds.Condition(watcher).create_observed_value(value.condition) } --: is(own, Not)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Not(value)
	--: is(value, Not)
	--: returns(String)
	return call_observer.fields("Not", call_observer.field("condition", texts.Condition(value.condition)))
end

function kinds.AnyOf(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.AnyOf, AnyOf))
	local function create_observed_value(value)
		--: is(value, property.AnyOf)
		--: returns(AnyOf)
		local own = { discriminator = "any of", conditions = call_observer.list(kinds.Condition(watcher)).create_observed_value(value.conditions) } --: is(own, AnyOf)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.AnyOf(value)
	--: is(value, AnyOf)
	--: returns(String)
	return call_observer.fields("AnyOf", call_observer.field("conditions", call_observer.list_text(texts.Condition)(value.conditions)))
end

function kinds.Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Condition, Condition))
	local function create_observed_value(value)
		--: is(value, property.Condition)
		--: returns(Condition)
		if value.discriminator == "has" then return kinds.Has(watcher).create_observed_value(value)
		elseif value.discriminator == "text has" then return kinds.TextContains(watcher).create_observed_value(value)
		elseif value.discriminator == "text is" then return kinds.TextEquals(watcher).create_observed_value(value)
		elseif value.discriminator == "number from to" then return kinds.NumberFromTo(watcher).create_observed_value(value)
		elseif value.discriminator == "time from before" then return kinds.TimeFromBefore(watcher).create_observed_value(value)
		elseif value.discriminator == "is so" then return kinds.IsSo(watcher).create_observed_value(value)
		elseif value.discriminator == "not" then return kinds.Not(watcher).create_observed_value(value)
		else return kinds.AnyOf(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Condition(value)
	--: is(value, Condition)
	--: returns(String)
		if value.discriminator == "has" then return texts.Has(value)
		elseif value.discriminator == "text has" then return texts.TextContains(value)
		elseif value.discriminator == "text is" then return texts.TextEquals(value)
		elseif value.discriminator == "number from to" then return texts.NumberFromTo(value)
		elseif value.discriminator == "time from before" then return texts.TimeFromBefore(value)
		elseif value.discriminator == "is so" then return texts.IsSo(value)
		elseif value.discriminator == "not" then return texts.Not(value)
		else return texts.AnyOf(value) end
end

function M.UnreadText(value, watcher)
	--: is(value, property.UnreadText)
	--: is(watcher, Watcher)
	--: returns(property.UnreadText)
	return kinds.UnreadText(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	walks.UnreadText(call.on, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	return texts.UnreadText(call.on) .. ": read()" .. call_observer.result_text(call_observer.optional_text(call_observer.content_text))(call.result)
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
