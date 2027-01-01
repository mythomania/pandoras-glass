-- What reads files that have files in them (docs/archives.md), in the order in which they're tried.
--
--   archives(sys) -> a list of formats, for pdog.local_opener. sys: a Computer (computer.platform_interface)
local abilities = require("computer.platform_interface")
local gzip = require("files.formats.gzip")
local inside = require("files.container_formats")
local memories = require("bind.memory")
local packed = require("files.formats.libarchive_single_file")
local results = require("results")
local solid = require("files.formats.libarchive_archives")
local tar = require("files.formats.tar")
local zip = require("files.formats.zip")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), memory = memories.Memory }
--: extends(Tools, results.EventLoop); extends(Tools, gzip.GzipFormatDependencies); extends(Tools, tar.EventLoopWithUnixTime); extends(Tools, zip.ZipFormatDependencies)

return function(sys)
	--: is(sys, abilities.Computer)
	local packed_tools = { now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, memory = sys.memory } --: is(packed_tools, Tools)
	local inside_formats = { zip(packed_tools), tar(packed_tools), gzip(packed_tools), require("files.formats.asar")(packed_tools) } --: is(inside_formats, List(inside.ContainerFormat))
	local libarchive = sys.libarchive
	if libarchive then
		for _, name in ipairs({ "7z", "RAR" }) do inside_formats[#inside_formats + 1] = solid({ event_loop = packed_tools, libarchive = libarchive }, name) end
		for _, name in ipairs({ "xz", "zstd", "bzip2" }) do inside_formats[#inside_formats + 1] = packed({ event_loop = packed_tools, libarchive = libarchive }, name) end
	end
	return inside_formats
end
