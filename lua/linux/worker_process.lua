-- worker_process.lua, on Linux: the stream is a socket, 3 in the other process.
--
--   companions({ c, memory, architecture, root, socket, now_ms }) -> { start }; as linux.system has them
--   companions.inside(c, memory, parent, architecture, root) -> an Inside, and its linux.sockets; parent: the id of the process that started this one
local worker_processes = require("worker_process")
local connections = require("linux.connections")
local libc = require("c.libc")
local memories = require("bind.memory")
local files_of = require("linux.files")
local folders = require("folders.disk_folder")
local processes = require("linux.processes")
local programs = require("linux.luajit_processes")
local sockets = require("linux.sockets")
local streams = require("net.streams")
local watching = require("linux.watcher")

local LEAVE_MS = 2000

--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }) }

local M = {}

function M.new(opts)
	--: is(opts, Options)
	local c = opts.c
	local program = programs({ c = c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket = opts.socket, now_ms = opts.now_ms })
	local connect = connections.create_connection_factory(c, opts.memory, opts.socket)
	local Other = {}
	Other.__index = Other
	function Other:read(max)
		--: is(max, Number)
		return self.own:read(max)
	end
	function Other:write(data)
		--: is(data, String)
		return self.own:write(data)
	end
	function Other:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		self.own:watch(handler, mode)
	end
	function Other:close()
		if not self.is_open then return end
		self.is_open = false
		self.own:close()
		program.reap(self.id, opts.now_ms() + LEAVE_MS, function() end)
	end
	--: extends(Other, streams.Stream)

	local function start(file, arguments)
		--: is(file, String)
		--: is(arguments, List(String))
		local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not ours or not theirs then return nil, "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
		local all = { opts.root .. "/lua/" .. file, opts.root, ("%d"):format(c.getpid()) }
		if file:find("^start=") then all[1], all[2] = opts.root .. "/lua/pdog/start.lua", file end
		for _, one in ipairs(arguments) do all[#all + 1] = one end
		local id, why = program.start(all, nil, theirs)
		c.close(theirs)
		if not id then
			c.close(ours)
			return nil, why
		end
		c.fcntl_F_SETFL(ours, c.O_NONBLOCK)
		return setmetatable({ own = connect(ours), id = id, is_open = true }, Other), nil
	end
	--: is(start, worker_processes.StartWorkerProcess)
	return { start = start }
end

function M.inside(c, memory, parent, architecture, root)
	--: is(architecture, String); is(root, String)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(parent, Number)
	-- Whatever it does then: what it does can be cut off anywhere.
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= parent then return nil end
	local fd = assert((c.dup(3)), "there is no socket")
	c.fcntl_F_SETFL(fd, c.O_NONBLOCK)
	local socket, process, files = sockets.create_socket_event_loop(c, memory, function(why) error(why, 0) end), processes.create_process_functions(c), files_of(c, memory)
	local start = M.new({ c = c, memory = memory, architecture = architecture, root = root, socket = socket, now_ms = process.now_ms }).start
	local context = { create_disk_folders = function(is_low)
		--: is(is_low, Boolean)
		local watch = watching({ c = c, memory = memory, socket = socket })
		local disk = folders({ start_worker_process = start, schedule = socket.schedule, now_ms = process.now_ms, watch_folder = watch.file, is_low_priority = is_low })
		return { get_folder = disk.get_folder, close = function()
			disk.close()
			watch.close()
		end }
	end, lower_priority = function()
		-- The lowest. The disk follows it (ioprio_set(2), "Notes").
		c.setpriority(c.PRIO_PROCESS, 0, 19)
	end, memory = memory, files = files.get_file_system(), random_bytes = files.random, now_ms = process.now_ms, now_unix_seconds = process.now_unix_seconds, wait = socket.wait_for_events, schedule = socket.schedule, parent_stream = connections.create_connection_factory(c, memory, socket)(fd) }
	--: is(context, worker_processes.WorkerContext)
	return context, socket
end

return M
