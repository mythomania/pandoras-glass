-- Frees unused memory while the program is idle.
local M = {}

-- LuaJIT's garbage collector, provided by platform.lua.
-- run_step(): Runs the smallest step, which takes some microseconds. Returns whether it completed a collection.
-- set_pause(percent): Sets how much memory may be in use when the next collection starts, relative to the end of the previous one. 200
--   means twice as much.
-- discard_compiled_code(): The code is compiled again when it's needed.
--: LuaCollector = { get_memory_kb = Function({}, { Number }), run_step = Function({}, { Boolean }), collect_fully = Function({}, {}), set_pause = Function({ Number }, {}), discard_compiled_code = Function({}, {}) }
-- create_idle_garbage_collector(has_closed): Returns nil if there is little to free, or otherwise collect(duration_ms), which continues the
--   collection for this time and returns whether it's complete. has_closed: Whether a window was closed.
-- collect_garbage_for_ms(duration_ms): Returns whether a collection was completed.
-- set_frequent_garbage_collection(is_frequent): For work that produces a lot of garbage.
--: IdleGarbageCollection = { create_idle_garbage_collector = Function({ Boolean }, { Optional(Function({ Number }, { Boolean })) }), collect_garbage_for_ms = Function({ Number }, { Boolean }), set_frequent_garbage_collection = Function({ Boolean }, {}) }

-- This much garbage is tolerated. LuaJIT only collects while it allocates, so an idle program would keep the memory of a closed text or a
-- finished copy, which can be hundreds of MB.
local MAX_GARBAGE_KB = 32768
-- DEFAULT_PAUSE_PERCENT is LuaJIT's default.
local DEFAULT_PAUSE_PERCENT, FREQUENT_PAUSE_PERCENT = 200, 125

function M.create_idle_garbage_collection(collector, now_ms)
	--: is(collector, LuaCollector); is(now_ms, Function({}, { Number }))
	--: returns(IdleGarbageCollection)
	local min_memory_kb = 0
	-- Can take longer than duration_ms, because the end of the mark phase can't be divided into steps.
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
		-- The first pass may have started long ago. Only the next one finds objects that have become garbage since.
		local pass_count, has_flushed = 0, false
		return function(duration_ms)
			if not collect_garbage_for_ms(duration_ms) then return false end
			local previous_memory_kb = memory_kb
			pass_count, memory_kb = pass_count + 1, collector.get_memory_kb()
			-- LuaJIT's buffer for concatenated strings, which is as long as the longest one, only shrinks by half with each collection.
			if pass_count < 2 or previous_memory_kb - memory_kb >= MAX_GARBAGE_KB / 8 then return false end
			-- Compiled code references the functions that it was compiled for, and through them the text of a closed window.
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
		-- The new pause only applies after the end of a collection.
		if is_frequent then collector.collect_fully() end
	end }
end

return M
