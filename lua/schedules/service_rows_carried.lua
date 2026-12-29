-- From lua/schedules/service_rows.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local service_rows = require("schedules.service_rows")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local property_carried = require("finding.property_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "c9672a7d"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Row_of = weak.create() --: is(Row_of, weak.Weak(carried.Entry, service_rows.Row))
local Row_at = weak.create() --: is(Row_at, weak.Weak(service_rows.Row, String))
local Listing_of = weak.create() --: is(Listing_of, weak.Weak(carried.Entry, service_rows.Listing))
local Listing_at = weak.create() --: is(Listing_at, weak.Weak(service_rows.Listing, String))

function M.Row(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, service_rows.Row)
		--: is(way, String)
		local at = Row_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_start_service = value.start_service
		if own_start_service then
			calls["start_service"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_start_service, carried.nothing, own_way, hear)
			end }
		end
		local own_stop_service = value.stop_service
		if own_stop_service then
			calls["stop_service"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_stop_service, carried.nothing, own_way, hear)
			end }
		end
		local own_restart_service = value.restart_service
		if own_restart_service then
			calls["restart_service"] = { does = "changes", call = function(_, own_way, hear)
				return carried.give(own_restart_service, carried.nothing, own_way, hear)
			end }
		end
		local own_enable_service = value.enable_service
		if own_enable_service then
			calls["enable_service"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_enable_service, carried.nothing, own_way, hear)
			end }
		end
		local own_disable_service = value.disable_service
		if own_disable_service then
			calls["disable_service"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_disable_service, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "schedules.service_rows.Row", carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("properties", carried.list(property_carried.Property(side), side).write(value.properties, way .. "/properties")) }), calls)
		Row_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { service_rows.Row, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Row_of.get(entry) or values.wrong("Row")
		end
		local can = carried.names(f.can)
		local own = {
			key = carried.text.read(f.key),
			name = carried.text.read(f.name),
			properties = carried.list(property_carried.Property(side), side).read(f.properties),
			start_service = can["start_service"] and function(told) return carried.ask(side, at, "start_service", "can repeat", nil, carried.nothing, told) end or nil,
			stop_service = can["stop_service"] and function(told) return carried.ask(side, at, "stop_service", "can repeat", nil, carried.nothing, told) end or nil,
			restart_service = can["restart_service"] and function(told) return carried.ask(side, at, "restart_service", "changes", nil, carried.nothing, told) end or nil,
			enable_service = can["enable_service"] and function(told) return carried.ask(side, at, "enable_service", "can repeat", nil, carried.nothing, told) end or nil,
			disable_service = can["disable_service"] and function(told) return carried.ask(side, at, "disable_service", "can repeat", nil, carried.nothing, told) end or nil,
		} --: is(own, service_rows.Row)
		Row_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { service_rows.Row })
	local function key(value)
		--: is(value, service_rows.Row)
		return value.key
	end
	--: is_function(key, { service_rows.Row }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Row, { carried.Side }, { carried.Carried(service_rows.Row) })

function M.Changes(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, service_rows.Changes)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("rows", carried.list(M.Row(side), side).write(value.rows, way .. "/rows")), carried.field("gone", carried.list(carried.text, side).write(value.gone, way .. "/gone")) }) .. "}"
	end
	--: is_function(write, { service_rows.Changes, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { rows = carried.list(M.Row(side), side).read(f.rows), gone = carried.list(carried.text, side).read(f.gone) }
	end
	--: is_function(read, { Optional(json.Json) }, { service_rows.Changes })
	local function key() return nil end
	--: is_function(key, { service_rows.Changes }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Changes, { carried.Side }, { carried.Carried(service_rows.Changes) })

function M.Listing(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, service_rows.Listing)
		--: is(way, String)
		local at = Listing_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list = value.list
		calls["list"] = { does = "reads", one = "find_one", call = function(_, own_way, hear)
			return carried.give(own_list, carried.part(M.Row(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_find_one(own_given, told) end, carried.optional(M.Row(side)), own_way, hear)
		end }
		local own_follow_changes = value.follow_changes
		if own_follow_changes then
			calls["follow_changes"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow_changes, M.Changes(side), own_way, hear) end }
		end
		local entry = side.add(way, "schedules.service_rows.Listing", carried.join({  }), calls)
		Listing_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { service_rows.Listing, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Listing_of.get(entry) or values.wrong("Listing")
		end
		local can = carried.names(f.can)
		local own = {
			list = function(told) return carried.ask(side, at, "list", "reads", nil, carried.part(M.Row(side), side), told) end,
			find_one = function(given, told) return carried.ask(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Row(side)), told) end,
			follow_changes = can["follow_changes"] and side.follow and function(follower) return carried.follow(side, at, "follow_changes", M.Changes(side), follower) end or nil,
		} --: is(own, service_rows.Listing)
		Listing_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { service_rows.Listing })
	local function key() return nil end
	--: is_function(key, { service_rows.Listing }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Listing, { carried.Side }, { carried.Carried(service_rows.Listing) })

return M
