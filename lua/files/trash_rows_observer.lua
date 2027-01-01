-- From lua/files/trash_rows.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local trash_rows = require("files.trash_rows")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")

--: Place = OneOf("TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: TrashRow = { key = String, name = String, properties = List(property_observer.Property) }
--: TrashRowChanges = { changed_rows = List(TrashRow), removed_keys = List(String) }
--: TrashListing_list = { does = "trash_rows.TrashListing.list", on = trash_rows.TrashListing, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(TrashRow))) }
--: TrashListing_find_row_by_key = { does = "trash_rows.TrashListing.find_row_by_key", on = trash_rows.TrashListing, given = String, result = Optional(results.Result(Optional(TrashRow))) }
--: TrashListing_subscribe_to_changes = { does = "trash_rows.TrashListing.subscribe_to_changes", on = trash_rows.TrashListing, heard = Optional(call_observer.SubscriptionEvent(TrashRowChanges)) }
--: Call = OneOf(TrashListing_list, TrashListing_find_row_by_key, TrashListing_subscribe_to_changes, property_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { TrashListing = Optional(Function({ trash_rows.TrashListing }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local TrashListing_originals = weak_map() --: is(TrashListing_originals, Map(trash_rows.TrashListing, trash_rows.TrashListing))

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

function kinds.TrashRow(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(trash_rows.TrashRow, TrashRow))
	local function create_observed_value(value)
		--: is(value, trash_rows.TrashRow)
		--: returns(TrashRow)
		local own = { key = value.key, name = value.name, properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties) } --: is(own, TrashRow)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TrashRow(value)
	--: is(value, TrashRow)
	--: returns(String)
	return call_observer.format_record("TrashRow", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end

function kinds.TrashRowChanges(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(trash_rows.TrashRowChanges, TrashRowChanges))
	local function create_observed_value(value)
		--: is(value, trash_rows.TrashRowChanges)
		--: returns(TrashRowChanges)
		local own = { changed_rows = call_observer.create_list_wrapper(kinds.TrashRow(watcher)).create_observed_value(value.changed_rows), removed_keys = value.removed_keys } --: is(own, TrashRowChanges)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TrashRowChanges(value)
	--: is(value, TrashRowChanges)
	--: returns(String)
	return call_observer.format_record("TrashRowChanges", call_observer.format_field("changed_rows", call_observer.create_list_formatter(texts.TrashRow)(value.changed_rows)) .. call_observer.format_field("removed_keys", call_observer.create_list_formatter(call_observer.quote_text)(value.removed_keys)))
end

function kinds.TrashListing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(trash_rows.TrashListing, trash_rows.TrashListing))
	local function unwrap(value)
		--: is(value, trash_rows.TrashListing)
		--: returns(trash_rows.TrashListing)
		return TrashListing_originals[value] or value
	end
	local function wrap(value)
		--: is(value, trash_rows.TrashListing)
		--: returns(trash_rows.TrashListing)
		local own_list = value.list
		local own_find_row_by_key = value.find_row_by_key
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(trash_rows.TrashListing))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_list_function(own_list, kinds.TrashRow(watcher), watcher.began, function(part, result)
				local call = { does = "trash_rows.TrashListing.list", on = on(), part = part, result = result } --: is(call, TrashListing_list)
				return call
			end, 1),
			find_row_by_key = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_row_by_key(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.TrashRow(watcher)), watcher.began, function(result)
				local call = { does = "trash_rows.TrashListing.find_row_by_key", on = on(), given = given_noted, result = result } --: is(call, TrashListing_find_row_by_key)
				return call
			end)(told)
		end,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, kinds.TrashRowChanges(watcher), watcher.began, function(heard)
				local call = { does = "trash_rows.TrashListing.subscribe_to_changes", on = on(), heard = heard } --: is(call, TrashListing_subscribe_to_changes)
				return call
			end) or nil,
		} --: is(wrapped, trash_rows.TrashListing)
		kept[1] = wrapped
		TrashListing_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.TrashListing(_)
	--: is(_, trash_rows.TrashListing)
	--: returns(String)
	return "TrashListing"
end
function walks.TrashListing(value, visitor)
	--: is(value, trash_rows.TrashListing)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.TrashListing
	if take then take(value) end
end

function M.TrashListing(value, watcher)
	--: is(value, trash_rows.TrashListing)
	--: is(watcher, Watcher)
	--: returns(trash_rows.TrashListing)
	return kinds.TrashListing(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "trash_rows.TrashListing.list" then
		walks.TrashListing(call.on, visitor)
	elseif call.does == "trash_rows.TrashListing.find_row_by_key" then
		walks.TrashListing(call.on, visitor)
	else
		walks.TrashListing(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "trash_rows.TrashListing.list" then
		return texts.TrashListing(call.on) .. ": list(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.TrashRow))(call.result)
	elseif call.does == "trash_rows.TrashListing.find_row_by_key" then
		return texts.TrashListing(call.on) .. ": find_row_by_key(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.TrashRow))(call.result)
	else
		return texts.TrashListing(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.TrashRowChanges)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
