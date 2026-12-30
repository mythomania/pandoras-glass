-- What reads files that have files in them (docs/archives.md), in the order in which they're tried.
--
--   archives(sys) -> a list of formats, for pdog.opening. sys: a Computer (computer.abilities)
local abilities = require("computer.abilities")
local gzip = require("files.formats.gzip")
local inside = require("files.inside")
local memories = require("bind.memory")
local packed = require("files.formats.packed")
local results = require("results")
local solid = require("files.formats.solid")
local tar = require("files.formats.tar")
local zip = require("files.formats.zip")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), memory = memories.Memory }
--: extends(Tools, results.EventLoop); extends(Tools, gzip.GzipFormatDependencies); extends(Tools, tar.EventLoopWithUnixTime); extends(Tools, zip.ZipFormatDependencies)

return function(sys)
	--: is(sys, abilities.Computer)
	local packed_tools = { now_ms = sys.now_ms, schedule = sys.schedule, unix_time = sys.unix_time, memory = sys.memory } --: is(packed_tools, Tools)
	local inside_formats = { zip(packed_tools), tar(packed_tools), gzip(packed_tools), require("files.formats.asar")(packed_tools) } --: is(inside_formats, List(inside.Format))
	local libarchive = sys.libarchive
	if libarchive then
		for _, name in ipairs({ "7z", "RAR" }) do inside_formats[#inside_formats + 1] = solid({ event_loop = packed_tools, libarchive = libarchive }, name) end
		for _, name in ipairs({ "xz", "zstd", "bzip2" }) do inside_formats[#inside_formats + 1] = packed({ event_loop = packed_tools, libarchive = libarchive }, name) end
	end
	return inside_formats
end
