-- From lua/pdog/resource_opener.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local resource_opener = require("pdog.resource_opener")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local folder_codec = require("folders.folder_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "8924632d"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Opener_of = weak.create() --: is(Opener_of, weak.WeakTable(carried.RegisteredObject, resource_opener.Opener))
local Opener_at = weak.create() --: is(Opener_at, weak.WeakTable(resource_opener.Opener, String))

function M.Where(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(resource_opener.Where))
	local function write(value, way)
		--: is(value, resource_opener.Where)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("path", carried.text.write(value.path, way .. "/path")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Where)
		local f = values.expect_fields(value)
		return { path = carried.text.read(f.path) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Inside(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(resource_opener.Inside))
	local function write(value, way)
		--: is(value, resource_opener.Inside)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("path", carried.text.write(value.path, way .. "/path")), carried.serialize_field("within", carried.list(carried.text, side).write(value.within, way .. "/within")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Inside)
		local f = values.expect_fields(value)
		return { path = carried.text.read(f.path), within = carried.list(carried.text, side).read(f.within) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Place(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(resource_opener.Place))
	local function write(value, way)
		--: is(value, resource_opener.Place)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("address", carried.text.write(value.address, way .. "/address")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Place)
		local f = values.expect_fields(value)
		return { address = carried.text.read(f.address) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Opener(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(resource_opener.Opener))
	local function write(value, way)
		--: is(value, resource_opener.Opener)
		--: is(way, String)
		--: returns(String)
		local at = Opener_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_open_folder = value.open_folder
		calls["open_folder"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Where(side).read(given)
			return carried.serve_call(function(told) return own_open_folder(own_given, told) end, folder_codec.Folder(side), own_way, hear)
		end }
		local own_open_inside = value.open_inside
		calls["open_inside"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Inside(side).read(given)
			return carried.serve_call(function(told) return own_open_inside(own_given, told) end, folder_codec.Folder(side), own_way, hear)
		end }
		local own_open_place = value.open_place
		calls["open_place"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.serve_call(function(told) return own_open_place(own_given, told) end, folder_codec.Folder(side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.resource_opener.Opener", carried.join_fields({  }), calls)
		Opener_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Opener)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Opener_of.get(entry) or values.reject("Opener")
		end
		local own = {
			open_folder = function(given, told) return carried.call_remote_method(side, at, "open_folder", "reads", M.Where(side).write(given, ""), folder_codec.Folder(side), told) end,
			open_inside = function(given, told) return carried.call_remote_method(side, at, "open_inside", "reads", M.Inside(side).write(given, ""), folder_codec.Folder(side), told) end,
			open_place = function(given, told) return carried.call_remote_method(side, at, "open_place", "reads", M.Place(side).write(given, ""), folder_codec.Folder(side), told) end,
		} --: is(own, resource_opener.Opener)
		Opener_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
