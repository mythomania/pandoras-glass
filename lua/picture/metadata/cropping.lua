-- The metadata for a cropped image: without outdated values such as dimensions, and without anything that may still show what was cropped off (docs/metadata.md).
-- It works as an allowlist: only what is known to be harmless is copied.
--
--   kept(read, w, h, way) -> parts, said. read: what metadata.reading read of the original; w, h: the size of the cropped image, as it's stored
--     way: the orientation if the cropped image is a JPEG that is still turned; nil: it's a PNG, and the orientation is already applied
--     said: a message for the user about what was left out because it may contain a picture or is damaged, or nil
--   turned(way) -> a part that only has this orientation
--   chunks(parts) -> for draw.png_file. segments(parts) -> the segments for a JPEG file
local bytes_ = require("picture.metadata.bytes")
local exif_edits = require("picture.metadata.exif_edits")
local founds = require("picture.metadata.found")
local generators = require("picture.metadata.generators")
local hash = require("web.hash")
local iptc = require("picture.metadata.iptc")
local png_file = require("draw.png_file")
local readings = require("picture.metadata.reading")
local tiffs = require("picture.metadata.tiff")
local words = require("picture.metadata.words")
local xmps = require("picture.metadata.xmp")

local M = {}

--: local Chunk = png_file.Chunk
-- kind: "exif", "xmp", "iptc" (as resources of Photoshop) or "text" (name: its keyword)
--: Part = { kind = String, name = String, bytes = String }

-- ImageMagick also writes EXIF values as separate texts.
local STALE = { "^exif:Orientation$", "^exif:Pixel[XY]Dimension$", "^exif:Image[WL]%a+$", "^exif:SubjectArea$", "^date:", "^png:", "^tiff:Orientation$" }
local PICTURES = { "^exif:Thumbnail", "^exif:MakerNote$", "^Thumb::" }
-- Bytes. Smaller unknown parts are dropped without a message, because they're too small for a recognizable picture.
local LARGE = 1000
-- What a segment of a JPEG file can hold besides its name (T.81, B.1.1.4).
local MOST_IN_SEGMENT = 65535 - 2 - 40

local function is_one_of(name, all)
	--: is(name, String); is(all, List(String))
	for _, one in ipairs(all) do if name:find(one) then return true end end
	return false
end
--: is_function(is_one_of, { String, List(String) }, { Boolean })

-- Keywords are Latin-1 (11.3.3.2), of 1 to 79 bytes.
local function keyword(name)
	--: is(name, String)
	local out = name:gsub("([\194\195])([\128-\191])", function(first, second)
		--: is(first, String); is(second, String)
		return string.char((second:byte() or 0) + (first == "\195" and 64 or 0))
	end)
	return out:sub(1, 79)
end
--: is_function(keyword, { String }, { String })

local function text_chunk(name, text)
	--: is(name, String); is(text, String)
	if text:find("[\128-\255]") then return { kind = "iTXt", data = keyword(name) .. "\0\0\0\0\0" .. text } end
	return { kind = "tEXt", data = keyword(name) .. "\0" .. text }
end
--: is_function(text_chunk, { String, String }, { Chunk })

-- Removes pictures in Base64, which some ComfyUI nodes have as an input. JSON stays valid.
local function without_pictures(name, text)
	--: is(name, String); is(text, String)
	if name ~= "chara" and name ~= "ccv3" then return bytes_.without_data(text) end
	local content = hash.from_base64(text)
	local new = bytes_.without_data(content)
	return new == content and text or hash.base64(new)
end
--: is_function(without_pictures, { String, String }, { String })

function M.turned(way)
	--: is(way, Number)
	return { kind = "exif", name = "", bytes = tiffs.orientation(way) }
end
--: is_function(M.turned, { Number }, { Part })

function M.kept(read, w, h, way)
	--: is(read, readings.Read); is(w, Number); is(h, Number); is(way, Optional(Number))
	local out, names, left, is_left, damaged = {}, {}, {}, {}, {} --: is(out, List(Part)); is(names, Set(String)); is(left, List(String)); is(is_left, Set(String)); is(damaged, List(String))
	local function leave(what)
		--: is(what, String)
		if not is_left[what] then left[#left + 1], is_left[what] = what, true end
	end
	--: is(leave, exif_edits.Leave)
	local is_turned = way ~= nil and way ~= 1
	local function add(kind, name, new)
		--: is(kind, String); is(name, String); is(new, String)
		if way and #new > MOST_IN_SEGMENT then return leave("large metadata") end
		if kind == "exif" then is_turned = false end
		out[#out + 1] = { kind = kind, name = name, bytes = new }
	end
	local function add_text(name, text)
		--: is(name, String); is(text, String)
		names[name] = true
		if is_one_of(name, STALE) or name == "" then return end
		if is_one_of(name, PICTURES) then return leave(name:find("Maker") and "maker note" or "thumbnail") end
		local new = without_pictures(name, text)
		if new ~= text then leave("images in texts") end
		if new ~= "" then add("text", name, new) end
	end
	--: is_function(add_text, { String, String }, {})
	for _, one in ipairs(read.found.blocks) do
		local why = nil --: is(why, Optional(String))
		if one.kind == "exif" then
			local new, trouble = attempt(function() return exif_edits.cropped(one.bytes, read.found.format == "TIFF", w, h, way or 1, leave) end)
			why = trouble
			if new then add("exif", "", new) end
		elseif one.kind == "xmp" then
			if one.name == "Extended XMP" then leave("large XMP data") else
				local new, trouble = attempt(function() return xmps.cropped(one.bytes, w, h, leave) end)
				why = trouble
				if new then add("xmp", "", new) end
			end
		elseif one.kind == "iptc" then
			local new, trouble = attempt(function() return iptc.without_pictures(one.bytes, leave) end)
			why = trouble
			if new and new ~= "" then
				add("iptc", "", "8BIM\4\4\0\0" .. bytes_.write(#new, 4, false) .. new .. (#new % 2 == 1 and "\0" or ""))
			end
		elseif one.kind == "text" then add_text(one.name, one.bytes)
		elseif one.kind == "other" then
			if one.name:find("^Thumbnail") then leave("thumbnail") elseif one.name:find("MPF", 1, true) then leave("other images")
			elseif one.name:find("C2PA", 1, true) then leave("Content Credentials") elseif one.name == "Photoshop layers" then leave("Photoshop layers")
			elseif one.name:find("^Data after") then leave("data after the image") elseif one.size > LARGE then leave("unknown data") end
		end
		if why then damaged[#damaged + 1] = one.name end
	end
	-- Report unreadable parts, as they aren't copied.
	for _, one in ipairs(read.container and read.found.problems or {}) do if one.what ~= "Color profile" and one.what ~= "Metadata in the pixels" and #damaged == 0 then damaged[1] = "damaged metadata" end end
	-- Cropping destroys metadata hidden in the pixels, so it's written as text.
	local hidden = read.hidden
	if hidden then
		for name, text in pairs(generators.fields_in(hidden.text) or { parameters = hidden.text }) do if not names[name] then add_text(name, text) end end
	end
	if is_turned then out[#out + 1] = M.turned(way or 1) end
	local said = {} --: is(said, List(String))
	if not read.container then said[1] = "Metadata of this format isn't copied." end
	if #left > 0 then said[#said + 1] = words.lines("Removed (could show the cropped area): ", left) end
	if #damaged > 0 then said[#said + 1] = words.lines("Removed (damaged): ", damaged) end
	return out, #said > 0 and table.concat(said, "\n") or nil
end
--: is_function(M.kept, { readings.Read, Number, Number, Optional(Number) }, { List(Part), Optional(String) })

function M.chunks(parts)
	--: is(parts, List(Part))
	local out = {} --: is(out, List(Chunk))
	for i, one in ipairs(parts) do
		out[i] = one.kind == "exif" and { kind = "eXIf", data = one.bytes } or one.kind == "xmp" and { kind = "iTXt", data = "XML:com.adobe.xmp\0\0\0\0\0" .. one.bytes }
			or one.kind == "iptc" and { kind = "tEXt", data = "Raw profile type iptc\0" .. founds.raw_profile("iptc", one.bytes) } or text_chunk(one.name, one.bytes)
	end
	return out
end
--: is_function(M.chunks, { List(Part) }, { List(Chunk) })

function M.segments(parts)
	--: is(parts, List(Part))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(parts) do
		-- JPEG has no names for texts.
		local marker, data = "\254", one.bytes
		if one.kind == "exif" then marker, data = "\225", "Exif\0\0" .. data
		elseif one.kind == "xmp" then marker, data = "\225", "http://ns.adobe.com/xap/1.0/\0" .. data
		elseif one.kind == "iptc" then marker, data = "\237", "Photoshop 3.0\0" .. data end
		out[i] = "\255" .. marker .. bytes_.write(#data + 2, 2, false) .. data
	end
	return table.concat(out)
end
--: is_function(M.segments, { List(Part) }, { String })

return M
