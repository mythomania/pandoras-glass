-- Metadata in HEIC and AVIF (ISO/IEC 14496-12 and 23008-12): items beside those of the image, and boxes of others.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers). `without` overwrites them in place, as every other item is found by its offset in the file
local bytes = require("image.metadata.bytes")
local founds = require("image.metadata.metadata_blocks")

local M = {}

local number, part = bytes.number, bytes.read_byte_range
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
	--: returns(List(Box))
	local out, position = {}, from --: is(out, List(Box))
	while position + 7 <= to do
		local size, head = number(s, position, 4, false), 8
		if size == 1 then size, head = number(s, position + 8, 8, false), 16 elseif size == 0 then size = to - position + 1 end
		if size < head or position + size - 1 > to or #out >= MOST_BOXES then error("the file is damaged, or ends too early", 0) end
		out[#out + 1] = { kind = s:sub(position + 4, position + 7), at = position, from = position + head, to = position + size - 1 }
		position = position + size
	end
	return out
end

local function find(all, kind)
	--: is(all, List(Box)); is(kind, String)
	--: returns(Optional(Box))
	for _, box in ipairs(all) do if box.kind == kind then return box end end
	return nil
end

-- All that aren't images, or parts of one.
local function items_of(s, meta)
	--: is(s, String); is(meta, Box)
	--: returns(List(Item))
	local inside = boxes(s, meta.from + 4, meta.to)
	local iinf, iloc, idat = find(inside, "iinf"), find(inside, "iloc"), find(inside, "idat")
	local items, by_id = {}, {} --: is(items, List(Item)); is(by_id, Map(Number, Item))
	if not iinf or not iloc then return items end
	for _, box in ipairs(boxes(s, iinf.from + (number(s, iinf.from, 1, false) == 0 and 6 or 8), iinf.to)) do
		local version = number(s, box.from, 1, false)
		if box.kind ~= "infe" or version < 2 then continue end
		local width = version == 2 and 2 or 4
		local kind_at = box.from + 4 + width + 2
		local mime = part(s, kind_at, 4) == "mime" and s:sub(kind_at + 4, box.to):match("^%Z*%z(%Z*)") or ""
		local item = { id = number(s, box.from + 4, width, false), kind = s:sub(kind_at, kind_at + 3), mime = mime, extents = {} } --: is(item, Item)
		if item.kind == "Exif" or item.kind == "mime" then items[#items + 1], by_id[item.id] = item, item end
	end
	local version, sizes, at = number(s, iloc.from, 1, false), number(s, iloc.from + 4, 2, false), iloc.from + 6
	local offset_size, length_size, base_size, index_size = math.floor(sizes / 4096), math.floor(sizes / 256) % 16, math.floor(sizes / 16) % 16, version > 0 and sizes % 16 or 0
	if offset_size > 8 or length_size > 8 or base_size > 8 or index_size > 8 then error("the list of its parts is damaged", 0) end
	local function take(size)
		--: is(size, Number)
		--: returns(Number)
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
	return items
end

local function content(s, item)
	--: is(s, String); is(item, Item)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i, one in ipairs(item.extents) do parts[i] = part(s, one.at, one.size) end
	return table.concat(parts)
end

-- Boxes at the top that are part of the image. Others are from phones, such as the video of a motion photo.
local OF_IMAGE = { ftyp = true, styp = true, meta = true, mdat = true, idat = true, moov = true, moof = true, free = true, skip = true, wide = true } --: is(OF_IMAGE, Set(String))
local function is_other(box)
	--: is(box, Box)
	--: returns(Boolean)
	return not OF_IMAGE[box.kind]
end

local function largest(s, meta, found)
	--: is(s, String); is(meta, Box); is(found, founds.Found)
	--: returns()
	local iprp = find(boxes(s, meta.from + 4, meta.to), "iprp")
	local ipco = iprp and find(boxes(s, iprp.from, iprp.to), "ipco")
	local w, h = 0, 0
	for _, box in ipairs(ipco and boxes(s, ipco.from, ipco.to) or {}) do
		if box.kind == "ispe" then
			local width, height = number(s, box.from + 4, 4, false), number(s, box.from + 8, 4, false)
			if width * height > w * h then w, h = width, height end
		elseif box.kind == "colr" and s:sub(box.from, box.from + 3) == "prof" then founds.add_block(found, "icc", "Color profile", s:sub(box.from + 4, box.to)) end
	end
	if w > 0 then found.width, found.height = w, h end
end

function M.read(s, found)
	--: is(s, String); is(found, founds.Found)
	--: returns()
	local all = boxes(s, 1, #s)
	local meta = find(all, "meta")
	for _, box in ipairs(all) do
		if box.kind == "uuid" and s:sub(box.from, box.from + 15) == C2PA then founds.add_block(found, "other", "Content Credentials (C2PA)", s:sub(box.from, box.to))
		elseif is_other(box) then founds.add_block(found, "other", "Box " .. bytes.text(box.kind), s:sub(box.from, box.to)) end
	end
	if not meta then return end
	founds.attempt_part(found, "Dimensions", function() largest(s, meta, found) end)
	for _, item in ipairs(items_of(s, meta)) do
		founds.attempt_part(found, item.kind, function()
			local data = content(s, item)
			if item.kind == "Exif" then
				if data:sub(1, #EMPTY_EXIF) ~= EMPTY_EXIF then founds.add_block(found, "exif", "EXIF", data:sub(5 + number(data, 1, 4, false))) end
			elseif item.mime == "application/rdf+xml" then
				if data:sub(1, #EMPTY_XMP) ~= EMPTY_XMP then founds.add_block(found, "xmp", "XMP", data) end
			elseif data:find("[^ ]") then founds.add_block(found, "other", "Item " .. bytes.text(item.mime ~= "" and item.mime or item.kind), data) end
		end)
	end
end

function M.remove_metadata(s)
	--: is(s, String)
	--: returns(String)
	local all, patches = boxes(s, 1, #s), {} --: is(patches, List(bytes.Patch))
	for _, box in ipairs(all) do
		if is_other(box) then
			patches[#patches + 1] = { at = box.at + 4, bytes = "free" }
			patches[#patches + 1] = { at = box.from, bytes = ("\0"):rep(box.to - box.from + 1) }
		end
	end
	local meta = find(all, "meta")
	for _, item in ipairs(meta and items_of(s, meta) or {}) do
		local new = item.kind == "Exif" and EMPTY_EXIF or item.mime == "application/rdf+xml" and EMPTY_XMP or ""
		local size, position, filler = 0, 1, item.kind == "Exif" and "\0" or " "
		for _, one in ipairs(item.extents) do size = size + one.size end
		new = new:sub(1, size) .. filler:rep(size - #new)
		for _, one in ipairs(item.extents) do
			patches[#patches + 1] = { at = one.at, bytes = new:sub(position, position + one.size - 1) }
			position = position + one.size
		end
	end
	return bytes.patched(s, patches)
end

return M
