-- Reads and removes metadata in WebP files (RFC 9649).
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")
local in_png = require("image.metadata.in_png")
local tiff_structure = require("image.metadata.tiff")

local read_unsigned_integer, read_byte_range = byte_functions.read_unsigned_integer, byte_functions.read_byte_range
local IMAGE_CHUNK_TYPES = { VP8X = true, ["VP8 "] = true, VP8L = true, ALPH = true, ANIM = true, ANMF = true, ICCP = true } --: is(IMAGE_CHUNK_TYPES, Set(String))
-- Bits in the first byte of VP8X, which declare the chunks in the file.
local XMP_FLAG, EXIF_FLAG, ANIMATION_FLAG = 4, 8, 2

local M = {}

--: WebpChunk = { chunk_type = String, start_position = Number, byte_count = Number }
--: ReadPngChunks = Function({ metadata_blocks.FoundMetadata, String, List(in_png.PngChunkPosition) }, {})
local WebpContainer = {} --: is_interface(WebpContainer)
function WebpContainer.read_metadata(webp_file_bytes, found_metadata)
	--: is(webp_file_bytes, String)
	--: is(found_metadata, metadata_blocks.FoundMetadata)
	--: returns()
end
function WebpContainer.remove_metadata(webp_file_bytes, exif_orientation)
	--: is(webp_file_bytes, String)
	--: is(exif_orientation, Number)
	--: returns(String)
end

local function list_chunks(s, on_error)
	--: is(s, String); is(on_error, Optional(Function({ String }, {})))
	--: returns(List(WebpChunk), Number)
	local chunks, position, end_position = {}, 13, math.min(#s, read_unsigned_integer(s, 5, 4, true) + 8) --: is(chunks, List(WebpChunk))
	while position + 7 <= end_position do
		local size = read_unsigned_integer(s, position + 4, 4, true)
		if position + 7 + size > #s then
			if not on_error then error("the file is truncated", 0) end
			on_error("the file is truncated")
			return chunks, #s + 1
		end
		chunks[#chunks + 1] = { chunk_type = s:sub(position, position + 3), start_position = position, byte_count = size }
		position = position + 8 + size + size % 2
	end
	return chunks, end_position + 1
end

-- create_webp_container(read_png_chunks): read_png_chunks(found_metadata, s, chunks): Reads the PNG chunks that programs such as
-- chub-mirrorer keep in the chunk "PNGC" when they convert a PNG file.
function M.create_webp_container(read_png_chunks)
	--: is(read_png_chunks, ReadPngChunks)
	--: returns(WebpContainer)
	return { read_metadata = function(s, found_metadata)
		--: is(s, String); is(found_metadata, metadata_blocks.FoundMetadata)
		local chunks, end_position = list_chunks(s, function(error_message) metadata_blocks.add_problem(found_metadata, "File", error_message) end)
		found_metadata.bits_per_channel = 8
		for _, chunk in ipairs(chunks) do
			local data_position, chunk_type = chunk.start_position + 8, chunk.chunk_type
			metadata_blocks.attempt_part(found_metadata, byte_functions.utf8_from_utf8_or_latin1(chunk_type), function()
				if chunk_type == "VP8X" then
					found_metadata.width, found_metadata.height = read_unsigned_integer(s, data_position + 4, 3, true) + 1, read_unsigned_integer(s, data_position + 7, 3, true) + 1
					found_metadata.is_animated = math.floor(read_unsigned_integer(s, data_position, 1, true) / ANIMATION_FLAG) % 2 == 1
				elseif chunk_type == "VP8L" then
					found_metadata.is_lossless = true
					local packed_dimensions = read_unsigned_integer(s, data_position + 1, 4, true)
					found_metadata.width, found_metadata.height = found_metadata.width or packed_dimensions % 2 ^ 14 + 1, found_metadata.height or math.floor(packed_dimensions / 2 ^ 14) % 2 ^ 14 + 1
				elseif chunk_type == "VP8 " then
					found_metadata.width, found_metadata.height = found_metadata.width or read_unsigned_integer(s, data_position + 6, 2, true) % 2 ^ 14, found_metadata.height or read_unsigned_integer(s, data_position + 8, 2, true) % 2 ^ 14
				elseif chunk_type == "ICCP" then metadata_blocks.add_block(found_metadata, "icc", "Color profile", read_byte_range(s, data_position, chunk.byte_count))
				elseif chunk_type == "EXIF" then metadata_blocks.add_block(found_metadata, "exif", "EXIF", (read_byte_range(s, data_position, chunk.byte_count):gsub("^Exif%z%z", "")))
				elseif chunk_type == "XMP " then metadata_blocks.add_block(found_metadata, "xmp", "XMP", read_byte_range(s, data_position, chunk.byte_count))
				elseif chunk_type == "PNGC" then
					local png_chunk_bytes = read_byte_range(s, data_position, chunk.byte_count)
					read_png_chunks(found_metadata, png_chunk_bytes, (in_png.list_chunks(png_chunk_bytes, 1, function(error_message) metadata_blocks.add_problem(found_metadata, "PNGC", error_message) end)))
				elseif not IMAGE_CHUNK_TYPES[chunk_type] then metadata_blocks.add_block(found_metadata, chunk_type == "C2PA" and "content_credentials" or "other", "Chunk " .. byte_functions.utf8_from_utf8_or_latin1(chunk_type), read_byte_range(s, data_position, chunk.byte_count)) end
			end)
		end
		if end_position <= #s then metadata_blocks.add_block(found_metadata, "trailing_data", "Data after the image", s:sub(end_position)) end
	end, remove_metadata = function(s, orientation)
		--: is(s, String); is(orientation, Number)
		local parts = {} --: is(parts, List(String))
		for _, chunk in ipairs((list_chunks(s, nil))) do
			if not IMAGE_CHUNK_TYPES[chunk.chunk_type] then continue end
			local data = read_byte_range(s, chunk.start_position + 8, chunk.byte_count)
			if chunk.chunk_type == "VP8X" then
				local flags = data:byte(1) or 0
				if math.floor(flags / XMP_FLAG) % 2 == 1 then flags = flags - XMP_FLAG end
				if math.floor(flags / EXIF_FLAG) % 2 == 1 and orientation == 1 then flags = flags - EXIF_FLAG end
				data = string.char(flags) .. data:sub(2)
			end
			parts[#parts + 1] = chunk.chunk_type .. byte_functions.bytes_from_unsigned_integer(#data, 4, true) .. data .. (#data % 2 == 1 and "\0" or "")
		end
		if orientation ~= 1 then
			local exif = tiff_structure.create_orientation_exif(orientation)
			parts[#parts + 1] = "EXIF" .. byte_functions.bytes_from_unsigned_integer(#exif, 4, true) .. exif .. (#exif % 2 == 1 and "\0" or "")
		end
		local chunk_bytes = table.concat(parts)
		return "RIFF" .. byte_functions.bytes_from_unsigned_integer(#chunk_bytes + 4, 4, true) .. "WEBP" .. chunk_bytes
	end }
end

M.WebpContainer = WebpContainer

return M
