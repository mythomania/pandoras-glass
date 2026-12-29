-- From lua/everything/rendered_texts.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local rendered_texts = require("everything.rendered_texts")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "8d20d800"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local RenderedTexts_of = weak.create() --: is(RenderedTexts_of, weak.Weak(carried.Entry, rendered_texts.RenderedTexts))
local RenderedTexts_at = weak.create() --: is(RenderedTexts_at, weak.Weak(rendered_texts.RenderedTexts, String))

function M.What(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, rendered_texts.What)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("format", carried.text.write(value.format, way .. "/format")), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("file", carried.optional(file_carried.File(side)).write(value.file, way .. "/file")), carried.field("is_once", carried.boolean.write(value.is_once, way .. "/is_once")), carried.field("from", carried.optional(carried.text).write(value.from, way .. "/from")) }) .. "}"
	end
	--: is_function(write, { rendered_texts.What, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { format = carried.text.read(f.format), text = carried.content.read(f.text), file = carried.optional(file_carried.File(side)).read(f.file), is_once = carried.boolean.read(f.is_once), from = carried.optional(carried.text).read(f.from) }
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.What })
	local function key() return nil end
	--: is_function(key, { rendered_texts.What }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.What, { carried.Side }, { carried.Carried(rendered_texts.What) })

function M.Beginning(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, rendered_texts.Beginning)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("format", carried.text.write(value.format, way .. "/format")), carried.field("file", file_carried.File(side).write(value.file, way .. "/file")) }) .. "}"
	end
	--: is_function(write, { rendered_texts.Beginning, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { format = carried.text.read(f.format), file = file_carried.File(side).read(f.file) }
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.Beginning })
	local function key() return nil end
	--: is_function(key, { rendered_texts.Beginning }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Beginning, { carried.Side }, { carried.Carried(rendered_texts.Beginning) })

function M.Rendered(_)
	local function write(value, way)
		--: is(value, rendered_texts.Rendered)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("html", carried.content.write(value.html, way .. "/html")), carried.field("css", carried.text.write(value.css, way .. "/css")), carried.field("next", carried.optional(carried.text).write(value.next, way .. "/next")) }) .. "}"
	end
	--: is_function(write, { rendered_texts.Rendered, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { html = carried.content.read(f.html), css = carried.text.read(f.css), next = carried.optional(carried.text).read(f.next) }
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.Rendered })
	local function key() return nil end
	--: is_function(key, { rendered_texts.Rendered }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Rendered, { carried.Side }, { carried.Carried(rendered_texts.Rendered) })

function M.Block(_)
	local function write(value, way)
		--: is(value, rendered_texts.Block)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("format", carried.text.write(value.format, way .. "/format")), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("number", carried.number.write(value.number, way .. "/number")) }) .. "}"
	end
	--: is_function(write, { rendered_texts.Block, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { format = carried.text.read(f.format), text = carried.content.read(f.text), number = carried.number.read(f.number) }
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.Block })
	local function key() return nil end
	--: is_function(key, { rendered_texts.Block }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Block, { carried.Side }, { carried.Carried(rendered_texts.Block) })

function M.Picture(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, rendered_texts.Picture)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("format", carried.text.write(value.format, way .. "/format")), carried.field("file", carried.optional(file_carried.File(side)).write(value.file, way .. "/file")), carried.field("address", carried.content.write(value.address, way .. "/address")), carried.field("is_once", carried.boolean.write(value.is_once, way .. "/is_once")) }) .. "}"
	end
	--: is_function(write, { rendered_texts.Picture, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { format = carried.text.read(f.format), file = carried.optional(file_carried.File(side)).read(f.file), address = carried.content.read(f.address), is_once = carried.boolean.read(f.is_once) }
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.Picture })
	local function key() return nil end
	--: is_function(key, { rendered_texts.Picture }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Picture, { carried.Side }, { carried.Carried(rendered_texts.Picture) })

function M.RenderedTexts(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, rendered_texts.RenderedTexts)
		--: is(way, String)
		local at = RenderedTexts_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, M.Rendered(side), own_way, hear)
		end }
		local own_read_beginning = value.read_beginning
		calls["read_beginning"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Beginning(side).read(given)
			return carried.give(function(told) return own_read_beginning(own_given, told) end, M.Rendered(side), own_way, hear)
		end }
		local own_find_block = value.find_block
		calls["find_block"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Block(side).read(given)
			return carried.give(function(told) return own_find_block(own_given, told) end, carried.optional(carried.number), own_way, hear)
		end }
		local own_load_picture = value.load_picture
		calls["load_picture"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = M.Picture(side).read(given)
			return carried.give(function(told) return own_load_picture(own_given, told) end, file_carried.File(side), own_way, hear)
		end }
		local own_allow_pictures = value.allow_pictures
		if own_allow_pictures then
			calls["allow_pictures"] = { does = "can repeat", call = function(given, own_way, hear)
				local own_given = file_carried.File(side).read(given)
				return carried.give(function(told) return own_allow_pictures(own_given, told) end, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "everything.rendered_texts.RenderedTexts", carried.join({  }), calls)
		RenderedTexts_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { rendered_texts.RenderedTexts, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and RenderedTexts_of.get(entry) or values.wrong("RenderedTexts")
		end
		local can = carried.names(f.can)
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", M.What(side).write(given, ""), M.Rendered(side), told) end,
			read_beginning = function(given, told) return carried.ask(side, at, "read_beginning", "reads", M.Beginning(side).write(given, ""), M.Rendered(side), told) end,
			find_block = function(given, told) return carried.ask(side, at, "find_block", "reads", M.Block(side).write(given, ""), carried.optional(carried.number), told) end,
			load_picture = function(given, told) return carried.ask(side, at, "load_picture", "reads", M.Picture(side).write(given, ""), file_carried.File(side), told) end,
			allow_pictures = can["allow_pictures"] and function(given, told) return carried.ask(side, at, "allow_pictures", "can repeat", file_carried.File(side).write(given, ""), carried.nothing, told) end or nil,
		} --: is(own, rendered_texts.RenderedTexts)
		RenderedTexts_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.RenderedTexts })
	local function key() return nil end
	--: is_function(key, { rendered_texts.RenderedTexts }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.RenderedTexts, { carried.Side }, { carried.Carried(rendered_texts.RenderedTexts) })

return M
