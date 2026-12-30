-- Processes of our own that do something for this one, so that it never stands still for it: LuaJIT, started anew. linux.worker_process and windows.worker_process start them.
--
--   start(file, arguments) -> a Stream (net.streams) to it, or nil and why. file: what it runs, in lua/. It gets the directory above lua/, what platform.lua takes as
--     companion_of, and the arguments. Or "start=MODULE", which pdog/start.lua starts: that has the directory itself, and hands on the other two. It ends when the stream is closed, and it's ended if it hasn't soon after; and also if this process ends, however that happens
--   Inside: what platform.lua gives with companion_of, or nil if whoever started it is gone already. It ends once parent says "closed"
--     take_low_priority(): from here on, others go first at the processor and the disk. It can't be taken back. Nothing happens where the system can't do it
--     disk_folders(is_low): as linux.system's, without copy: it starts processes of its own for them, which end with this one
--   random(count): bytes that nobody can guess
local folders = require("folders.folder")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local streams = require("net.streams")

--: StartWorkerProcess = Function({ String, List(String) }, { Optional(streams.Stream), Optional(String) })
--: DiskFolders = { get_folder = Function({ String }, { folders.Folder }), close = Function({}, {}) }
--: WorkerContext = { disk_folders = Function({ Boolean }, { DiskFolders }), lower_priority = Function({}, {}), memory = memories.Memory, files = file_system.Files, random = Function({ Number }, { String }), now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wait = Function({ Number }, { Boolean }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), parent = streams.Stream }

return {}
