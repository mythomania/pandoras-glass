-- Files that are one content, packed by what libarchive knows: a Format of lua/files/container_formats.lua. They have no name and no time, and how much comes out is only known at the end, as more can always follow. For gzip there is formats/gzip.lua.
--
--   packed({ tools, libarchive }, "zstd") -> the Format. Also "xz" and "bzip2". libarchive: files.libarchive
local libarchive_entry_streams = require("files.libarchive_entry_streams")
local libarchives = require("files.libarchive")
local single_file_compression = require("files.single_file_compression")
local results = require("results")

--: Kind = OneOf("zstd", "xz", "bzip2")
--: Options = { event_loop = results.EventLoop, libarchive = libarchives.Libarchive }

-- Of RFC 8878, the .xz file format 1.2.1, and bzip2. What zstd lets anybody skip isn't looked for.
local BEGINNINGS = { zstd = "\40\181\47\253", xz = "\253\55zXZ\0", bzip2 = "BZh" }
--: is(BEGINNINGS, Map(String, String))

return function(options, kind)
	--: is(options, Options)
	--: is(kind, Kind)
	local tools, beginning = options.event_loop, BEGINNINGS[kind] or ""
	return single_file_compression({ tools = tools, name = kind, recognize = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = #beginning }, function(got) if got.discriminator == "done" then callback(results.success(got.value == beginning)) else callback(got) end end)
	end, look = function(steps, file, fail, next_)
		steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = #beginning }, function(got)
			if got.discriminator ~= "done" then return fail(got) end
			if got.value ~= beginning then return fail(results.failed("it isn't " .. kind .. " data")) end
			local stream = libarchive_entry_streams(tools, function() return options.libarchive.read(file, nil, { "raw" }, { kind }) end)
			next_({ size_bytes = nil, changed_at_unix_seconds = nil, properties = {}, start = function()
				return stream(1)
			end, pack = function() return options.libarchive.packer(kind) end })
		end))
	end })
end
