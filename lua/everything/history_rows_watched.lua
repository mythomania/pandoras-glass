-- From lua/everything/history_rows.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local history_rows = require("everything.history_rows")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")

--: Place = OneOf("Text.text", "TextHas.text", "TextIs.text", "UnreadText.read")
--: Row = { key = String, name = String, properties = List(property_watched.Property), go_to_step = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), undo_from_step = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }
--: Changes = { rows = List(Row), gone = List(String) }
--: Row_go_to_step = { does = "history_rows.Row.go_to_step", on = Row, result = Optional(results.Result(results.Nothing)) }
--: Row_undo_from_step = { does = "history_rows.Row.undo_from_step", on = Row, result = Optional(results.Result(results.Nothing)) }
--: Listing_list = { does = "history_rows.Listing.list", on = history_rows.Listing, part = Number, result = Optional(results.Result(watching.SomeOf(Row))) }
--: Listing_find_one = { does = "history_rows.Listing.find_one", on = history_rows.Listing, given = String, result = Optional(results.Result(Optional(Row))) }
--: Listing_follow_changes = { does = "history_rows.Listing.follow_changes", on = history_rows.Listing, heard = Optional(watching.Heard(Changes)) }
--: Call = OneOf(Row_go_to_step, Row_undo_from_step, Listing_list, Listing_find_one, Listing_follow_changes, property_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Row = Optional(Function({ Row }, {})), Listing = Optional(Function({ history_rows.Listing }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Row_originals = weak_map() --: is(Row_originals, Map(history_rows.Row, history_rows.Row))
local Listing_originals = weak_map() --: is(Listing_originals, Map(history_rows.Listing, history_rows.Listing))
local Row_whole = weak_map() --: is(Row_whole, Map(Row, history_rows.Row))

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
		--: is(value, history_rows.Row)
		local own = { key = value.key, name = value.name, properties = watching.list(kind_property_Property(watcher)).note(value.properties), go_to_step = value.go_to_step, undo_from_step = value.undo_from_step } --: is(own, Row)
		if keeps(watcher, "Text.text") then Row_whole[own] = value end
		return own
	end
	--: is_function(note, { history_rows.Row }, { Row })
	local function unwrap(value)
		--: is(value, history_rows.Row)
		return Row_originals[value] or value
	end
	--: is_function(unwrap, { history_rows.Row }, { history_rows.Row })
	local function wrap(value)
		--: is(value, history_rows.Row)
		local own_go_to_step = value.go_to_step
		local own_undo_from_step = value.undo_from_step
		local kept = {} --: is(kept, List(history_rows.Row))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			name = value.name,
			properties = value.properties,
			go_to_step = own_go_to_step and watching.called(own_go_to_step, watching.nothing, watcher.began, function(result)
				local call = { does = "history_rows.Row.go_to_step", on = on(), result = result } --: is(call, Row_go_to_step)
				return call
			end) or nil,
			undo_from_step = own_undo_from_step and watching.called(own_undo_from_step, watching.nothing, watcher.began, function(result)
				local call = { does = "history_rows.Row.undo_from_step", on = on(), result = result } --: is(call, Row_undo_from_step)
				return call
			end) or nil,
		} --: is(wrapped, history_rows.Row)
		kept[1] = wrapped
		Row_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { history_rows.Row }, { history_rows.Row })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Row, { Watcher }, { watching.Kind(history_rows.Row, Row) })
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
		--: is(value, history_rows.Changes)
		local own = { rows = watching.list(kinds.Row(watcher)).note(value.rows), gone = value.gone } --: is(own, Changes)
		return own
	end
	--: is_function(note, { history_rows.Changes }, { Changes })
	local function unwrap(value)
		--: is(value, history_rows.Changes)
		return { rows = watching.list(kinds.Row(watcher)).unwrap(value.rows), gone = value.gone }
	end
	--: is_function(unwrap, { history_rows.Changes }, { history_rows.Changes })
	local function wrap(value)
		--: is(value, history_rows.Changes)
		return {
			rows = watching.list(kinds.Row(watcher)).wrap(value.rows),
			gone = value.gone,
		}
	end
	--: is_function(wrap, { history_rows.Changes }, { history_rows.Changes })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Changes, { Watcher }, { watching.Kind(history_rows.Changes, Changes) })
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
		--: is(value, history_rows.Listing)
		return Listing_originals[value] or value
	end
	--: is_function(unwrap, { history_rows.Listing }, { history_rows.Listing })
	local function wrap(value)
		--: is(value, history_rows.Listing)
		local own_list = value.list
		local own_find_one = value.find_one
		local own_follow_changes = value.follow_changes
		local kept = {} --: is(kept, List(history_rows.Listing))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.listed(own_list, kinds.Row(watcher), watcher.began, function(part, result)
				local call = { does = "history_rows.Listing.list", on = on(), part = part, result = result } --: is(call, Listing_list)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Row(watcher)), watcher.began, function(result)
				local call = { does = "history_rows.Listing.find_one", on = on(), given = given_noted, result = result } --: is(call, Listing_find_one)
				return call
			end)(told)
		end,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, kinds.Changes(watcher), watcher.began, function(heard)
				local call = { does = "history_rows.Listing.follow_changes", on = on(), heard = heard } --: is(call, Listing_follow_changes)
				return call
			end) or nil,
		} --: is(wrapped, history_rows.Listing)
		kept[1] = wrapped
		Listing_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { history_rows.Listing }, { history_rows.Listing })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Listing, { Watcher }, { watching.Kind(history_rows.Listing, history_rows.Listing) })
function texts.Listing(_)
	--: is(_, history_rows.Listing)
	return "Listing"
end
function walks.Listing(value, visitor)
	--: is(value, history_rows.Listing)
	--: is(visitor, Visitor)
	local take = visitor.Listing
	if take then take(value) end
end

function M.Row(value, watcher)
	--: is(value, history_rows.Row)
	--: is(watcher, Watcher)
	return kinds.Row(watcher).wrap(value)
end
--: is_function(M.Row, { history_rows.Row, Watcher }, { history_rows.Row })

function M.Listing(value, watcher)
	--: is(value, history_rows.Listing)
	--: is(watcher, Watcher)
	return kinds.Listing(watcher).wrap(value)
end
--: is_function(M.Listing, { history_rows.Listing, Watcher }, { history_rows.Listing })

function M.whole_Row(value)
	--: is(value, Row)
	return Row_whole[value]
end
--: is_function(M.whole_Row, { Row }, { Optional(history_rows.Row) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "history_rows.Row.go_to_step" then
		walks.Row(call.on, visitor)
	elseif call.does == "history_rows.Row.undo_from_step" then
		walks.Row(call.on, visitor)
	elseif call.does == "history_rows.Listing.list" then
		walks.Listing(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Row))(call.result, visitor)
	elseif call.does == "history_rows.Listing.find_one" then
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
	elseif call.does == "history_rows.Row.go_to_step" then
		return texts.Row(call.on) .. ": go_to_step()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "history_rows.Row.undo_from_step" then
		return texts.Row(call.on) .. ": undo_from_step()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "history_rows.Listing.list" then
		return texts.Listing(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Row))(call.result)
	elseif call.does == "history_rows.Listing.find_one" then
		return texts.Listing(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Row))(call.result)
	else
		return texts.Listing(call.on) .. ": follow_changes()" .. watching.heard_text(texts.Changes)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
