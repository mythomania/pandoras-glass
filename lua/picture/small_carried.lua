-- From lua/picture/small.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local small = require("picture.small")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "be555465"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Smalls_of = weak.create() --: is(Smalls_of, weak.Weak(carried.Entry, small.Smalls))
local Smalls_at = weak.create() --: is(Smalls_at, weak.Weak(small.Smalls, String))

function M.Wanted(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, small.Wanted)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")) }) .. "}"
	end
	--: is_function(write, { small.Wanted, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), width = carried.number.read(f.width), height = carried.number.read(f.height) }
	end
	--: is_function(read, { Optional(json.Json) }, { small.Wanted })
	local function key() return nil end
	--: is_function(key, { small.Wanted }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Wanted, { carried.Side }, { carried.Carried(small.Wanted) })

function M.Smalls(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, small.Smalls)
		--: is(way, String)
		local at = Smalls_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Wanted(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.add(way, "picture.small.Smalls", carried.join({  }), calls)
		Smalls_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { small.Smalls, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Smalls_of.get(entry) or values.wrong("Smalls")
		end
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", M.Wanted(side).write(given, ""), carried.content, told) end,
		} --: is(own, small.Smalls)
		Smalls_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { small.Smalls })
	local function key() return nil end
	--: is_function(key, { small.Smalls }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Smalls, { carried.Side }, { carried.Carried(small.Smalls) })

return M
