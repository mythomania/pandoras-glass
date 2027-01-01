-- The abstract socket name (unix.7) that identifies the running instance of a program.
local M = {}

-- The address has room for 108 bytes, and the first one is zero.
local MAX_NAME_BYTES = 107

-- Returns the name without the zero byte. A name that is too long is cut, and the SHA-256 of the whole name is appended, so different
-- names stay different. Programs of earlier versions that are still running use the same names, so the format can't change.
function M.create_instance_socket_name(program_name, user_id)
	--: is(program_name, String); is(user_id, Number)
	--: returns(String)
	local full_name = ("%s %d"):format(program_name, user_id)
	if #full_name <= MAX_NAME_BYTES then return full_name end
	local hash = require("web.hash")
	local hash_suffix = " " .. hash.hex_from_bytes(hash.sha256(full_name))
	return full_name:sub(1, MAX_NAME_BYTES - #hash_suffix) .. hash_suffix
end

return M
