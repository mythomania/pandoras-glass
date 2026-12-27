-- From lua/everything/model_views.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local model_views = require("everything.model_views")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "b92c688f"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local ModelViews_of = weak.create() --: is(ModelViews_of, weak.Weak(carried.Entry, model_views.ModelViews))
local ModelViews_at = weak.create() --: is(ModelViews_at, weak.Weak(model_views.ModelViews, String))

function M.Camera(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Camera)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("field", carried.number.write(value.field, way .. "/field")), carried.field("pose", carried.list(carried.number, side).write(value.pose, way .. "/pose")), carried.field("half", carried.number.write(value.half, way .. "/half")) }) .. "}"
	end
	--: is_function(write, { model_views.Camera, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), field = carried.number.read(f.field), pose = carried.list(carried.number, side).read(f.pose), half = carried.number.read(f.half) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Camera })
	local function key() return nil end
	--: is_function(key, { model_views.Camera }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Camera, { carried.Side }, { carried.Carried(model_views.Camera) })

function M.Lack(_)
	local function write(value, way)
		--: is(value, model_views.Lack)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("text", carried.text.write(value.text, way .. "/text")), carried.field("is_minor", carried.boolean.write(value.is_minor, way .. "/is_minor")) }) .. "}"
	end
	--: is_function(write, { model_views.Lack, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { text = carried.text.read(f.text), is_minor = carried.boolean.read(f.is_minor) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Lack })
	local function key() return nil end
	--: is_function(key, { model_views.Lack }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Lack, { carried.Side }, { carried.Carried(model_views.Lack) })

function M.Read(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Read)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("cameras", carried.list(M.Camera(side), side).write(value.cameras, way .. "/cameras")), carried.field("lacks", carried.list(M.Lack(side), side).write(value.lacks, way .. "/lacks")) }) .. "}"
	end
	--: is_function(write, { model_views.Read, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.text.read(f.id), cameras = carried.list(M.Camera(side), side).read(f.cameras), lacks = carried.list(M.Lack(side), side).read(f.lacks) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Read })
	local function key() return nil end
	--: is_function(key, { model_views.Read }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Read, { carried.Side }, { carried.Carried(model_views.Read) })

function M.Shown(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Shown)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("least", carried.list(carried.number, side).write(value.least, way .. "/least")), carried.field("most", carried.list(carried.number, side).write(value.most, way .. "/most")), carried.field("lacks", carried.list(M.Lack(side), side).write(value.lacks, way .. "/lacks")) }) .. "}"
	end
	--: is_function(write, { model_views.Shown, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { least = carried.list(carried.number, side).read(f.least), most = carried.list(carried.number, side).read(f.most), lacks = carried.list(M.Lack(side), side).read(f.lacks) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Shown })
	local function key() return nil end
	--: is_function(key, { model_views.Shown }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Shown, { carried.Side }, { carried.Carried(model_views.Shown) })

function M.Whole(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Whole)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("lacks", carried.list(M.Lack(side), side).write(value.lacks, way .. "/lacks")) }) .. "}"
	end
	--: is_function(write, { model_views.Whole, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { lacks = carried.list(M.Lack(side), side).read(f.lacks) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Whole })
	local function key() return nil end
	--: is_function(key, { model_views.Whole }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Whole, { carried.Side }, { carried.Carried(model_views.Whole) })

function M.ToDraw(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.ToDraw)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("to_screen", carried.list(carried.number, side).write(value.to_screen, way .. "/to_screen")), carried.field("eye", carried.list(carried.number, side).write(value.eye, way .. "/eye")), carried.field("light", carried.list(carried.number, side).write(value.light, way .. "/light")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("is_exact", carried.boolean.write(value.is_exact, way .. "/is_exact")) }) .. "}"
	end
	--: is_function(write, { model_views.ToDraw, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.text.read(f.id), to_screen = carried.list(carried.number, side).read(f.to_screen), eye = carried.list(carried.number, side).read(f.eye), light = carried.list(carried.number, side).read(f.light), width = carried.number.read(f.width), height = carried.number.read(f.height), is_exact = carried.boolean.read(f.is_exact) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.ToDraw })
	local function key() return nil end
	--: is_function(key, { model_views.ToDraw }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ToDraw, { carried.Side }, { carried.Carried(model_views.ToDraw) })

function M.ToPreview(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.ToPreview)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("side", carried.number.write(value.side, way .. "/side")) }) .. "}"
	end
	--: is_function(write, { model_views.ToPreview, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), side = carried.number.read(f.side) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.ToPreview })
	local function key() return nil end
	--: is_function(key, { model_views.ToPreview }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ToPreview, { carried.Side }, { carried.Carried(model_views.ToPreview) })

function M.ModelViews(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.ModelViews)
		--: is(way, String)
		local at = ModelViews_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_open = value.open
		calls["open"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_open(own_given, told) end, M.Read(side), own_way, hear)
		end }
		local own_show = value.show
		calls["show"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_show(own_given, told) end, M.Shown(side), own_way, hear)
		end }
		local own_await_textures = value.await_textures
		calls["await_textures"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_await_textures(own_given, told) end, M.Whole(side), own_way, hear)
		end }
		local own_draw = value.draw
		calls["draw"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.ToDraw(side).read(given)
			return carried.give(function(told) return own_draw(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_close = value.close
		calls["close"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_close(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_small = value.small
		calls["small"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = M.ToPreview(side).read(given)
			return carried.give(function(told) return own_small(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.add(way, "everything.model_views.ModelViews", carried.join({  }), calls)
		ModelViews_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { model_views.ModelViews, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and ModelViews_of.get(entry) or values.wrong("ModelViews")
		end
		local own = {
			open = function(given, told) return carried.ask(side, at, "open", "reads", file_carried.File(side).write(given, ""), M.Read(side), told) end,
			show = function(given, told) return carried.ask(side, at, "show", "reads", carried.text.write(given, ""), M.Shown(side), told) end,
			await_textures = function(given, told) return carried.ask(side, at, "await_textures", "reads", carried.text.write(given, ""), M.Whole(side), told) end,
			draw = function(given, told) return carried.ask(side, at, "draw", "reads", M.ToDraw(side).write(given, ""), carried.content, told) end,
			close = function(given, told) return carried.ask(side, at, "close", "reads", carried.text.write(given, ""), carried.nothing, told) end,
			small = function(given, told) return carried.ask(side, at, "small", "reads", M.ToPreview(side).write(given, ""), carried.content, told) end,
		} --: is(own, model_views.ModelViews)
		ModelViews_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.ModelViews })
	local function key() return nil end
	--: is_function(key, { model_views.ModelViews }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ModelViews, { carried.Side }, { carried.Carried(model_views.ModelViews) })

return M
