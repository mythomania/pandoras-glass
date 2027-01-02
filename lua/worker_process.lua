-- Worker processes, which do slow work so that this process never blocks. Each is a new LuaJIT process. Implemented by linux.worker_process
-- and windows.worker_process.
local folders = require("folders.folder")
local memories = require("bind.memory")
local file_system = require("files.file_system")
--: local sqlite = require("tables.sqlite")
local streams = require("net.streams")

-- Starts a file of lua/ in a new process. Returns a stream to it, or nil and the error. The process has to end when the
-- stream is closed, and is killed if it hasn't after 2 s. It also ends if this process ends, for whatever reason.
-- The file receives the directory above lua/, the companion_of option for platform.lua, and the given arguments. For "start=MODULE" instead
-- of a file, pdog/start.lua starts the module, handles the directory itself and passes on the other two.
--: StartWorkerProcess = Function({ String, List(String) }, { Optional(streams.Stream), Optional(String) })
local DiskFolders = {} --: is_interface(DiskFolders)
function DiskFolders.get_folder(folder_path)
	--: is(folder_path, String)
	--: returns(folders.Folder)
end
function DiskFolders.close()
	--: returns()
end
-- What platform.lua returns for companion_of in a worker process, or nil if the process that started it has already ended.
-- create_disk_folders(is_low_priority): As in linux.system, but without copy. Starts processes of its own, which end with this one.
-- continue_after_parent_ends(): from then on, the worker process isn't ended with the process that started it, and has to end by
-- itself. Does nothing where unsupported.
-- lower_priority(): Gives other processes precedence on the processor and the disk. Can't be undone. Does nothing where unsupported.
-- random(count): Returns random bytes that can't be predicted.
-- open_worker_database(path): as Computer.open_database (computer.platform_interface). nil where the system can't.
-- parent: Stream to the process that started this one. The worker process has to end once it is closed.
--: WorkerContext = { create_disk_folders = Function({ Boolean }, { DiskFolders }), lower_priority = Function({}, {}), continue_after_parent_ends = Function({}, {}), memory = memories.Memory, files = file_system.FileSystem, random_bytes = Function({ Number }, { String }), now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), wait = Function({ Number }, { Boolean }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), parent_stream = streams.Stream, open_worker_database = Optional(Function({ String }, { sqlite.DatabaseClient })) }
--: is_data_type(WorkerContext)

return { DiskFolders = DiskFolders }
