-- Makes sure that a program runs only once per user and name. Another start notifies the running instance.
--
-- The instance listens on an abstract socket name (unix.7), which the kernel frees however the process ends. Every program of this computer
-- can take such a name or connect to it, so a connection only means that somebody connected.
local instance_name = require("linux.instance_name")
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")

local MAX_PENDING_CONNECTIONS = 8

local M = {}

-- create_single_instance_function(c, memory, socket_event_loop, log): Returns acquire_single_instance(program_name, on_started_again).
--   acquire_single_instance: Returns a function that releases the name, or nil and an error message if an instance is already running,
--   which is notified. on_started_again(): Called when the program was started again.
function M.create_single_instance_function(c, memory, socket_event_loop, log)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(socket_event_loop, socket_event_loops.SocketEventLoop)
	--: is(log, Function({ String }, {}))
	--: returns(Function({ String, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }))
	return function(program_name, on_started_again)
		--: is(program_name, String)
		--: is(on_started_again, Function({}, {}))
		--: returns(Optional(Function({}, {})), Optional(String))
		local socket_name = instance_name.create_instance_socket_name(program_name, c.getuid())
		local fd, socket_errno = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, "cannot see whether it runs already: " .. (socket_errno and c.strerror(socket_errno) or "") end
		-- The same address as in connect of linux.sockets.
		local has_succeeded, errno = c.bind(fd, memory.view(string.char(c.AF_UNIX, 0) .. "\0" .. socket_name))
		if has_succeeded then has_succeeded, errno = c.listen(fd, MAX_PENDING_CONNECTIONS) end
		if not has_succeeded then
			c.close(fd)
			if errno ~= c.EADDRINUSE then return nil, "cannot see whether it runs already: " .. (errno and c.strerror(errno) or "") end
			local notifying_socket, error_message = socket_event_loop.connect_to_abstract_name_without_waiting(socket_name)
			if notifying_socket then notifying_socket:close() else log(error_message or "") end
			return nil, "it runs already"
		end
		socket_event_loop.watch_descriptor(fd, function()
			local has_accepted = false
			for _ = 1, MAX_PENDING_CONNECTIONS do
				local accepted = c.accept4(fd, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
				if not accepted then break end
				c.close(accepted)
				has_accepted = true
			end
			if has_accepted then on_started_again() end
		end)
		return function()
			socket_event_loop.watch_descriptor(fd, nil)
			c.close(fd)
		end
	end
end

return M
