-- EXIF for a cropped image.
--
--   cropped(bytes, is_file, w, h, way, leave) -> EXIF for the cropped image of w x h, as it's stored, or nil if it would be empty. way: its new orientation, 1 if it's already applied. is_file: `bytes` is a TIFF file. Raises an error if it can't be read
--     It's written from scratch with only the lists Image, Exif, GPS and Interoperability. So data that no tag points to is lost, such as a preview that only the maker note refers to
--     leave(what): called for everything that is left out because it may contain a picture
local bytes = require("picture.metadata.bytes")
local exif_tags = require("picture.metadata.exif_tags")
local in_tiff = require("picture.metadata.in_tiff")
local tiffs = require("picture.metadata.tiff")

local M = {}

--: Leave = Function({ String }, {})

local WIDTHS, HEIGHTS = { [256] = true, [40962] = true }, { [257] = true, [40963] = true } --: is(WIDTHS, Set(Number)); is(HEIGHTS, Set(Number))
-- Which lists can contain which. This also prevents cycles in damaged files.
local INSIDE = { Image = { [34665] = "Exif", [34853] = "GPS" }, Exif = { [40965] = "Interoperability" } } --: is(INSIDE, Map(String, Map(Number, String)))
-- Outdated: the subject's position. Handled as separate blocks: XMP, IPTC and Photoshop data. Offsets of image data: strips, tiles, JPEG. Pointers to other lists are written again.
local GONE = { [37396] = true, [41492] = true, [700] = true, [33723] = true, [34377] = true, [34675] = true, [273] = true, [279] = true, [324] = true, [325] = true, [513] = true, [514] = true, [34665] = true, [34853] = true, [40965] = true } --: is(GONE, Set(Number))
local PICTURES = { [330] = "other images", [37724] = "Photoshop layers", [37500] = "maker note", [50740] = "maker note" } --: is(PICTURES, Map(Number, String))
-- Bytes. Larger values are only kept if they're text.
local LARGE = 1000

local function is_harmless(tiff, name, tag)
	--: is(tiff, tiffs.Tiff); is(name, String); is(tag, tiffs.Tag)
	if tag.size <= LARGE then return true end
	if exif_tags.label(name, tag.number) == "Tag " .. tag.number then return false end
	local text = exif_tags.is_text(name, tag) and exif_tags.value(tiff, name, tag)
	return text and not text:find("[%z\1-\8\14-\31]") and not bytes.has_data(text) or false
end
--: is_function(is_harmless, { tiffs.Tiff, String, tiffs.Tag }, { Boolean })

-- Writes a list, followed by the lists it points to; "" if it's empty. at: its offset in the new EXIF.
local function copy(tiff, name, at, is_file, leave)
	--: is(tiff, tiffs.Tiff); is(name, String); is(at, Number); is(is_file, Boolean); is(leave, Leave)
	local own = nil --: is(own, Optional(tiffs.List_))
	for _, one in ipairs(tiff.lists) do if one.name == name and not own then own = one end end
	if not own then return "" end
	local tags, inner = {}, INSIDE[name] or {} --: is(tags, List(tiffs.Tag)); is(inner, Map(Number, String))
	for _, tag in ipairs(own.tags) do
		local number = tag.number
		local list = inner[number]
		if list then
			if copy(tiff, list, 0, is_file, function() end) ~= "" then tags[#tags + 1] = tag end
		elseif PICTURES[number] then leave(PICTURES[number] or "")
		elseif not GONE[number] and not (is_file and name == "Image" and in_tiff.NEEDED[number]) then
			if is_harmless(tiff, name, tag) then tags[#tags + 1] = tag else leave("unknown data") end
		end
	end
	if #tags == 0 then return "" end
	local head, data, next_at = { bytes.write(#tags, 2, tiff.is_little) }, {}, at + 2 + #tags * 12 + 4 --: is(head, List(String)); is(data, List(String))
	for _, tag in ipairs(tags) do
		local list, value = inner[tag.number], bytes.part(tiff.bytes, tag.at, tag.size)
		local begins = bytes.part(tiff.bytes, tag.entry_at, 4)
		if list then
			local made = copy(tiff, list, next_at, is_file, leave)
			head[#head + 1] = begins:sub(1, 2) .. bytes.write(4, 2, tiff.is_little) .. bytes.write(1, 4, tiff.is_little) .. bytes.write(next_at, 4, tiff.is_little)
			data[#data + 1], next_at = made, next_at + #made
		else
			-- Drop anything hidden after the terminating zero.
			if tag.kind == 2 then value = tiffs.text(tiff, tag) .. "\0" end
			head[#head + 1] = begins .. bytes.write(tag.kind == 2 and #value or tag.count, 4, tiff.is_little)
			if #value <= 4 then head[#head + 1] = value .. ("\0"):rep(4 - #value)
			else
				value = value .. (#value % 2 == 1 and "\0" or "")
				head[#head + 1] = bytes.write(next_at, 4, tiff.is_little)
				data[#data + 1], next_at = value, next_at + #value
			end
		end
	end
	return table.concat(head) .. "\0\0\0\0" .. table.concat(data)
end
--: is_function(copy, { tiffs.Tiff, String, Number, Boolean, Leave }, { String })

function M.cropped(s, is_file, w, h, way, leave)
	--: is(s, String); is(is_file, Boolean); is(w, Number); is(h, Number); is(way, Number); is(leave, Leave)
	local old = tiffs.open(s, is_file)
	for _, list in ipairs(old.lists) do
		if list.name == "Thumbnail" then leave("thumbnail") elseif list.name:find("^Page ") or list.name == "Other image" then leave("other images") end
	end
	local list = copy(old, "Image", 8, is_file, leave)
	if list == "" then return nil end
	local tiff = tiffs.open(s:sub(1, 4) .. bytes.write(8, 4, old.is_little) .. list, false)
	local patches = {} --: is(patches, List(bytes.Patch))
	for _, one in ipairs(tiff.lists) do
		for _, tag in ipairs(one.tags) do
			local number, size = tag.number, tag.kind == 3 and 2 or 4
			local value = number == tiffs.ORIENTATION and way or WIDTHS[number] and w or HEIGHTS[number] and h or nil
			if value and one.name ~= "GPS" and tag.count == 1 and (tag.kind == 3 or tag.kind == 4) and value < 256 ^ size then patches[#patches + 1] = { at = tag.at, bytes = bytes.write(value, size, tiff.is_little) } end
		end
	end
	return bytes.patched(tiff.bytes, patches)
end
--: is_function(M.cropped, { String, Boolean, Number, Number, Number, Leave }, { Optional(String) })

return M
