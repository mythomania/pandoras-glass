-- Implements worker_process on Linux. The stream is a socket, which is descriptor 3 in the worker process.
local connections = require("linux.connections")
--: local libraries = require("library_process.libraries")
--: local sqlite = require("tables.sqlite")
local disk_folder = require("folders.disk_folder")
local libc = require("c.libc")
local linux_files = require("linux.files")
local luajit_processes = require("linux.luajit_processes")
local memories = require("bind.memory")
local processes = require("linux.processes")
local socket_event_loops = require("linux.socket_event_loop")
local streams = require("net.streams")
local watcher = require("linux.watcher")
local worker_process = require("worker_process")

-- How long a worker process may take to exit after its stream was closed, before it's killed.
local EXIT_TIMEOUT_MS = 2000

local M = {}

function M.create_worker_process_starter(dependencies)
	--: is(dependencies, luajit_processes.LuajitProcessDependencies)
	--: returns(worker_process.StartWorkerProcess)
	local c, root = dependencies.c, dependencies.root
	local started_processes = luajit_processes.create_luajit_processes(dependencies)
	local create_connection = connections.create_connection_factory(c, dependencies.memory, dependencies.socket_event_loop)
	local WorkerStream = {}
	WorkerStream.__index = WorkerStream
	function WorkerStream:read(max_bytes)
		--: is(max_bytes, Number)
		return self.connection:read(max_bytes)
	end
	function WorkerStream:write(data)
		--: is(data, String)
		return self.connection:write(data)
	end
	function WorkerStream:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		self.connection:watch(handler, mode)
	end
	function WorkerStream:close()
		if not self.is_open then return end
		self.is_open = false
		self.connection:close()
		started_processes.wait_for_exit(self.process_id, dependencies.now_ms() + EXIT_TIMEOUT_MS, function() end)
	end
	--: extends(WorkerStream, streams.Stream)

	local function start_worker_process(script_path, arguments)
		--: is(script_path, String)
		--: is(arguments, List(String))
		local our_socket, worker_socket, errno = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not our_socket or not worker_socket then return nil, "cannot make sockets: " .. (errno and c.strerror(errno) or "") end
		local program_arguments = { root .. "/lua/" .. script_path, root, ("%d"):format(c.getpid()) }
		if script_path:find("^start=") then program_arguments[1], program_arguments[2] = root .. "/lua/pdog/start.lua", script_path end
		for _, argument in ipairs(arguments) do program_arguments[#program_arguments + 1] = argument end
		local process_id, error_message = started_processes.start_luajit(program_arguments, nil, worker_socket, nil)
		c.close(worker_socket)
		if not process_id then
			c.close(our_socket)
			return nil, error_message
		end
		c.fcntl_F_SETFL(our_socket, c.O_NONBLOCK)
		return setmetatable({ connection = create_connection(our_socket), process_id = process_id, is_open = true }, WorkerStream), nil
	end
	--: is(start_worker_process, worker_process.StartWorkerProcess)
	return start_worker_process
end

-- For use in a worker process. Returns its context and event loop, or nil if the process that started it has already ended. From then on,
-- the worker process is killed when that process ends, so its work can stop at any point.
function M.create_worker_context(c, memory, parent_process_id, architecture, root, create_socket_event_loop, create_database_opener)
	--: is(create_database_opener, Optional(Function({ libraries.LibraryStarterOptions }, { Function({ String }, { sqlite.DatabaseClient }) })))
	--: is(architecture, String); is(root, String); is(create_socket_event_loop, Function({ libc.Library, memories.Memory, Function({ String }, {}) }, { socket_event_loops.SocketEventLoop }))
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(parent_process_id, Number)
	--: returns(Optional(worker_process.WorkerContext), Optional(socket_event_loops.SocketEventLoop))
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= parent_process_id then return nil end
	local fd = assert((c.dup(3)), "there is no socket")
	c.fcntl_F_SETFL(fd, c.O_NONBLOCK)
	local socket_event_loop, process_functions, files = create_socket_event_loop(c, memory, function(error_message) error(error_message, 0) end), processes.create_process_functions(c), linux_files(c, memory)
	local start_worker_process = M.create_worker_process_starter({ c = c, memory = memory, architecture = architecture, root = root, socket_event_loop = socket_event_loop, now_ms = process_functions.now_ms })
	local worker_context = { create_disk_folders = function(is_low_priority)
		--: is(is_low_priority, Boolean)
		local file_watcher = watcher.create_watcher({ c = c, memory = memory, socket_event_loop = socket_event_loop })
		local disk_folders = disk_folder({ start_worker_process = start_worker_process, schedule = socket_event_loop.schedule, now_ms = process_functions.now_ms, watch_folder = file_watcher.watch_file, is_low_priority = is_low_priority })
		return { get_folder = disk_folders.get_folder, close = function()
			disk_folders.close()
			file_watcher.close()
		end }
	end, continue_after_parent_ends = function()
		assert((c.prctl_PR_SET_PDEATHSIG(0)), "cannot go on without the program")
		-- A new session, so that a signal to the program's process group, as from a terminal, doesn't arrive here.
		c.setsid()
	end, lower_priority = function()
		-- The lowest priority. The I/O priority follows it (ioprio_set(2), "Notes").
		c.setpriority(c.PRIO_PROCESS, 0, 19)
	end, memory = memory, files = files.get_file_system(), random_bytes = files.random, now_ms = process_functions.now_ms, now_unix_seconds = process_functions.now_unix_seconds, wait = socket_event_loop.wait_for_events, schedule = socket_event_loop.schedule, parent_stream = connections.create_connection_factory(c, memory, socket_event_loop)(fd),
		open_worker_database = create_database_opener and create_database_opener({ c = c, memory = memory, architecture = architecture, root = root, socket = socket_event_loop, now_ms = process_functions.now_ms, log = function(error_message) error(error_message, 0) end }) or nil }
	--: is(worker_context, worker_process.WorkerContext)
	return worker_context, socket_event_loop
end

return M
