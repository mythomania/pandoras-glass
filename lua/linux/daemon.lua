-- The common part of the daemons that keep terminals or processes running for all programs of this user: listening on a socket, and
-- exiting. There is one daemon per folder. linux.daemon_launcher starts it and connects to it.
local connections = require("linux.connections")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local processes = require("linux.processes")
local results = require("results")
local socket_event_loops = require("linux.socket_event_loop")
local streams = require("net.streams")

-- serve_connection(stream, on_ended): Owns the connection from then on, and calls on_ended once when it has ended. end_all_kept(): Has
--   ended everything when it returns.
local DaemonService = {} --: is_interface(DaemonService)
function DaemonService.serve_connection(connection_stream, on_ended)
	--: is(connection_stream, streams.Stream); is(on_ended, Function({}, {}))
	--: returns()
end
function DaemonService.end_all_kept()
	--: returns()
end
-- daemon_folder_path: Contains the socket, named "socket". The daemon creates the folder if necessary, and allows only this user to access
--   it.
-- exit_when_idle_ms: The daemon exits after nothing was kept and nobody was connected for this long.
-- max_kept_bytes: The most output that is kept: of each process for linux.process_daemon, and of each terminal what has scrolled away for
--   linux.terminal_daemon.
--: DaemonOptions = { daemon_folder_path = String, exit_when_idle_ms = Number, max_kept_bytes = Number }
-- create_service(event_loop, on_kept_count_changed): on_kept_count_changed(count): To be called with the number of
--   things that are kept now.
--: CreateDaemonService = Function({ results.EventLoop, Function({ Number }, {}) }, { DaemonService })
-- on_started(error_message): Called once: with nil when a daemon accepts connections, which can be another one that already exists, or with
--   the error.
--: DaemonStartedCallback = Function({ Optional(String) }, {})

local MAX_PENDING_CONNECTIONS = 32
local MAX_WAIT_MS = 1000
-- The size of sun_path of struct sockaddr_un, without the zero byte at the end.
local MAX_SOCKET_PATH_BYTES = 107

local M = {}

-- Returns when the daemon may exit: after exit_when_idle_ms, or immediately if it can't start or another daemon uses the folder.
function M.run_daemon(c, memory, socket_event_loop, options, on_started, create_service)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket_event_loop, socket_event_loops.SocketEventLoop); is(options, DaemonOptions); is(on_started, DaemonStartedCallback); is(create_service, CreateDaemonService)
	--: returns()
	local files = linux_files(c, memory)
	-- A session of its own, so that the daemon isn't ended together with the session of the program that started it.
	c.setsid()
	local is_prepared, prepare_error = files.create_private_directories(options.daemon_folder_path)
	-- Fails if the folder belongs to another user.
	if is_prepared then is_prepared, prepare_error = files.set_permissions(options.daemon_folder_path, 448) end -- 0700
	local folder_handle, open_error = files.open_file_for_reading(options.daemon_folder_path)
	if not is_prepared or not folder_handle then return on_started(prepare_error or open_error or "") end
	local lock_descriptor = folder_handle.fd
	if not lock_descriptor then return on_started("the directory is closed") end
	if not c.flock(lock_descriptor, c.LOCK_EX + c.LOCK_NB) then return on_started(nil) end

	local now_ms = processes.create_process_functions(c).now_ms
	local event_loop = { now_ms = now_ms, schedule = socket_event_loop.schedule } --: is(event_loop, results.EventLoop)
	local kept_count, connection_count, idle_since_ms = 0, 0, now_ms()
	local service = create_service(event_loop, function(count) kept_count, idle_since_ms = count, now_ms() end)
	local create_connection, socket_path = connections.create_connection_factory(c, memory, socket_event_loop), options.daemon_folder_path .. "/socket"

	-- Returns whether there was any.
	local function accept_connections(listening_descriptor)
		--: is(listening_descriptor, libc.Descriptor)
		--: returns(Boolean)
		local has_accepted = false
		for _ = 1, MAX_PENDING_CONNECTIONS do
			local accepted = c.accept4(listening_descriptor, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
			if not accepted then break end
			has_accepted, connection_count = true, connection_count + 1
			service.serve_connection(create_connection(accepted), function() connection_count, idle_since_ms = connection_count - 1, now_ms() end)
		end
		return has_accepted
	end
	local function listen()
		--: returns(Optional(libc.Descriptor), Optional(String))
		-- Left by a daemon that was killed. This one has the lock, so none is running.
		if files.status(socket_path) then files.remove_file_or_link(socket_path) end
		if #socket_path > MAX_SOCKET_PATH_BYTES then return nil, "the path is too long for a socket: " .. socket_path end
		local fd, socket_errno = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, "cannot make a socket: " .. (socket_errno and c.strerror(socket_errno) or "") end
		-- The same address as in connect of linux.sockets.
		local has_succeeded, errno = c.bind(fd, memory.view(string.char(c.AF_UNIX, 0) .. socket_path .. "\0"))
		if has_succeeded then has_succeeded, errno = c.listen(fd, MAX_PENDING_CONNECTIONS) end
		if not has_succeeded then
			c.close(fd)
			return nil, "cannot listen at " .. socket_path .. ": " .. (errno and c.strerror(errno) or "")
		end
		local listening_descriptor = fd
		socket_event_loop.watch_descriptor(listening_descriptor, function() accept_connections(listening_descriptor) end)
		return listening_descriptor
	end

	local listening_descriptor, listen_error = listen()
	if not listening_descriptor then return on_started(listen_error or "") end
	on_started(nil)
	while true do
		socket_event_loop.wait_for_events(math.min(MAX_WAIT_MS, options.exit_when_idle_ms))
		if kept_count == 0 and connection_count == 0 and now_ms() - idle_since_ms >= options.exit_when_idle_ms then
			-- From now on, nobody can connect. If somebody did just before, the daemon keeps running.
			files.remove_file_or_link(socket_path)
			local has_accepted = accept_connections(listening_descriptor)
			socket_event_loop.watch_descriptor(listening_descriptor, nil)
			c.close(listening_descriptor)
			if not has_accepted then break end
			listening_descriptor, listen_error = listen()
			if not listening_descriptor then break end
		end
	end
	service.end_all_kept()
end

M.DaemonService = DaemonService
return M
