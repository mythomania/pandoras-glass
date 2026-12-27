-- From lua/everything/model_views.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local model_views = require("everything.model_views")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "46cc967f"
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

function M.Run(_)
	local function write(value, way)
		--: is(value, model_views.Run)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("at", carried.number.write(value.at, way .. "/at")), carried.field("stride", carried.number.write(value.stride, way .. "/stride")), carried.field("kind", carried.text.write(value.kind, way .. "/kind")), carried.field("parts", carried.number.write(value.parts, way .. "/parts")), carried.field("is_normalized", carried.boolean.write(value.is_normalized, way .. "/is_normalized")) }) .. "}"
	end
	--: is_function(write, { model_views.Run, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { at = carried.number.read(f.at), stride = carried.number.read(f.stride), kind = carried.text.read(f.kind), parts = carried.number.read(f.parts), is_normalized = carried.boolean.read(f.is_normalized) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Run })
	local function key() return nil end
	--: is_function(key, { model_views.Run }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Run, { carried.Side }, { carried.Carried(model_views.Run) })

function M.Part(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Part)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("mode", carried.text.write(value.mode, way .. "/mode")), carried.field("count", carried.number.write(value.count, way .. "/count")), carried.field("indices", carried.optional(M.Run(side)).write(value.indices, way .. "/indices")), carried.field("position", M.Run(side).write(value.position, way .. "/position")), carried.field("normal", carried.optional(M.Run(side)).write(value.normal, way .. "/normal")), carried.field("color", carried.optional(M.Run(side)).write(value.color, way .. "/color")), carried.field("uv", carried.optional(M.Run(side)).write(value.uv, way .. "/uv")), carried.field("vertex_end", carried.number.write(value.vertex_end, way .. "/vertex_end")), carried.field("index_end", carried.number.write(value.index_end, way .. "/index_end")), carried.field("base_color", carried.list(carried.number, side).write(value.base_color, way .. "/base_color")), carried.field("alpha_mode", carried.text.write(value.alpha_mode, way .. "/alpha_mode")), carried.field("alpha_cutoff", carried.number.write(value.alpha_cutoff, way .. "/alpha_cutoff")), carried.field("is_double_sided", carried.boolean.write(value.is_double_sided, way .. "/is_double_sided")), carried.field("is_unlit", carried.boolean.write(value.is_unlit, way .. "/is_unlit")), carried.field("image", carried.optional(carried.number).write(value.image, way .. "/image")), carried.field("wrap_u", carried.text.write(value.wrap_u, way .. "/wrap_u")), carried.field("wrap_v", carried.text.write(value.wrap_v, way .. "/wrap_v")), carried.field("uv_transform", carried.list(carried.number, side).write(value.uv_transform, way .. "/uv_transform")), carried.field("magnify", carried.optional(carried.text).write(value.magnify, way .. "/magnify")), carried.field("minify", carried.optional(carried.text).write(value.minify, way .. "/minify")), carried.field("between_levels", carried.optional(carried.text).write(value.between_levels, way .. "/between_levels")) }) .. "}"
	end
	--: is_function(write, { model_views.Part, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { mode = carried.text.read(f.mode), count = carried.number.read(f.count), indices = carried.optional(M.Run(side)).read(f.indices), position = M.Run(side).read(f.position), normal = carried.optional(M.Run(side)).read(f.normal), color = carried.optional(M.Run(side)).read(f.color), uv = carried.optional(M.Run(side)).read(f.uv), vertex_end = carried.number.read(f.vertex_end), index_end = carried.number.read(f.index_end), base_color = carried.list(carried.number, side).read(f.base_color), alpha_mode = carried.text.read(f.alpha_mode), alpha_cutoff = carried.number.read(f.alpha_cutoff), is_double_sided = carried.boolean.read(f.is_double_sided), is_unlit = carried.boolean.read(f.is_unlit), image = carried.optional(carried.number).read(f.image), wrap_u = carried.text.read(f.wrap_u), wrap_v = carried.text.read(f.wrap_v), uv_transform = carried.list(carried.number, side).read(f.uv_transform), magnify = carried.optional(carried.text).read(f.magnify), minify = carried.optional(carried.text).read(f.minify), between_levels = carried.optional(carried.text).read(f.between_levels) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Part })
	local function key() return nil end
	--: is_function(key, { model_views.Part }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Part, { carried.Side }, { carried.Carried(model_views.Part) })

function M.Draw(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Draw)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("part", carried.number.write(value.part, way .. "/part")), carried.field("matrix", carried.list(carried.number, side).write(value.matrix, way .. "/matrix")), carried.field("is_mirrored", carried.boolean.write(value.is_mirrored, way .. "/is_mirrored")) }) .. "}"
	end
	--: is_function(write, { model_views.Draw, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { part = carried.number.read(f.part), matrix = carried.list(carried.number, side).read(f.matrix), is_mirrored = carried.boolean.read(f.is_mirrored) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Draw })
	local function key() return nil end
	--: is_function(key, { model_views.Draw }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Draw, { carried.Side }, { carried.Carried(model_views.Draw) })

function M.Described(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Described)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("least", carried.list(carried.number, side).write(value.least, way .. "/least")), carried.field("most", carried.list(carried.number, side).write(value.most, way .. "/most")), carried.field("scale", carried.number.write(value.scale, way .. "/scale")), carried.field("center", carried.list(carried.number, side).write(value.center, way .. "/center")), carried.field("vertex_bytes", carried.number.write(value.vertex_bytes, way .. "/vertex_bytes")), carried.field("index_bytes", carried.number.write(value.index_bytes, way .. "/index_bytes")), carried.field("parts", carried.list(M.Part(side), side).write(value.parts, way .. "/parts")), carried.field("draws", carried.list(M.Draw(side), side).write(value.draws, way .. "/draws")), carried.field("images", carried.list(carried.number, side).write(value.images, way .. "/images")), carried.field("lacks", carried.list(M.Lack(side), side).write(value.lacks, way .. "/lacks")), carried.field("cameras", carried.list(M.Camera(side), side).write(value.cameras, way .. "/cameras")) }) .. "}"
	end
	--: is_function(write, { model_views.Described, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { least = carried.list(carried.number, side).read(f.least), most = carried.list(carried.number, side).read(f.most), scale = carried.number.read(f.scale), center = carried.list(carried.number, side).read(f.center), vertex_bytes = carried.number.read(f.vertex_bytes), index_bytes = carried.number.read(f.index_bytes), parts = carried.list(M.Part(side), side).read(f.parts), draws = carried.list(M.Draw(side), side).read(f.draws), images = carried.list(carried.number, side).read(f.images), lacks = carried.list(M.Lack(side), side).read(f.lacks), cameras = carried.list(M.Camera(side), side).read(f.cameras) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Described })
	local function key() return nil end
	--: is_function(key, { model_views.Described }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Described, { carried.Side }, { carried.Carried(model_views.Described) })

function M.Piece(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.Piece)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("is_indices", carried.boolean.write(value.is_indices, way .. "/is_indices")), carried.field("at", carried.number.write(value.at, way .. "/at")) }) .. "}"
	end
	--: is_function(write, { model_views.Piece, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), is_indices = carried.boolean.read(f.is_indices), at = carried.number.read(f.at) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.Piece })
	local function key() return nil end
	--: is_function(key, { model_views.Piece }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Piece, { carried.Side }, { carried.Carried(model_views.Piece) })

function M.ToTexture(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, model_views.ToTexture)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("image", carried.number.write(value.image, way .. "/image")), carried.field("size", carried.number.write(value.size, way .. "/size")) }) .. "}"
	end
	--: is_function(write, { model_views.ToTexture, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), image = carried.number.read(f.image), size = carried.number.read(f.size) }
	end
	--: is_function(read, { Optional(json.Json) }, { model_views.ToTexture })
	local function key() return nil end
	--: is_function(key, { model_views.ToTexture }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ToTexture, { carried.Side }, { carried.Carried(model_views.ToTexture) })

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
		local own_describe = value.describe
		calls["describe"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_describe(own_given, told) end, M.Described(side), own_way, hear)
		end }
		local own_geometry = value.geometry
		calls["geometry"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = M.Piece(side).read(given)
			return carried.give(function(told) return own_geometry(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_small_textures = value.small_textures
		calls["small_textures"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_small_textures(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_texture = value.texture
		calls["texture"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = M.ToTexture(side).read(given)
			return carried.give(function(told) return own_texture(own_given, told) end, carried.content, own_way, hear)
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
			describe = function(given, told) return carried.ask(side, at, "describe", "reads", file_carried.File(side).write(given, ""), M.Described(side), told) end,
			geometry = function(given, told) return carried.ask(side, at, "geometry", "reads", M.Piece(side).write(given, ""), carried.content, told) end,
			small_textures = function(given, told) return carried.ask(side, at, "small_textures", "reads", file_carried.File(side).write(given, ""), carried.content, told) end,
			texture = function(given, told) return carried.ask(side, at, "texture", "reads", M.ToTexture(side).write(given, ""), carried.content, told) end,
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
