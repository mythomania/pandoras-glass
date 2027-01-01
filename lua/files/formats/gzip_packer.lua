-- What writes gzip data piece by piece (RFC 1952). For files.formats.gzip, which replaces the content of a gzip file, and files.archive_writer, which writes new archives.
--
--   packer(tools, pack, crc32, name, comment) -> a files.single_file_compression's Packer. pack: deflate's; crc32: inflate's. name, comment: what the head says of the content, or nil
local single_file_compression = require("files.single_file_compression")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }) }
--: extends(Tools, results.EventLoop)

local HAS_NAME, HAS_COMMENT = 8, 16

local function four(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 2 ^ 24) % 256)
end

return function(tools, pack, crc32, name, comment)
	--: is(tools, Tools)
	--: is(pack, Function({ String, Boolean }, { String })); is(crc32, Function({ Number, String }, { Number }))
	--: is(name, Optional(String)); is(comment, Optional(String))
	local flags = (name and HAS_NAME or 0) + (comment and HAS_COMMENT or 0)
	local crc, size, before = 0, 0, "\31\139\8" .. string.char(flags) .. four(math.floor(tools.now_unix_seconds())) .. "\0\255" .. (name and name .. "\0" or "") .. (comment and comment .. "\0" or "")
	local out = { close = function() end, piece = function(text, callback)
		local operation_sequence, parts = results.create_operation_sequence(), { before }
		--: is(parts, List(String))
		before, size = "", size + #text
		tools.schedule(function()
			decompressed_random_access.slowly(tools, operation_sequence, text, function(slice)
				crc = crc32(crc, slice) % 2 ^ 32
				parts[#parts + 1] = pack(slice, false)
				return nil
			end, function() if operation_sequence.is_canceled() then callback({ discriminator = "stopped" }) else callback(results.success(table.concat(parts))) end end)
		end, tools.now_ms())
		return operation_sequence.operation
	end, finish = function(callback) return results.deliver_later(tools, callback, results.success(before .. pack("", true) .. four(crc) .. four(size % 2 ^ 32))) end } --: is(out, single_file_compression.Packer)
	return out
end
