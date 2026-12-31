-- Reads the parts of an image file that contain metadata, without the pixels, which are most of the file. For search indexes, which read
-- many files.
local files = require("files.file")
local in_jpeg = require("image.metadata.in_jpeg")
local in_png = require("image.metadata.in_png")
local byte_functions = require("image.metadata.bytes")
local format_detection = require("media.format_detection")
local results = require("results")

-- WINDOW_BYTES: How much is read at once. Most metadata is at the start or the end of a file.
-- MAX_WHOLE_FILE_BYTES: Formats other than PNG, JPEG and WebP can have metadata anywhere, so files up to this size are read completely.
local WINDOW_BYTES, MAX_METADATA_BYTES, MAX_WHOLE_FILE_BYTES = 2 ^ 16, 2 ^ 24, 2 ^ 25
-- The limit for the parts of a file that are examined.
local MAX_PARTS = 5000

local M = {}

--: ReadFilePart = Function({ Number, Number, Function({ String }, {}) }, {})
--: SegmentsReadCallback = Function({ Optional(String) }, {})

-- Returns the position after the last IDAT chunk in `s`, which is the end of a file, or nil. Compressed data can contain "IDAT" by chance,
-- so the chunks from there on must lead to IEND.
local function find_position_after_pixels(s)
	--: is(s, String)
	--: returns(Optional(Number))
	local end_position, position = nil, 1 --: is(end_position, Optional(Number))
	while true do
		local type_position = s:find("IDAT", position, true) or s:find("fdAT", position, true)
		if not type_position then return end_position end
		if type_position > 4 then
			local chunks, chunks_end_position = in_png.list_chunks(s, type_position - 4, function() end)
			local last_chunk = chunks[#chunks]
			if last_chunk and last_chunk.chunk_type == "IEND" and chunks_end_position <= #s + 1 then
				end_position = type_position - 4
				for _, chunk in ipairs(chunks) do if chunk.chunk_type == "IDAT" or chunk.chunk_type == "fdAT" then end_position = chunk.start_position + 12 + chunk.byte_count end end
				return end_position
			end
		end
		position = type_position + 1
	end
end

-- Positions are counted from 0 here.

local function read_png(file_size, read_part, callback)
	--: is(file_size, Number); is(read_part, ReadFilePart); is(callback, SegmentsReadCallback)
	--: returns()
	local parts, metadata_byte_count, part_count, is_tail_tried = { in_png.SIGNATURE }, 0, 0, false --: is(parts, List(String))
	local function read_chunk(offset)
		--: is(offset, Number)
		--: returns()
		part_count = part_count + 1
		if offset + 12 > file_size or part_count > MAX_PARTS then return callback(table.concat(parts)) end
		return read_part(offset, 8, function(header)
			local length, chunk_type = byte_functions.read_unsigned_integer(header, 1, 4, false), header:sub(5, 8)
			if chunk_type == "IEND" then return callback(table.concat(parts)) end
			if chunk_type == "IDAT" or chunk_type == "fdAT" then
				if is_tail_tried or file_size - offset <= 2 * WINDOW_BYTES then return read_chunk(offset + 12 + length) end
				is_tail_tried = true
				return read_part(file_size - WINDOW_BYTES, WINDOW_BYTES, function(tail)
					local position_in_tail = find_position_after_pixels(tail)
					return read_chunk(position_in_tail and file_size - WINDOW_BYTES + position_in_tail - 1 or offset + 12 + length)
				end)
			end
			metadata_byte_count = metadata_byte_count + length
			if metadata_byte_count > MAX_METADATA_BYTES or offset + 12 + length > file_size then return callback(table.concat(parts)) end
			return read_part(offset, 12 + length, function(chunk)
				parts[#parts + 1] = chunk
				return read_chunk(offset + 12 + length)
			end)
		end)
	end
	return read_chunk(8)
end

local function read_jpeg(file_size, read_part, callback)
	--: is(file_size, Number); is(read_part, ReadFilePart); is(callback, SegmentsReadCallback)
	--: returns()
	local parts, metadata_byte_count, part_count = { "\255\216" }, 0, 0 --: is(parts, List(String))
	local function finish() return callback(table.concat(parts) .. "\255\217") end
	local function read_segment(offset)
		--: is(offset, Number)
		--: returns()
		part_count = part_count + 1
		if offset + 4 > file_size or part_count > MAX_PARTS then return finish() end
		return read_part(offset, 4, function(header)
			local marker, length = header:byte(2) or 0, byte_functions.read_unsigned_integer(header, 3, 2, false)
			if header:byte(1) ~= 0xFF then return finish() end
			if marker == 0xFF then return read_segment(offset + 1) end
			-- SOS or EOI. All segments with metadata come before the image data.
			if marker == 0xDA or marker == 0xD9 or length < 2 or offset + 2 + length > file_size then return finish() end
			-- EXIF and XMP, Photoshop resources with IPTC, comments, and the frame header, which has the size.
			if marker ~= 0xE1 and marker ~= 0xED and marker ~= 0xFE and not in_jpeg.is_frame_marker(marker) then return read_segment(offset + 2 + length) end
			metadata_byte_count = metadata_byte_count + length
			if metadata_byte_count > MAX_METADATA_BYTES then return finish() end
			return read_part(offset, 2 + length, function(segment)
				parts[#parts + 1] = segment
				return read_segment(offset + 2 + length)
			end)
		end)
	end
	return read_segment(2)
end

-- How many bytes at the start of the chunks with pixels contain the size (RFC 9649, 2.5 to 2.7): all of VP8X; for VP8 the frame tag, the
-- start code and both sizes (RFC 6386, 9.1); for VP8L the signature and 4 bytes with both sizes.
local WEBP_DIMENSION_BYTES = { VP8X = 10, ["VP8 "] = 10, VP8L = 5 } --: is(WEBP_DIMENSION_BYTES, Map(String, Number))

local function read_webp(file_size, read_part, callback)
	--: is(file_size, Number); is(read_part, ReadFilePart); is(callback, SegmentsReadCallback)
	--: returns()
	local parts, metadata_byte_count, part_count = {}, 0, 0 --: is(parts, List(String))
	local function finish()
		local chunk_bytes = table.concat(parts)
		return callback("RIFF" .. byte_functions.bytes_from_unsigned_integer(#chunk_bytes + 4, 4, true) .. "WEBP" .. chunk_bytes)
	end
	local function read_chunk(offset)
		--: is(offset, Number)
		--: returns()
		part_count = part_count + 1
		if offset + 8 > file_size or part_count > MAX_PARTS then return finish() end
		return read_part(offset, 8, function(header)
			local chunk_type, length = header:sub(1, 4), byte_functions.read_unsigned_integer(header, 5, 4, true)
			local padded_length = 8 + length + length % 2
			local dimension_byte_count = WEBP_DIMENSION_BYTES[chunk_type]
			if dimension_byte_count then
				-- Shorten the chunk to those bytes, because reading the size requires no more.
				local kept_byte_count = math.min(dimension_byte_count, length)
				if offset + 8 + kept_byte_count > file_size then return finish() end
				return read_part(offset + 8, kept_byte_count, function(chunk_start)
					parts[#parts + 1] = chunk_type .. byte_functions.bytes_from_unsigned_integer(kept_byte_count, 4, true) .. chunk_start .. (kept_byte_count % 2 == 1 and "\0" or "")
					return read_chunk(offset + padded_length)
				end)
			end
			if chunk_type ~= "EXIF" and chunk_type ~= "XMP " and chunk_type ~= "PNGC" then return read_chunk(offset + padded_length) end
			metadata_byte_count = metadata_byte_count + length
			if metadata_byte_count > MAX_METADATA_BYTES or offset + 8 + length > file_size then return finish() end
			return read_part(offset, math.min(padded_length, file_size - offset), function(chunk)
				parts[#parts + 1] = chunk
				return read_chunk(offset + padded_length)
			end)
		end)
	end
	return read_chunk(12)
end

-- read_metadata_segments(file, callback): Returns a shorter file in the same format, which a MetadataContainer (image.metadata.containers)
-- can read, but an image decoder can't. It contains the size of the image if a PNG, JPEG or WebP file has it before the pixels. Previews
-- and data after the image can be missing. The value is nil if the format isn't supported, the metadata is too large, or the start of the
-- file is damaged.
function M.read_metadata_segments(file, callback)
	--: is(file, files.File); is(callback, results.ResultCallback(Optional(results.Content(String))))
	--: returns(results.Operation)
	local operation_sequence, file_size, window_offset, window, is_over = results.create_operation_sequence(), file.size_bytes or 0, 0, "", false
	local function finish(metadata_bytes)
		--: is(metadata_bytes, Optional(String))
		if is_over then return end
		is_over = true
		callback(results.success(metadata_bytes))
	end
	--: is(finish, SegmentsReadCallback)
	local function read_part(offset, byte_count, continuation)
		--: is(offset, Number); is(byte_count, Number); is(continuation, Function({ String }, {}))
		if is_over then return end
		if offset >= window_offset and offset + byte_count <= window_offset + #window then return continuation(window:sub(offset - window_offset + 1, offset - window_offset + byte_count)) end
		operation_sequence.set_current_operation(file.read_part({ from_byte = offset, count_bytes = math.min(math.max(byte_count, WINDOW_BYTES), file_size - offset) }, function(read_result)
			if is_over then return end
			if read_result.discriminator ~= "done" then
				is_over = true
				return callback(read_result)
			end
			if #read_result.value < byte_count then return finish(nil) end
			window_offset, window = offset, read_result.value
			return continuation(window:sub(1, byte_count))
		end))
	end
	--: is(read_part, ReadFilePart)
	if file_size < 64 then
		finish(nil)
		return operation_sequence.operation
	end
	read_part(0, 64, function(first_bytes)
		local format = format_detection.detect_image_format(first_bytes)
		if format == "PNG" then return read_png(file_size, read_part, finish) end
		if format == "JPEG" then return read_jpeg(file_size, read_part, finish) end
		if format == "WEBP" then return read_webp(file_size, read_part, finish) end
		if not format or file_size > MAX_WHOLE_FILE_BYTES then return finish(nil) end
		return read_part(0, file_size, finish)
	end)
	return operation_sequence.operation
end

return M
