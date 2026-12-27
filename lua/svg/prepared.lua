-- An SVG file with what the process that reads it can't make itself: its texts as outlines, and the pictures in it as pixels. The process first says what it needs (`wants`), and gets all of it in one
-- file in memory, together with the SVG itself.
--
--   prepared.want(scene) -> what svg.scene still needs, as bytes, or nil; prepared.wanted(bytes) -> { texts, pictures }: keys, and the bytes of the pictures in it, or nil if it isn't that
--   prepared.write(svg, shaped, pictures) -> bytes: in the order of what was wanted; nil for what there isn't
--   prepared.read(bytes) -> svg, shaped, pictures; or nil if these bytes are something else, such as the SVG alone
local hash = require("web.hash")
local json = require("web.json")
local paths = require("svg.paths")
local percent = require("web.percent")
local scenes = require("svg.scene")
local texts = require("svg.texts")

local M = {}

--: local Json = json.Json
--: local Path = paths.Path
--: Wants = { texts = List(String), pictures = List(String) }
-- w, h: what the file calls its size. across, down: of px, which are blue, green, red and alpha, multiplied by it
--: Picture = { w = Number, h = Number, across = Number, down = Number, px = String }

local BEGINS = "SVG, texts and pictures: "
-- What one file may have shaped, so that nobody waits for it: texts, bytes of one, and of all.
local MOST_TEXTS, MOST_TEXT, MOST_IN_ALL, MOST_PICTURES = 20000, 20000, 400000, 1000

local function list_of(value)
	--: is(value, Optional(Json))
	if type(value) ~= "table" or value.is ~= "list" then return {} end
	return value.items
end
--: is_function(list_of, { Optional(Json) }, { List(Json) })
local function field(value, name)
	--: is(value, Optional(Json)); is(name, String)
	if type(value) ~= "table" or value.is ~= "object" then return nil end
	return value.fields[name]
end
--: is_function(field, { Optional(Json), String }, { Optional(Json) })
local function number(value, least, most)
	--: is(value, Optional(Json)); is(least, Number); is(most, Number)
	if type(value) ~= "number" or not (value >= least and value <= most) then return nil end
	return value
end
--: is_function(number, { Optional(Json), Number, Number }, { Optional(Number) })

-- What a data: address stands for (RFC 2397), or "".
local function data_of(address)
	--: is(address, String)
	local comma = address:find(",", 1, true)
	if not comma then return "" end
	local data = address:sub(comma + 1)
	if address:sub(1, comma - 1):lower():find(";%s*base64%s*$") then return hash.from_base64(data:find("%", 1, true) and percent.decoded(data) or data) end
	return percent.decoded(data)
end
--: is_function(data_of, { String }, { String })

function M.want(scene)
	--: is(scene, scenes.Scene)
	if #scene.texts == 0 and #scene.pictures == 0 then return nil end
	local its_texts, its_pictures, all = {}, {}, {} --: is(its_texts, List(Json)); is(its_pictures, List(Json)); is(all, List(String))
	for i, one in ipairs(scene.texts) do its_texts[i] = one end
	for i, one in ipairs(scene.pictures) do
		local data = data_of(one)
		its_pictures[i], all[i] = #data, data
	end
	local said = json.write_any({ is = "object", fields = { texts = { is = "list", items = its_texts }, pictures = { is = "list", items = its_pictures } } })
	return #said .. "\n" .. said .. table.concat(all)
end
--: is_function(M.want, { scenes.Scene }, { Optional(String) })

function M.wanted(bytes)
	--: is(bytes, String)
	local size = tonumber(bytes:match("^(%d+)\n") or "")
	if not size then return nil end
	local at = #tostring(size) + 2
	local value = json.read_any(bytes:sub(at, at + size - 1))
	if not value then return nil end
	at = at + size
	local out, all = { texts = {}, pictures = {} }, 0 --: is(out, Wants)
	for i, one in ipairs(list_of(field(value, "texts"))) do
		if type(one) ~= "string" then return nil end
		all = all + #one
		out.texts[i] = i <= MOST_TEXTS and #one <= MOST_TEXT and all <= MOST_IN_ALL and one or ""
	end
	for i, one in ipairs(list_of(field(value, "pictures"))) do
		local long = number(one, 0, #bytes)
		if not long then return nil end
		out.pictures[i] = i <= MOST_PICTURES and bytes:sub(at, at + long - 1) or ""
		at = at + long
	end
	return out
end
--: is_function(M.wanted, { String }, { Optional(Wants) })

local function words_of(path)
	--: is(path, Path)
	local out = {} --: is(out, List(String))
	for i, one in ipairs(path) do out[i] = ("%.5g"):format(one) end
	return table.concat(out, " ")
end
--: is_function(words_of, { Path }, { String })

function M.write(svg, count, shaped, pictures, picture_count)
	--: is(svg, String); is(count, Number); is(shaped, Map(Number, texts.Shaped)); is(pictures, Map(Number, Picture)); is(picture_count, Number)
	local outlines, number_of, its_texts, its_pictures, pixels = {}, {}, {}, {}, {} --: is(outlines, List(Json)); is(number_of, Map(Path, Number)); is(its_texts, List(Json)); is(its_pictures, List(Json)); is(pixels, List(String))
	for i = 1, count do
		local one = shaped[i]
		if one then
			local glyphs = {} --: is(glyphs, List(Json))
			for k, glyph in ipairs(one.glyphs) do
				local own = number_of[glyph.path]
				if not own then
					own = #outlines + 1
					number_of[glyph.path], outlines[own] = own, words_of(glyph.path)
				end
				glyphs[k] = { is = "list", items = { glyph.at, glyph.advance, glyph.x, glyph.y, own } }
			end
			its_texts[i] = { is = "object", fields = { ascent = one.ascent, descent = one.descent, x_height = one.x_height, glyphs = { is = "list", items = glyphs } } }
		else its_texts[i] = { is = "null" } end
	end
	for i = 1, picture_count do
		local one = pictures[i]
		if one then
			its_pictures[i], pixels[#pixels + 1] = { is = "list", items = { one.w, one.h, one.across, one.down } }, one.px
		else its_pictures[i] = { is = "null" } end
	end
	local said, all = json.write({ is = "object", fields = { outlines = { is = "list", items = outlines }, texts = { is = "list", items = its_texts }, pictures = { is = "list", items = its_pictures } } }), table.concat(pixels)
	return ("%s%d %d\n"):format(BEGINS, #said, #all) .. said .. all .. svg
end
--: is_function(M.write, { String, Number, Map(Number, texts.Shaped), Map(Number, Picture), Number }, { String })

function M.read(bytes)
	--: is(bytes, String)
	if bytes:sub(1, #BEGINS) ~= BEGINS then return nil end
	local said, all, from = bytes:match("^(%d+) (%d+)\n()", #BEGINS + 1)
	local size, pixels, at = tonumber(said), tonumber(all), tonumber(from)
	if not size or not pixels or not at then return nil end
	local value = json.read(bytes:sub(at, at + size - 1))
	local outlines, shaped, pictures = {}, {}, {} --: is(outlines, List(Path)); is(shaped, Map(Number, texts.Shaped)); is(pictures, Map(Number, Picture))
	for i, one in ipairs(list_of(field(value, "outlines"))) do
		local path = {} --: is(path, Path)
		for word in (type(one) == "string" and one or ""):gmatch("%S+") do path[#path + 1] = tonumber(word) or 0 end
		outlines[i] = path
	end
	for i, one in ipairs(list_of(field(value, "texts"))) do
		local own = { glyphs = {}, ascent = number(field(one, "ascent"), -10, 10) or 1, descent = number(field(one, "descent"), -10, 10) or 0, x_height = number(field(one, "x_height"), 0, 10) or 0.5 } --: is(own, texts.Shaped)
		for k, glyph in ipairs(list_of(field(one, "glyphs"))) do
			local n = list_of(glyph)
			own.glyphs[k] = { at = number(n[1], 1, 2 ^ 31) or 1, advance = number(n[2], -1000, 1000) or 0, x = number(n[3], -1000, 1000) or 0, y = number(n[4], -1000, 1000) or 0, path = outlines[number(n[5], 1, 2 ^ 31) or 0] or {} }
		end
		if field(one, "glyphs") then shaped[i] = own end
	end
	local place = at + size
	for i, one in ipairs(list_of(field(value, "pictures"))) do
		local n = list_of(one)
		local w, h, across, down = number(n[1], 1, 2 ^ 31), number(n[2], 1, 2 ^ 31), number(n[3], 1, 2 ^ 15), number(n[4], 1, 2 ^ 15)
		if w and h and across and down then
			pictures[i] = { w = w, h = h, across = across, down = down, px = bytes:sub(place, place + 4 * across * down - 1) }
			place = place + 4 * across * down
		end
	end
	return bytes:sub(at + size + pixels), shaped, pictures
end
--: is_function(M.read, { String }, { Optional(String), Optional(Map(Number, texts.Shaped)), Optional(Map(Number, Picture)) })

return M
