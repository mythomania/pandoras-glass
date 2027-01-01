-- From lua/processes/program_rows.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local program_rows = require("processes.program_rows")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")

--: Place = OneOf("TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: Row = { key = String, name = String, properties = List(property_observer.Property), pause = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), go_on = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), ask_to_end = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }), end_now = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: Changes = { changed_rows = List(Row), removed_keys = List(String) }
--: Row_pause = { does = "program_rows.Row.pause", on = Row, result = Optional(results.Result(results.NoValue)) }
--: Row_go_on = { does = "program_rows.Row.go_on", on = Row, result = Optional(results.Result(results.NoValue)) }
--: Row_ask_to_end = { does = "program_rows.Row.ask_to_end", on = Row, result = Optional(results.Result(results.NoValue)) }
--: Row_end_now = { does = "program_rows.Row.end_now", on = Row, result = Optional(results.Result(results.NoValue)) }
--: Listing_list = { does = "program_rows.Listing.list", on = program_rows.Listing, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Row))) }
--: Listing_find_row_by_key = { does = "program_rows.Listing.find_row_by_key", on = program_rows.Listing, given = String, result = Optional(results.Result(Optional(Row))) }
--: Listing_subscribe_to_changes = { does = "program_rows.Listing.subscribe_to_changes", on = program_rows.Listing, heard = Optional(call_observer.SubscriptionEvent(Changes)) }
--: Call = OneOf(Row_pause, Row_go_on, Row_ask_to_end, Row_end_now, Listing_list, Listing_find_row_by_key, Listing_subscribe_to_changes, property_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Row = Optional(Function({ Row }, {})), Listing = Optional(Function({ program_rows.Listing }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Row_originals = weak_map() --: is(Row_originals, Map(program_rows.Row, program_rows.Row))
local Listing_originals = weak_map() --: is(Listing_originals, Map(program_rows.Listing, program_rows.Listing))
local Row_whole = weak_map() --: is(Row_whole, Map(Row, program_rows.Row))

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
	--: returns(call_observer.ValueWrapper(program_rows.Row, Row))
	local function create_observed_value(value)
		--: is(value, program_rows.Row)
		--: returns(Row)
		local own = { key = value.key, name = value.name, properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties), pause = value.pause, go_on = value.go_on, ask_to_end = value.ask_to_end, end_now = value.end_now } --: is(own, Row)
		if keeps(watcher, "TextProperty.text") then Row_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, program_rows.Row)
		--: returns(program_rows.Row)
		return Row_originals[value] or value
	end
	local function wrap(value)
		--: is(value, program_rows.Row)
		--: returns(program_rows.Row)
		local own_pause = value.pause
		local own_go_on = value.go_on
		local own_ask_to_end = value.ask_to_end
		local own_end_now = value.end_now
		local kept = {} --: is(kept, List(program_rows.Row))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			name = value.name,
			properties = value.properties,
			pause = own_pause and call_observer.wrap_async_function(own_pause, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "program_rows.Row.pause", on = on(), result = result } --: is(call, Row_pause)
				return call
			end) or nil,
			go_on = own_go_on and call_observer.wrap_async_function(own_go_on, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "program_rows.Row.go_on", on = on(), result = result } --: is(call, Row_go_on)
				return call
			end) or nil,
			ask_to_end = call_observer.wrap_async_function(own_ask_to_end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "program_rows.Row.ask_to_end", on = on(), result = result } --: is(call, Row_ask_to_end)
				return call
			end),
			end_now = call_observer.wrap_async_function(own_end_now, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "program_rows.Row.end_now", on = on(), result = result } --: is(call, Row_end_now)
				return call
			end),
		} --: is(wrapped, program_rows.Row)
		kept[1] = wrapped
		Row_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Row(value)
	--: is(value, Row)
	--: returns(String)
	return call_observer.format_record("Row", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end
function walks.Row(value, visitor)
	--: is(value, Row)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Row
	if take then take(value) end
end

function kinds.Changes(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(program_rows.Changes, Changes))
	local function create_observed_value(value)
		--: is(value, program_rows.Changes)
		--: returns(Changes)
		local own = { changed_rows = call_observer.create_list_wrapper(kinds.Row(watcher)).create_observed_value(value.changed_rows), removed_keys = value.removed_keys } --: is(own, Changes)
		return own
	end
	local function unwrap(value)
		--: is(value, program_rows.Changes)
		--: returns(program_rows.Changes)
		return { changed_rows = call_observer.create_list_wrapper(kinds.Row(watcher)).unwrap(value.changed_rows), removed_keys = value.removed_keys }
	end
	local function wrap(value)
		--: is(value, program_rows.Changes)
		--: returns(program_rows.Changes)
		return {
			changed_rows = call_observer.create_list_wrapper(kinds.Row(watcher)).wrap(value.changed_rows),
			removed_keys = value.removed_keys,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Changes(value)
	--: is(value, Changes)
	--: returns(String)
	return call_observer.format_record("Changes", call_observer.format_field("changed_rows", call_observer.create_list_formatter(texts.Row)(value.changed_rows)) .. call_observer.format_field("removed_keys", call_observer.create_list_formatter(call_observer.quote_text)(value.removed_keys)))
end
function walks.Changes(value, visitor)
	--: is(value, Changes)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Row)(value.changed_rows, visitor)
end

function kinds.Listing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(program_rows.Listing, program_rows.Listing))
	local function unwrap(value)
		--: is(value, program_rows.Listing)
		--: returns(program_rows.Listing)
		return Listing_originals[value] or value
	end
	local function wrap(value)
		--: is(value, program_rows.Listing)
		--: returns(program_rows.Listing)
		local own_list = value.list
		local own_find_row_by_key = value.find_row_by_key
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(program_rows.Listing))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_list_function(own_list, kinds.Row(watcher), watcher.began, function(part, result)
				local call = { does = "program_rows.Listing.list", on = on(), part = part, result = result } --: is(call, Listing_list)
				return call
			end, 1),
			find_row_by_key = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_row_by_key(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Row(watcher)), watcher.began, function(result)
				local call = { does = "program_rows.Listing.find_row_by_key", on = on(), given = given_noted, result = result } --: is(call, Listing_find_row_by_key)
				return call
			end)(told)
		end,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, kinds.Changes(watcher), watcher.began, function(heard)
				local call = { does = "program_rows.Listing.subscribe_to_changes", on = on(), heard = heard } --: is(call, Listing_subscribe_to_changes)
				return call
			end) or nil,
		} --: is(wrapped, program_rows.Listing)
		kept[1] = wrapped
		Listing_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Listing(_)
	--: is(_, program_rows.Listing)
	--: returns(String)
	return "Listing"
end
function walks.Listing(value, visitor)
	--: is(value, program_rows.Listing)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Listing
	if take then take(value) end
end

function M.Row(value, watcher)
	--: is(value, program_rows.Row)
	--: is(watcher, Watcher)
	--: returns(program_rows.Row)
	return kinds.Row(watcher).wrap(value)
end

function M.Listing(value, watcher)
	--: is(value, program_rows.Listing)
	--: is(watcher, Watcher)
	--: returns(program_rows.Listing)
	return kinds.Listing(watcher).wrap(value)
end

function M.whole_Row(value)
	--: is(value, Row)
	--: returns(Optional(program_rows.Row))
	return Row_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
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
		call_observer.walk_result(call_observer.walk_list_page(walks.Row))(call.result, visitor)
	elseif call.does == "program_rows.Listing.find_row_by_key" then
		walks.Listing(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Row))(call.result, visitor)
	else
		walks.Listing(call.on, visitor)
		call_observer.walk_subscription_event(walks.Changes)(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "program_rows.Row.pause" then
		return texts.Row(call.on) .. ": pause()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "program_rows.Row.go_on" then
		return texts.Row(call.on) .. ": go_on()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "program_rows.Row.ask_to_end" then
		return texts.Row(call.on) .. ": ask_to_end()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "program_rows.Row.end_now" then
		return texts.Row(call.on) .. ": end_now()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "program_rows.Listing.list" then
		return texts.Listing(call.on) .. ": list(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Row))(call.result)
	elseif call.does == "program_rows.Listing.find_row_by_key" then
		return texts.Listing(call.on) .. ": find_row_by_key(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Row))(call.result)
	else
		return texts.Listing(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.Changes)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
