-- From lua/logs/log.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local log = require("logs.log")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")

--: Place = OneOf("Entry.text", "Field.content", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read")
--: Entry = { at_unix_seconds = Number, text = watching.Content, severity = Optional(log.Severity), program_name = Optional(String), process_number = Optional(Number), fields = List(Field) }
--: Field = { name = String, content = watching.Content }
--: Log_find = { does = "log.Log.find", on = log.Log, given = List(property_watched.Condition), part = Number, result = Optional(results.Result(watching.SomeOf(Entry))) }
--: Log_follow = { does = "log.Log.follow", on = log.Log, heard = Optional(watching.Heard(Entry)) }
--: Call = OneOf(Log_find, Log_follow, property_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Log = Optional(Function({ log.Log }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Log_originals = weak_map() --: is(Log_originals, Map(log.Log, log.Log))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(property_watcher, { Watcher }, { property_watched.Watcher })
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText }
end
--: is_function(property_visitor, { Visitor }, { property_watched.Visitor })
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	return property_watched.kinds.Condition(property_watcher(watcher))
end

function kinds.Severity(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Severity, { Watcher }, { watching.Kind(log.Severity, log.Severity) })
function texts.Severity(value)
	--: is(value, log.Severity)
	return watching.quoted(value)
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, log.Entry)
		local own = { at_unix_seconds = value.at_unix_seconds, text = watching.content(keeps(watcher, "Entry.text")).note(value.text), severity = value.severity, program_name = value.program_name, process_number = value.process_number, fields = watching.list(kinds.Field(watcher)).note(value.fields) } --: is(own, Entry)
		return own
	end
	--: is_function(note, { log.Entry }, { Entry })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(log.Entry, Entry) })
function texts.Entry(value)
	--: is(value, Entry)
	return watching.fields("Entry", watching.field("at_unix_seconds", watching.number_text(value.at_unix_seconds)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("severity", watching.optional_text(texts.Severity)(value.severity)) .. watching.field("program_name", watching.optional_text(watching.quoted)(value.program_name)) .. watching.field("process_number", watching.optional_text(watching.number_text)(value.process_number)) .. watching.field("fields", watching.list_text(texts.Field)(value.fields)))
end

function kinds.Field(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, log.Field)
		local own = { name = value.name, content = watching.content(keeps(watcher, "Field.content")).note(value.content) } --: is(own, Field)
		return own
	end
	--: is_function(note, { log.Field }, { Field })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Field, { Watcher }, { watching.Kind(log.Field, Field) })
function texts.Field(value)
	--: is(value, Field)
	return watching.fields("Field", watching.field("name", watching.quoted(value.name)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.Log(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, log.Log)
		return Log_originals[value] or value
	end
	--: is_function(unwrap, { log.Log }, { log.Log })
	local function wrap(value)
		--: is(value, log.Log)
		local own_find = value.find
		local own_follow = value.follow
		local kept = {} --: is(kept, List(log.Log))
		local function on() return kept[1] or value end
		local wrapped = {
			find = function(given, told)
			local given_noted = watching.list(kind_property_Condition(watcher)).note(given)
			return watching.listed(function(own_told) return own_find(watching.list(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "log.Log.find", on = on(), given = given_noted, part = part, result = result } --: is(call, Log_find)
				return call
			end, 1)(told)
		end,
			follow = own_follow and watching.followed(own_follow, kinds.Entry(watcher), watcher.began, function(heard)
				local call = { does = "log.Log.follow", on = on(), heard = heard } --: is(call, Log_follow)
				return call
			end) or nil,
		} --: is(wrapped, log.Log)
		kept[1] = wrapped
		Log_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { log.Log }, { log.Log })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Log, { Watcher }, { watching.Kind(log.Log, log.Log) })
function texts.Log(_)
	--: is(_, log.Log)
	return "Log"
end
function walks.Log(value, visitor)
	--: is(value, log.Log)
	--: is(visitor, Visitor)
	local take = visitor.Log
	if take then take(value) end
end

function M.Log(value, watcher)
	--: is(value, log.Log)
	--: is(watcher, Watcher)
	return kinds.Log(watcher).wrap(value)
end
--: is_function(M.Log, { log.Log, Watcher }, { log.Log })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "log.Log.find" then
		walks.Log(call.on, visitor)
	else
		walks.Log(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "log.Log.find" then
		return texts.Log(call.on) .. ": find(" .. watching.list_text(property_watched.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	else
		return texts.Log(call.on) .. ": follow()" .. watching.heard_text(texts.Entry)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
