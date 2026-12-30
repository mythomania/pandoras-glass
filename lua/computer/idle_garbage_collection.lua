-- Gives back the memory of what isn't needed any more, when a program has the time for it.
--
--   garbage.new(collector, now_ms) -> { before_waiting, collect_for, collect_often }, as computer.platform_interface has them. collector: LuaJIT's, which platform.lua hands out:
--     count(): how much memory Lua uses (KB). step(): LuaJIT's smallest step, some microseconds -> whether everything was looked at once with it. all(): all of it at once. set_pause(percent): by how much the memory grows between two collections, counted from the end of
--       one: 200 is twice as much. forget_code(): what was compiled is compiled again when it's needed
local M = {}

--: Collector = { count = Function({}, { Number }), step = Function({}, { Boolean }), all = Function({}, {}), set_pause = Function({ Number }, {}), forget_code = Function({}, {}) }
--: Garbage = { create_idle_garbage_collector = Function({ Boolean }, { Optional(Function({ Number }, { Boolean })) }), collect_garbage_for_ms = Function({ Number }, { Boolean }), set_frequent_garbage_collection = Function({ Boolean }, {}) }

-- So many KB of garbage are kept. LuaJIT only collects while it allocates, so a program that waits would keep what a closed text or a saved copy has left, which can be hundreds of MB.
local KEPT = 32768
-- LuaJIT's own pace, and that of whoever makes a lot of garbage (percent).
local USUAL, OFTEN = 200, 125

function M.new(collector, now_ms)
	--: is(collector, Collector); is(now_ms, Function({}, { Number }))
	--: returns(Garbage)
	local least = 0
	-- Only the end of the marking can't be divided.
	local function collect_for(ms)
		--: is(ms, Number)
		--: returns(Boolean)
		local until_ms = now_ms() + ms
		repeat
			if collector.step() then return true end
		until now_ms() >= until_ms
		return false
	end
	return { collect_garbage_for_ms = collect_for, create_idle_garbage_collector = function(has_closed)
		local count = collector.count()
		if count < least then least = count end
		if count - (has_closed and 0 or least) < KEPT then return nil end
		-- The first pass may have begun long ago, and what became garbage since is only found by the next one.
		local passes, has_flushed = 0, false
		return function(ms)
			if not collect_for(ms) then return false end
			local before = count
			passes, count = passes + 1, collector.count()
			-- LuaJIT's buffer for joined strings, which is as long as the longest, only halves with each collection.
			if passes < 2 or before - count >= KEPT / 8 then return false end
			-- Compiled code keeps the functions that it was made for, and with them the text of a closed window. It's compiled again as soon as it's needed.
			if has_closed and not has_flushed and count > 2 * KEPT then
				collector.forget_code()
				passes, has_flushed = 0, true
				return false
			end
			least = count
			return true
		end
	end, set_frequent_garbage_collection = function(is_so)
		collector.set_pause(is_so and OFTEN or USUAL)
		-- A new pace counts from the end of a collection.
		if is_so then collector.all() end
	end }
end

return M
