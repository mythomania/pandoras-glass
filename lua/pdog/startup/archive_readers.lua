-- What reads files that have files in them (docs/archives.md), in the order in which they're tried.
--
--   archives(event_loop, get_current_unix_seconds, memory_allocator, libarchive) -> a list of formats, for pdog.local_opener. libarchive: nil where
--   the system has none
local gzip = require("files.formats.gzip")
local inside = require("files.container_formats")
local libarchives = require("files.libarchive")
local memories = require("bind.memory")
local packed = require("files.formats.libarchive_single_file")
local results = require("results")
local solid = require("files.formats.libarchive_archives")
local tar = require("files.formats.tar")
local zip = require("files.formats.zip")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), memory = memories.Memory }
--: extends(Tools, results.EventLoop); extends(Tools, gzip.GzipFormatDependencies); extends(Tools, tar.EventLoopWithUnixTime); extends(Tools, zip.ZipFormatDependencies)

return function(event_loop, get_current_unix_seconds, memory_allocator, libarchive)
	--: is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(memory_allocator, memories.Memory); is(libarchive, Optional(libarchives.Libarchive))
	local packed_tools = { now_ms = event_loop.now_ms, schedule = event_loop.schedule, now_unix_seconds = get_current_unix_seconds, memory = memory_allocator } --: is(packed_tools, Tools)
	local inside_formats = { zip(packed_tools), tar(packed_tools), gzip(packed_tools), require("files.formats.asar")(packed_tools) } --: is(inside_formats, List(inside.ContainerFormat))
	if libarchive then
		for _, name in ipairs({ "7z", "RAR" }) do inside_formats[#inside_formats + 1] = solid({ event_loop = packed_tools, libarchive = libarchive }, name) end
		for _, name in ipairs({ "xz", "zstd", "bzip2" }) do inside_formats[#inside_formats + 1] = packed({ event_loop = packed_tools, libarchive = libarchive }, name) end
	end
	return inside_formats
end
