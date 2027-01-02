-- Connectors (net.streams) to programs on this computer that listen on a socket file. Having one gives access to that program only.
local connections = require("linux.connections")
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local streams = require("net.streams")

--: SocketFileDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }) }

local M = {}

-- create_socket_file_connector_factory(dependencies): Returns a function that makes a Connector from the path of a socket file.
function M.create_socket_file_connector_factory(dependencies)
	--: is(dependencies, SocketFileDependencies)
	--: returns(Function({ String }, { streams.Connector }))
	local create_connection = connections.create_connection_factory(dependencies.c, dependencies.memory, dependencies.socket_event_loop)
	return function(path)
		--: is(path, String)
		return { name = path, open = function(callback)
			local is_pending = true
			dependencies.socket_event_loop.schedule(function()
				if not is_pending then return end
				-- Connecting either succeeds immediately or fails, also if the server's queue of connections is full.
				local connected_socket, error_message = dependencies.socket_event_loop.connect_to_path_without_waiting(path)
				local fd = connected_socket and connected_socket.fd
				if not fd then return callback(nil, error_message or "it can't be reached") end
				callback(create_connection(fd))
			end, dependencies.now_ms())
			return function() is_pending = false end
		end }
	end
end

return M
