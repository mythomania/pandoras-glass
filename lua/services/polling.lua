-- looked_again.follow(tools, look, listen, key, follower) -> a Running: follows what can only be looked at as a whole, by looking again whenever something may have changed.
--
--   look(told): as it is now. listen(changed) -> stop: calls changed() whenever something may have. key(value) -> a text that is the same if nothing changed that anybody wants to hear of
--   Several changes that come together are one. If it can't be looked at, that's told once, and tried again until it can
local results = require("results")

local TOGETHER_MS, AGAIN_MS = 30, 1000

local M = {}

function M.follow(tools, look, listen, key, follower)
	--: is(tools, results.EventLoop)
	--: is(look, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: is(listen, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: is(key, Function({ T }, { String }))
	--: is(follower, results.EventListener(T))
	--: returns(results.Operation)
	local steady, is_first, is_stopped, is_looking, wants_more, last = results.create_order_enforcing_listener(follower), true, false, false, false, nil
	--: is(last, Optional(String))
	local own = { running = nil }
	--: is(own, { running = Optional(results.Operation) })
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
			if result.discriminator ~= "done" then
				steady.on_interrupted(results.error_message_from_result(result))
				last = nil
				return tools.schedule(look_now, tools.now_ms() + AGAIN_MS)
			end
			steady.on_started({ can_have_missed_events = not is_first })
			is_first = false
			local now = key(result.value)
			if now ~= last then steady.on_event(result.value) end
			last = now
			if wants_more then look_now() end
		end)
	end
	local stop = listen(function() if not is_stopped then tools.schedule(look_now, tools.now_ms() + TOGETHER_MS) end end)
	look_now()
	return { cancel = function()
		if is_stopped then return end
		is_stopped = true
		stop()
		tools.schedule(look_now, nil)
		local running = own.running
		if is_looking and running then running.cancel() end
	end }
end

return M
