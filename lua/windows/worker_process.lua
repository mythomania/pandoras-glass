-- Implements lua/worker_process.lua on Windows. The two processes communicate through the worker's stdin and stdout.
local worker_processes = require("worker_process")
local file_modules = require("windows.files")
local folders = require("folders.disk_folder")
local memories = require("bind.memory")
local net_streams = require("net.streams")
local process_starters = require("windows.starting")
local stream_factories = require("windows.streams")
local event_loops = require("windows.event_loop")
local file_watchers = require("windows.file_watcher")
local win = require("c.win")

local EXIT_TIMEOUT_MS, POLL_INTERVAL_MS = 2000, 10
-- Only the end of the worker's error output is logged.
local MAX_STDERR_BYTES = 4096

-- root: The folder of this program, as a path of lua/path.lua.
--: WorkerProcessDependencies = { c = win.Library, memory = memories.Memory, event_loop = event_loops.WindowsEventLoop, root = String, now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(WorkerProcessDependencies)

local M = {}

function M.create_worker_process_starter(dependencies)
	--: is(dependencies, WorkerProcessDependencies)
	--: returns(worker_processes.StartWorkerProcess)
	local c, event_loop = dependencies.c, dependencies.event_loop
	-- LuaJIT needs native paths: "C:/…" instead of "/C:/…".
	local root = dependencies.root:sub(2)
	local start_process = process_starters(c, dependencies.memory, event_loop).start_process

	local WorkerProcessStream = {}
	WorkerProcessStream.__index = WorkerProcessStream
	function WorkerProcessStream:read(max_byte_count)
		--: is(max_byte_count, Number)
		--: returns(Optional(String), Optional(String))
		return self.started_process.output:read(max_byte_count)
	end
	function WorkerProcessStream:write(data)
		--: is(data, String)
		--: returns(Optional(Number), Optional(String))
		return self.started_process.input:write(data)
	end
	function WorkerProcessStream:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		self.started_process.output:watch(mode ~= "write" and handler or nil, "read")
		self.started_process.input:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	-- Closes the worker's stdin, which tells it to end.
	function WorkerProcessStream:close()
		--: returns()
		if not self.is_open then return end
		self.is_open = false
		local program, timeout_at_ms = self.started_process, dependencies.now_ms() + EXIT_TIMEOUT_MS
		program.output:close()
		program.input:close()
		local function close_after_exit()
			if c.win_program_result(program.win_program) < 0 and dependencies.now_ms() < timeout_at_ms then return event_loop.schedule(close_after_exit, dependencies.now_ms() + POLL_INTERVAL_MS) end
			program.close()
		end
		close_after_exit()
	end
	--: extends(WorkerProcessStream, net_streams.Stream)

	local function start_worker_process(lua_file, arguments)
		--: is(lua_file, String); is(arguments, List(String))
		local process_arguments = { root .. "/lua/" .. lua_file, root, "1" }
		if lua_file:find("^start=") then process_arguments[1], process_arguments[2] = root .. "/lua/pdog/start.lua", lua_file end
		for _, argument in ipairs(arguments) do process_arguments[#process_arguments + 1] = argument end
		local started_process, error_message = start_process({ program_path = dependencies.root .. "/bin/luajit.exe", arguments = process_arguments, working_directory_path = dependencies.root, environment = nil, container = nil, max_memory_bytes = nil, pipe_mode = c.WIN_PIPES_FOR_US })
		if not started_process then return nil, error_message end
		local stderr_text = ""
		started_process.stderr:watch(function()
			local chunk = started_process.stderr:read(MAX_STDERR_BYTES)
			if chunk then
				stderr_text = (stderr_text .. chunk):sub(-MAX_STDERR_BYTES)
				return
			end
			started_process.stderr:watch(nil)
			if stderr_text ~= "" then dependencies.log(lua_file .. ": " .. stderr_text) end
		end)
		return setmetatable({ started_process = started_process, is_open = true }, WorkerProcessStream), nil
	end
	--: is(start_worker_process, worker_processes.StartWorkerProcess)
	return start_worker_process
end

-- Returns what this process, a worker, can use. Returns nil if it wasn't started as a worker. root: The folder of this program, as a path
-- of lua/path.lua.
function M.create_worker_context(c, memory, root)
	--: is(c, win.Library); is(memory, memories.Memory); is(root, String)
	--: returns(Optional(worker_processes.WorkerContext))
	local event_loop = event_loops(c, function(error_message) error(error_message, 0) end)
	local create_stream, file_access = stream_factories(c, memory, event_loop), file_modules(c, memory)
	local win_input, win_output = c.win_parent(0), c.win_parent(1)
	if not win_input or not win_output then return nil end
	local input, output = create_stream(win_input), create_stream(win_output)
	local ParentStream = {}
	ParentStream.__index = ParentStream
	function ParentStream:read(max_byte_count)
		--: is(max_byte_count, Number)
		--: returns(Optional(String), Optional(String))
		return self.input:read(max_byte_count)
	end
	function ParentStream:write(data)
		--: is(data, String)
		--: returns(Optional(Number), Optional(String))
		return self.output:write(data)
	end
	function ParentStream:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		self.input:watch(mode ~= "write" and handler or nil, "read")
		self.output:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	function ParentStream:close()
		--: returns()
		self.input:close()
		self.output:close()
	end
	--: extends(ParentStream, net_streams.Stream)
	-- TODO: Implement lower_priority with SetPriorityClass and PROCESS_MODE_BACKGROUND_BEGIN.
	local start_worker_process = M.create_worker_process_starter({ c = c, memory = memory, event_loop = event_loop, root = root, now_ms = c.win_now_ms, log = function(_) end })
	local context = { create_disk_folders = function(is_low_priority)
		--: is(is_low_priority, Boolean)
		local disk_folders = folders({ is_low_priority = is_low_priority, start_worker_process = start_worker_process, schedule = event_loop.schedule, now_ms = c.win_now_ms, watch_folder = file_watchers({ c = c, memory = memory, event_loop = event_loop }) })
		return { get_folder = disk_folders.get_folder, close = disk_folders.close }
	end, lower_priority = function() end, continue_after_parent_ends = function() end, memory = memory, files = file_access.files, random_bytes = file_access.random_bytes, now_ms = c.win_now_ms, now_unix_seconds = c.win_unix_time, wait = event_loop.wait, schedule = event_loop.schedule,
		parent_stream = setmetatable({ input = input, output = output }, ParentStream) }
	--: is(context, worker_processes.WorkerContext)
	return context
end

return M
