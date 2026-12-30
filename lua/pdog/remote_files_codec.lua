-- From lua/pdog/remote_files.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local remote_files = require("pdog.remote_files")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local folder_codec = require("folders.folder_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "458da75b"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local RemoteFiles_of = weak.create() --: is(RemoteFiles_of, weak.WeakTable(carried.Entry, remote_files.RemoteFiles))
local RemoteFiles_at = weak.create() --: is(RemoteFiles_at, weak.WeakTable(remote_files.RemoteFiles, String))

function M.What(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_files.What))
	local function write(value, way)
		--: is(value, remote_files.What)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("folder", folder_codec.Folder(side).write(value.folder, way .. "/folder")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("entity_tag", carried.text.write(value.entity_tag, way .. "/entity_tag")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.What)
		local f = values.fields(value)
		return { folder = folder_codec.Folder(side).read(f.folder), name = carried.text.read(f.name), entity_tag = carried.text.read(f.entity_tag) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Put(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_files.Put))
	local function write(value, way)
		--: is(value, remote_files.Put)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.Put)
		local f = values.fields(value)
		return { name = carried.text.read(f.name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ToCopy(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_files.ToCopy))
	local function write(value, way)
		--: is(value, remote_files.ToCopy)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("folder", folder_codec.Folder(side).write(value.folder, way .. "/folder")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("entity_tag", carried.text.write(value.entity_tag, way .. "/entity_tag")), carried.field("to", folder_codec.Folder(side).write(value.to, way .. "/to")), carried.field("to_name", carried.text.write(value.to_name, way .. "/to_name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.ToCopy)
		local f = values.fields(value)
		return { folder = folder_codec.Folder(side).read(f.folder), name = carried.text.read(f.name), entity_tag = carried.text.read(f.entity_tag), to = folder_codec.Folder(side).read(f.to), to_name = carried.text.read(f.to_name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Copied(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_files.Copied))
	local function write(value, way)
		--: is(value, remote_files.Copied)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("losses", carried.list(carried.loss, side).write(value.losses, way .. "/losses")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.Copied)
		local f = values.fields(value)
		return { losses = carried.list(carried.loss, side).read(f.losses) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.RemoteFiles(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_files.RemoteFiles))
	local function write(value, way)
		--: is(value, remote_files.RemoteFiles)
		--: is(way, String)
		--: returns(String)
		local at = RemoteFiles_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_put_in_trash = value.put_in_trash
		calls["put_in_trash"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_put_in_trash(own_given, told) end, M.Put(side), own_way, hear)
		end }
		local own_copy = value.copy
		calls["copy"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = M.ToCopy(side).read(given)
			return carried.give(function(told) return own_copy(own_given, told) end, M.Copied(side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.remote_files.RemoteFiles", carried.join({  }), calls)
		RemoteFiles_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.RemoteFiles)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and RemoteFiles_of.get(entry) or values.wrong("RemoteFiles")
		end
		local own = {
			put_in_trash = function(given, told) return carried.ask(side, at, "put_in_trash", "changes", M.What(side).write(given, ""), M.Put(side), told) end,
			copy = function(given, told) return carried.ask(side, at, "copy", "changes", M.ToCopy(side).write(given, ""), M.Copied(side), told) end,
		} --: is(own, remote_files.RemoteFiles)
		RemoteFiles_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
