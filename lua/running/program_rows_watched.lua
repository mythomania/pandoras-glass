-- From lua/running/program_rows.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local program_rows = require("running.program_rows")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")

--: Place = OneOf("Text.text", "TextHas.text", "TextIs.text", "UnreadText.read")
--: Row = { key = String, name = String, properties = List(property_watched.Property), pause = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), go_on = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), ask_to_end = Function({ results.Told(results.Nothing) }, { results.Running }), end_now = Function({ results.Told(results.Nothing) }, { results.Running }) }
--: Changes = { rows = List(Row), gone = List(String) }
--: Row_pause = { does = "program_rows.Row.pause", on = Row, result = Optional(results.Result(results.Nothing)) }
--: Row_go_on = { does = "program_rows.Row.go_on", on = Row, result = Optional(results.Result(results.Nothing)) }
--: Row_ask_to_end = { does = "program_rows.Row.ask_to_end", on = Row, result = Optional(results.Result(results.Nothing)) }
--: Row_end_now = { does = "program_rows.Row.end_now", on = Row, result = Optional(results.Result(results.Nothing)) }
--: Listing_list = { does = "program_rows.Listing.list", on = program_rows.Listing, part = Number, result = Optional(results.Result(watching.SomeOf(Row))) }
--: Listing_find_one = { does = "program_rows.Listing.find_one", on = program_rows.Listing, given = String, result = Optional(results.Result(Optional(Row))) }
--: Listing_follow_changes = { does = "program_rows.Listing.follow_changes", on = program_rows.Listing, heard = Optional(watching.Heard(Changes)) }
--: Call = OneOf(Row_pause, Row_go_on, Row_ask_to_end, Row_end_now, Listing_list, Listing_find_one, Listing_follow_changes, property_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Row = Optional(Function({ Row }, {})), Listing = Optional(Function({ program_rows.Listing }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Row_originals = weak_map() --: is(Row_originals, Map(program_rows.Row, program_rows.Row))
local Listing_originals = weak_map() --: is(Listing_originals, Map(program_rows.Listing, program_rows.Listing))
local Row_whole = weak_map() --: is(Row_whole, Map(Row, program_rows.Row))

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
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	return property_watched.kinds.Property(property_watcher(watcher))
end

function kinds.Row(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, program_rows.Row)
		local own = { key = value.key, name = value.name, properties = watching.list(kind_property_Property(watcher)).note(value.properties), pause = value.pause, go_on = value.go_on, ask_to_end = value.ask_to_end, end_now = value.end_now } --: is(own, Row)
		if keeps(watcher, "Text.text") then Row_whole[own] = value end
		return own
	end
	--: is_function(note, { program_rows.Row }, { Row })
	local function unwrap(value)
		--: is(value, program_rows.Row)
		return Row_originals[value] or value
	end
	--: is_function(unwrap, { program_rows.Row }, { program_rows.Row })
	local function wrap(value)
		--: is(value, program_rows.Row)
		local own_pause = value.pause
		local own_go_on = value.go_on
		local own_ask_to_end = value.ask_to_end
		local own_end_now = value.end_now
		local kept = {} --: is(kept, List(program_rows.Row))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			name = value.name,
			properties = value.properties,
			pause = own_pause and watching.called(own_pause, watching.nothing, watcher.began, function(result)
				local call = { does = "program_rows.Row.pause", on = on(), result = result } --: is(call, Row_pause)
				return call
			end) or nil,
			go_on = own_go_on and watching.called(own_go_on, watching.nothing, watcher.began, function(result)
				local call = { does = "program_rows.Row.go_on", on = on(), result = result } --: is(call, Row_go_on)
				return call
			end) or nil,
			ask_to_end = watching.called(own_ask_to_end, watching.nothing, watcher.began, function(result)
				local call = { does = "program_rows.Row.ask_to_end", on = on(), result = result } --: is(call, Row_ask_to_end)
				return call
			end),
			end_now = watching.called(own_end_now, watching.nothing, watcher.began, function(result)
				local call = { does = "program_rows.Row.end_now", on = on(), result = result } --: is(call, Row_end_now)
				return call
			end),
		} --: is(wrapped, program_rows.Row)
		kept[1] = wrapped
		Row_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { program_rows.Row }, { program_rows.Row })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Row, { Watcher }, { watching.Kind(program_rows.Row, Row) })
function texts.Row(value)
	--: is(value, Row)
	return watching.fields("Row", watching.field("key", watching.quoted(value.key)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)))
end
function walks.Row(value, visitor)
	--: is(value, Row)
	--: is(visitor, Visitor)
	local take = visitor.Row
	if take then take(value) end
end

function kinds.Changes(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, program_rows.Changes)
		local own = { rows = watching.list(kinds.Row(watcher)).note(value.rows), gone = value.gone } --: is(own, Changes)
		return own
	end
	--: is_function(note, { program_rows.Changes }, { Changes })
	local function unwrap(value)
		--: is(value, program_rows.Changes)
		return { rows = watching.list(kinds.Row(watcher)).unwrap(value.rows), gone = value.gone }
	end
	--: is_function(unwrap, { program_rows.Changes }, { program_rows.Changes })
	local function wrap(value)
		--: is(value, program_rows.Changes)
		return {
			rows = watching.list(kinds.Row(watcher)).wrap(value.rows),
			gone = value.gone,
		}
	end
	--: is_function(wrap, { program_rows.Changes }, { program_rows.Changes })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Changes, { Watcher }, { watching.Kind(program_rows.Changes, Changes) })
function texts.Changes(value)
	--: is(value, Changes)
	return watching.fields("Changes", watching.field("rows", watching.list_text(texts.Row)(value.rows)) .. watching.field("gone", watching.list_text(watching.quoted)(value.gone)))
end
function walks.Changes(value, visitor)
	--: is(value, Changes)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Row)(value.rows, visitor)
end

function kinds.Listing(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, program_rows.Listing)
		return Listing_originals[value] or value
	end
	--: is_function(unwrap, { program_rows.Listing }, { program_rows.Listing })
	local function wrap(value)
		--: is(value, program_rows.Listing)
		local own_list = value.list
		local own_find_one = value.find_one
		local own_follow_changes = value.follow_changes
		local kept = {} --: is(kept, List(program_rows.Listing))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.listed(own_list, kinds.Row(watcher), watcher.began, function(part, result)
				local call = { does = "program_rows.Listing.list", on = on(), part = part, result = result } --: is(call, Listing_list)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Row(watcher)), watcher.began, function(result)
				local call = { does = "program_rows.Listing.find_one", on = on(), given = given_noted, result = result } --: is(call, Listing_find_one)
				return call
			end)(told)
		end,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, kinds.Changes(watcher), watcher.began, function(heard)
				local call = { does = "program_rows.Listing.follow_changes", on = on(), heard = heard } --: is(call, Listing_follow_changes)
				return call
			end) or nil,
		} --: is(wrapped, program_rows.Listing)
		kept[1] = wrapped
		Listing_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { program_rows.Listing }, { program_rows.Listing })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Listing, { Watcher }, { watching.Kind(program_rows.Listing, program_rows.Listing) })
function texts.Listing(_)
	--: is(_, program_rows.Listing)
	return "Listing"
end
function walks.Listing(value, visitor)
	--: is(value, program_rows.Listing)
	--: is(visitor, Visitor)
	local take = visitor.Listing
	if take then take(value) end
end

function M.Row(value, watcher)
	--: is(value, program_rows.Row)
	--: is(watcher, Watcher)
	return kinds.Row(watcher).wrap(value)
end
--: is_function(M.Row, { program_rows.Row, Watcher }, { program_rows.Row })

function M.Listing(value, watcher)
	--: is(value, program_rows.Listing)
	--: is(watcher, Watcher)
	return kinds.Listing(watcher).wrap(value)
end
--: is_function(M.Listing, { program_rows.Listing, Watcher }, { program_rows.Listing })

function M.whole_Row(value)
	--: is(value, Row)
	return Row_whole[value]
end
--: is_function(M.whole_Row, { Row }, { Optional(program_rows.Row) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "program_rows.Row.pause" then
		walks.Row(call.on, visitor)
	elseif call.does == "program_rows.Row.go_on" then
		walks.Row(call.on, visitor)
	elseif call.does == "program_rows.Row.ask_to_end" then
		walks.Row(call.on, visitor)
	elseif call.does == "program_rows.Row.end_now" then
		walks.Row(call.on, visitor)
	elseif call.does == "program_rows.Listing.list" then
		walks.Listing(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Row))(call.result, visitor)
	elseif call.does == "program_rows.Listing.find_one" then
		walks.Listing(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Row))(call.result, visitor)
	else
		walks.Listing(call.on, visitor)
		watching.walk_heard(walks.Changes)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "program_rows.Row.pause" then
		return texts.Row(call.on) .. ": pause()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "program_rows.Row.go_on" then
		return texts.Row(call.on) .. ": go_on()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "program_rows.Row.ask_to_end" then
		return texts.Row(call.on) .. ": ask_to_end()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "program_rows.Row.end_now" then
		return texts.Row(call.on) .. ": end_now()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "program_rows.Listing.list" then
		return texts.Listing(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Row))(call.result)
	elseif call.does == "program_rows.Listing.find_one" then
		return texts.Listing(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Row))(call.result)
	else
		return texts.Listing(call.on) .. ": follow_changes()" .. watching.heard_text(texts.Changes)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
