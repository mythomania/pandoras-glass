-- The name in the abstract namespace (unix.7) by which the instance of a program that runs is found: linux.only_one takes it and
-- linux.calling looks for it, so both have it from here.
--
--   one_name(name, user) -> the name, without the zero byte before it. user: the number of the user, of getuid
-- The address of a socket has room for 108 bytes, of which the zero byte is one. A longer name, as of a store deep in folders, is its
-- beginning and the SHA-256 of all of it, so that two names are the same exactly when they were before the cut. A name that fits stays as
-- it is, which is what a program that has run since before this was written holds.
local MOST = 107

local function one_name(name, user)
	--: is(name, String); is(user, Number)
	local all = ("%s %d"):format(name, user)
	if #all <= MOST then return all end
	local hash = require("web.hash")
	local mark = " " .. hash.hex(hash.sha256(all))
	return all:sub(1, MOST - #mark) .. mark
end
--: is_function(one_name, { String, Number }, { String })

return one_name
