-- Notifies the running instance of a program that the program was started again. Only needs the C library, which takes about a tenth of the
-- time of loading everything for a window.
local instance_name = require("linux.instance_name")
local libc = require("c.libc")
local memories = require("bind.memory")

local M = {}

-- program_name: The same as for acquire_single_instance of linux.single_instance. Returns whether there is a running instance.
function M.notify_running_instance(c, memory, program_name)
	--: is(c, libc.Library); is(memory, memories.Memory); is(program_name, String)
	--: returns(Boolean)
	-- The same address as in connect of linux.sockets.
	local address = string.char(c.AF_UNIX, 0) .. "\0" .. instance_name.create_instance_socket_name(program_name, c.getuid())
	local fd = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
	if not fd then return false end
	local is_connected = c.connect(fd, memory.view(address))
	c.close(fd)
	return is_connected == true
end

return M
