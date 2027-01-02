-- Chooses what implements the event loop of a process on Linux.
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local epoll_socket_event_loop = require("linux.sockets")

local M = {}

function M.create_socket_event_loop(c, memory, log)
	--: is(c, libc.Library); is(memory, memories.Memory); is(log, Function({ String }, {}))
	--: returns(socket_event_loops.SocketEventLoop)
	return epoll_socket_event_loop.create_socket_event_loop(c, memory, log)
end

return M
