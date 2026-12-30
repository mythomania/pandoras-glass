-- From lua/logs/log.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local log = require("logs.log")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")

--: Place = OneOf("Entry.text", "Field.content", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read")
--: Entry = { at_unix_seconds = Number, text = watching.Content, severity = Optional(log.Severity), program_name = Optional(String), process_number = Optional(Number), fields = List(Field) }
--: Field = { name = String, content = watching.Content }
--: Log_find_entries = { does = "log.Log.find_entries", on = log.Log, given = List(property_watched.Condition), part = Number, result = Optional(results.Result(watching.ObservedListPage(Entry))) }
--: Log_follow = { does = "log.Log.follow", on = log.Log, heard = Optional(watching.SubscriptionEvent(Entry)) }
--: Call = OneOf(Log_find_entries, Log_follow, property_watched.Call)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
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
	--: returns(property_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_watched.Visitor)
	return { UnreadText = visitor.UnreadText }
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(property.Condition, property_watched.Condition))
	return property_watched.kinds.Condition(property_watcher(watcher))
end

function kinds.Severity(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(log.Severity, log.Severity))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Severity(value)
	--: is(value, log.Severity)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(log.Entry, Entry))
	local function create_observed_value(value)
		--: is(value, log.Entry)
		--: returns(Entry)
		local own = { at_unix_seconds = value.at_unix_seconds, text = watching.content(keeps(watcher, "Entry.text")).create_observed_value(value.text), severity = value.severity, program_name = value.program_name, process_number = value.process_number, fields = watching.list(kinds.Field(watcher)).create_observed_value(value.fields) } --: is(own, Entry)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Entry(value)
	--: is(value, Entry)
	--: returns(String)
	return watching.fields("Entry", watching.field("at_unix_seconds", watching.number_text(value.at_unix_seconds)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("severity", watching.optional_text(texts.Severity)(value.severity)) .. watching.field("program_name", watching.optional_text(watching.quoted)(value.program_name)) .. watching.field("process_number", watching.optional_text(watching.number_text)(value.process_number)) .. watching.field("fields", watching.list_text(texts.Field)(value.fields)))
end

function kinds.Field(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(log.Field, Field))
	local function create_observed_value(value)
		--: is(value, log.Field)
		--: returns(Field)
		local own = { name = value.name, content = watching.content(keeps(watcher, "Field.content")).create_observed_value(value.content) } --: is(own, Field)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Field(value)
	--: is(value, Field)
	--: returns(String)
	return watching.fields("Field", watching.field("name", watching.quoted(value.name)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.Log(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(log.Log, log.Log))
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
			local given_noted = watching.list(kind_property_Condition(watcher)).create_observed_value(given)
			return watching.wrap_list_function(function(own_told) return own_find_entries(watching.list(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "log.Log.find_entries", on = on(), given = given_noted, part = part, result = result } --: is(call, Log_find_entries)
				return call
			end, 1)(told)
		end,
			follow = own_follow and watching.observe_subscription(own_follow, kinds.Entry(watcher), watcher.began, function(heard)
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
		property_watched.visit(call, property_visitor(visitor))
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
		return property_watched.to_text(call)
	elseif call.does == "log.Log.find_entries" then
		return texts.Log(call.on) .. ": find_entries(" .. watching.list_text(property_watched.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	else
		return texts.Log(call.on) .. ": follow()" .. watching.heard_text(texts.Entry)(call.heard)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
