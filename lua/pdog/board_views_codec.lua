-- From lua/pdog/board_views.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local board_views = require("pdog.board_views")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local board_codec = require("boards.board_codec")
local file_codec = require("files.file_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "4c3a4058"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local BoardViews_of = weak.create() --: is(BoardViews_of, weak.WeakTable(carried.RegisteredObject, board_views.BoardViews))
local BoardViews_at = weak.create() --: is(BoardViews_at, weak.WeakTable(board_views.BoardViews, String))

function M.What(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.What))
	local function write(value, way)
		--: is(value, board_views.What)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.serialize_field("format", carried.text.write(value.format, way .. "/format")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.What)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), text = carried.optional(carried.content).read(f.text), format = carried.text.read(f.format) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ToChange(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.ToChange))
	local function write(value, way)
		--: is(value, board_views.ToChange)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("format", carried.text.write(value.format, way .. "/format")), carried.serialize_field("edits", carried.list(board_codec.Edit(side), side).write(value.edits, way .. "/edits")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.ToChange)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), format = carried.text.read(f.format), edits = carried.list(board_codec.Edit(side), side).read(f.edits) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Changed(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.Changed))
	local function write(value, way)
		--: is(value, board_views.Changed)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("content", carried.content.write(value.content, way .. "/content")), carried.serialize_field("unfit", carried.list(board_codec.Edit(side), side).write(value.unfit, way .. "/unfit")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.Changed)
		local f = values.expect_fields(value)
		return { content = carried.content.read(f.content), unfit = carried.list(board_codec.Edit(side), side).read(f.unfit) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.BoardViews(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.BoardViews))
	local function write(value, way)
		--: is(value, board_views.BoardViews)
		--: is(way, String)
		--: returns(String)
		local at = BoardViews_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_change = value.change
		calls["change"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.ToChange(side).read(given)
			return carried.serve_call(function(told) return own_change(own_given, told) end, M.Changed(side), own_way, hear)
		end }
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.serve_call(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.board_views.BoardViews", carried.join_fields({  }), calls)
		BoardViews_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.BoardViews)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and BoardViews_of.get(entry) or values.reject("BoardViews")
		end
		local own = {
			change = function(given, told) return carried.call_remote_method(side, at, "change", "reads", M.ToChange(side).write(given, ""), M.Changed(side), told) end,
			read = function(given, told) return carried.call_remote_method(side, at, "read", "reads", M.What(side).write(given, ""), carried.content, told) end,
		} --: is(own, board_views.BoardViews)
		BoardViews_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
