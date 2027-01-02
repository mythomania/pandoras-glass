-- The format of gzip files (RFC 1952). The content of a .tar.gz is a tar file, which has a format of its own.
--
-- The name and the comment in the header are the properties "name" and "comment" of the content. They stay when the content is replaced.
-- The size of the content is unknown, because the file only contains that of its last member, modulo 4 GB.
local create_deflate = require("deflate")
local gzip_packer = require("files.formats.gzip_packer")
local container_formats = require("files.container_formats")
local files = require("files.file")
local create_inflate = require("inflate")
local memories = require("bind.memory")
local property = require("search.property")
local results = require("results")
local single_file_compression = require("files.single_file_compression")
local decompressed_random_access = require("files.decompressed_random_access")

--: GzipFormatDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), memory = memories.Memory }
--: is_data_type(GzipFormatDependencies)
--: extends(GzipFormatDependencies, decompressed_random_access.InflateDependencies)
--: extends(GzipFormatDependencies, results.EventLoop)
--: extends(GzipFormatDependencies, gzip_packer.GzipCompressorDependencies)
--: GzipHeader = { flags = Number, changed_at_unix_seconds = Number, original_name = Optional(String), file_comment = Optional(String) }

-- Names and comments can have any length. A header that is longer isn't read completely.
local MAX_HEADER_BYTES = 65536
local FEXTRA, FNAME, FCOMMENT = 4, 8, 16

local function parse_header(bytes)
	--: is(bytes, String)
	--: returns(Optional(GzipHeader))
	if bytes:sub(1, 3) ~= "\31\139\8" or #bytes < 10 then return nil end
	local flags, position = bytes:byte(4) or 0, 11
	local changed_at_unix_seconds = (bytes:byte(5) or 0) + (bytes:byte(6) or 0) * 256 + (bytes:byte(7) or 0) * 65536 + (bytes:byte(8) or 0) * 2 ^ 24
	local header = { flags = flags, changed_at_unix_seconds = changed_at_unix_seconds, original_name = nil, file_comment = nil } --: is(header, GzipHeader)
	if flags % (2 * FEXTRA) >= FEXTRA then position = position + 2 + (bytes:byte(11) or 0) + (bytes:byte(12) or 0) * 256 end
	local function read_zero_terminated_text()
		--: returns(Optional(String))
		local end_position = bytes:find("\0", position, true)
		if not end_position then return nil end
		local field_text = bytes:sub(position, end_position - 1)
		position = end_position + 1
		return field_text
	end
	if flags % (2 * FNAME) >= FNAME then header.original_name = read_zero_terminated_text() end
	if flags % (2 * FCOMMENT) >= FCOMMENT then header.file_comment = read_zero_terminated_text() end
	return header
end

return function(dependencies)
	--: is(dependencies, GzipFormatDependencies)
	--: returns(container_formats.ContainerFormat)
	local deflate, inflate = create_deflate(dependencies.memory), create_inflate(dependencies.memory)

	local function read_compressed_file_info(operation_sequence, file, on_failed, continuation)
		--: is(operation_sequence, results.OperationSequence)
		--: is(file, files.File)
		--: is(on_failed, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ single_file_compression.CompressedFileInfo }, {}))
		--: returns()
		operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = MAX_HEADER_BYTES }, function(part_result)
			if part_result.discriminator ~= "done" then return on_failed(part_result) end
			local header = parse_header(part_result.value)
			if not header then return on_failed(results.failed("it isn't gzip data")) end
			local properties = {}
			--: is(properties, List(property.Property))
			local name, comment = header.original_name, header.file_comment
			if name then properties[#properties + 1] = { discriminator = "text", name = "name", text = name } end
			if comment then properties[#properties + 1] = { discriminator = "text", name = "comment", text = comment } end
			continuation({ size_bytes = nil, changed_at_unix_seconds = header.changed_at_unix_seconds > 0 and header.changed_at_unix_seconds or nil, content_properties = properties, open_content_stream = function() return decompressed_random_access.create_inflate_stream(dependencies, file, 0, nil, "", "") end, create_compressor = function() return gzip_packer(dependencies, deflate.deflate_chunk, inflate.crc32, name, comment) end })
		end))
	end

	return single_file_compression({ event_loop = dependencies, name = "gzip", read_compressed_file_info = read_compressed_file_info, is_recognized = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = 3 }, function(part_result) if part_result.discriminator == "done" then callback(results.success(part_result.value == "\31\139\8")) else callback(part_result) end end)
	end })
end
