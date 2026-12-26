-- Tells the instance of a program that runs already that it was started again, with the C library alone: a start that is only for that
-- doesn't have to load what a program with windows needs, which takes about ten times as long.
--
--   calling(c, memory, name) -> whether there is one, which has been told then. name: as linux.only_one gets it, which takes the name that this looks for
local libc = require("c.libc")
local memories = require("bind.memory")

local function calling(c, memory, name)
	--: is(c, libc.Library); is(memory, memories.Memory); is(name, String)
	-- The name in the abstract namespace, as in linux.only_one, and the address as in linux.sockets' connect.
	local address = string.char(c.AF_UNIX, 0) .. "\0" .. ("%s %d"):format(name, c.getuid())
	if #address > 110 then return false end
	local fd = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
	if not fd then return false end
	local ok = c.connect(fd, memory.view(address))
	c.close(fd)
	return ok == true
end
--: is_function(calling, { libc.Library, memories.Memory, String }, { Boolean })

return calling
