-- From lua/everything/board_views.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local board_views = require("everything.board_views")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "9b9a81b0"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local BoardViews_of = weak.create() --: is(BoardViews_of, weak.Weak(carried.Entry, board_views.BoardViews))
local BoardViews_at = weak.create() --: is(BoardViews_at, weak.Weak(board_views.BoardViews, String))

function M.What(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board_views.What)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.field("format", carried.text.write(value.format, way .. "/format")) }) .. "}"
	end
	--: is_function(write, { board_views.What, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), text = carried.optional(carried.content).read(f.text), format = carried.text.read(f.format) }
	end
	--: is_function(read, { Optional(json.Json) }, { board_views.What })
	local function key() return nil end
	--: is_function(key, { board_views.What }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.What, { carried.Side }, { carried.Carried(board_views.What) })

function M.BoardViews(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board_views.BoardViews)
		--: is(way, String)
		local at = BoardViews_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.add(way, "everything.board_views.BoardViews", carried.join({  }), calls)
		BoardViews_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { board_views.BoardViews, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and BoardViews_of.get(entry) or values.wrong("BoardViews")
		end
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", M.What(side).write(given, ""), carried.content, told) end,
		} --: is(own, board_views.BoardViews)
		BoardViews_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { board_views.BoardViews })
	local function key() return nil end
	--: is_function(key, { board_views.BoardViews }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.BoardViews, { carried.Side }, { carried.Carried(board_views.BoardViews) })

return M
