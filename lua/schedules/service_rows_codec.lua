-- From lua/schedules/service_rows.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local service_rows = require("schedules.service_rows")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "3652805a"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Row_of = weak.create() --: is(Row_of, weak.WeakTable(carried.RegisteredObject, service_rows.Row))
local Row_at = weak.create() --: is(Row_at, weak.WeakTable(service_rows.Row, String))
local Listing_of = weak.create() --: is(Listing_of, weak.WeakTable(carried.RegisteredObject, service_rows.Listing))
local Listing_at = weak.create() --: is(Listing_at, weak.WeakTable(service_rows.Listing, String))

function M.Row(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(service_rows.Row))
	local function write(value, way)
		--: is(value, service_rows.Row)
		--: is(way, String)
		--: returns(String)
		local at = Row_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_start_service = value.start_service
		if own_start_service then
			calls["start_service"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_start_service, carried.no_value, own_way, hear)
			end }
		end
		local own_stop_service = value.stop_service
		if own_stop_service then
			calls["stop_service"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_stop_service, carried.no_value, own_way, hear)
			end }
		end
		local own_restart_service = value.restart_service
		if own_restart_service then
			calls["restart_service"] = { side_effects = "changes", call = function(_, own_way, hear)
				return carried.serve_call(own_restart_service, carried.no_value, own_way, hear)
			end }
		end
		local own_enable_service = value.enable_service
		if own_enable_service then
			calls["enable_service"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_enable_service, carried.no_value, own_way, hear)
			end }
		end
		local own_disable_service = value.disable_service
		if own_disable_service then
			calls["disable_service"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_disable_service, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "schedules.service_rows.Row", carried.join_fields({ carried.serialize_field("key", carried.text.write(value.key, way .. "/key")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("properties", carried.list(property_codec.Property(side), side).write(value.properties, way .. "/properties")) }), calls)
		Row_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(service_rows.Row)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Row_of.get(entry) or values.reject("Row")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			key = carried.text.read(f.key),
			name = carried.text.read(f.name),
			properties = carried.list(property_codec.Property(side), side).read(f.properties),
			start_service = can["start_service"] and function(told) return carried.call_remote_method(side, at, "start_service", "can repeat", nil, carried.no_value, told) end or nil,
			stop_service = can["stop_service"] and function(told) return carried.call_remote_method(side, at, "stop_service", "can repeat", nil, carried.no_value, told) end or nil,
			restart_service = can["restart_service"] and function(told) return carried.call_remote_method(side, at, "restart_service", "changes", nil, carried.no_value, told) end or nil,
			enable_service = can["enable_service"] and function(told) return carried.call_remote_method(side, at, "enable_service", "can repeat", nil, carried.no_value, told) end or nil,
			disable_service = can["disable_service"] and function(told) return carried.call_remote_method(side, at, "disable_service", "can repeat", nil, carried.no_value, told) end or nil,
		} --: is(own, service_rows.Row)
		Row_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, service_rows.Row)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Changes(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(service_rows.Changes))
	local function write(value, way)
		--: is(value, service_rows.Changes)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("rows", carried.list(M.Row(side), side).write(value.rows, way .. "/rows")), carried.serialize_field("gone", carried.list(carried.text, side).write(value.gone, way .. "/gone")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(service_rows.Changes)
		local f = values.expect_fields(value)
		return { rows = carried.list(M.Row(side), side).read(f.rows), gone = carried.list(carried.text, side).read(f.gone) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Listing(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(service_rows.Listing))
	local function write(value, way)
		--: is(value, service_rows.Listing)
		--: is(way, String)
		--: returns(String)
		local at = Listing_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list = value.list
		calls["list"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, own_way, hear)
			return carried.serve_call(own_list, carried.list_page(M.Row(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.serve_call(function(told) return own_find_one(own_given, told) end, carried.optional(M.Row(side)), own_way, hear)
		end }
		local own_follow_changes = value.follow_changes
		if own_follow_changes then
			calls["follow_changes"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow_changes, M.Changes(side), own_way, hear) end }
		end
		local entry = side.register_object(way, "schedules.service_rows.Listing", carried.join_fields({  }), calls)
		Listing_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(service_rows.Listing)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Listing_of.get(entry) or values.reject("Listing")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			list = function(told) return carried.call_remote_method(side, at, "list", "reads", nil, carried.list_page(M.Row(side), side), told) end,
			find_one = function(given, told) return carried.call_remote_method(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Row(side)), told) end,
			follow_changes = can["follow_changes"] and side.subscribe_to_events and function(follower) return carried.subscribe_to_remote_events(side, at, "follow_changes", M.Changes(side), follower) end or nil,
		} --: is(own, service_rows.Listing)
		Listing_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
