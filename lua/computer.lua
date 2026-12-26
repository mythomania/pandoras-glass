-- What the library uses of the computer that it runs on, whichever that is: takes the impls for its system and hands them out as one table. It is outside
-- (sandbox.lua): the file that starts a program installs the library's modules and loads this file with dofile.
--
--   open(opts) -> sys, as linux.system describes both; windows.system gives the same, and what a system doesn't have is nil there
--     sys.before_waiting(has_closed): for whoever is about to wait for a person: gives back memory. has_closed: something was closed, so much of what was needed until now may not be any more
--     sys.collect_for(ms) -> whether everything was looked at once: gives back memory in small steps for about so long, for whoever has no pause that is long enough for before_waiting

-- So many KB of garbage are kept. LuaJIT only collects while it allocates, so a program that waits would keep what a closed text or a saved copy has left, which can be hundreds of MB.
local KEPT = 32768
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
local function before_waiting(has_closed)
	local count = collectgarbage("count")
	if count < least then least = count end
	if count - (has_closed and 0 or least) < KEPT then return end
	least = collected()
	-- Compiled code keeps the functions that it was made for, and with them the text of a closed window. It's compiled again as soon as it's needed.
	if has_closed and least > 2 * KEPT then
		jit.flush()
		least = collected()
	end
end

return function(opts)
	local sys = dofile(opts.root .. (jit.os == "Windows" and "/lua/windows.lua" or "/lua/linux.lua"))(opts)
	sys.before_waiting = before_waiting
	function sys.collect_for(ms)
		local until_ms = sys.now_ms() + ms
		repeat
			-- LuaJIT's own smallest step, some microseconds. Only the end of the marking can't be divided.
			if collectgarbage("step", 0) then return true end
		until sys.now_ms() >= until_ms
		return false
	end
	return sys
end
