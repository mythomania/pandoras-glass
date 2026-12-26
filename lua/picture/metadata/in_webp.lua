-- Metadata in WebP (RFC 9649).
--
--   webp(png) -> a Container (metadata.containers). png: metadata.in_png's, as a program that converts PNG to WebP keeps the chunks of the PNG in one called "PNGC" (chub-mirrorer)
local bytes = require("picture.metadata.bytes")
local founds = require("picture.metadata.found")
local in_png = require("picture.metadata.in_png")
local tiffs = require("picture.metadata.tiff")

local number, part = bytes.number, bytes.part
local NEEDED = { VP8X = true, ["VP8 "] = true, VP8L = true, ALPH = true, ANIM = true, ANMF = true, ICCP = true } --: is(NEEDED, Set(String))
-- Bits in the first byte of VP8X: which chunks there are.
local HAS_XMP, HAS_EXIF, IS_ANIMATED = 4, 8, 2

--: Chunk = { kind = String, at = Number, size = Number }
--: ReadChunks = Function({ founds.Found, String, List(in_png.Placed) }, {})

local function chunks(s, failed)
	--: is(s, String); is(failed, Optional(Function({ String }, {})))
	local out, at, ends = {}, 13, math.min(#s, number(s, 5, 4, true) + 8) --: is(out, List(Chunk))
	while at + 7 <= ends do
		local size = number(s, at + 4, 4, true)
		if at + 7 + size > #s then
			if not failed then error("the file ends too early", 0) end
			failed("the file ends too early")
			return out, #s + 1
		end
		out[#out + 1] = { kind = s:sub(at, at + 3), at = at, size = size }
		at = at + 8 + size + size % 2
	end
	return out, ends + 1
end
--: is_function(chunks, { String, Optional(Function({ String }, {})) }, { List(Chunk), Number })

return function(read_png_chunks)
	--: is(read_png_chunks, ReadChunks)
	return { read = function(s, found)
		--: is(s, String); is(found, founds.Found)
		local all, ends = chunks(s, function(why) founds.fail(found, "File", why) end)
		found.bits = 8
		for _, one in ipairs(all) do
			local from, kind = one.at + 8, one.kind
			founds.attempt_part(found, bytes.text(kind), function()
				if kind == "VP8X" then
					found.width, found.height = number(s, from + 4, 3, true) + 1, number(s, from + 7, 3, true) + 1
					found.is_animated = math.floor(number(s, from, 1, true) / IS_ANIMATED) % 2 == 1
				elseif kind == "VP8L" then
					found.is_lossless = true
					local size = number(s, from + 1, 4, true)
					found.width, found.height = found.width or size % 2 ^ 14 + 1, found.height or math.floor(size / 2 ^ 14) % 2 ^ 14 + 1
				elseif kind == "VP8 " then
					found.width, found.height = found.width or number(s, from + 6, 2, true) % 2 ^ 14, found.height or number(s, from + 8, 2, true) % 2 ^ 14
				elseif kind == "ICCP" then founds.add(found, "icc", "Color profile", part(s, from, one.size))
				elseif kind == "EXIF" then founds.add(found, "exif", "EXIF", (part(s, from, one.size):gsub("^Exif%z%z", "")))
				elseif kind == "XMP " then founds.add(found, "xmp", "XMP", part(s, from, one.size))
				elseif kind == "PNGC" then
					local inside = part(s, from, one.size)
					read_png_chunks(found, inside, (in_png.chunks(inside, 1, function(why) founds.fail(found, "PNGC", why) end)))
				elseif not NEEDED[kind] then founds.add(found, "other", "Chunk " .. bytes.text(kind), part(s, from, one.size)) end
			end)
		end
		if ends <= #s then founds.add(found, "other", "Data after the image", s:sub(ends)) end
	end, without = function(s, way)
		--: is(s, String); is(way, Number)
		local out = {} --: is(out, List(String))
		for _, one in ipairs((chunks(s, nil))) do
			if not NEEDED[one.kind] then continue end
			local data = part(s, one.at + 8, one.size)
			if one.kind == "VP8X" then
				local flags = data:byte(1) or 0
				if math.floor(flags / HAS_XMP) % 2 == 1 then flags = flags - HAS_XMP end
				if math.floor(flags / HAS_EXIF) % 2 == 1 and way == 1 then flags = flags - HAS_EXIF end
				data = string.char(flags) .. data:sub(2)
			end
			out[#out + 1] = one.kind .. bytes.write(#data, 4, true) .. data .. (#data % 2 == 1 and "\0" or "")
		end
		if way ~= 1 then
			local exif = tiffs.orientation(way)
			out[#out + 1] = "EXIF" .. bytes.write(#exif, 4, true) .. exif .. (#exif % 2 == 1 and "\0" or "")
		end
		local all = table.concat(out)
		return "RIFF" .. bytes.write(#all + 4, 4, true) .. "WEBP" .. all
	end }
end
