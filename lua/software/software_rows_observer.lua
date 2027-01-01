-- From lua/software/software_rows.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local software_rows = require("software.software_rows")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")

--: Place = OneOf("TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: Row = { key = String, name = String, properties = List(property_observer.Property) }
--: Changes = { changed_rows = List(Row), removed_keys = List(String) }
--: Listing_list = { does = "software_rows.Listing.list", on = software_rows.Listing, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Row))) }
--: Listing_find_row_by_key = { does = "software_rows.Listing.find_row_by_key", on = software_rows.Listing, given = String, result = Optional(results.Result(Optional(Row))) }
--: Listing_subscribe_to_changes = { does = "software_rows.Listing.subscribe_to_changes", on = software_rows.Listing, heard = Optional(call_observer.SubscriptionEvent(Changes)) }
--: Call = OneOf(Listing_list, Listing_find_row_by_key, Listing_subscribe_to_changes, property_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Listing = Optional(Function({ software_rows.Listing }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Listing_originals = weak_map() --: is(Listing_originals, Map(software_rows.Listing, software_rows.Listing))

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
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Property, property_observer.Property))
	return property_observer.kinds.Property(property_watcher(watcher))
end

function kinds.Row(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(software_rows.Row, Row))
	local function create_observed_value(value)
		--: is(value, software_rows.Row)
		--: returns(Row)
		local own = { key = value.key, name = value.name, properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties) } --: is(own, Row)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Row(value)
	--: is(value, Row)
	--: returns(String)
	return call_observer.format_record("Row", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end

function kinds.Changes(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(software_rows.Changes, Changes))
	local function create_observed_value(value)
		--: is(value, software_rows.Changes)
		--: returns(Changes)
		local own = { changed_rows = call_observer.create_list_wrapper(kinds.Row(watcher)).create_observed_value(value.changed_rows), removed_keys = value.removed_keys } --: is(own, Changes)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Changes(value)
	--: is(value, Changes)
	--: returns(String)
	return call_observer.format_record("Changes", call_observer.format_field("changed_rows", call_observer.create_list_formatter(texts.Row)(value.changed_rows)) .. call_observer.format_field("removed_keys", call_observer.create_list_formatter(call_observer.quote_text)(value.removed_keys)))
end

function kinds.Listing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(software_rows.Listing, software_rows.Listing))
	local function unwrap(value)
		--: is(value, software_rows.Listing)
		--: returns(software_rows.Listing)
		return Listing_originals[value] or value
	end
	local function wrap(value)
		--: is(value, software_rows.Listing)
		--: returns(software_rows.Listing)
		local own_list = value.list
		local own_find_row_by_key = value.find_row_by_key
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(software_rows.Listing))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_list_function(own_list, kinds.Row(watcher), watcher.began, function(part, result)
				local call = { does = "software_rows.Listing.list", on = on(), part = part, result = result } --: is(call, Listing_list)
				return call
			end, 1),
			find_row_by_key = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_row_by_key(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Row(watcher)), watcher.began, function(result)
				local call = { does = "software_rows.Listing.find_row_by_key", on = on(), given = given_noted, result = result } --: is(call, Listing_find_row_by_key)
				return call
			end)(told)
		end,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, kinds.Changes(watcher), watcher.began, function(heard)
				local call = { does = "software_rows.Listing.subscribe_to_changes", on = on(), heard = heard } --: is(call, Listing_subscribe_to_changes)
				return call
			end) or nil,
		} --: is(wrapped, software_rows.Listing)
		kept[1] = wrapped
		Listing_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Listing(_)
	--: is(_, software_rows.Listing)
	--: returns(String)
	return "Listing"
end
function walks.Listing(value, visitor)
	--: is(value, software_rows.Listing)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Listing
	if take then take(value) end
end

function M.Listing(value, watcher)
	--: is(value, software_rows.Listing)
	--: is(watcher, Watcher)
	--: returns(software_rows.Listing)
	return kinds.Listing(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "software_rows.Listing.list" then
		walks.Listing(call.on, visitor)
	elseif call.does == "software_rows.Listing.find_row_by_key" then
		walks.Listing(call.on, visitor)
	else
		walks.Listing(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "software_rows.Listing.list" then
		return texts.Listing(call.on) .. ": list(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Row))(call.result)
	elseif call.does == "software_rows.Listing.find_row_by_key" then
		return texts.Listing(call.on) .. ": find_row_by_key(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Row))(call.result)
	else
		return texts.Listing(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.Changes)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
