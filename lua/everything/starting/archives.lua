-- What reads files that have files in them (docs/archives.md), in the order in which they're tried.
--
--   archives(sys) -> a list of formats, for everything.opening. sys: a Computer (computer.abilities)
local abilities = require("computer.abilities")
local gzip = require("files.formats.gzip")
local inside = require("files.inside")
local memories = require("bind.memory")
local packed = require("files.formats.packed")
local results = require("results")
local solid = require("files.formats.solid")
local tar = require("files.formats.tar")
local zip = require("files.formats.zip")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), memory = memories.Memory }
--: extends(Tools, results.Tools); extends(Tools, gzip.Tools); extends(Tools, tar.Tools); extends(Tools, zip.Tools)

return function(sys)
	--: is(sys, abilities.Computer)
	local packed_tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, memory = sys.memory } --: is(packed_tools, Tools)
	local inside_formats = { zip(packed_tools), tar(packed_tools), gzip(packed_tools), require("files.formats.asar")(packed_tools) } --: is(inside_formats, List(inside.Format))
	local libarchive = sys.libarchive
	if libarchive then
		for _, name in ipairs({ "7z", "RAR" }) do inside_formats[#inside_formats + 1] = solid({ tools = packed_tools, libarchive = libarchive }, name) end
		for _, name in ipairs({ "xz", "zstd", "bzip2" }) do inside_formats[#inside_formats + 1] = packed({ tools = packed_tools, libarchive = libarchive }, name) end
	end
	return inside_formats
end
