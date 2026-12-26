-- The metadata of an image for a PNG with a part of it: without what isn't true any more, such as its dimensions, and without anything that can still show what was cropped off (docs/metadata.md).
-- So only what is known to be harmless is taken over, rather than taking out what is known to hold pictures.
--
--   kept(bytes, read, w, h) -> chunks, said. bytes: the original file; read: what metadata.reading read of it; w, h: of the part, as it's seen. chunks: for draw.png_file
--     said: for the person: what was left out as it can hold a picture, or as it's damaged; or nil
local bytes_ = require("picture.metadata.bytes")
local exif_edits = require("picture.metadata.exif_edits")
local founds = require("picture.metadata.found")
local generators = require("picture.metadata.generators")
local hash = require("web.hash")
local in_png = require("picture.metadata.in_png")
local iptc = require("picture.metadata.iptc")
local png_file = require("draw.png_file")
local readings = require("picture.metadata.reading")
local words = require("picture.metadata.words")
local xmps = require("picture.metadata.xmp")

local M = {}

--: local Chunk = png_file.Chunk

-- ImageMagick writes EXIF as single texts, too.
local STALE = { "^exif:Orientation$", "^exif:Pixel[XY]Dimension$", "^exif:Image[WL]%a+$", "^exif:SubjectArea$", "^date:", "^png:", "^tiff:Orientation$" }
local PICTURES = { "^exif:Thumbnail", "^exif:MakerNote$", "^Thumb::" }
-- A part of a file that isn't read any further, with fewer bytes, can't hold a picture that anybody could recognize.
local LARGE = 1000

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

-- Without pictures that are written in it as Base64, such as those that some ComfyUI nodes have as an input. What is around them stays valid JSON.
local function without_pictures(name, text)
	--: is(name, String); is(text, String)
	if name ~= "chara" and name ~= "ccv3" then return bytes_.without_data(text) end
	local content = hash.from_base64(text)
	local new = bytes_.without_data(content)
	return new == content and text or hash.base64(new)
end
--: is_function(without_pictures, { String, String }, { String })

function M.kept(bytes, read, w, h)
	--: is(bytes, String); is(read, readings.Read); is(w, Number); is(h, Number)
	local out, names, left, is_left, damaged = {}, {}, {}, {}, {} --: is(out, List(Chunk)); is(names, Set(String)); is(left, List(String)); is(is_left, Set(String)); is(damaged, List(String))
	local function leave(what)
		--: is(what, String)
		if not is_left[what] then left[#left + 1], is_left[what] = what, true end
	end
	--: is(leave, exif_edits.Leave)
	local function add_text(name, text)
		--: is(name, String); is(text, String)
		names[name] = true
		if is_one_of(name, STALE) or name == "" then return end
		if is_one_of(name, PICTURES) then return leave(name:find("Maker") and "maker note" or "thumbnail") end
		local new = without_pictures(name, text)
		if new ~= text then leave("pictures in texts") end
		if new ~= "" then out[#out + 1] = text_chunk(name, new) end
	end
	--: is_function(add_text, { String, String }, {})
	for _, one in ipairs(read.found.format == "PNG" and in_png.kept(bytes) or {}) do if one.kind == "pHYs" then out[#out + 1] = one end end
	for _, one in ipairs(read.found.blocks) do
		local made, why = nil, nil --: is(made, Optional(Chunk)); is(why, Optional(String))
		if one.kind == "exif" then
			local new, trouble = attempt(function() return exif_edits.cropped(one.bytes, read.found.format == "TIFF", w, h, leave) end)
			made, why = new and { kind = "eXIf", data = new } or nil, trouble
		elseif one.kind == "xmp" then
			if one.name == "Extended XMP" then leave("large XMP data") else
				local new, trouble = attempt(function() return xmps.cropped(one.bytes, w, h, leave) end)
				made, why = new and { kind = "iTXt", data = "XML:com.adobe.xmp\0\0\0\0\0" .. new } or nil, trouble
			end
		elseif one.kind == "iptc" then
			local new, trouble = attempt(function() return iptc.without_pictures(one.bytes, leave) end)
			why = trouble
			if new and new ~= "" then
				local resource = "8BIM\4\4\0\0" .. bytes_.write(#new, 4, false) .. new .. (#new % 2 == 1 and "\0" or "")
				made = { kind = "tEXt", data = "Raw profile type iptc\0" .. founds.raw_profile("iptc", resource) }
			end
		elseif one.kind == "text" then add_text(one.name, one.bytes)
		elseif one.kind == "other" then
			if one.name:find("^Thumbnail") then leave("thumbnail") elseif one.name:find("MPF", 1, true) then leave("other images")
			elseif one.name:find("C2PA", 1, true) then leave("Content Credentials") elseif one.name == "Photoshop layers" then leave("Photoshop layers")
			elseif one.name:find("^Data after") then leave("data after the image") elseif one.size > LARGE then leave("unknown data") end
		end
		if made then out[#out + 1] = made elseif why then damaged[#damaged + 1] = one.name end
	end
	-- What couldn't be read could be anything.
	for _, one in ipairs(read.found.problems) do if one.what ~= "Color profile" and one.what ~= "Metadata in the pixels" and #damaged == 0 then damaged[1] = "damaged metadata" end end
	-- What was in the pixels of the whole image doesn't survive in a part of it.
	local hidden = read.hidden
	if hidden then
		for name, text in pairs(generators.fields_in(hidden.text) or { parameters = hidden.text }) do if not names[name] then add_text(name, text) end end
	end
	local said = {} --: is(said, List(String))
	if #left > 0 then said[1] = words.lines("Left out, as it may show what was cropped off: ", left) end
	if #damaged > 0 then said[#said + 1] = words.lines("Left out, as it's damaged: ", damaged) end
	return out, #said > 0 and table.concat(said, "\n") or nil
end
--: is_function(M.kept, { String, readings.Read, Number, Number }, { List(Chunk), Optional(String) })

return M
