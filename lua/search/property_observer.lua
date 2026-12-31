-- From lua/search/property.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local property = require("search.property")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: TextProperty = { discriminator = "text", name = String, text = call_observer.ObservedContent }
--: Property = OneOf(TextProperty, property.NumberProperty, property.TimeProperty, property.BooleanProperty)
--: TextContains = { discriminator = "text has", name = Optional(String), text = call_observer.ObservedContent }
--: TextEquals = { discriminator = "text is", name = Optional(String), text = call_observer.ObservedContent }
--: Not = { discriminator = "not", condition = Condition }
--: AnyOf = { discriminator = "any of", conditions = List(Condition) }
--: Condition = OneOf(property.PropertyExists, TextContains, TextEquals, property.NumberInRange, property.TimeInRange, property.BooleanEquals, Not, AnyOf)
--: Call = { does = "property.UnreadText.read", on = property.UnreadText, result = Optional(results.Result(Optional(call_observer.ObservedContent))) }
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local UnreadText_originals = weak_map() --: is(UnreadText_originals, Map(property.UnreadText, property.UnreadText))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.TextProperty(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.TextProperty, TextProperty))
	local function create_observed_value(value)
		--: is(value, property.TextProperty)
		--: returns(TextProperty)
		local own = { discriminator = "text", name = value.name, text = call_observer.create_content_wrapper(keeps(watcher, "TextProperty.text")).create_observed_value(value.text) } --: is(own, TextProperty)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextProperty(value)
	--: is(value, TextProperty)
	--: returns(String)
	return call_observer.format_record("TextProperty", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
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
			read = call_observer.wrap_async_function(own_read, call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "UnreadText.read"))), watcher.began, function(result)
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
	return call_observer.format_record("UnreadText", call_observer.format_field("name", call_observer.quote_text(value.name)))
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
	return call_observer.format_record("NumberProperty", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("number", call_observer.text_from_number(value.number)))
end

function kinds.TimeProperty(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.TimeProperty, property.TimeProperty))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.TimeProperty(value)
	--: is(value, property.TimeProperty)
	--: returns(String)
	return call_observer.format_record("TimeProperty", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("unix_seconds", call_observer.text_from_number(value.unix_seconds)))
end

function kinds.BooleanProperty(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.BooleanProperty, property.BooleanProperty))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.BooleanProperty(value)
	--: is(value, property.BooleanProperty)
	--: returns(String)
	return call_observer.format_record("BooleanProperty", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("is_true", call_observer.text_from_boolean(value.is_true)))
end

function kinds.Property(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Property, Property))
	local function create_observed_value(value)
		--: is(value, property.Property)
		--: returns(Property)
		if value.discriminator == "text" then return kinds.TextProperty(watcher).create_observed_value(value)
		elseif value.discriminator == "number" then return kinds.NumberProperty(watcher).create_observed_value(value)
		elseif value.discriminator == "time" then return kinds.TimeProperty(watcher).create_observed_value(value)
		else return kinds.BooleanProperty(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Property(value)
	--: is(value, Property)
	--: returns(String)
		if value.discriminator == "text" then return texts.TextProperty(value)
		elseif value.discriminator == "number" then return texts.NumberProperty(value)
		elseif value.discriminator == "time" then return texts.TimeProperty(value)
		else return texts.BooleanProperty(value) end
end

function kinds.PropertyExists(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.PropertyExists, property.PropertyExists))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PropertyExists(value)
	--: is(value, property.PropertyExists)
	--: returns(String)
	return call_observer.format_record("PropertyExists", call_observer.format_field("name", call_observer.quote_text(value.name)))
end

function kinds.TextContains(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.TextContains, TextContains))
	local function create_observed_value(value)
		--: is(value, property.TextContains)
		--: returns(TextContains)
		local own = { discriminator = "text has", name = value.name, text = call_observer.create_content_wrapper(keeps(watcher, "TextContains.text")).create_observed_value(value.text) } --: is(own, TextContains)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextContains(value)
	--: is(value, TextContains)
	--: returns(String)
	return call_observer.format_record("TextContains", call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.TextEquals(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.TextEquals, TextEquals))
	local function create_observed_value(value)
		--: is(value, property.TextEquals)
		--: returns(TextEquals)
		local own = { discriminator = "text is", name = value.name, text = call_observer.create_content_wrapper(keeps(watcher, "TextEquals.text")).create_observed_value(value.text) } --: is(own, TextEquals)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextEquals(value)
	--: is(value, TextEquals)
	--: returns(String)
	return call_observer.format_record("TextEquals", call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.NumberInRange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.NumberInRange, property.NumberInRange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NumberInRange(value)
	--: is(value, property.NumberInRange)
	--: returns(String)
	return call_observer.format_record("NumberInRange", call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)) .. call_observer.format_field("min_number", call_observer.create_optional_formatter(call_observer.text_from_number)(value.min_number)) .. call_observer.format_field("max_number", call_observer.create_optional_formatter(call_observer.text_from_number)(value.max_number)))
end

function kinds.TimeInRange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.TimeInRange, property.TimeInRange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.TimeInRange(value)
	--: is(value, property.TimeInRange)
	--: returns(String)
	return call_observer.format_record("TimeInRange", call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)) .. call_observer.format_field("from_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.from_unix_seconds)) .. call_observer.format_field("before_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.before_unix_seconds)))
end

function kinds.BooleanEquals(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(property.BooleanEquals, property.BooleanEquals))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.BooleanEquals(value)
	--: is(value, property.BooleanEquals)
	--: returns(String)
	return call_observer.format_record("BooleanEquals", call_observer.format_field("name", call_observer.create_optional_formatter(call_observer.quote_text)(value.name)) .. call_observer.format_field("is_true", call_observer.text_from_boolean(value.is_true)))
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
	return call_observer.format_record("Not", call_observer.format_field("condition", texts.Condition(value.condition)))
end

function kinds.AnyOf(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.AnyOf, AnyOf))
	local function create_observed_value(value)
		--: is(value, property.AnyOf)
		--: returns(AnyOf)
		local own = { discriminator = "any of", conditions = call_observer.create_list_wrapper(kinds.Condition(watcher)).create_observed_value(value.conditions) } --: is(own, AnyOf)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.AnyOf(value)
	--: is(value, AnyOf)
	--: returns(String)
	return call_observer.format_record("AnyOf", call_observer.format_field("conditions", call_observer.create_list_formatter(texts.Condition)(value.conditions)))
end

function kinds.Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Condition, Condition))
	local function create_observed_value(value)
		--: is(value, property.Condition)
		--: returns(Condition)
		if value.discriminator == "has" then return kinds.PropertyExists(watcher).create_observed_value(value)
		elseif value.discriminator == "text has" then return kinds.TextContains(watcher).create_observed_value(value)
		elseif value.discriminator == "text is" then return kinds.TextEquals(watcher).create_observed_value(value)
		elseif value.discriminator == "number from to" then return kinds.NumberInRange(watcher).create_observed_value(value)
		elseif value.discriminator == "time from before" then return kinds.TimeInRange(watcher).create_observed_value(value)
		elseif value.discriminator == "is so" then return kinds.BooleanEquals(watcher).create_observed_value(value)
		elseif value.discriminator == "not" then return kinds.Not(watcher).create_observed_value(value)
		else return kinds.AnyOf(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Condition(value)
	--: is(value, Condition)
	--: returns(String)
		if value.discriminator == "has" then return texts.PropertyExists(value)
		elseif value.discriminator == "text has" then return texts.TextContains(value)
		elseif value.discriminator == "text is" then return texts.TextEquals(value)
		elseif value.discriminator == "number from to" then return texts.NumberInRange(value)
		elseif value.discriminator == "time from before" then return texts.TimeInRange(value)
		elseif value.discriminator == "is so" then return texts.BooleanEquals(value)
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
	return texts.UnreadText(call.on) .. ": read()" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(call_observer.text_from_content))(call.result)
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
