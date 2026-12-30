-- From lua/logs/log.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local log = require("logs.log")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")

--: Place = OneOf("Entry.text", "Field.content", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read")
--: Entry = { at_unix_seconds = Number, text = call_observer.Content, severity = Optional(log.Severity), program_name = Optional(String), process_number = Optional(Number), fields = List(Field) }
--: Field = { name = String, content = call_observer.Content }
--: Log_find_entries = { does = "log.Log.find_entries", on = log.Log, given = List(property_observer.Condition), part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Entry))) }
--: Log_follow = { does = "log.Log.follow", on = log.Log, heard = Optional(call_observer.SubscriptionEvent(Entry)) }
--: Call = OneOf(Log_find_entries, Log_follow, property_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Log = Optional(Function({ log.Log }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Log_originals = weak_map() --: is(Log_originals, Map(log.Log, log.Log))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Condition, property_observer.Condition))
	return property_observer.kinds.Condition(property_watcher(watcher))
end

function kinds.Severity(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(log.Severity, log.Severity))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Severity(value)
	--: is(value, log.Severity)
	--: returns(String)
	return call_observer.quoted(value)
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(log.Entry, Entry))
	local function create_observed_value(value)
		--: is(value, log.Entry)
		--: returns(Entry)
		local own = { at_unix_seconds = value.at_unix_seconds, text = call_observer.content(keeps(watcher, "Entry.text")).create_observed_value(value.text), severity = value.severity, program_name = value.program_name, process_number = value.process_number, fields = call_observer.list(kinds.Field(watcher)).create_observed_value(value.fields) } --: is(own, Entry)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Entry(value)
	--: is(value, Entry)
	--: returns(String)
	return call_observer.fields("Entry", call_observer.field("at_unix_seconds", call_observer.number_text(value.at_unix_seconds)) .. call_observer.field("text", call_observer.content_text(value.text)) .. call_observer.field("severity", call_observer.optional_text(texts.Severity)(value.severity)) .. call_observer.field("program_name", call_observer.optional_text(call_observer.quoted)(value.program_name)) .. call_observer.field("process_number", call_observer.optional_text(call_observer.number_text)(value.process_number)) .. call_observer.field("fields", call_observer.list_text(texts.Field)(value.fields)))
end

function kinds.Field(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(log.Field, Field))
	local function create_observed_value(value)
		--: is(value, log.Field)
		--: returns(Field)
		local own = { name = value.name, content = call_observer.content(keeps(watcher, "Field.content")).create_observed_value(value.content) } --: is(own, Field)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Field(value)
	--: is(value, Field)
	--: returns(String)
	return call_observer.fields("Field", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("content", call_observer.content_text(value.content)))
end

function kinds.Log(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(log.Log, log.Log))
	local function unwrap(value)
		--: is(value, log.Log)
		--: returns(log.Log)
		return Log_originals[value] or value
	end
	local function wrap(value)
		--: is(value, log.Log)
		--: returns(log.Log)
		local own_find_entries = value.find_entries
		local own_follow = value.follow
		local kept = {} --: is(kept, List(log.Log))
		local function on() return kept[1] or value end
		local wrapped = {
			find_entries = function(given, told)
			local given_noted = call_observer.list(kind_property_Condition(watcher)).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_find_entries(call_observer.list(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "log.Log.find_entries", on = on(), given = given_noted, part = part, result = result } --: is(call, Log_find_entries)
				return call
			end, 1)(told)
		end,
			follow = own_follow and call_observer.observe_subscription(own_follow, kinds.Entry(watcher), watcher.began, function(heard)
				local call = { does = "log.Log.follow", on = on(), heard = heard } --: is(call, Log_follow)
				return call
			end) or nil,
		} --: is(wrapped, log.Log)
		kept[1] = wrapped
		Log_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Log(_)
	--: is(_, log.Log)
	--: returns(String)
	return "Log"
end
function walks.Log(value, visitor)
	--: is(value, log.Log)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Log
	if take then take(value) end
end

function M.Log(value, watcher)
	--: is(value, log.Log)
	--: is(watcher, Watcher)
	--: returns(log.Log)
	return kinds.Log(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "log.Log.find_entries" then
		walks.Log(call.on, visitor)
	else
		walks.Log(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "log.Log.find_entries" then
		return texts.Log(call.on) .. ": find_entries(" .. call_observer.list_text(property_observer.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. call_observer.result_text(call_observer.some_text(texts.Entry))(call.result)
	else
		return texts.Log(call.on) .. ": follow()" .. call_observer.heard_text(texts.Entry)(call.heard)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
