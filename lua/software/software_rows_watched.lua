-- From lua/software/software_rows.lua. Made by tools/watched/write.lua: don't change it here.
local software_rows = require("software.software_rows")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")

--: Place = OneOf("Text.text", "TextHas.text", "TextIs.text", "UnreadText.read")
--: Row = { key = String, name = String, properties = List(property_watched.Property), remove_software = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }
--: Changes = { rows = List(Row), gone = List(String) }
--: Row_remove_software = { does = "software_rows.Row.remove_software", on = Row, result = Optional(results.Result(results.Nothing)) }
--: Listing_list = { does = "software_rows.Listing.list", on = software_rows.Listing, part = Number, result = Optional(results.Result(watching.SomeOf(Row))) }
--: Listing_find_one = { does = "software_rows.Listing.find_one", on = software_rows.Listing, given = String, result = Optional(results.Result(Optional(Row))) }
--: Listing_follow_changes = { does = "software_rows.Listing.follow_changes", on = software_rows.Listing, heard = Optional(watching.Heard(Changes)) }
--: Call = OneOf(Row_remove_software, Listing_list, Listing_find_one, Listing_follow_changes, property_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Row = Optional(Function({ Row }, {})), Listing = Optional(Function({ software_rows.Listing }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Row_originals = weak_map() --: is(Row_originals, Map(software_rows.Row, software_rows.Row))
local Listing_originals = weak_map() --: is(Listing_originals, Map(software_rows.Listing, software_rows.Listing))
local Row_whole = weak_map() --: is(Row_whole, Map(Row, software_rows.Row))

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
		--: is(value, software_rows.Row)
		local own = { key = value.key, name = value.name, properties = watching.list(kind_property_Property(watcher)).note(value.properties), remove_software = value.remove_software } --: is(own, Row)
		if keeps(watcher, "Text.text") then Row_whole[own] = value end
		return own
	end
	--: is_function(note, { software_rows.Row }, { Row })
	local function unwrap(value)
		--: is(value, software_rows.Row)
		return Row_originals[value] or value
	end
	--: is_function(unwrap, { software_rows.Row }, { software_rows.Row })
	local function wrap(value)
		--: is(value, software_rows.Row)
		local own_remove_software = value.remove_software
		local kept = {} --: is(kept, List(software_rows.Row))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			name = value.name,
			properties = value.properties,
			remove_software = own_remove_software and watching.called(own_remove_software, watching.nothing, watcher.began, function(result)
				local call = { does = "software_rows.Row.remove_software", on = on(), result = result } --: is(call, Row_remove_software)
				return call
			end) or nil,
		} --: is(wrapped, software_rows.Row)
		kept[1] = wrapped
		Row_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { software_rows.Row }, { software_rows.Row })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Row, { Watcher }, { watching.Kind(software_rows.Row, Row) })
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
		--: is(value, software_rows.Changes)
		local own = { rows = watching.list(kinds.Row(watcher)).note(value.rows), gone = value.gone } --: is(own, Changes)
		return own
	end
	--: is_function(note, { software_rows.Changes }, { Changes })
	local function unwrap(value)
		--: is(value, software_rows.Changes)
		return { rows = watching.list(kinds.Row(watcher)).unwrap(value.rows), gone = value.gone }
	end
	--: is_function(unwrap, { software_rows.Changes }, { software_rows.Changes })
	local function wrap(value)
		--: is(value, software_rows.Changes)
		return {
			rows = watching.list(kinds.Row(watcher)).wrap(value.rows),
			gone = value.gone,
		}
	end
	--: is_function(wrap, { software_rows.Changes }, { software_rows.Changes })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Changes, { Watcher }, { watching.Kind(software_rows.Changes, Changes) })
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
		--: is(value, software_rows.Listing)
		return Listing_originals[value] or value
	end
	--: is_function(unwrap, { software_rows.Listing }, { software_rows.Listing })
	local function wrap(value)
		--: is(value, software_rows.Listing)
		local own_list = value.list
		local own_find_one = value.find_one
		local own_follow_changes = value.follow_changes
		local kept = {} --: is(kept, List(software_rows.Listing))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.listed(own_list, kinds.Row(watcher), watcher.began, function(part, result)
				local call = { does = "software_rows.Listing.list", on = on(), part = part, result = result } --: is(call, Listing_list)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Row(watcher)), watcher.began, function(result)
				local call = { does = "software_rows.Listing.find_one", on = on(), given = given_noted, result = result } --: is(call, Listing_find_one)
				return call
			end)(told)
		end,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, kinds.Changes(watcher), watcher.began, function(heard)
				local call = { does = "software_rows.Listing.follow_changes", on = on(), heard = heard } --: is(call, Listing_follow_changes)
				return call
			end) or nil,
		} --: is(wrapped, software_rows.Listing)
		kept[1] = wrapped
		Listing_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { software_rows.Listing }, { software_rows.Listing })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Listing, { Watcher }, { watching.Kind(software_rows.Listing, software_rows.Listing) })
function texts.Listing(_)
	--: is(_, software_rows.Listing)
	return "Listing"
end
function walks.Listing(value, visitor)
	--: is(value, software_rows.Listing)
	--: is(visitor, Visitor)
	local take = visitor.Listing
	if take then take(value) end
end

function M.Row(value, watcher)
	--: is(value, software_rows.Row)
	--: is(watcher, Watcher)
	return kinds.Row(watcher).wrap(value)
end
--: is_function(M.Row, { software_rows.Row, Watcher }, { software_rows.Row })

function M.Listing(value, watcher)
	--: is(value, software_rows.Listing)
	--: is(watcher, Watcher)
	return kinds.Listing(watcher).wrap(value)
end
--: is_function(M.Listing, { software_rows.Listing, Watcher }, { software_rows.Listing })

function M.whole_Row(value)
	--: is(value, Row)
	return Row_whole[value]
end
--: is_function(M.whole_Row, { Row }, { Optional(software_rows.Row) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "software_rows.Row.remove_software" then
		walks.Row(call.on, visitor)
	elseif call.does == "software_rows.Listing.list" then
		walks.Listing(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Row))(call.result, visitor)
	elseif call.does == "software_rows.Listing.find_one" then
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
	elseif call.does == "software_rows.Row.remove_software" then
		return texts.Row(call.on) .. ": remove_software()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "software_rows.Listing.list" then
		return texts.Listing(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Row))(call.result)
	elseif call.does == "software_rows.Listing.find_one" then
		return texts.Listing(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Row))(call.result)
	else
		return texts.Listing(call.on) .. ": follow_changes()" .. watching.heard_text(texts.Changes)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
