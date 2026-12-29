-- From lua/everything/opener.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local opener = require("everything.opener")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local folder_carried = require("folders.folder_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "f1af6968"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Opener_of = weak.create() --: is(Opener_of, weak.Weak(carried.Entry, opener.Opener))
local Opener_at = weak.create() --: is(Opener_at, weak.Weak(opener.Opener, String))

function M.Where(_)
	local function write(value, way)
		--: is(value, opener.Where)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("path", carried.text.write(value.path, way .. "/path")) }) .. "}"
	end
	--: is_function(write, { opener.Where, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { path = carried.text.read(f.path) }
	end
	--: is_function(read, { Optional(json.Json) }, { opener.Where })
	local function key() return nil end
	--: is_function(key, { opener.Where }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Where, { carried.Side }, { carried.Carried(opener.Where) })

function M.Inside(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, opener.Inside)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("path", carried.text.write(value.path, way .. "/path")), carried.field("within", carried.list(carried.text, side).write(value.within, way .. "/within")) }) .. "}"
	end
	--: is_function(write, { opener.Inside, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { path = carried.text.read(f.path), within = carried.list(carried.text, side).read(f.within) }
	end
	--: is_function(read, { Optional(json.Json) }, { opener.Inside })
	local function key() return nil end
	--: is_function(key, { opener.Inside }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Inside, { carried.Side }, { carried.Carried(opener.Inside) })

function M.Place(_)
	local function write(value, way)
		--: is(value, opener.Place)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("address", carried.text.write(value.address, way .. "/address")) }) .. "}"
	end
	--: is_function(write, { opener.Place, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { address = carried.text.read(f.address) }
	end
	--: is_function(read, { Optional(json.Json) }, { opener.Place })
	local function key() return nil end
	--: is_function(key, { opener.Place }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Place, { carried.Side }, { carried.Carried(opener.Place) })

function M.Opener(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, opener.Opener)
		--: is(way, String)
		local at = Opener_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_open_folder = value.open_folder
		calls["open_folder"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Where(side).read(given)
			return carried.give(function(told) return own_open_folder(own_given, told) end, folder_carried.Folder(side), own_way, hear)
		end }
		local own_open_inside = value.open_inside
		calls["open_inside"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Inside(side).read(given)
			return carried.give(function(told) return own_open_inside(own_given, told) end, folder_carried.Folder(side), own_way, hear)
		end }
		local own_open_place = value.open_place
		calls["open_place"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Place(side).read(given)
			return carried.give(function(told) return own_open_place(own_given, told) end, folder_carried.Folder(side), own_way, hear)
		end }
		local entry = side.add(way, "everything.opener.Opener", carried.join({  }), calls)
		Opener_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { opener.Opener, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Opener_of.get(entry) or values.wrong("Opener")
		end
		local own = {
			open_folder = function(given, told) return carried.ask(side, at, "open_folder", "reads", M.Where(side).write(given, ""), folder_carried.Folder(side), told) end,
			open_inside = function(given, told) return carried.ask(side, at, "open_inside", "reads", M.Inside(side).write(given, ""), folder_carried.Folder(side), told) end,
			open_place = function(given, told) return carried.ask(side, at, "open_place", "reads", M.Place(side).write(given, ""), folder_carried.Folder(side), told) end,
		} --: is(own, opener.Opener)
		Opener_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { opener.Opener })
	local function key() return nil end
	--: is_function(key, { opener.Opener }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Opener, { carried.Side }, { carried.Carried(opener.Opener) })

return M
