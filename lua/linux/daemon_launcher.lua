-- Connects to the daemon of this user that keeps terminals or processes running (linux.daemon), and starts it if there is none.
--
-- The daemon continues when this process ends. Where systemd ends everything that is left of a login session (KillUserProcesses), it ends
-- with the session.
local connections = require("linux.connections")
local daemon = require("linux.daemon")
local length_prefixed_messages = require("object_store.length_prefixed_messages")
local luajit_processes = require("linux.luajit_processes")
local streams = require("net.streams")

-- How long the daemon may take until it accepts connections.
local START_TIMEOUT_MS = 10000
local CONNECT_RETRY_INTERVAL_MS = 20

local M = {}

-- watch_process: That of linux.watcher. kept_items: "terminals": starts linux.terminal_daemon, for terminals.client. "programs": starts
-- linux.process_daemon, for persistent_processes.client. Returns a Connector, whose open starts the daemon if necessary.
function M.create_daemon_connector(dependencies, watch_process, kept_items, daemon_options)
	--: is(dependencies, luajit_processes.LuajitProcessDependencies); is(watch_process, Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) })); is(kept_items, OneOf("terminals", "programs")); is(daemon_options, daemon.DaemonOptions)
	--: returns(streams.Connector)
	local c, socket_event_loop, now_ms = dependencies.c, dependencies.socket_event_loop, dependencies.now_ms
	local started_processes = luajit_processes.create_luajit_processes(dependencies)
	local create_connection, socket_path = connections.create_connection_factory(c, dependencies.memory, socket_event_loop), daemon_options.daemon_folder_path .. "/socket"

	local function connect()
		--: returns(Optional(streams.Stream), Optional(String))
		local daemon_socket, error_message = socket_event_loop.connect_to_path_without_waiting(socket_path)
		local fd = daemon_socket and daemon_socket.fd
		if not fd then return nil, error_message end
		return create_connection(fd)
	end

	-- Calls back with nil when the daemon accepts connections, or with an error message.
	local function start_daemon(callback)
		--: is(callback, Function({ Optional(String) }, {}))
		--: returns()
		local our_descriptor, daemon_descriptor, errno = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not our_descriptor or not daemon_descriptor then return callback("cannot make sockets: " .. (errno and c.strerror(errno) or "")) end
		local arguments = { dependencies.root .. "/lua/linux/daemon_start.lua", dependencies.root, kept_items, daemon_options.daemon_folder_path, ("%d"):format(daemon_options.exit_when_idle_ms), ("%d"):format(daemon_options.max_kept_bytes) }
		local started_process_id, error_message = started_processes.start_luajit(arguments, nil, daemon_descriptor, nil)
		c.close(daemon_descriptor)
		if not started_process_id then
			c.close(our_descriptor)
			return callback(error_message or "")
		end
		local process_id = started_process_id
		-- The kernel keeps an ended process until this.
		watch_process(process_id, function() c.waitpid(process_id, c.WNOHANG) end)
		local start_socket, decode, start_message = socket_event_loop.socket_from_descriptor(our_descriptor), length_prefixed_messages.create_message_decoder(), nil
		--: is(start_message, Optional(String))
		socket_event_loop.watch_descriptor(our_descriptor, function()
			local received = start_socket:receive(4096, 0)
			if received then start_message = decode(received.data)[1] end
			if received and not start_message then return end
			start_socket:close()
			if start_message == "" then callback(nil) else callback(start_message or "what keeps the " .. kept_items .. " has ended at once") end
		end)
	end

	return { name = "the " .. kept_items .. " that are kept", open = function(callback)
		local is_finished, give_up_at_ms = false, now_ms() + START_TIMEOUT_MS
		local try_to_connect
		local function schedule_attempt(has_started_daemon)
			--: is(has_started_daemon, Boolean)
			--: returns()
			socket_event_loop.schedule(function() try_to_connect(has_started_daemon) end, now_ms() + (has_started_daemon and CONNECT_RETRY_INTERVAL_MS or 0))
		end
		function try_to_connect(has_started_daemon)
			--: is(has_started_daemon, Boolean)
			--: returns()
			if is_finished then return end
			local stream, connect_error = connect()
			if stream then return callback(stream, nil) end
			if now_ms() > give_up_at_ms then return callback(nil, connect_error) end
			if has_started_daemon then return schedule_attempt(true) end
			start_daemon(function(start_error)
				if is_finished then return end
				if start_error then callback(nil, start_error) else schedule_attempt(true) end
			end)
		end
		schedule_attempt(false)
		return function() is_finished = true end
	end }
end

return M
