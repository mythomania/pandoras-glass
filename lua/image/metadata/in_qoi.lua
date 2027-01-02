-- Reads the header of QOI files (https://qoiformat.org/qoi-specification.pdf), which can't contain metadata.
local byte_functions = require("image.metadata.bytes")
--: local metadata_blocks = require("image.metadata.metadata_blocks")

local M = {}

local read_unsigned_integer = byte_functions.read_unsigned_integer

function M.read_metadata(qoi_file_bytes, found_metadata)
	--: is(qoi_file_bytes, String); is(found_metadata, metadata_blocks.FoundMetadata)
	--: returns()
	found_metadata.width, found_metadata.height = read_unsigned_integer(qoi_file_bytes, 5, 4, false), read_unsigned_integer(qoi_file_bytes, 9, 4, false)
	found_metadata.bits_per_channel, found_metadata.is_lossless = 8, true
end

return M
