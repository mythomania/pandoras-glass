-- What writes new archives (docs/archives.md, "Compress…"), with the formats that this system can write.
--
--   packing(sys) -> files.packing's Packing, for pdog.files_here. sys: a Computer (computer.abilities)
local abilities = require("computer.abilities")
local packings = require("files.packing")

return function(sys)
	--: is(sys, abilities.Computer)
	return packings({ dependencies = { now_ms = sys.now_ms, schedule = sys.schedule, unix_time = sys.unix_time, memory = sys.memory }, libarchive = sys.libarchive })
end
