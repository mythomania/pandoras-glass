-- Gives back the memory of what isn't needed any more, when a program has the time for it.
--
--   garbage.new(collector, now_ms) -> { before_waiting, collect_for, collect_often }, as computer.platform_interface has them. collector: LuaJIT's, which platform.lua hands out:
--     count(): how much memory Lua uses (KB). step(): LuaJIT's smallest step, some microseconds -> whether everything was looked at once with it. all(): all of it at once. set_pause(percent): by how much the memory grows between two collections, counted from the end of
--       one: 200 is twice as much. forget_code(): what was compiled is compiled again when it's needed
local M = {}

--: LuaCollector = { get_memory_kb = Function({}, { Number }), run_step = Function({}, { Boolean }), collect_fully = Function({}, {}), set_pause = Function({ Number }, {}), discard_compiled_code = Function({}, {}) }
--: IdleGarbageCollection = { create_idle_garbage_collector = Function({ Boolean }, { Optional(Function({ Number }, { Boolean })) }), collect_garbage_for_ms = Function({ Number }, { Boolean }), set_frequent_garbage_collection = Function({ Boolean }, {}) }

-- So many KB of garbage are kept. LuaJIT only collects while it allocates, so a program that waits would keep what a closed text or a saved copy has left, which can be hundreds of MB.
local MAX_GARBAGE_KB = 32768
-- LuaJIT's own pace, and that of whoever makes a lot of garbage (percent).
local DEFAULT_PAUSE_PERCENT, FREQUENT_PAUSE_PERCENT = 200, 125

function M.create_idle_garbage_collection(collector, now_ms)
	--: is(collector, LuaCollector); is(now_ms, Function({}, { Number }))
	--: returns(IdleGarbageCollection)
	local min_memory_kb = 0
	-- Only the end of the marking can't be divided.
	local function collect_garbage_for_ms(duration_ms)
		--: is(duration_ms, Number)
		--: returns(Boolean)
		local until_ms = now_ms() + duration_ms
		repeat
			if collector.run_step() then return true end
		until now_ms() >= until_ms
		return false
	end
	return { collect_garbage_for_ms = collect_garbage_for_ms, create_idle_garbage_collector = function(has_closed)
		local memory_kb = collector.get_memory_kb()
		if memory_kb < min_memory_kb then min_memory_kb = memory_kb end
		if memory_kb - (has_closed and 0 or min_memory_kb) < MAX_GARBAGE_KB then return nil end
		-- The first pass may have begun long ago, and what became garbage since is only found by the next one.
		local pass_count, has_flushed = 0, false
		return function(duration_ms)
			if not collect_garbage_for_ms(duration_ms) then return false end
			local previous_memory_kb = memory_kb
			pass_count, memory_kb = pass_count + 1, collector.get_memory_kb()
			-- LuaJIT's buffer for joined strings, which is as long as the longest, only halves with each collection.
			if pass_count < 2 or previous_memory_kb - memory_kb >= MAX_GARBAGE_KB / 8 then return false end
			-- Compiled code keeps the functions that it was made for, and with them the text of a closed window. It's compiled again as soon as it's needed.
			if has_closed and not has_flushed and memory_kb > 2 * MAX_GARBAGE_KB then
				collector.discard_compiled_code()
				pass_count, has_flushed = 0, true
				return false
			end
			min_memory_kb = memory_kb
			return true
		end
	end, set_frequent_garbage_collection = function(is_frequent)
		collector.set_pause(is_frequent and FREQUENT_PAUSE_PERCENT or DEFAULT_PAUSE_PERCENT)
		-- A new pace counts from the end of a collection.
		if is_frequent then collector.collect_fully() end
	end }
end

return M
