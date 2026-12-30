-- From lua/pdog/remote_image_edits.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local remote_image_edits = require("pdog.remote_image_edits")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local board_codec = require("boards.board_codec")
local file_codec = require("files.file_codec")
local folder_codec = require("folders.folder_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "cd3a3635"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local PictureEdits_of = weak.create() --: is(PictureEdits_of, weak.WeakTable(carried.RegisteredObject, remote_image_edits.PictureEdits))
local PictureEdits_at = weak.create() --: is(PictureEdits_at, weak.WeakTable(remote_image_edits.PictureEdits, String))

function M.Area(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.Area))
	local function write(value, way)
		--: is(value, remote_image_edits.Area)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("x", carried.number.write(value.x, way .. "/x")), carried.serialize_field("y", carried.number.write(value.y, way .. "/y")), carried.serialize_field("width", carried.number.write(value.width, way .. "/width")), carried.serialize_field("height", carried.number.write(value.height, way .. "/height")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Area)
		local f = values.expect_fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y), width = carried.number.read(f.width), height = carried.number.read(f.height) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Jpeg(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.Jpeg))
	local function write(value, way)
		--: is(value, remote_image_edits.Jpeg)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("exif_orientation", carried.number.write(value.exif_orientation, way .. "/exif_orientation")), carried.serialize_field("width", carried.number.write(value.width, way .. "/width")), carried.serialize_field("height", carried.number.write(value.height, way .. "/height")), carried.serialize_field("step_x", carried.number.write(value.step_x, way .. "/step_x")), carried.serialize_field("step_y", carried.number.write(value.step_y, way .. "/step_y")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Jpeg)
		local f = values.expect_fields(value)
		return { exif_orientation = carried.number.read(f.exif_orientation), width = carried.number.read(f.width), height = carried.number.read(f.height), step_x = carried.number.read(f.step_x), step_y = carried.number.read(f.step_y) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ImageFormatInfo(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.ImageFormatInfo))
	local function write(value, way)
		--: is(value, remote_image_edits.ImageFormatInfo)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("is_png", carried.boolean.write(value.is_png, way .. "/is_png")), carried.serialize_field("is_jpeg", carried.boolean.write(value.is_jpeg, way .. "/is_jpeg")), carried.serialize_field("formats", carried.optional(carried.list(carried.text, side)).write(value.formats, way .. "/formats")), carried.serialize_field("jpeg", carried.optional(M.Jpeg(side)).write(value.jpeg, way .. "/jpeg")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.ImageFormatInfo)
		local f = values.expect_fields(value)
		return { is_png = carried.boolean.read(f.is_png), is_jpeg = carried.boolean.read(f.is_jpeg), formats = carried.optional(carried.list(carried.text, side)).read(f.formats), jpeg = carried.optional(M.Jpeg(side)).read(f.jpeg) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Wanted(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.Wanted))
	local function write(value, way)
		--: is(value, remote_image_edits.Wanted)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("crop_rectangle", carried.optional(M.Area(side)).write(value.crop_rectangle, way .. "/crop_rectangle")), carried.serialize_field("should_remove_metadata", carried.boolean.write(value.should_remove_metadata, way .. "/should_remove_metadata")), carried.serialize_field("is_png", carried.boolean.write(value.is_png, way .. "/is_png")), carried.serialize_field("is_jpeg", carried.optional(carried.boolean).write(value.is_jpeg, way .. "/is_jpeg")), carried.serialize_field("format", carried.optional(carried.text).write(value.format, way .. "/format")), carried.serialize_field("quality_preset", carried.optional(carried.text).write(value.quality_preset, way .. "/quality_preset")), carried.serialize_field("most_bytes", carried.optional(carried.number).write(value.most_bytes, way .. "/most_bytes")), carried.serialize_field("number", carried.optional(carried.number).write(value.number, way .. "/number")), carried.serialize_field("enlarged_by", carried.optional(carried.number).write(value.enlarged_by, way .. "/enlarged_by")), carried.serialize_field("shapes", carried.optional(carried.list(board_codec.Item(side), side)).write(value.shapes, way .. "/shapes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Wanted)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), crop_rectangle = carried.optional(M.Area(side)).read(f.crop_rectangle), should_remove_metadata = carried.boolean.read(f.should_remove_metadata), is_png = carried.boolean.read(f.is_png), is_jpeg = carried.optional(carried.boolean).read(f.is_jpeg), format = carried.optional(carried.text).read(f.format), quality_preset = carried.optional(carried.text).read(f.quality_preset), most_bytes = carried.optional(carried.number).read(f.most_bytes), number = carried.optional(carried.number).read(f.number), enlarged_by = carried.optional(carried.number).read(f.enlarged_by), shapes = carried.optional(carried.list(board_codec.Item(side), side)).read(f.shapes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Made(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.Made))
	local function write(value, way)
		--: is(value, remote_image_edits.Made)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("id", carried.text.write(value.id, way .. "/id")), carried.serialize_field("is_png", carried.boolean.write(value.is_png, way .. "/is_png")), carried.serialize_field("format", carried.optional(carried.text).write(value.format, way .. "/format")), carried.serialize_field("message", carried.optional(carried.text).write(value.message, way .. "/message")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Made)
		local f = values.expect_fields(value)
		return { id = carried.text.read(f.id), is_png = carried.boolean.read(f.is_png), format = carried.optional(carried.text).read(f.format), message = carried.optional(carried.text).read(f.message) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ToAdd(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.ToAdd))
	local function write(value, way)
		--: is(value, remote_image_edits.ToAdd)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("id", carried.text.write(value.id, way .. "/id")), carried.serialize_field("folder", folder_codec.Folder(side).write(value.folder, way .. "/folder")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.ToAdd)
		local f = values.expect_fields(value)
		return { id = carried.text.read(f.id), folder = folder_codec.Folder(side).read(f.folder), name = carried.text.read(f.name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ToReplace(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.ToReplace))
	local function write(value, way)
		--: is(value, remote_image_edits.ToReplace)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("id", carried.text.write(value.id, way .. "/id")), carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.ToReplace)
		local f = values.expect_fields(value)
		return { id = carried.text.read(f.id), file = file_codec.File(side).read(f.file) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Before(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.Before))
	local function write(value, way)
		--: is(value, remote_image_edits.Before)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("id", carried.text.write(value.id, way .. "/id")), carried.serialize_field("is_in_trash", carried.boolean.write(value.is_in_trash, way .. "/is_in_trash")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.Before)
		local f = values.expect_fields(value)
		return { id = carried.text.read(f.id), is_in_trash = carried.boolean.read(f.is_in_trash) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.PictureEdits(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(remote_image_edits.PictureEdits))
	local function write(value, way)
		--: is(value, remote_image_edits.PictureEdits)
		--: is(way, String)
		--: returns(String)
		local at = PictureEdits_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read_format_info = value.read_format_info
		calls["read_format_info"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.serve_call(function(told) return own_read_format_info(own_given, told) end, M.ImageFormatInfo(side), own_way, hear)
		end }
		local own_create_edited_image = value.create_edited_image
		calls["create_edited_image"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = M.Wanted(side).read(given)
			return carried.serve_call(function(told) return own_create_edited_image(own_given, told) end, M.Made(side), own_way, hear)
		end }
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.serve_call(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_save_as_new_file = value.save_as_new_file
		calls["save_as_new_file"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = M.ToAdd(side).read(given)
			return carried.serve_call(function(told) return own_save_as_new_file(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local own_replace = value.replace
		calls["replace"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = M.ToReplace(side).read(given)
			return carried.serve_call(function(told) return own_replace(own_given, told) end, M.Before(side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.remote_image_edits.PictureEdits", carried.join_fields({  }), calls)
		PictureEdits_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_image_edits.PictureEdits)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and PictureEdits_of.get(entry) or values.reject("PictureEdits")
		end
		local own = {
			read_format_info = function(given, told) return carried.call_remote_method(side, at, "read_format_info", "reads", file_codec.File(side).write(given, ""), M.ImageFormatInfo(side), told) end,
			create_edited_image = function(given, told) return carried.call_remote_method(side, at, "create_edited_image", "changes", M.Wanted(side).write(given, ""), M.Made(side), told) end,
			read = function(given, told) return carried.call_remote_method(side, at, "read", "reads", carried.text.write(given, ""), carried.content, told) end,
			save_as_new_file = function(given, told) return carried.call_remote_method(side, at, "save_as_new_file", "changes", M.ToAdd(side).write(given, ""), carried.no_value, told) end,
			replace = function(given, told) return carried.call_remote_method(side, at, "replace", "changes", M.ToReplace(side).write(given, ""), M.Before(side), told) end,
		} --: is(own, remote_image_edits.PictureEdits)
		PictureEdits_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
