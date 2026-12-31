-- Metadata in WebP (RFC 9649).
--
--   webp(png) -> a Container (metadata.containers). png: metadata.in_png's, as a program that converts PNG to WebP keeps the chunks of the PNG in one called "PNGC" (chub-mirrorer)
local bytes = require("image.metadata.bytes")
local founds = require("image.metadata.metadata_blocks")
local in_png = require("image.metadata.in_png")
local tiffs = require("image.metadata.tiff")

local number, part = bytes.number, bytes.read_byte_range
local NEEDED = { VP8X = true, ["VP8 "] = true, VP8L = true, ALPH = true, ANIM = true, ANMF = true, ICCP = true } --: is(NEEDED, Set(String))
-- Bits in the first byte of VP8X: which chunks there are.
local HAS_XMP, HAS_EXIF, IS_ANIMATED = 4, 8, 2

--: Chunk = { kind = String, at = Number, size = Number }
--: ReadChunks = Function({ founds.Found, String, List(in_png.Placed) }, {})

local function chunks(s, failed)
	--: is(s, String); is(failed, Optional(Function({ String }, {})))
	--: returns(List(Chunk), Number)
	local out, position, ends = {}, 13, math.min(#s, number(s, 5, 4, true) + 8) --: is(out, List(Chunk))
	while position + 7 <= ends do
		local size = number(s, position + 4, 4, true)
		if position + 7 + size > #s then
			if not failed then error("the file is truncated", 0) end
			failed("the file is truncated")
			return out, #s + 1
		end
		out[#out + 1] = { kind = s:sub(position, position + 3), at = position, size = size }
		position = position + 8 + size + size % 2
	end
	return out, ends + 1
end

return function(read_png_chunks)
	--: is(read_png_chunks, ReadChunks)
	return { read = function(s, found)
		--: is(s, String); is(found, founds.Found)
		local all, ends = chunks(s, function(error_message) founds.fail(found, "File", error_message) end)
		found.bits = 8
		for _, chunk in ipairs(all) do
			local from, kind = chunk.at + 8, chunk.kind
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
				elseif kind == "ICCP" then founds.add_block(found, "icc", "Color profile", part(s, from, chunk.size))
				elseif kind == "EXIF" then founds.add_block(found, "exif", "EXIF", (part(s, from, chunk.size):gsub("^Exif%z%z", "")))
				elseif kind == "XMP " then founds.add_block(found, "xmp", "XMP", part(s, from, chunk.size))
				elseif kind == "PNGC" then
					local inside = part(s, from, chunk.size)
					read_png_chunks(found, inside, (in_png.chunks(inside, 1, function(error_message) founds.fail(found, "PNGC", error_message) end)))
				elseif not NEEDED[kind] then founds.add_block(found, "other", "Chunk " .. bytes.text(kind), part(s, from, chunk.size)) end
			end)
		end
		if ends <= #s then founds.add_block(found, "other", "Data after the image", s:sub(ends)) end
	end, without = function(s, way)
		--: is(s, String); is(way, Number)
		local parts = {} --: is(parts, List(String))
		for _, chunk in ipairs((chunks(s, nil))) do
			if not NEEDED[chunk.kind] then continue end
			local data = part(s, chunk.at + 8, chunk.size)
			if chunk.kind == "VP8X" then
				local flags = data:byte(1) or 0
				if math.floor(flags / HAS_XMP) % 2 == 1 then flags = flags - HAS_XMP end
				if math.floor(flags / HAS_EXIF) % 2 == 1 and way == 1 then flags = flags - HAS_EXIF end
				data = string.char(flags) .. data:sub(2)
			end
			parts[#parts + 1] = chunk.kind .. bytes.write(#data, 4, true) .. data .. (#data % 2 == 1 and "\0" or "")
		end
		if way ~= 1 then
			local exif = tiffs.orientation(way)
			parts[#parts + 1] = "EXIF" .. bytes.write(#exif, 4, true) .. exif .. (#exif % 2 == 1 and "\0" or "")
		end
		local all = table.concat(parts)
		return "RIFF" .. bytes.write(#all + 4, 4, true) .. "WEBP" .. all
	end }
end
