-- What writes new archives (docs/archives.md, "Compress…"), with the formats that this system can write.
--
--   packing(sys) -> files.packing's Packing, for everything.files_here. sys: linux.system's
local libarchives = require("files.libarchive")
local memories = require("bind.memory")
local packings = require("files.packing")

--: Sys = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), memory = memories.Memory, libarchive = Optional(libarchives.Libarchive) }

return function(sys)
	--: is(sys, Sys)
	return packings({ tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time, memory = sys.memory }, libarchive = sys.libarchive })
end
