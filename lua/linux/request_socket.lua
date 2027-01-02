-- Requests from other processes over a socket file: one line, and a response that can take any time. Each side notices when the other is
-- gone. Every process that can access the folder of the file can connect, so it has to be a private folder.
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")

-- send_response(text): Sends it and closes the connection. end_unanswered(): Closes the connection.
-- set_disconnect_callback(callback): Called once if the other side closes the connection before one of these was called.
-- client_process_id: The ID of the process that connected, or nil if it's unknown.
--: RequestConnection = { send_response = Function({ String }, {}), end_unanswered = Function({}, {}), set_disconnect_callback = Function({ Function({}, {}) }, {}), client_process_id = Optional(Number) }
-- serve_requests(socket_path, on_request): on_request(request_line, request_connection): request_line: Without the newline. Returns a
--   function that has to be called when the program exits, or nil and an error message. Replaces an existing file, so the caller has to
--   make sure that no other process uses the path.
--: ServeRequests = Function({ String, Function({ String, RequestConnection }, {}) }, { Optional(Function({}, {})), Optional(String) })
-- "nobody_listens": Within the timeout. "failed": The connection failed, or was closed without a response.
--: RequestErrorCode = OneOf("nobody_listens", "failed")
-- send_request_and_wait(socket_path, request_line, connect_timeout_ms): Returns the response, or nil, an error message and an error code.
--   The timeout doesn't include the response. Handlers of the event loop run only until it's connected.
--: SendRequestAndWait = Function({ String, String, Number }, { Optional(String), Optional(String), Optional(RequestErrorCode) })

local MAX_PENDING_CONNECTIONS = 8
-- The longest line that is read.
local MAX_REQUEST_BYTES = 4096
local RESPONSE_READ_BYTES = 65536
local CONNECT_RETRY_INTERVAL_MS = 30
-- The size of sun_path of struct sockaddr_un, without the zero byte at the end.
local MAX_SOCKET_PATH_BYTES = 107

local M = {}

function M.create_request_server(c, memory, socket_event_loop, log)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket_event_loop, socket_event_loops.SocketEventLoop); is(log, Function({ String }, {}))
	--: returns(ServeRequests)

	-- Returns nil if it's unknown, which includes processes in another PID namespace.
	local function read_peer_process_id(descriptor)
		--: is(descriptor, libc.Descriptor)
		--: returns(Optional(Number))
		-- struct ucred: three 32-bit numbers, little-endian on the supported architectures. The first is the process ID.
		local credentials = memory.Bytes(12)
		if not c.getsockopt_SO_PEERCRED(descriptor, c.SOL_SOCKET, credentials) then return nil end
		local process_id = credentials:get(0) + credentials:get(1) * 256 + credentials:get(2) * 65536 + credentials:get(3) * 16777216
		return process_id ~= 0 and process_id or nil
	end

	return function(socket_path, on_request)
		if #socket_path > MAX_SOCKET_PATH_BYTES then return nil, "the path of the socket is too long: " .. socket_path end
		local listening_descriptor, socket_errno = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not listening_descriptor then return nil, "no socket: " .. (socket_errno and c.strerror(socket_errno) or "") end
		-- Left by a process that was killed.
		c.unlink(socket_path)
		-- struct sockaddr_un.
		local has_succeeded, errno = c.bind(listening_descriptor, memory.view(string.char(c.AF_UNIX, 0) .. socket_path .. "\0"))
		if has_succeeded then has_succeeded, errno = c.listen(listening_descriptor, MAX_PENDING_CONNECTIONS) end
		if not has_succeeded then
			c.close(listening_descriptor)
			return nil, "nobody can wait at " .. socket_path .. ": " .. (errno and c.strerror(errno) or "")
		end
		local function serve_connection(descriptor)
			--: is(descriptor, libc.Descriptor)
			--: returns()
			local socket, received_text, disconnect_callback, is_finished, has_request = socket_event_loop.socket_from_descriptor(descriptor), "", nil, false, false
			--: is(disconnect_callback, Optional(Function({}, {})))
			local request_connection = { client_process_id = read_peer_process_id(descriptor), send_response = function(text)
				if is_finished then return end
				is_finished = true
				local is_sent, send_error = socket:send(text)
				if not is_sent then log(send_error or "") end
				socket:close()
			end, end_unanswered = function()
				if is_finished then return end
				is_finished = true
				socket:close()
			end, set_disconnect_callback = function(callback) disconnect_callback = callback end } --: is(request_connection, RequestConnection)
			socket_event_loop.watch_descriptor(descriptor, function()
				local received, receive_error = socket:receive(MAX_REQUEST_BYTES, 0)
				if received then
					if has_request or received.data == "" then return end
					received_text = received_text .. received.data
					local request_line = received_text:match("^([^\n]*)\n")
					if request_line then
						has_request = true
						on_request(request_line, request_connection)
					elseif #received_text > MAX_REQUEST_BYTES then
						is_finished = true
						socket:close()
					end
					return
				end
				if is_finished then return end
				is_finished = true
				if receive_error ~= "closed" then log(receive_error or "") end
				socket:close()
				if disconnect_callback then disconnect_callback() end
			end)
		end
		socket_event_loop.watch_descriptor(listening_descriptor, function()
			for _ = 1, MAX_PENDING_CONNECTIONS do
				local accepted = c.accept4(listening_descriptor, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
				if not accepted then break end
				serve_connection(accepted)
			end
		end)
		return function()
			socket_event_loop.watch_descriptor(listening_descriptor, nil)
			c.close(listening_descriptor)
			c.unlink(socket_path)
		end
	end
end

function M.create_request_sender(socket_event_loop)
	--: is(socket_event_loop, socket_event_loops.SocketEventLoop)
	--: returns(SendRequestAndWait)
	return function(socket_path, request_line, connect_timeout_ms)
		local socket = nil --: is(socket, Optional(socket_event_loops.Socket))
		local remaining_ms = connect_timeout_ms
		while not socket do
			socket = socket_event_loop.connect_to_path(socket_path)
			if not socket then
				if remaining_ms <= 0 then return nil, "nobody is there", "nobody_listens" end
				socket_event_loop.wait_for_events(CONNECT_RETRY_INTERVAL_MS)
				remaining_ms = remaining_ms - CONNECT_RETRY_INTERVAL_MS
			end
		end
		local is_sent, send_error = socket:send(request_line .. "\n")
		if not is_sent then
			socket:close()
			return nil, send_error, "failed"
		end
		local chunks = {} --: is(chunks, List(String))
		while true do
			local received, receive_error = socket:receive(RESPONSE_READ_BYTES, -1)
			if not received then
				socket:close()
				if receive_error ~= "closed" then return nil, receive_error, "failed" end
				if #chunks == 0 then return nil, "it ended", "failed" end
				return table.concat(chunks)
			end
			chunks[#chunks + 1] = received.data
		end
	end
end

return M
