-- looked_again.follow(tools, look, listen, key, follower) -> a Running: follows what can only be looked at as a whole, by looking again whenever something may have changed.
--
--   look(told): as it is now. listen(changed) -> stop: calls changed() whenever something may have. key(value) -> a text that is the same if nothing changed that anybody wants to hear of
--   Several changes that come together are one. If it can't be looked at, that's told once, and tried again until it can
local results = require("results")

local TOGETHER_MS, AGAIN_MS = 30, 1000

local M = {}

function M.follow(tools, look, listen, key, follower)
	--: is(tools, results.Tools)
	--: is(look, Function({ results.Told(T) }, { results.Running }))
	--: is(listen, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: is(key, Function({ T }, { String }))
	--: is(follower, results.Follower(T))
	local steady, is_first, is_stopped, is_looking, wants_more, last = results.steady(follower), true, false, false, false, nil
	--: is(last, Optional(String))
	local own = { running = nil }
	--: is(own, { running = Optional(results.Running) })
	local look_now = function() end
	look_now = function()
		if is_stopped then return end
		if is_looking then
			wants_more = true
			return
		end
		is_looking, wants_more = true, false
		own.running = look(function(result)
			--: is(result, results.Result(T))
			is_looking = false
			if is_stopped then return end
			if result.is ~= "done" then
				steady.interrupted(results.why(result))
				last = nil
				return tools.wake(look_now, tools.now_ms() + AGAIN_MS)
			end
			steady.started({ can_have_missed_some = not is_first })
			is_first = false
			local now = key(result.value)
			if now ~= last then steady.heard(result.value) end
			last = now
			if wants_more then look_now() end
		end)
	end
	local stop = listen(function() if not is_stopped then tools.wake(look_now, tools.now_ms() + TOGETHER_MS) end end)
	look_now()
	return { stop = function()
		if is_stopped then return end
		is_stopped = true
		stop()
		tools.wake(look_now, nil)
		local running = own.running
		if is_looking and running then running.stop() end
	end }
end
--: is_function(M.follow, { results.Tools, Function({ results.Told(T) }, { results.Running }), Function({ Function({}, {}) }, { Function({}, {}) }), Function({ T }, { String }), results.Follower(T) }, { results.Running })

return M
