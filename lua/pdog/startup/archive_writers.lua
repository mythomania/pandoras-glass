-- What writes new archives (docs/archives.md, "Compress…"), with the formats that this system can write.
--
--   packing(event_loop, get_current_unix_seconds, memory_allocator, libarchive) -> files.archive_writer's Packing, for
--   pdog.local_file_operations. libarchive: nil where the system has none
local libarchives = require("files.libarchive")
local memories = require("bind.memory")
local packings = require("files.archive_writer")
local results = require("results")

return function(event_loop, get_current_unix_seconds, memory_allocator, libarchive)
	--: is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(memory_allocator, memories.Memory); is(libarchive, Optional(libarchives.Libarchive))
	return packings({ dependencies = { now_ms = event_loop.now_ms, schedule = event_loop.schedule, now_unix_seconds = get_current_unix_seconds, memory = memory_allocator }, libarchive = libarchive })
end
