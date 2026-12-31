-- What writes new archives (docs/archives.md, "Compress…"), with the formats that this system can write.
--
--   packing(sys) -> files.archive_writer's Packing, for pdog.local_file_operations. sys: a Computer (computer.platform_interface)
local abilities = require("computer.platform_interface")
local packings = require("files.archive_writer")

return function(sys)
	--: is(sys, abilities.Computer)
	return packings({ dependencies = { now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds, memory = sys.memory }, libarchive = sys.libarchive })
end
