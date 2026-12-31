-- Metadata in PNG (third edition), and in the chunks of one that a WebP file has in "PNGC".
--
--   png(inflate) -> a Container (metadata.containers); besides:
--     chunks(bytes, at) -> the chunks from there on, up to IEND. Raises an error at the first one that is cut off, unless `failed` is given: then it's called with the reason
--     read_chunks(found, chunks)
--     kept(bytes) -> the chunks that say how the pixels are to be understood, for a file with the same pixels: colors and pixel density. Of a file that is cut off, those that are there
--   chunk(kind, data): one that draw.png_file writes
local bytes = require("image.metadata.bytes")
local founds = require("image.metadata.metadata_blocks")
local png_file = require("draw.png_file")
local tiffs = require("image.metadata.tiff")

local M = {}

--: local Chunk = png_file.Chunk
--: Placed = { chunk_type = String, at = Number, size = Number }

M.BEGINS = "\137PNG\r\n\26\n"
local number, part = bytes.number, bytes.read_byte_range
local XMP = "XML:com.adobe.xmp"
-- What a file needs to be seen as before: the pixels, transparency, animation, colors, and how large it is meant to be.
local COLORS = { gAMA = true, cHRM = true, sRGB = true, iCCP = true, cICP = true, mDCV = true, cLLI = true } --: is(COLORS, Set(String))
local NEEDED = { IHDR = true, PLTE = true, IDAT = true, IEND = true, tRNS = true, bKGD = true, sBIT = true, hIST = true, pHYs = true, acTL = true, fcTL = true, fdAT = true } --: is(NEEDED, Set(String))
local NAMES = { tIME = "Modification time", caBX = "Content Credentials (C2PA)", sPLT = "Suggested palette", vpAg = "Virtual page", oFFs = "Offset" } --: is(NAMES, Map(String, String))

function M.chunks(s, position, failed)
	--: is(s, String); is(position, Number); is(failed, Optional(Function({ String }, {})))
	--: returns(List(Placed), Number)
	local out = {} --: is(out, List(Placed))
	while position <= #s do
		local size = position + 11 <= #s and number(s, position, 4, false) or 0
		local kind = s:sub(position + 4, position + 7)
		if position + 11 + size > #s then
			local why = "the file is truncated in a chunk (" .. bytes.text(kind) .. ")"
			if not failed then error(why, 0) end
			failed(why)
			break
		end
		out[#out + 1] = { chunk_type = kind, at = position, size = size }
		position = position + 12 + size
		if kind == "IEND" then break end
	end
	return out, position
end

function M.png(inflate)
	--: is(inflate, bytes.Inflate)
	--: returns({ read_chunks = Function({ founds.Found, String, List(Placed) }, {}), read = Function({ String, founds.Found }, {}), without = Function({ String, Number, Function({ String, String }, { String }) }, { String }) })
	-- The keyword and the text of a chunk (11.3.3).
	local function text_of(kind, data)
		--: is(kind, String); is(data, String)
		--: returns(String, String)
		local keyword, rest = data:match("^(%Z*)%z(.*)$")
		if not keyword or not rest then error("it has no keyword", 0) end
		local name = bytes.text(keyword)
		if kind == "tEXt" then return name, bytes.text(rest) end
		if kind == "zTXt" then return name, bytes.text(inflate(rest:sub(2), founds.MOST_TEXT)) end
		local text = rest:match("^..%Z*%z%Z*%z(.*)$")
		if not text then error("it ends too early", 0) end
		return name, bytes.text(rest:byte(1) == 1 and inflate(text, founds.MOST_TEXT) or text)
	end
	local function read_chunks(found, s, all)
		--: is(found, founds.Found); is(s, String); is(all, List(Placed))
		--: returns()
		local left = founds.MOST_TEXT
		for _, one in ipairs(all) do
			local kind = one.chunk_type
			if NEEDED[kind] or COLORS[kind] and kind ~= "iCCP" then continue end
			local data = part(s, one.at + 8, one.size)
			local called = data:match("^[\32-\126]+%z")
			founds.attempt_part(found, (kind == "tEXt" or kind == "zTXt" or kind == "iTXt") and "Text " .. (called and called:sub(1, -2) or "") or kind, function()
				if kind == "tEXt" or kind == "zTXt" or kind == "iTXt" then
					local name, text = text_of(kind, data)
					left = left - #text
					if left < 0 then error("there is too much text in this file", 0) end
					local profile = name:match("^Raw profile type (.+)$")
					if name == XMP then founds.add_block(found, "xmp", "XMP", text)
					elseif profile then founds.profile(found, profile, text)
					else founds.add_block(found, "text", name, text) end
				elseif kind == "eXIf" then founds.add_block(found, "exif", "EXIF", (data:gsub("^Exif%z%z", "")))
				elseif kind == "iCCP" then
					local packed = data:match("^%Z*%z%z(.*)$")
					if not packed then error("it isn't written as expected", 0) end
					founds.add_block(found, "icc", "Color profile", inflate(packed, founds.MOST_TEXT))
				else founds.add_block(found, "other", NAMES[kind] or "Chunk " .. bytes.text(kind), data) end
			end)
		end
	end
	return { read_chunks = read_chunks, read = function(s, found)
		--: is(s, String); is(found, founds.Found)
		found.width, found.height, found.bits, found.is_lossless = number(s, 17, 4, false), number(s, 21, 4, false), number(s, 25, 1, false), true
		local all, ends = M.chunks(s, 9, function(error_message) founds.fail(found, "File", error_message) end)
		for _, one in ipairs(all) do if one.chunk_type == "acTL" then found.is_animated = true end end
		read_chunks(found, s, all)
		local last = all[#all]
		if ends <= #s and last and last.chunk_type == "IEND" then founds.add_block(found, "other", "Data after the image", s:sub(ends)) end
	end, without = function(s, way, chunk)
		--: is(s, String); is(way, Number); is(chunk, Function({ String, String }, { String }))
		local parts = { M.BEGINS } --: is(parts, List(String))
		for _, one in ipairs((M.chunks(s, 9, nil))) do
			if NEEDED[one.chunk_type] or COLORS[one.chunk_type] then parts[#parts + 1] = part(s, one.at, one.size + 12) end
			if one.chunk_type == "IHDR" and way ~= 1 then parts[#parts + 1] = chunk("eXIf", tiffs.orientation(way)) end
		end
		return table.concat(parts)
	end }
end

function M.list_color_and_density_chunks(s)
	--: is(s, String)
	--: returns(List(Chunk))
	local chunks = {} --: is(chunks, List(Chunk))
	for _, one in ipairs((M.chunks(s, 9, function() end))) do
		if COLORS[one.chunk_type] or one.chunk_type == "pHYs" then chunks[#chunks + 1] = { chunk_type = one.chunk_type, data = part(s, one.at + 8, one.size) } end
	end
	return chunks
end

return M
