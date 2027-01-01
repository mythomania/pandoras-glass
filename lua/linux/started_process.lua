-- What a process of the app does after opening the C library. Entry points call these functions instead of c, because the type checker
-- checks the use of c only in files with types.
local libc = require("c.libc")

local M = {}

-- Sets the name that the kernel displays for this process. Linux truncates it to 15 bytes (pdog.startup.process_names).
function M.set_process_name(c, name)
	--: is(c, libc.Library); is(name, String)
	--: returns()
	c.prctl_PR_SET_NAME(name)
end

-- Returns a copy of descriptor 3, the socket to the process that started this one. Raises an error if there is none.
function M.duplicate_inherited_socket(c)
	--: is(c, libc.Library)
	--: returns(libc.Descriptor)
	return (assert((c.dup(3)), "there is no socket"))
end

return M
