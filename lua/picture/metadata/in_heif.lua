-- Metadata in HEIC and AVIF (ISO/IEC 14496-12 and 23008-12): items beside those of the image, and boxes of others.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers). `without` overwrites them in place, as every other item is found by its offset in the file
local bytes = require("picture.metadata.bytes")
local founds = require("picture.metadata.found")

local M = {}

local number, part = bytes.number, bytes.part
local MOST_BOXES, MOST_ITEMS = 10000, 10000
-- What replaces EXIF and XMP: valid, and without any content. The offset before EXIF says how many bytes are skipped until TIFF begins.
local EMPTY_EXIF, EMPTY_XMP = "\0\0\0\0MM\0*\0\0\0\8\0\0\0\0\0\0", '<x:xmpmeta xmlns:x="adobe:ns:meta/"/>'
-- "C2PA" as a UUID, of a box at the top.
local C2PA = "\216\254\195\214\27\14\72\60\146\151\88\40\135\126\196\129"

--: Box = { kind = String, at = Number, from = Number, to = Number }
--: Extent = { at = Number, size = Number }
--: Item = { id = Number, kind = String, mime = String, extents = List(Extent) }

local function boxes(s, from, to)
	--: is(s, String); is(from, Number); is(to, Number)
	local out, at = {}, from --: is(out, List(Box))
	while at + 7 <= to do
		local size, head = number(s, at, 4, false), 8
		if size == 1 then size, head = number(s, at + 8, 8, false), 16 elseif size == 0 then size = to - at + 1 end
		if size < head or at + size - 1 > to or #out >= MOST_BOXES then error("the file is damaged, or ends too early", 0) end
		out[#out + 1] = { kind = s:sub(at + 4, at + 7), at = at, from = at + head, to = at + size - 1 }
		at = at + size
	end
	return out
end
--: is_function(boxes, { String, Number, Number }, { List(Box) })

local function find(all, kind)
	--: is(all, List(Box)); is(kind, String)
	for _, one in ipairs(all) do if one.kind == kind then return one end end
	return nil
end
--: is_function(find, { List(Box), String }, { Optional(Box) })

-- All that aren't images, or parts of one.
local function items_of(s, meta)
	--: is(s, String); is(meta, Box)
	local inside = boxes(s, meta.from + 4, meta.to)
	local iinf, iloc, idat = find(inside, "iinf"), find(inside, "iloc"), find(inside, "idat")
	local out, by_id = {}, {} --: is(out, List(Item)); is(by_id, Map(Number, Item))
	if not iinf or not iloc then return out end
	for _, one in ipairs(boxes(s, iinf.from + (number(s, iinf.from, 1, false) == 0 and 6 or 8), iinf.to)) do
		local version = number(s, one.from, 1, false)
		if one.kind ~= "infe" or version < 2 then continue end
		local wide = version == 2 and 2 or 4
		local kind_at = one.from + 4 + wide + 2
		local mime = part(s, kind_at, 4) == "mime" and s:sub(kind_at + 4, one.to):match("^%Z*%z(%Z*)") or ""
		local item = { id = number(s, one.from + 4, wide, false), kind = s:sub(kind_at, kind_at + 3), mime = mime, extents = {} } --: is(item, Item)
		if item.kind == "Exif" or item.kind == "mime" then out[#out + 1], by_id[item.id] = item, item end
	end
	local version, sizes, at = number(s, iloc.from, 1, false), number(s, iloc.from + 4, 2, false), iloc.from + 6
	local offset_size, length_size, base_size, index_size = math.floor(sizes / 4096), math.floor(sizes / 256) % 16, math.floor(sizes / 16) % 16, version > 0 and sizes % 16 or 0
	if offset_size > 8 or length_size > 8 or base_size > 8 or index_size > 8 then error("the list of its parts is damaged", 0) end
	local function take(size)
		--: is(size, Number)
		if at + size - 1 > iloc.to then error("the list of its parts is damaged", 0) end
		at = at + size
		return size == 0 and 0 or number(s, at - size, size, false)
	end
	local count = take(version < 2 and 2 or 4)
	if count > MOST_ITEMS then error("it has too many parts", 0) end
	for _ = 1, count do
		local item = by_id[take(version < 2 and 2 or 4)]
		local method = version > 0 and take(2) % 16 or 0
		take(2)
		local base, extents = take(base_size), take(2)
		for _ = 1, extents do
			take(index_size)
			local offset, length = take(offset_size), take(length_size)
			if item then
				-- 0: from the beginning of the file; 1: in "idat".
				local place = method == 0 and base + offset + 1 or method == 1 and idat and idat.from + base + offset or 0
				if place < 1 or place + length - 1 > #s then error("a part is outside of the file", 0) end
				item.extents[#item.extents + 1] = { at = place, size = length > 0 and length or #s - place + 1 }
			end
		end
	end
	return out
end
--: is_function(items_of, { String, Box }, { List(Item) })

local function content(s, item)
	--: is(s, String); is(item, Item)
	local out = {} --: is(out, List(String))
	for i, one in ipairs(item.extents) do out[i] = part(s, one.at, one.size) end
	return table.concat(out)
end
--: is_function(content, { String, Item }, { String })

-- Boxes at the top that are part of the image. Others are from phones, such as the video of a motion photo.
local OF_IMAGE = { ftyp = true, styp = true, meta = true, mdat = true, idat = true, moov = true, moof = true, free = true, skip = true, wide = true } --: is(OF_IMAGE, Set(String))
local function is_other(box) return not OF_IMAGE[box.kind] end
--: is_function(is_other, { Box }, { Boolean })

local function largest(s, meta, found)
	--: is(s, String); is(meta, Box); is(found, founds.Found)
	local iprp = find(boxes(s, meta.from + 4, meta.to), "iprp")
	local ipco = iprp and find(boxes(s, iprp.from, iprp.to), "ipco")
	local w, h = 0, 0
	for _, one in ipairs(ipco and boxes(s, ipco.from, ipco.to) or {}) do
		if one.kind == "ispe" then
			local wide, high = number(s, one.from + 4, 4, false), number(s, one.from + 8, 4, false)
			if wide * high > w * h then w, h = wide, high end
		elseif one.kind == "colr" and s:sub(one.from, one.from + 3) == "prof" then founds.add(found, "icc", "Color profile", s:sub(one.from + 4, one.to)) end
	end
	if w > 0 then found.width, found.height = w, h end
end
--: is_function(largest, { String, Box, founds.Found }, {})

function M.read(s, found)
	--: is(s, String); is(found, founds.Found)
	local all = boxes(s, 1, #s)
	local meta = find(all, "meta")
	for _, one in ipairs(all) do
		if one.kind == "uuid" and s:sub(one.from, one.from + 15) == C2PA then founds.add(found, "other", "Content Credentials (C2PA)", s:sub(one.from, one.to))
		elseif is_other(one) then founds.add(found, "other", "Box " .. bytes.text(one.kind), s:sub(one.from, one.to)) end
	end
	if not meta then return end
	founds.attempt_part(found, "Dimensions", function() largest(s, meta, found) end)
	for _, item in ipairs(items_of(s, meta)) do
		founds.attempt_part(found, item.kind, function()
			local data = content(s, item)
			if item.kind == "Exif" then
				if data:sub(1, #EMPTY_EXIF) ~= EMPTY_EXIF then founds.add(found, "exif", "EXIF", data:sub(5 + number(data, 1, 4, false))) end
			elseif item.mime == "application/rdf+xml" then
				if data:sub(1, #EMPTY_XMP) ~= EMPTY_XMP then founds.add(found, "xmp", "XMP", data) end
			elseif data:find("[^ ]") then founds.add(found, "other", "Item " .. bytes.text(item.mime ~= "" and item.mime or item.kind), data) end
		end)
	end
end
--: is_function(M.read, { String, founds.Found }, {})

function M.without(s)
	--: is(s, String)
	local all, patches = boxes(s, 1, #s), {} --: is(patches, List(bytes.Patch))
	for _, one in ipairs(all) do
		if is_other(one) then
			patches[#patches + 1] = { at = one.at + 4, bytes = "free" }
			patches[#patches + 1] = { at = one.from, bytes = ("\0"):rep(one.to - one.from + 1) }
		end
	end
	local meta = find(all, "meta")
	for _, item in ipairs(meta and items_of(s, meta) or {}) do
		local new = item.kind == "Exif" and EMPTY_EXIF or item.mime == "application/rdf+xml" and EMPTY_XMP or ""
		local size, at, filler = 0, 1, item.kind == "Exif" and "\0" or " "
		for _, one in ipairs(item.extents) do size = size + one.size end
		new = new:sub(1, size) .. filler:rep(size - #new)
		for _, one in ipairs(item.extents) do
			patches[#patches + 1] = { at = one.at, bytes = new:sub(at, at + one.size - 1) }
			at = at + one.size
		end
	end
	return bytes.patched(s, patches)
end
--: is_function(M.without, { String }, { String })

return M
