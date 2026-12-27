-- What reads files that have files in them (docs/archives.md), in the order in which they're tried.
--
--   archives(sys) -> a list of formats, for everything.opening. sys: linux.system's
return function(sys)
	local packed_tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, memory = sys.memory }
	local inside_formats = { require("files.formats.zip")(packed_tools), require("files.formats.tar")(packed_tools), require("files.formats.gzip")(packed_tools), require("files.formats.asar")(packed_tools) }
	if sys.libarchive then
		local with_library = { tools = packed_tools, libarchive = sys.libarchive }
		for _, name in ipairs({ "7z", "RAR" }) do inside_formats[#inside_formats + 1] = require("files.formats.solid")(with_library, name) end
		for _, name in ipairs({ "xz", "zstd", "bzip2" }) do inside_formats[#inside_formats + 1] = require("files.formats.packed")(with_library, name) end
	end
	return inside_formats
end
