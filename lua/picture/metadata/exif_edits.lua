-- EXIF for an image that was changed.
--
--   cropped(bytes, is_file, w, h) -> EXIF for a part of the image of w x h that has its orientation applied: with these dimensions, and without the thumbnail. is_file: these bytes are a whole TIFF file, of which only what describes the image is taken
--     Raises an error if it can't be read. Otherwise it's changed in place, so that all offsets stay valid, also those in a maker note, whose format only its maker knows
local bytes = require("picture.metadata.bytes")
local in_tiff = require("picture.metadata.in_tiff")
local tiffs = require("picture.metadata.tiff")

local M = {}

-- Where the subject is.
local PLACES = { [37396] = true, [41492] = true } --: is(PLACES, Set(Number))
local WIDTHS, HEIGHTS = { [256] = true, [40962] = true }, { [257] = true, [40963] = true } --: is(WIDTHS, Set(Number)); is(HEIGHTS, Set(Number))
local LISTS = { [34665] = "Exif", [34853] = "GPS", [40965] = "Interoperability" } --: is(LISTS, Map(Number, String))
-- XMP, IPTC, Photoshop's resources and layers, which are taken from the file on their own, or not at all.
local ELSEWHERE = { [700] = true, [33723] = true, [34377] = true, [37724] = true, [330] = true } --: is(ELSEWHERE, Set(Number))

-- A list as new EXIF, with those that it leads to behind it. at: where it begins, from 0.
local function copy(tiff, name, at)
	--: is(tiff, tiffs.Tiff); is(name, String); is(at, Number)
	local own = nil --: is(own, Optional(tiffs.List_))
	for _, one in ipairs(tiff.lists) do if one.name == name and not own then own = one end end
	if not own then return "" end
	local tags = {} --: is(tags, List(tiffs.Tag))
	for _, tag in ipairs(own.tags) do if not (name == "Image" and in_tiff.NEEDED[tag.number]) and not ELSEWHERE[tag.number] then tags[#tags + 1] = tag end end
	local head, data, next_at = { bytes.write(#tags, 2, tiff.is_little) }, {}, at + 2 + #tags * 12 + 4 --: is(head, List(String)); is(data, List(String))
	for _, tag in ipairs(tags) do
		local inside, value = LISTS[tag.number], bytes.part(tiff.bytes, tag.at, tag.size)
		local begins = bytes.part(tiff.bytes, tag.entry_at, 8)
		if inside then
			local list = copy(tiff, inside, next_at)
			head[#head + 1] = begins .. bytes.write(next_at, 4, tiff.is_little)
			data[#data + 1], next_at = list, next_at + #list
		elseif #value <= 4 then head[#head + 1] = begins .. value .. ("\0"):rep(4 - #value)
		else
			value = value .. (#value % 2 == 1 and "\0" or "")
			head[#head + 1] = begins .. bytes.write(next_at, 4, tiff.is_little)
			data[#data + 1], next_at = value, next_at + #value
		end
	end
	return table.concat(head) .. "\0\0\0\0" .. table.concat(data)
end
--: is_function(copy, { tiffs.Tiff, String, Number }, { String })

function M.cropped(s, is_file, w, h)
	--: is(s, String); is(is_file, Boolean); is(w, Number); is(h, Number)
	local tiff = tiffs.open(s, is_file)
	if is_file then
		s = s:sub(1, 4) .. bytes.write(8, 4, tiff.is_little) .. copy(tiff, "Image", 8)
		tiff = tiffs.open(s, false)
	end
	local patches = {} --: is(patches, List(bytes.Patch))
	for _, list in ipairs(tiff.lists) do
		for _, tag in ipairs(list.tags) do
			local number, size = tag.number, tag.kind == 3 and 2 or 4
			local value = number == tiffs.ORIENTATION and 1 or WIDTHS[number] and w or HEIGHTS[number] and h or nil
			if value and tag.count == 1 and (tag.kind == 3 or tag.kind == 4) and value < 256 ^ size then patches[#patches + 1] = { at = tag.at, bytes = bytes.write(value, size, tiff.is_little) } end
		end
	end
	tiff = tiffs.open(bytes.patched(s, patches), false)
	return bytes.patched(tiff.bytes, tiffs.without(tiff, function(list, tag) return list.name == "Thumbnail" or PLACES[tag.number] == true end))
end
--: is_function(M.cropped, { String, Boolean, Number, Number }, { String })

return M
