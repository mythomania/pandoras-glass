-- From lua/pdog/board_views.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local board_views = require("pdog.board_views")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local board_codec = require("boards.board_codec")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "2db2cccd"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local BoardViews_by_registered_object = weak_maps.create() --: is(BoardViews_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, board_views.BoardViews))
local BoardViews_addresses = weak_maps.create() --: is(BoardViews_addresses, weak_maps.WeakTable(board_views.BoardViews, String))

function M.What(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(board_views.What))
	local function write(value, path)
		--: is(value, board_views.What)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") }, { json_field_name = "text", json_field_value = codec.optional(codec.content).write(value.text, path .. "/text") }, { json_field_name = "format", json_field_value = codec.text.write(value.format, path .. "/format") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.What)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), text = codec.optional(codec.content).read(fields.text), format = codec.text.read(fields.format) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ToChange(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(board_views.ToChange))
	local function write(value, path)
		--: is(value, board_views.ToChange)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") }, { json_field_name = "format", json_field_value = codec.text.write(value.format, path .. "/format") }, { json_field_name = "edits", json_field_value = codec.list(board_codec.Edit(endpoint), endpoint).write(value.edits, path .. "/edits") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.ToChange)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), format = codec.text.read(fields.format), edits = codec.list(board_codec.Edit(endpoint), endpoint).read(fields.edits) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Changed(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(board_views.Changed))
	local function write(value, path)
		--: is(value, board_views.Changed)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "content", json_field_value = codec.content.write(value.content, path .. "/content") }, { json_field_name = "unfit", json_field_value = codec.list(board_codec.Edit(endpoint), endpoint).write(value.unfit, path .. "/unfit") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.Changed)
		local fields = json_validation.expect_fields(value)
		return { content = codec.content.read(fields.content), unfit = codec.list(board_codec.Edit(endpoint), endpoint).read(fields.unfit) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.BoardViews(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(board_views.BoardViews))
	local function write(value, path)
		--: is(value, board_views.BoardViews)
		--: is(path, String)
		--: returns(json.Json)
		local address = BoardViews_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local change_function = value.change
		remote_methods["change"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.ToChange(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return change_function(argument, on_result) end, M.Changed(endpoint), result_path, callback)
		end }
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.What(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.board_views.BoardViews", codec.create_json_object_without_null_fields({  }), remote_methods)
		BoardViews_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.BoardViews)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and BoardViews_by_registered_object.get(registered_object) or json_validation.reject("BoardViews")
		end
		local remote_object = {
			change = function(argument, callback) return codec.call_remote_method(endpoint, address, "change", "reads", M.ToChange(endpoint).write(argument, ""), M.Changed(endpoint), callback) end,
			read = function(argument, callback) return codec.call_remote_method(endpoint, address, "read", "reads", M.What(endpoint).write(argument, ""), codec.content, callback) end,
		} --: is(remote_object, board_views.BoardViews)
		BoardViews_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
