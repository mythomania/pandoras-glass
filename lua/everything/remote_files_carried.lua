-- From lua/everything/remote_files.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local remote_files = require("everything.remote_files")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local folder_carried = require("folders.folder_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "2da9b4e5"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local RemoteFiles_of = weak.create() --: is(RemoteFiles_of, weak.Weak(carried.Entry, remote_files.RemoteFiles))
local RemoteFiles_at = weak.create() --: is(RemoteFiles_at, weak.Weak(remote_files.RemoteFiles, String))

function M.What(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, remote_files.What)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("folder", folder_carried.Folder(side).write(value.folder, way .. "/folder")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")) }) .. "}"
	end
	--: is_function(write, { remote_files.What, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { folder = folder_carried.Folder(side).read(f.folder), name = carried.text.read(f.name), told_by = carried.text.read(f.told_by) }
	end
	--: is_function(read, { Optional(json.Json) }, { remote_files.What })
	local function key() return nil end
	--: is_function(key, { remote_files.What }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.What, { carried.Side }, { carried.Carried(remote_files.What) })

function M.Put(_)
	local function write(value, way)
		--: is(value, remote_files.Put)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	--: is_function(write, { remote_files.Put, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name) }
	end
	--: is_function(read, { Optional(json.Json) }, { remote_files.Put })
	local function key() return nil end
	--: is_function(key, { remote_files.Put }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Put, { carried.Side }, { carried.Carried(remote_files.Put) })

function M.ToCopy(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, remote_files.ToCopy)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("folder", folder_carried.Folder(side).write(value.folder, way .. "/folder")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")), carried.field("to", folder_carried.Folder(side).write(value.to, way .. "/to")), carried.field("to_name", carried.text.write(value.to_name, way .. "/to_name")) }) .. "}"
	end
	--: is_function(write, { remote_files.ToCopy, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { folder = folder_carried.Folder(side).read(f.folder), name = carried.text.read(f.name), told_by = carried.text.read(f.told_by), to = folder_carried.Folder(side).read(f.to), to_name = carried.text.read(f.to_name) }
	end
	--: is_function(read, { Optional(json.Json) }, { remote_files.ToCopy })
	local function key() return nil end
	--: is_function(key, { remote_files.ToCopy }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ToCopy, { carried.Side }, { carried.Carried(remote_files.ToCopy) })

function M.Copied(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, remote_files.Copied)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("losses", carried.list(carried.loss, side).write(value.losses, way .. "/losses")) }) .. "}"
	end
	--: is_function(write, { remote_files.Copied, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { losses = carried.list(carried.loss, side).read(f.losses) }
	end
	--: is_function(read, { Optional(json.Json) }, { remote_files.Copied })
	local function key() return nil end
	--: is_function(key, { remote_files.Copied }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Copied, { carried.Side }, { carried.Carried(remote_files.Copied) })

function M.RemoteFiles(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, remote_files.RemoteFiles)
		--: is(way, String)
		local at = RemoteFiles_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_put_in_trash = value.put_in_trash
		calls["put_in_trash"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_put_in_trash(own_given, told) end, M.Put(side), own_way, hear)
		end }
		local own_copy = value.copy
		calls["copy"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.ToCopy(side).read(given)
			return carried.give(function(told) return own_copy(own_given, told) end, M.Copied(side), own_way, hear)
		end }
		local entry = side.add(way, "everything.remote_files.RemoteFiles", carried.join({  }), calls)
		RemoteFiles_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { remote_files.RemoteFiles, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and RemoteFiles_of.get(entry) or values.wrong("RemoteFiles")
		end
		local own = {
			put_in_trash = function(given, told) return carried.ask(side, at, "put_in_trash", "changes", M.What(side).write(given, ""), M.Put(side), told) end,
			copy = function(given, told) return carried.ask(side, at, "copy", "changes", M.ToCopy(side).write(given, ""), M.Copied(side), told) end,
		} --: is(own, remote_files.RemoteFiles)
		RemoteFiles_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { remote_files.RemoteFiles })
	local function key() return nil end
	--: is_function(key, { remote_files.RemoteFiles }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.RemoteFiles, { carried.Side }, { carried.Carried(remote_files.RemoteFiles) })

return M
