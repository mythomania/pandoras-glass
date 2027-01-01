-- Subscriptions to a state that can only be read as a whole, by reading it again whenever it may have changed.
local results = require("results")

-- CHANGE_DELAY_MS: Changes within this time cause only one reading. RETRY_DELAY_MS: The delay after a failure.
local CHANGE_DELAY_MS, RETRY_DELAY_MS = 30, 1000

local M = {}

-- read_state(callback): Reads the current state. A failure is reported as an interruption, and reading is repeated until it succeeds.
-- subscribe_to_changes(on_change): Calls on_change() whenever the state may have changed. Returns a function that unsubscribes.
-- key_from_state(state): Returns a text. The listener only gets a state whose key differs from that of the previous one.
function M.subscribe_to_state(event_loop, read_state, subscribe_to_changes, key_from_state, listener)
	--: is(event_loop, results.EventLoop)
	--: is(read_state, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: is(subscribe_to_changes, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: is(key_from_state, Function({ T }, { String }))
	--: is(listener, results.EventListener(T))
	--: returns(results.Operation)
	local order_enforcing_listener, is_first, is_stopped, is_reading, must_read_again, last_key = results.create_order_enforcing_listener(listener), true, false, false, false, nil
	--: is(last_key, Optional(String))
	local current = { read_operation = nil }
	--: is(current, { read_operation = Optional(results.Operation) })
	local start_reading = function() end
	start_reading = function()
		if is_stopped then return end
		if is_reading then
			must_read_again = true
			return
		end
		is_reading, must_read_again = true, false
		current.read_operation = read_state(function(result)
			--: is(result, results.Result(T))
			is_reading = false
			if is_stopped then return end
			if result.discriminator ~= "done" then
				order_enforcing_listener.on_interrupted(results.error_message_from_result(result))
				last_key = nil
				return event_loop.schedule(start_reading, event_loop.now_ms() + RETRY_DELAY_MS)
			end
			order_enforcing_listener.on_started({ can_have_missed_events = not is_first })
			is_first = false
			local current_key = key_from_state(result.value)
			if current_key ~= last_key then order_enforcing_listener.on_event(result.value) end
			last_key = current_key
			if must_read_again then start_reading() end
		end)
	end
	local unsubscribe = subscribe_to_changes(function() if not is_stopped then event_loop.schedule(start_reading, event_loop.now_ms() + CHANGE_DELAY_MS) end end)
	start_reading()
	return { cancel = function()
		if is_stopped then return end
		is_stopped = true
		unsubscribe()
		event_loop.schedule(start_reading, nil)
		local operation = current.read_operation
		if is_reading and operation then operation.cancel() end
	end }
end

return M
