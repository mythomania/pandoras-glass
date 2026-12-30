-- From lua/processes/program_rows.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local program_rows = require("processes.program_rows")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "d71e9978"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Row_of = weak.create() --: is(Row_of, weak.WeakTable(carried.Entry, program_rows.Row))
local Row_at = weak.create() --: is(Row_at, weak.WeakTable(program_rows.Row, String))
local Listing_of = weak.create() --: is(Listing_of, weak.WeakTable(carried.Entry, program_rows.Listing))
local Listing_at = weak.create() --: is(Listing_at, weak.WeakTable(program_rows.Listing, String))

function M.Row(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(program_rows.Row))
	local function write(value, way)
		--: is(value, program_rows.Row)
		--: is(way, String)
		--: returns(String)
		local at = Row_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_pause = value.pause
		if own_pause then
			calls["pause"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_pause, carried.no_value, own_way, hear)
			end }
		end
		local own_go_on = value.go_on
		if own_go_on then
			calls["go_on"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_go_on, carried.no_value, own_way, hear)
			end }
		end
		local own_ask_to_end = value.ask_to_end
		calls["ask_to_end"] = { side_effects = "can repeat", call = function(_, own_way, hear)
			return carried.give(own_ask_to_end, carried.no_value, own_way, hear)
		end }
		local own_end_now = value.end_now
		calls["end_now"] = { side_effects = "can repeat", destroys = true, call = function(_, own_way, hear)
			return carried.give(own_end_now, carried.no_value, own_way, hear)
		end }
		local entry = side.register_object(way, "processes.program_rows.Row", carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("properties", carried.list(property_codec.Property(side), side).write(value.properties, way .. "/properties")) }), calls)
		Row_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(program_rows.Row)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and Row_of.get(entry) or values.wrong("Row")
		end
		local can = carried.names(f.can)
		local own = {
			key = carried.text.read(f.key),
			name = carried.text.read(f.name),
			properties = carried.list(property_codec.Property(side), side).read(f.properties),
			pause = can["pause"] and function(told) return carried.ask(side, at, "pause", "can repeat", nil, carried.no_value, told) end or nil,
			go_on = can["go_on"] and function(told) return carried.ask(side, at, "go_on", "can repeat", nil, carried.no_value, told) end or nil,
			ask_to_end = function(told) return carried.ask(side, at, "ask_to_end", "can repeat", nil, carried.no_value, told) end,
			end_now = function(told) return carried.ask(side, at, "end_now", "can repeat", nil, carried.no_value, told) end,
		} --: is(own, program_rows.Row)
		Row_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, program_rows.Row)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Changes(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(program_rows.Changes))
	local function write(value, way)
		--: is(value, program_rows.Changes)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("rows", carried.list(M.Row(side), side).write(value.rows, way .. "/rows")), carried.field("gone", carried.list(carried.text, side).write(value.gone, way .. "/gone")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(program_rows.Changes)
		local f = values.fields(value)
		return { rows = carried.list(M.Row(side), side).read(f.rows), gone = carried.list(carried.text, side).read(f.gone) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Listing(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(program_rows.Listing))
	local function write(value, way)
		--: is(value, program_rows.Listing)
		--: is(way, String)
		--: returns(String)
		local at = Listing_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list = value.list
		calls["list"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, own_way, hear)
			return carried.give(own_list, carried.list_page(M.Row(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_find_one(own_given, told) end, carried.optional(M.Row(side)), own_way, hear)
		end }
		local own_follow_changes = value.follow_changes
		if own_follow_changes then
			calls["follow_changes"] = { side_effects = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow_changes, M.Changes(side), own_way, hear) end }
		end
		local entry = side.register_object(way, "processes.program_rows.Listing", carried.join({  }), calls)
		Listing_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(program_rows.Listing)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and Listing_of.get(entry) or values.wrong("Listing")
		end
		local can = carried.names(f.can)
		local own = {
			list = function(told) return carried.ask(side, at, "list", "reads", nil, carried.list_page(M.Row(side), side), told) end,
			find_one = function(given, told) return carried.ask(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Row(side)), told) end,
			follow_changes = can["follow_changes"] and side.follow and function(follower) return carried.follow(side, at, "follow_changes", M.Changes(side), follower) end or nil,
		} --: is(own, program_rows.Listing)
		Listing_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
