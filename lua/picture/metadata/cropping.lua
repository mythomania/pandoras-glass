-- The metadata of an image for a PNG with a part of it: all of it but for what isn't true any more, such as its dimensions, and what would still show what was cropped off, such as its thumbnail (docs/metadata.md).
--
--   kept(bytes, read, w, h) -> chunks, lost. bytes: the original file; read: what metadata.reading read of it; w, h: of the part, as it's seen. chunks: for draw.png_file
--     lost: what can't be kept because it's damaged, or nil
local bytes_ = require("picture.metadata.bytes")
local exif_edits = require("picture.metadata.exif_edits")
local founds = require("picture.metadata.found")
local generators = require("picture.metadata.generators")
local in_png = require("picture.metadata.in_png")
local png_file = require("draw.png_file")
local readings = require("picture.metadata.reading")
local xmps = require("picture.metadata.xmp")

local M = {}

--: local Chunk = png_file.Chunk

-- ImageMagick writes EXIF as single texts, too.
local STALE = { "^exif:Orientation$", "^exif:Pixel[XY]Dimension$", "^exif:Image[WL]%a+$", "^exif:Thumbnail", "^exif:SubjectArea$", "^Thumb::", "^date:", "^png:", "^tiff:Orientation$" }

local function is_stale(name)
	--: is(name, String)
	for _, one in ipairs(STALE) do if name:find(one) then return true end end
	return false
end
--: is_function(is_stale, { String }, { Boolean })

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

function M.kept(bytes, read, w, h)
	--: is(bytes, String); is(read, readings.Read); is(w, Number); is(h, Number)
	local out, lost, names = {}, nil, {} --: is(out, List(Chunk)); is(lost, Optional(String)); is(names, Set(String))
	local is_png = read.found.format == "PNG"
	for _, one in ipairs(is_png and in_png.kept(bytes) or {}) do if one.kind == "pHYs" then out[#out + 1] = one end end
	for _, one in ipairs(read.found.blocks) do
		if one.kind == "exif" then
			local new, why = attempt(function() return exif_edits.cropped(one.bytes, read.found.format == "TIFF", w, h) end)
			if new then out[#out + 1] = { kind = "eXIf", data = new } elseif why then lost = "EXIF (" .. why .. ")" end
		elseif one.kind == "xmp" and one.name ~= "Extended XMP" then out[#out + 1] = { kind = "iTXt", data = "XML:com.adobe.xmp\0\0\0\0\0" .. xmps.after_change(one.bytes, w, h) }
		elseif one.kind == "iptc" then
			local resource = "8BIM\4\4\0\0" .. bytes_.write(#one.bytes, 4, false) .. one.bytes .. (#one.bytes % 2 == 1 and "\0" or "")
			out[#out + 1] = { kind = "tEXt", data = "Raw profile type iptc\0" .. founds.raw_profile("iptc", resource) }
		elseif one.kind == "text" then
			names[one.name] = true
			if not is_png and not is_stale(one.name) then out[#out + 1] = text_chunk(one.name, one.bytes) end
		end
	end
	-- Those of a PNG stay byte by byte, also if they can't be read here.
	for _, one in ipairs(is_png and (in_png.chunks(bytes, 9, function() end)) or {}) do
		if one.kind == "tEXt" or one.kind == "zTXt" or one.kind == "iTXt" then
			local data = bytes_.part(bytes, one.at + 8, one.size)
			local name = bytes_.text(data:match("^%Z*") or "")
			if name ~= "XML:com.adobe.xmp" and not name:find("^Raw profile type ") and not is_stale(name) then out[#out + 1] = { kind = one.kind, data = data } end
		end
	end
	-- What was in the pixels of the whole image doesn't survive in a part of it.
	local hidden = read.hidden
	if hidden then
		for name, text in pairs(generators.fields_in(hidden.text) or { parameters = hidden.text }) do if not names[name] and name ~= "" then out[#out + 1] = text_chunk(name, text) end end
	end
	return out, lost
end
--: is_function(M.kept, { String, readings.Read, Number, Number }, { List(Chunk), Optional(String) })

return M
