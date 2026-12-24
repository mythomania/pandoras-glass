-- deep(run) -> the same function, for one that calls itself through the result: it can do so any number of times, as every
-- so many levels it goes on with a new stack, that of a coroutine. rustc does this with its `ensure_sufficient_stack`.
--
-- A Lua stack has room for 65,500 values. Several such functions can take turns, each with fewer than LEVELS on one stack.
local LEVELS = 40

return function(run)
	local depth = 0
	local function leave(...)
		depth = depth - 1
		return ...
	end
	return function(...)
		depth = depth + 1
		if depth % LEVELS == 0 then
			return leave(coroutine.wrap(run)(...))
		end
		return leave(run(...))
	end
end
