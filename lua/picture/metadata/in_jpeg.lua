-- Metadata in JPEG (ITU-T T.81): segments before the image data, and data after its end.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers)
--   segments(bytes) -> all of them up to the end of the image. Raises an error if it's cut off. is_frame(marker): whether this one begins a frame, which has the size (SOF)
local bytes = require("picture.metadata.bytes")
local founds = require("picture.metadata.found")
local tiffs = require("picture.metadata.tiff")

local M = {}

local number = bytes.number
local SOS, EOI, COM, APP0, APP15 = 0xDA, 0xD9, 0xFE, 0xE0, 0xEF
local EXIF, XMP, EXTENDED, ICC, PHOTOSHOP = "Exif\0", "http://ns.adobe.com/xap/1.0/\0", "http://ns.adobe.com/xmp/extension/\0", "ICC_PROFILE\0", "Photoshop 3.0\0"
-- Of extended XMP, which can have whole images in it.
local MOST_EXTENDED = 16 * 2 ^ 20

-- at: of the marker. to: the last byte, for SOS with the image data after it.
--: Segment = { marker = Number, at = Number, from = Number, to = Number }

-- Up to and with EOI; then where the rest of the file begins.
local function segments(s, failed)
	--: is(s, String); is(failed, Optional(Function({ String }, {})))
	local out, at = {}, 3 --: is(out, List(Segment))
	local function fail(why)
		--: is(why, String)
		if not failed then error(why, 0) end
		failed(why)
		return out, #s + 1
	end
	--: is_function(fail, { String }, { List(Segment), Number })
	while true do
		-- Any number of 0xFF can be before a marker.
		at = s:match("^\255*()\255[^\255]", at) or at
		if at + 1 > #s then return fail("the file ends too early") end
		if s:byte(at) ~= 0xFF then return fail("there is no marker where one should be") end
		local marker = s:byte(at + 1) or 0
		if marker == EOI then
			out[#out + 1] = { marker = marker, at = at, from = at + 2, to = at + 1 }
			return out, at + 2
		elseif marker == 1 or marker >= 0xD0 and marker <= 0xD7 then
			at = at + 2
		else
			local size = at + 3 <= #s and number(s, at + 2, 2, false) or 0
			local to = at + 1 + size
			if size < 2 or to > #s then return fail("the file ends too early") end
			if marker == SOS then
				local stop = s:find("\255[^%z\255\208-\215]", to + 1)
				if not stop then return fail("the file ends inside of the image") end
				to = stop - 1
			end
			out[#out + 1] = { marker = marker, at = at, from = at + 4, to = to }
			at = to + 1
		end
	end
end
--: is_function(segments, { String, Optional(Function({ String }, {})) }, { List(Segment), Number })

function M.segments(s)
	--: is(s, String)
	return (segments(s, nil))
end
--: is_function(M.segments, { String }, { List(Segment) })

function M.is_frame(marker) return marker >= 0xC0 and marker <= 0xCF and marker ~= 0xC4 and marker ~= 0xC8 and marker ~= 0xCC end
--: is_function(M.is_frame, { Number }, { Boolean })

local function label_of(marker, data)
	--: is(marker, Number); is(data, String)
	local app = "APP" .. marker - APP0
	if data:sub(1, 4) == "MPF\0" then return "Other images (MPF)" end
	if data:sub(1, 5) == "JFXX\0" then return "Thumbnail (JFIF)" end
	if marker == 0xEB and data:sub(1, 2) == "JP" then return "Content Credentials (C2PA)" end
	local name = data:match("^([%w%p ]+)%z")
	return name and #name < 60 and app .. " (" .. name .. ")" or app
end
--: is_function(label_of, { Number, String }, { String })

function M.read(s, found)
	--: is(s, String); is(found, founds.Found)
	local all, ends = segments(s, function(why) founds.fail(found, "File", why) end)
	local extended, sizes, profiles, resources = {}, {}, {}, {}
	--: is(extended, Map(String, List(bytes.Patch))); is(sizes, Map(String, Number)); is(profiles, List(String)); is(resources, List(String))
	for _, one in ipairs(all) do
		local marker = one.marker
		if M.is_frame(marker) and not found.width then
			founds.attempt_part(found, "Dimensions", function() found.bits, found.height, found.width = number(s, one.from, 1, false), number(s, one.from + 1, 2, false), number(s, one.from + 3, 2, false) end)
		end
		if marker ~= COM and (marker < APP0 or marker > APP15) then continue end
		local data = s:sub(one.from, one.to)
		founds.attempt_part(found, "Segment at " .. one.at - 1, function()
			if marker == COM then founds.add(found, "text", "Comment", bytes.text((data:gsub("%z+$", ""))))
			elseif marker == APP0 and data:sub(1, 5) == "JFIF\0" then
				if #data > 14 then founds.add(found, "other", "Thumbnail (JFIF)", data:sub(15)) end
			elseif marker == 0xE1 and data:sub(1, #EXIF) == EXIF then founds.add(found, "exif", "EXIF", data:sub(#EXIF + 2))
			elseif marker == 0xE1 and data:sub(1, #XMP) == XMP then founds.add(found, "xmp", "XMP", data:sub(#XMP + 1))
			elseif marker == 0xE1 and data:sub(1, #EXTENDED) == EXTENDED then
				-- The hash that all parts of one have in common, its whole size, and where this part goes.
				local id, size, at = data:sub(#EXTENDED + 1, #EXTENDED + 32), number(data, #EXTENDED + 33, 4, false), number(data, #EXTENDED + 37, 4, false)
				local parts = extended[id] or {} --: is(parts, List(bytes.Patch))
				extended[id], sizes[id] = parts, size
				parts[#parts + 1] = { at = at + 1, bytes = data:sub(#EXTENDED + 41) }
			elseif marker == 0xE2 and data:sub(1, #ICC) == ICC then profiles[number(data, #ICC + 1, 1, false)] = data:sub(#ICC + 3)
			elseif marker == 0xED and data:sub(1, #PHOTOSHOP) == PHOTOSHOP then resources[#resources + 1] = data:sub(#PHOTOSHOP + 1)
			elseif marker == 0xEE and data:sub(1, 5) == "Adobe" then return
			else founds.add(found, "other", label_of(marker, data), data) end
		end)
	end
	for id, parts in pairs(extended) do
		founds.attempt_part(found, "Extended XMP", function()
			local size, at, out = sizes[id] or 0, 1, {} --: is(out, List(String))
			if size > MOST_EXTENDED then error("it's larger than 16 MB", 0) end
			table.sort(parts, function(a, b) return a.at < b.at end)
			for _, one in ipairs(parts) do
				if one.at ~= at then error("a part is missing", 0) end
				out[#out + 1] = one.bytes
				at = at + #one.bytes
			end
			if at ~= size + 1 then error("a part is missing", 0) end
			founds.add(found, "xmp", "Extended XMP", table.concat(out))
		end)
	end
	if next(profiles) then founds.attempt_part(found, "Color profile", function() founds.add(found, "icc", "Color profile", table.concat(profiles)) end) end
	-- Resources can be spread over several segments.
	if #resources > 0 then founds.attempt_part(found, "Photoshop resources", function() founds.resources(found, table.concat(resources)) end) end
	if ends <= #s then founds.add(found, "other", "Data after the image", s:sub(ends)) end
end
--: is_function(M.read, { String, founds.Found }, {})

function M.without(s, way)
	--: is(s, String); is(way, Number)
	local out, is_said = { "\255\216" }, way == 1 --: is(out, List(String)); is(is_said, Boolean)
	local function say()
		if is_said then return end
		is_said = true
		local exif = EXIF .. "\0" .. tiffs.orientation(way)
		out[#out + 1] = "\255\225" .. bytes.write(#exif + 2, 2, false) .. exif
	end
	for _, one in ipairs((segments(s, nil))) do
		local marker, data = one.marker, s:sub(one.from, one.from + 15)
		if marker == APP0 and data:sub(1, 5) == "JFIF\0" then
			-- The last two bytes are the size of a thumbnail.
			out[#out + 1] = "\255\224\0\16" .. bytes.part(s, one.from, 12) .. "\0\0"
			say()
			continue
		end
		local is_kept = marker == 0xE2 and data:sub(1, #ICC) == ICC or marker == 0xEE and data:sub(1, 5) == "Adobe" or marker ~= COM and (marker < APP0 or marker > APP15)
		if is_kept then
			say()
			out[#out + 1] = s:sub(one.at, one.to)
		end
	end
	return table.concat(out)
end
--: is_function(M.without, { String, Number }, { String })

return M
