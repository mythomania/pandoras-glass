-- Stream sockets in the Unix domain that can carry file descriptors (SCM_RIGHTS), and the event loop that waits for them, for other
-- descriptors and for scheduled calls.
local libc = require("c.libc")
local memories = require("bind.memory")

--: local Descriptor = libc.Descriptor
-- data: "" if nothing arrived. received_descriptors: Are close-on-exec, and the receiver has to close them.
-- has_served_others: Whether handlers of other descriptors or scheduled calls ran while waiting.
--: ReceivedData = { data = String, received_descriptors = List(Descriptor), has_served_others = Boolean }
-- fd: nil after closing.
-- send(data, descriptors): Waits until all of data is sent. Attaches the descriptors to its first byte. Returns true, or nil and an error
--   message.
-- send_without_waiting(data, descriptors): Sends as much of data as there is room for. Returns the number of bytes sent, or nil and an
--   error message.
-- receive(max_bytes, timeout_ms): Waits for data, at most timeout_ms, or without a limit if it's -1. Returns nil and an error message if it
--   fails, and nil and "closed" at the end of the stream.
--: Socket = {
--:   fd = Optional(Descriptor),
--:   send = Method({ String, Optional(List(Descriptor)) }, { Optional(Boolean), Optional(String) }),
--:   send_without_waiting = Method({ memories.View, Optional(List(Descriptor)) }, { Optional(Number), Optional(String) }),
--:   receive = Method({ Number, Number }, { Optional(ReceivedData), Optional(String) }),
--:   close = Method({}, {}),
--: }

-- connect_to_…: Return a connected socket, or nil and an error message. Without "without_waiting", connecting waits while the server's
-- queue of connections is full, and the socket blocks. An abstract name has no file (unix.7, "abstract").
local SocketEventLoop = {} --: is_interface(SocketEventLoop)
-- Calls the handler whenever fd is ready, was hung up or failed, while receive or wait_for_events waits. Replaces the previous handler.
-- nil stops watching, which is necessary before closing fd. mode: "read" (the default), "write" or "both". While a handler runs, receive
-- doesn't call others.
function SocketEventLoop.watch_descriptor(fd, handler, mode)
	--: is(fd, Descriptor); is(handler, Optional(Function({}, {}))); is(mode, Optional(String))
	--: returns()
end
-- Calls the handler once when now_ms of linux.processes reaches time_ms, while receive or wait_for_events waits. Replaces an earlier time
-- of the same handler. nil cancels the call.
function SocketEventLoop.schedule(handler, time_ms)
	--: is(handler, Function({}, {})); is(time_ms, Optional(Number))
	--: returns()
end
-- Waits until at least one handler was called, at most timeout_ms, or without a limit if it's -1. Returns whether any was called. Raises an
-- error in a handler, because others can't run until that returns.
function SocketEventLoop.wait_for_events(timeout_ms)
	--: is(timeout_ms, Number)
	--: returns(Boolean)
end
function SocketEventLoop.socket_from_descriptor(fd)
	--: is(fd, Descriptor)
	--: returns(Socket)
end
function SocketEventLoop.connect_to_path(socket_path)
	--: is(socket_path, String)
	--: returns(Optional(Socket), Optional(String))
end
function SocketEventLoop.connect_to_path_without_waiting(socket_path)
	--: is(socket_path, String)
	--: returns(Optional(Socket), Optional(String))
end
function SocketEventLoop.connect_to_abstract_name(abstract_name)
	--: is(abstract_name, String)
	--: returns(Optional(Socket), Optional(String))
end
function SocketEventLoop.connect_to_abstract_name_without_waiting(abstract_name)
	--: is(abstract_name, String)
	--: returns(Optional(Socket), Optional(String))
end

-- create_socket_event_loop(c, memory, log): log is called with the error message of a handler that fails. That handler isn't called again.
--: SocketEventLoopConstructorDependency = { create_socket_event_loop = Function({ libc.Library, memories.Memory, Function({ String }, {}) }, { SocketEventLoop }) }
--: is_data_type(SocketEventLoopConstructorDependency)

return { SocketEventLoop = SocketEventLoop }
