-- What the library uses of the computer that it runs on, whichever that is: takes the impls for its system and hands them out as one table. It is outside
-- (sandbox.lua): the file that starts a program installs the library's modules and loads this file with dofile.
--
--   open(opts) -> sys, as linux.system describes both; windows.system gives the same, and what a system doesn't have is nil there
--     sys.before_waiting(has_closed) -> step or nil: for whoever is about to wait for a person: gives back memory. step(ms) -> whether that's done: goes on for about so long, so that what the person does isn't kept waiting. nil: there isn't enough to give back. has_closed: something was closed, so much of what was needed until now may not be any more
--     sys.collect_for(ms) -> whether everything was looked at once: gives back memory in small steps for about so long, for whoever has no pause that is long enough for before_waiting

-- So many KB of garbage are kept. LuaJIT only collects while it allocates, so a program that waits would keep what a closed text or a saved copy has left, which can be hundreds of MB.
local KEPT = 32768
local least = 0
-- For about so long, in LuaJIT's own smallest steps, some microseconds each -> whether everything was looked at once. Only the end of the marking can't be divided.
local function step_for(ms, now_ms)
	local until_ms = now_ms() + ms
	repeat
		if collectgarbage("step", 0) then return true end
	until now_ms() >= until_ms
	return false
end
local function before_waiting(has_closed, now_ms)
	local count = collectgarbage("count")
	if count < least then least = count end
	if count - (has_closed and 0 or least) < KEPT then return nil end
	-- The first pass may have begun long ago, and what became garbage since is only found by the next one.
	local passes, has_flushed = 0, false
	return function(ms)
		if not step_for(ms, now_ms) then return false end
		local before = count
		passes, count = passes + 1, collectgarbage("count")
		-- LuaJIT's buffer for joined strings, which is as long as the longest, only halves with each collection.
		if passes < 2 or before - count >= KEPT / 8 then return false end
		-- Compiled code keeps the functions that it was made for, and with them the text of a closed window. It's compiled again as soon as it's needed.
		if has_closed and not has_flushed and count > 2 * KEPT then
			jit.flush()
			passes, has_flushed = 0, true
			return false
		end
		least = count
		return true
	end
end

return function(opts)
	local sys = dofile(opts.root .. (jit.os == "Windows" and "/lua/windows.lua" or "/lua/linux.lua"))(opts)
	function sys.before_waiting(has_closed) return before_waiting(has_closed, sys.now_ms) end
	function sys.collect_for(ms) return step_for(ms, sys.now_ms) end
	return sys
end
