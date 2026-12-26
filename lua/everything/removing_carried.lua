-- From lua/everything/removing.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local removing = require("everything.removing")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local folder_carried = require("folders.folder_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "1e3b887b"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Removing_of = weak.create() --: is(Removing_of, weak.Weak(carried.Entry, removing.Removing))
local Removing_at = weak.create() --: is(Removing_at, weak.Weak(removing.Removing, String))

function M.What(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, removing.What)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("folder", folder_carried.Folder(side).write(value.folder, way .. "/folder")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")) }) .. "}"
	end
	--: is_function(write, { removing.What, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { folder = folder_carried.Folder(side).read(f.folder), name = carried.text.read(f.name), told_by = carried.text.read(f.told_by) }
	end
	--: is_function(read, { Optional(json.Json) }, { removing.What })
	local function key() return nil end
	--: is_function(key, { removing.What }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.What, { carried.Side }, { carried.Carried(removing.What) })

function M.Put(_)
	local function write(value, way)
		--: is(value, removing.Put)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	--: is_function(write, { removing.Put, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name) }
	end
	--: is_function(read, { Optional(json.Json) }, { removing.Put })
	local function key() return nil end
	--: is_function(key, { removing.Put }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Put, { carried.Side }, { carried.Carried(removing.Put) })

function M.Removing(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, removing.Removing)
		--: is(way, String)
		local at = Removing_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_put = value.put
		calls["put"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_put(own_given, told) end, M.Put(side), own_way, hear)
		end }
		local entry = side.add(way, "everything.removing.Removing", carried.join({  }), calls)
		Removing_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { removing.Removing, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Removing_of.get(entry) or values.wrong("Removing")
		end
		local own = {
			put = function(given, told) return carried.ask(side, at, "put", "changes", M.What(side).write(given, ""), M.Put(side), told) end,
		} --: is(own, removing.Removing)
		Removing_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { removing.Removing })
	local function key() return nil end
	--: is_function(key, { removing.Removing }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Removing, { carried.Side }, { carried.Carried(removing.Removing) })

return M
