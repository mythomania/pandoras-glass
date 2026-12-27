-- From lua/everything/rendered_texts.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local rendered_texts = require("everything.rendered_texts")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "fead9abb"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local RenderedTexts_of = weak.create() --: is(RenderedTexts_of, weak.Weak(carried.Entry, rendered_texts.RenderedTexts))
local RenderedTexts_at = weak.create() --: is(RenderedTexts_at, weak.Weak(rendered_texts.RenderedTexts, String))

function M.What(_)
	local function write(value, way)
		--: is(value, rendered_texts.What)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { rendered_texts.What, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.What })
	local function key() return nil end
	--: is_function(key, { rendered_texts.What }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.What, { carried.Side }, { carried.Carried(rendered_texts.What) })

function M.Rendered(_)
	local function write(value, way)
		--: is(value, rendered_texts.Rendered)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("html", carried.content.write(value.html, way .. "/html")), carried.field("css", carried.text.write(value.css, way .. "/css")) }) .. "}"
	end
	--: is_function(write, { rendered_texts.Rendered, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { html = carried.content.read(f.html), css = carried.text.read(f.css) }
	end
	--: is_function(read, { Optional(json.Json) }, { rendered_texts.Rendered })
	local function key() return nil end
	--: is_function(key, { rendered_texts.Rendered }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Rendered, { carried.Side }, { carried.Carried(rendered_texts.Rendered) })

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
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", M.What(side).write(given, ""), M.Rendered(side), told) end,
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
