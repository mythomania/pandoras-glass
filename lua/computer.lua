-- What the library uses of the computer that it runs on, whichever that is: takes the impls for its system and hands them out as one table. It is outside
-- (sandbox.lua): the file that starts a program installs the library's modules and loads this file with dofile.
--
--   open(opts) -> sys, as linux.system describes both; windows.system gives the same, and what a system doesn't have is nil there
--     sys.before_waiting(has_closed, is_quiet) -> whether to call it again once it's quiet: for whoever is about to wait for a person: gives back memory. has_closed: something was closed, so much of what was needed until now may not be any more.
--       is_quiet: nothing has happened for a moment. A collection takes about 0.1 s, in which scrolling or a film would stop

-- So many KB of garbage are kept. LuaJIT only collects while it allocates, so a program that waits would keep what a closed text or a saved copy has left, which can be hundreds of MB.
local KEPT = 32768
-- So much is collected even while something is going on.
local MOST = 8 * KEPT
local least = 0
-- Collects everything -> how many KB are left.
local function collected()
	local count = collectgarbage("count")
	-- LuaJIT's buffer for joined strings, which is as long as the longest, only halves with each collection.
	repeat
		local before = count
		collectgarbage()
		count = collectgarbage("count")
	until before - count < KEPT / 8
	return count
end
local function before_waiting(has_closed, is_quiet)
	local count = collectgarbage("count")
	if count < least then least = count end
	if count - (has_closed and 0 or least) < KEPT then return false end
	if not has_closed and not is_quiet and count - least < MOST then return true end
	least = collected()
	-- Compiled code keeps the functions that it was made for, and with them the text of a closed window. It's compiled again as soon as it's needed.
	if has_closed and least > 2 * KEPT then
		jit.flush()
		least = collected()
	end
	return false
end

return function(opts)
	local sys = dofile(opts.root .. (jit.os == "Windows" and "/lua/windows.lua" or "/lua/linux.lua"))(opts)
	sys.before_waiting = before_waiting
	return sys
end
