-- Reads and removes metadata in PNG files (third edition), and in the PNG chunks that some WebP files contain.
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")
local png_chunks = require("draw.png_chunk")
local tiff_structure = require("image.metadata.tiff")

local M = {}

--: local Chunk = png_chunks.PngChunk
--: PngChunkPosition = { chunk_type = String, start_position = Number, byte_count = Number }

M.SIGNATURE = "\137PNG\r\n\26\n"
local read_unsigned_integer, read_byte_range = byte_functions.read_unsigned_integer, byte_functions.read_byte_range
local XMP_KEYWORD = "XML:com.adobe.xmp"
-- The chunks that affect how the image is displayed: pixels, transparency, animation, colors and pixel density.
local COLOR_CHUNK_TYPES = { gAMA = true, cHRM = true, sRGB = true, iCCP = true, cICP = true, mDCV = true, cLLI = true } --: is(COLOR_CHUNK_TYPES, Set(String))
local IMAGE_CHUNK_TYPES = { IHDR = true, PLTE = true, IDAT = true, IEND = true, tRNS = true, bKGD = true, sBIT = true, hIST = true, pHYs = true, acTL = true, fcTL = true, fdAT = true } --: is(IMAGE_CHUNK_TYPES, Set(String))
local CHUNK_NAMES = { tIME = "Modification time", sPLT = "Suggested palette", vpAg = "Virtual page", oFFs = "Offset" } --: is(CHUNK_NAMES, Map(String, String))

-- list_chunks(s, position, on_error): Returns the chunks from this position up to IEND. If a chunk is truncated, calls
-- on_error(error_message) and returns the chunks before it. Raises an error if on_error is nil.
function M.list_chunks(s, position, on_error)
	--: is(s, String); is(position, Number); is(on_error, Optional(Function({ String }, {})))
	--: returns(List(PngChunkPosition), Number)
	local chunks = {} --: is(chunks, List(PngChunkPosition))
	while position <= #s do
		local size = position + 11 <= #s and read_unsigned_integer(s, position, 4, false) or 0
		local chunk_type = s:sub(position + 4, position + 7)
		if position + 11 + size > #s then
			local error_message = "the file is truncated in a chunk (" .. byte_functions.utf8_from_utf8_or_latin1(chunk_type) .. ")"
			if not on_error then error(error_message, 0) end
			on_error(error_message)
			break
		end
		chunks[#chunks + 1] = { chunk_type = chunk_type, start_position = position, byte_count = size }
		position = position + 12 + size
		if chunk_type == "IEND" then break end
	end
	return chunks, position
end

function M.create_png_container(inflate)
	--: is(inflate, byte_functions.Inflate)
	--: returns({ read_chunks = Function({ metadata_blocks.FoundMetadata, String, List(PngChunkPosition) }, {}), read_metadata = Function({ String, metadata_blocks.FoundMetadata }, {}), remove_metadata = Function({ String, Number, Function({ String, String }, { String }) }, { String }) })
	-- Returns the keyword and the text of a chunk (11.3.3).
	local function read_text(chunk_type, data)
		--: is(chunk_type, String); is(data, String)
		--: returns(String, String)
		local keyword, keyword_data = data:match("^(%Z*)%z(.*)$")
		if not keyword or not keyword_data then error("it has no keyword", 0) end
		local name = byte_functions.utf8_from_utf8_or_latin1(keyword)
		if chunk_type == "tEXt" then return name, byte_functions.utf8_from_utf8_or_latin1(keyword_data) end
		if chunk_type == "zTXt" then return name, byte_functions.utf8_from_utf8_or_latin1(inflate(keyword_data:sub(2), metadata_blocks.MAX_TEXT_BYTES)) end
		local text = keyword_data:match("^..%Z*%z%Z*%z(.*)$")
		if not text then error("it ends too early", 0) end
		return name, byte_functions.utf8_from_utf8_or_latin1(keyword_data:byte(1) == 1 and inflate(text, metadata_blocks.MAX_TEXT_BYTES) or text)
	end
	local function read_chunks(found_metadata, s, chunks)
		--: is(found_metadata, metadata_blocks.FoundMetadata); is(s, String); is(chunks, List(PngChunkPosition))
		--: returns()
		local remaining_text_bytes = metadata_blocks.MAX_TEXT_BYTES
		for _, chunk in ipairs(chunks) do
			local chunk_type = chunk.chunk_type
			if IMAGE_CHUNK_TYPES[chunk_type] or COLOR_CHUNK_TYPES[chunk_type] and chunk_type ~= "iCCP" then continue end
			local data = read_byte_range(s, chunk.start_position + 8, chunk.byte_count)
			local keyword = data:match("^[\32-\126]+%z")
			metadata_blocks.attempt_part(found_metadata, (chunk_type == "tEXt" or chunk_type == "zTXt" or chunk_type == "iTXt") and "Text " .. (keyword and keyword:sub(1, -2) or "") or chunk_type, function()
				if chunk_type == "tEXt" or chunk_type == "zTXt" or chunk_type == "iTXt" then
					local name, text = read_text(chunk_type, data)
					remaining_text_bytes = remaining_text_bytes - #text
					if remaining_text_bytes < 0 then error("there is too much text in this file", 0) end
					local profile_name = name:match("^Raw profile type (.+)$")
					if name == XMP_KEYWORD then metadata_blocks.add_block(found_metadata, "xmp", "XMP", text)
					elseif profile_name then metadata_blocks.add_raw_profile(found_metadata, profile_name, text)
					else metadata_blocks.add_block(found_metadata, "text", name, text) end
				elseif chunk_type == "eXIf" then metadata_blocks.add_block(found_metadata, "exif", "EXIF", (data:gsub("^Exif%z%z", "")))
				elseif chunk_type == "iCCP" then
					local compressed_profile = data:match("^%Z*%z%z(.*)$")
					if not compressed_profile then error("it isn't written as expected", 0) end
					metadata_blocks.add_block(found_metadata, "icc", "Color profile", inflate(compressed_profile, metadata_blocks.MAX_TEXT_BYTES))
				elseif chunk_type == "caBX" then metadata_blocks.add_block(found_metadata, "content_credentials", "Content Credentials (C2PA)", data)
				else metadata_blocks.add_block(found_metadata, "other", CHUNK_NAMES[chunk_type] or "Chunk " .. byte_functions.utf8_from_utf8_or_latin1(chunk_type), data) end
			end)
		end
	end
	return { read_chunks = read_chunks, read_metadata = function(s, found_metadata)
		--: is(s, String); is(found_metadata, metadata_blocks.FoundMetadata)
		found_metadata.width, found_metadata.height, found_metadata.bits_per_channel, found_metadata.is_lossless = read_unsigned_integer(s, 17, 4, false), read_unsigned_integer(s, 21, 4, false), read_unsigned_integer(s, 25, 1, false), true
		local chunks, end_position = M.list_chunks(s, 9, function(error_message) metadata_blocks.add_problem(found_metadata, "File", error_message) end)
		for _, chunk in ipairs(chunks) do if chunk.chunk_type == "acTL" then found_metadata.is_animated = true end end
		read_chunks(found_metadata, s, chunks)
		local last_chunk = chunks[#chunks]
		if end_position <= #s and last_chunk and last_chunk.chunk_type == "IEND" then metadata_blocks.add_block(found_metadata, "trailing_data", "Data after the image", s:sub(end_position)) end
	end, remove_metadata = function(s, orientation, create_png_chunk)
		--: is(s, String); is(orientation, Number); is(create_png_chunk, Function({ String, String }, { String }))
		local parts = { M.SIGNATURE } --: is(parts, List(String))
		for _, chunk in ipairs((M.list_chunks(s, 9, nil))) do
			if IMAGE_CHUNK_TYPES[chunk.chunk_type] or COLOR_CHUNK_TYPES[chunk.chunk_type] then parts[#parts + 1] = read_byte_range(s, chunk.start_position, chunk.byte_count + 12) end
			if chunk.chunk_type == "IHDR" and orientation ~= 1 then parts[#parts + 1] = create_png_chunk("eXIf", tiff_structure.create_orientation_exif(orientation)) end
		end
		return table.concat(parts)
	end }
end

-- list_color_and_density_chunks(s): Returns the chunks that define what the pixel values mean and the pixel density, for a new file with
-- the same pixels. Returns those before the damage if the file is truncated.
function M.list_color_and_density_chunks(s)
	--: is(s, String)
	--: returns(List(Chunk))
	local chunks = {} --: is(chunks, List(Chunk))
	for _, chunk in ipairs((M.list_chunks(s, 9, function() end))) do
		if COLOR_CHUNK_TYPES[chunk.chunk_type] or chunk.chunk_type == "pHYs" then chunks[#chunks + 1] = { chunk_type = chunk.chunk_type, data = read_byte_range(s, chunk.start_position + 8, chunk.byte_count) } end
	end
	return chunks
end

return M
