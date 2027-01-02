-- Writes gzip data (RFC 1952) in chunks.
local single_file_compression = require("files.single_file_compression")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: GzipCompressorDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }) }
--: is_data_type(GzipCompressorDependencies)
--: extends(GzipCompressorDependencies, results.EventLoop)

local HAS_NAME, HAS_COMMENT = 8, 16

local function uint32_bytes_from_number(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 2 ^ 24) % 256)
end

-- deflate_chunk: Of deflate.lua. crc32: Of inflate.lua. name, comment: For the header, or nil.
return function(dependencies, deflate_chunk, crc32, name, comment)
	--: is(dependencies, GzipCompressorDependencies)
	--: is(deflate_chunk, Function({ String, Boolean }, { String })); is(crc32, Function({ Number, String }, { Number }))
	--: is(name, Optional(String)); is(comment, Optional(String))
	--: returns(single_file_compression.Compressor)
	local flags = (name and HAS_NAME or 0) + (comment and HAS_COMMENT or 0)
	local crc, total_byte_count, unwritten_header = 0, 0, "\31\139\8" .. string.char(flags) .. uint32_bytes_from_number(math.floor(dependencies.now_unix_seconds())) .. "\0\255" .. (name and name .. "\0" or "") .. (comment and comment .. "\0" or "")
	local compressor = { cancel_compression = function() end, compress_chunk = function(bytes, callback)
		local operation_sequence, compressed_parts = results.create_operation_sequence(), { unwritten_header }
		--: is(compressed_parts, List(String))
		unwritten_header, total_byte_count = "", total_byte_count + #bytes
		dependencies.schedule(function()
			decompressed_random_access.process_in_steps(dependencies, operation_sequence, bytes, function(slice)
				crc = crc32(crc, slice) % 2 ^ 32
				compressed_parts[#compressed_parts + 1] = deflate_chunk(slice, false)
				return nil
			end, function() if operation_sequence.is_canceled() then callback({ discriminator = "stopped" }) else callback(results.success(table.concat(compressed_parts))) end end)
		end, dependencies.now_ms())
		return operation_sequence.operation
	end, finish_compression = function(callback) return results.deliver_later(dependencies, callback, results.success(unwritten_header .. deflate_chunk("", true) .. uint32_bytes_from_number(crc) .. uint32_bytes_from_number(total_byte_count % 2 ^ 32))) end } --: is(compressor, single_file_compression.Compressor)
	return compressor
end
