-- From lua/pdog/remote_image_edits.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local remote_image_edits = require("pdog.remote_image_edits")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local board_codec = require("boards.board_codec")
local file_codec = require("files.file_codec")
local folder_codec = require("folders.folder_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "e268c911"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local PictureEdits_by_registered_object = weak_maps.create() --: is(PictureEdits_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, remote_image_edits.PictureEdits))
local PictureEdits_addresses = weak_maps.create() --: is(PictureEdits_addresses, weak_maps.WeakTable(remote_image_edits.PictureEdits, String))

function M.Area(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.Area))
	local function write(value, path)
		--: is(value, remote_image_edits.Area)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "x", json_field_value = codec.number.write(value.x, path .. "/x") }, { json_field_name = "y", json_field_value = codec.number.write(value.y, path .. "/y") }, { json_field_name = "width", json_field_value = codec.number.write(value.width, path .. "/width") }, { json_field_name = "height", json_field_value = codec.number.write(value.height, path .. "/height") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Area)
		local fields = json_validation.expect_fields(value)
		return { x = codec.number.read(fields.x), y = codec.number.read(fields.y), width = codec.number.read(fields.width), height = codec.number.read(fields.height) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Jpeg(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.Jpeg))
	local function write(value, path)
		--: is(value, remote_image_edits.Jpeg)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "exif_orientation", json_field_value = codec.number.write(value.exif_orientation, path .. "/exif_orientation") }, { json_field_name = "width", json_field_value = codec.number.write(value.width, path .. "/width") }, { json_field_name = "height", json_field_value = codec.number.write(value.height, path .. "/height") }, { json_field_name = "step_x", json_field_value = codec.number.write(value.step_x, path .. "/step_x") }, { json_field_name = "step_y", json_field_value = codec.number.write(value.step_y, path .. "/step_y") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Jpeg)
		local fields = json_validation.expect_fields(value)
		return { exif_orientation = codec.number.read(fields.exif_orientation), width = codec.number.read(fields.width), height = codec.number.read(fields.height), step_x = codec.number.read(fields.step_x), step_y = codec.number.read(fields.step_y) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ImageFormatInfo(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.ImageFormatInfo))
	local function write(value, path)
		--: is(value, remote_image_edits.ImageFormatInfo)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "is_png", json_field_value = codec.boolean.write(value.is_png, path .. "/is_png") }, { json_field_name = "is_jpeg", json_field_value = codec.boolean.write(value.is_jpeg, path .. "/is_jpeg") }, { json_field_name = "formats", json_field_value = codec.optional(codec.list(codec.text, endpoint)).write(value.formats, path .. "/formats") }, { json_field_name = "jpeg", json_field_value = codec.optional(M.Jpeg(endpoint)).write(value.jpeg, path .. "/jpeg") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.ImageFormatInfo)
		local fields = json_validation.expect_fields(value)
		return { is_png = codec.boolean.read(fields.is_png), is_jpeg = codec.boolean.read(fields.is_jpeg), formats = codec.optional(codec.list(codec.text, endpoint)).read(fields.formats), jpeg = codec.optional(M.Jpeg(endpoint)).read(fields.jpeg) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Wanted(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.Wanted))
	local function write(value, path)
		--: is(value, remote_image_edits.Wanted)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") }, { json_field_name = "crop_rectangle", json_field_value = codec.optional(M.Area(endpoint)).write(value.crop_rectangle, path .. "/crop_rectangle") }, { json_field_name = "should_remove_metadata", json_field_value = codec.boolean.write(value.should_remove_metadata, path .. "/should_remove_metadata") }, { json_field_name = "is_png", json_field_value = codec.boolean.write(value.is_png, path .. "/is_png") }, { json_field_name = "is_jpeg", json_field_value = codec.optional(codec.boolean).write(value.is_jpeg, path .. "/is_jpeg") }, { json_field_name = "format", json_field_value = codec.optional(codec.text).write(value.format, path .. "/format") }, { json_field_name = "quality_preset", json_field_value = codec.optional(codec.text).write(value.quality_preset, path .. "/quality_preset") }, { json_field_name = "most_bytes", json_field_value = codec.optional(codec.number).write(value.most_bytes, path .. "/most_bytes") }, { json_field_name = "number", json_field_value = codec.optional(codec.number).write(value.number, path .. "/number") }, { json_field_name = "enlarged_by", json_field_value = codec.optional(codec.number).write(value.enlarged_by, path .. "/enlarged_by") }, { json_field_name = "shapes", json_field_value = codec.optional(codec.list(board_codec.Item(endpoint), endpoint)).write(value.shapes, path .. "/shapes") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Wanted)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), crop_rectangle = codec.optional(M.Area(endpoint)).read(fields.crop_rectangle), should_remove_metadata = codec.boolean.read(fields.should_remove_metadata), is_png = codec.boolean.read(fields.is_png), is_jpeg = codec.optional(codec.boolean).read(fields.is_jpeg), format = codec.optional(codec.text).read(fields.format), quality_preset = codec.optional(codec.text).read(fields.quality_preset), most_bytes = codec.optional(codec.number).read(fields.most_bytes), number = codec.optional(codec.number).read(fields.number), enlarged_by = codec.optional(codec.number).read(fields.enlarged_by), shapes = codec.optional(codec.list(board_codec.Item(endpoint), endpoint)).read(fields.shapes) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Made(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.Made))
	local function write(value, path)
		--: is(value, remote_image_edits.Made)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "id", json_field_value = codec.text.write(value.id, path .. "/id") }, { json_field_name = "is_png", json_field_value = codec.boolean.write(value.is_png, path .. "/is_png") }, { json_field_name = "format", json_field_value = codec.optional(codec.text).write(value.format, path .. "/format") }, { json_field_name = "message", json_field_value = codec.optional(codec.text).write(value.message, path .. "/message") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Made)
		local fields = json_validation.expect_fields(value)
		return { id = codec.text.read(fields.id), is_png = codec.boolean.read(fields.is_png), format = codec.optional(codec.text).read(fields.format), message = codec.optional(codec.text).read(fields.message) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ToAdd(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.ToAdd))
	local function write(value, path)
		--: is(value, remote_image_edits.ToAdd)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "id", json_field_value = codec.text.write(value.id, path .. "/id") }, { json_field_name = "folder", json_field_value = folder_codec.Folder(endpoint).write(value.folder, path .. "/folder") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.ToAdd)
		local fields = json_validation.expect_fields(value)
		return { id = codec.text.read(fields.id), folder = folder_codec.Folder(endpoint).read(fields.folder), name = codec.text.read(fields.name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ToReplace(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.ToReplace))
	local function write(value, path)
		--: is(value, remote_image_edits.ToReplace)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "id", json_field_value = codec.text.write(value.id, path .. "/id") }, { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.ToReplace)
		local fields = json_validation.expect_fields(value)
		return { id = codec.text.read(fields.id), file = file_codec.File(endpoint).read(fields.file) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Before(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.Before))
	local function write(value, path)
		--: is(value, remote_image_edits.Before)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "id", json_field_value = codec.text.write(value.id, path .. "/id") }, { json_field_name = "is_in_trash", json_field_value = codec.boolean.write(value.is_in_trash, path .. "/is_in_trash") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Before)
		local fields = json_validation.expect_fields(value)
		return { id = codec.text.read(fields.id), is_in_trash = codec.boolean.read(fields.is_in_trash) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.PictureEdits(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_image_edits.PictureEdits))
	local function write(value, path)
		--: is(value, remote_image_edits.PictureEdits)
		--: is(path, String)
		--: returns(json.Json)
		local address = PictureEdits_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_format_info_function = value.read_format_info
		remote_methods["read_format_info"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_format_info_function(argument, on_result) end, M.ImageFormatInfo(endpoint), result_path, callback)
		end }
		local create_edited_image_function = value.create_edited_image
		remote_methods["create_edited_image"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = M.Wanted(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return create_edited_image_function(argument, on_result) end, M.Made(endpoint), result_path, callback)
		end }
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return read_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local save_as_new_file_function = value.save_as_new_file
		remote_methods["save_as_new_file"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = M.ToAdd(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return save_as_new_file_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local replace_function = value.replace
		remote_methods["replace"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = M.ToReplace(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return replace_function(argument, on_result) end, M.Before(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.remote_image_edits.PictureEdits", codec.create_json_object_without_null_fields({  }), remote_methods)
		PictureEdits_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.PictureEdits)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and PictureEdits_by_registered_object.get(registered_object) or json_validation.reject("PictureEdits")
		end
		local remote_object = {
			read_format_info = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_format_info", "reads", file_codec.File(endpoint).write(argument, ""), M.ImageFormatInfo(endpoint), callback) end,
			create_edited_image = function(argument, callback) return codec.call_remote_method(endpoint, address, "create_edited_image", "changes", M.Wanted(endpoint).write(argument, ""), M.Made(endpoint), callback) end,
			read = function(argument, callback) return codec.call_remote_method(endpoint, address, "read", "reads", codec.text.write(argument, ""), codec.content, callback) end,
			save_as_new_file = function(argument, callback) return codec.call_remote_method(endpoint, address, "save_as_new_file", "changes", M.ToAdd(endpoint).write(argument, ""), codec.no_value, callback) end,
			replace = function(argument, callback) return codec.call_remote_method(endpoint, address, "replace", "changes", M.ToReplace(endpoint).write(argument, ""), M.Before(endpoint), callback) end,
		} --: is(remote_object, remote_image_edits.PictureEdits)
		PictureEdits_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
