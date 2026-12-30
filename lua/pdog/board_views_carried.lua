-- From lua/pdog/board_views.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local board_views = require("pdog.board_views")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local board_carried = require("boards.board_carried")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "b33b73f4"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local BoardViews_of = weak.create() --: is(BoardViews_of, weak.WeakTable(carried.Entry, board_views.BoardViews))
local BoardViews_at = weak.create() --: is(BoardViews_at, weak.WeakTable(board_views.BoardViews, String))

function M.What(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.What))
	local function write(value, way)
		--: is(value, board_views.What)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.field("format", carried.text.write(value.format, way .. "/format")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.What)
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), text = carried.optional(carried.content).read(f.text), format = carried.text.read(f.format) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ToChange(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.ToChange))
	local function write(value, way)
		--: is(value, board_views.ToChange)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("format", carried.text.write(value.format, way .. "/format")), carried.field("edits", carried.list(board_carried.Edit(side), side).write(value.edits, way .. "/edits")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.ToChange)
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), format = carried.text.read(f.format), edits = carried.list(board_carried.Edit(side), side).read(f.edits) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Changed(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.Changed))
	local function write(value, way)
		--: is(value, board_views.Changed)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("content", carried.content.write(value.content, way .. "/content")), carried.field("unfit", carried.list(board_carried.Edit(side), side).write(value.unfit, way .. "/unfit")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.Changed)
		local f = values.fields(value)
		return { content = carried.content.read(f.content), unfit = carried.list(board_carried.Edit(side), side).read(f.unfit) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.BoardViews(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board_views.BoardViews))
	local function write(value, way)
		--: is(value, board_views.BoardViews)
		--: is(way, String)
		--: returns(String)
		local at = BoardViews_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_change = value.change
		calls["change"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.ToChange(side).read(given)
			return carried.give(function(told) return own_change(own_given, told) end, M.Changed(side), own_way, hear)
		end }
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.board_views.BoardViews", carried.join({  }), calls)
		BoardViews_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board_views.BoardViews)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and BoardViews_of.get(entry) or values.wrong("BoardViews")
		end
		local own = {
			change = function(given, told) return carried.ask(side, at, "change", "reads", M.ToChange(side).write(given, ""), M.Changed(side), told) end,
			read = function(given, told) return carried.ask(side, at, "read", "reads", M.What(side).write(given, ""), carried.content, told) end,
		} --: is(own, board_views.BoardViews)
		BoardViews_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
