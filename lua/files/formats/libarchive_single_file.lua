-- The format of a single file that is compressed with zstd, xz or bzip2. It contains no name and no time. The decompressed size is only
-- known after reading everything.
local container_formats = require("files.container_formats")
local libarchive_entry_streams = require("files.libarchive_entry_streams")
local libarchives = require("files.libarchive")
local single_file_compression = require("files.single_file_compression")
local results = require("results")

--: CompressionFormatName = OneOf("zstd", "xz", "bzip2")
--: LibarchiveCompressionOptions = { event_loop = results.EventLoop, libarchive = libarchives.Libarchive }

-- RFC 8878, the .xz file format 1.2.1, and bzip2. A zstd file that starts with a skippable frame isn't recognized.
local MAGIC_BYTES_BY_FORMAT = { zstd = "\40\181\47\253", xz = "\253\55zXZ\0", bzip2 = "BZh" }
--: is(MAGIC_BYTES_BY_FORMAT, Map(String, String))

return function(options, format_name)
	--: is(options, LibarchiveCompressionOptions)
	--: is(format_name, CompressionFormatName)
	--: returns(container_formats.ContainerFormat)
	local event_loop, magic_bytes = options.event_loop, MAGIC_BYTES_BY_FORMAT[format_name] or ""
	return single_file_compression({ event_loop = event_loop, name = format_name, is_recognized = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = #magic_bytes }, function(part_result) if part_result.discriminator == "done" then callback(results.success(part_result.value == magic_bytes)) else callback(part_result) end end)
	end, read_compressed_file_info = function(operation_sequence, file, on_failed, continuation)
		operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = #magic_bytes }, function(part_result)
			if part_result.discriminator ~= "done" then return on_failed(part_result) end
			if part_result.value ~= magic_bytes then return on_failed(results.failed("it isn't " .. format_name .. " data")) end
			local open_entry_stream = libarchive_entry_streams(event_loop, function() return options.libarchive.open_sequential_archive(file, nil, { "raw" }, { format_name }) end)
			continuation({ size_bytes = nil, changed_at_unix_seconds = nil, content_properties = {}, open_content_stream = function()
				return open_entry_stream(1)
			end, create_compressor = function() return options.libarchive.create_filter_compressor(format_name) end })
		end))
	end })
end
