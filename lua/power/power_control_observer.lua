-- From lua/power/power_control.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local power_control = require("power.power_control")
local results = require("results")
local call_observer = require("call_observer")

--: Hold_let_go = { does = "power_control.Hold.let_go", on = power_control.Hold, result = Optional(results.Result(results.NoValue)) }
--: Computer_turn_off = { does = "power_control.Computer.turn_off", on = power_control.Computer, result = Optional(results.Result(results.NoValue)) }
--: Computer_restart = { does = "power_control.Computer.restart", on = power_control.Computer, result = Optional(results.Result(results.NoValue)) }
--: Computer_sleep = { does = "power_control.Computer.sleep", on = power_control.Computer, result = Optional(results.Result(results.NoValue)) }
--: Computer_hibernate = { does = "power_control.Computer.hibernate", on = power_control.Computer, result = Optional(results.Result(results.NoValue)) }
--: Computer_keep_awake = { does = "power_control.Computer.keep_awake", on = power_control.Computer, given = String, result = Optional(results.Result(power_control.Hold)) }
--: Computer_follow = { does = "power_control.Computer.follow", on = power_control.Computer, heard = Optional(call_observer.SubscriptionEvent(power_control.Happening)) }
--: Call = OneOf(Hold_let_go, Computer_turn_off, Computer_restart, Computer_sleep, Computer_hibernate, Computer_keep_awake, Computer_follow)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Hold = Optional(Function({ power_control.Hold }, {})), Computer = Optional(Function({ power_control.Computer }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Hold_originals = weak_map() --: is(Hold_originals, Map(power_control.Hold, power_control.Hold))
local Computer_originals = weak_map() --: is(Computer_originals, Map(power_control.Computer, power_control.Computer))

function kinds.Hold(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(power_control.Hold, power_control.Hold))
	local function unwrap(value)
		--: is(value, power_control.Hold)
		--: returns(power_control.Hold)
		return Hold_originals[value] or value
	end
	local function wrap(value)
		--: is(value, power_control.Hold)
		--: returns(power_control.Hold)
		local own_let_go = value.let_go
		local kept = {} --: is(kept, List(power_control.Hold))
		local function on() return kept[1] or value end
		local wrapped = {
			let_go = call_observer.wrap_async_function(own_let_go, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "power_control.Hold.let_go", on = on(), result = result } --: is(call, Hold_let_go)
				return call
			end),
		} --: is(wrapped, power_control.Hold)
		kept[1] = wrapped
		Hold_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Hold(_)
	--: is(_, power_control.Hold)
	--: returns(String)
	return "Hold"
end
function walks.Hold(value, visitor)
	--: is(value, power_control.Hold)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Hold
	if take then take(value) end
end

function kinds.Happening(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(power_control.Happening, power_control.Happening))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Happening(value)
	--: is(value, power_control.Happening)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Computer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(power_control.Computer, power_control.Computer))
	local function unwrap(value)
		--: is(value, power_control.Computer)
		--: returns(power_control.Computer)
		return Computer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, power_control.Computer)
		--: returns(power_control.Computer)
		local own_turn_off = value.turn_off
		local own_restart = value.restart
		local own_sleep = value.sleep
		local own_hibernate = value.hibernate
		local own_keep_awake = value.keep_awake
		local own_follow = value.follow
		local kept = {} --: is(kept, List(power_control.Computer))
		local function on() return kept[1] or value end
		local wrapped = {
			turn_off = call_observer.wrap_async_function(own_turn_off, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "power_control.Computer.turn_off", on = on(), result = result } --: is(call, Computer_turn_off)
				return call
			end),
			restart = call_observer.wrap_async_function(own_restart, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "power_control.Computer.restart", on = on(), result = result } --: is(call, Computer_restart)
				return call
			end),
			sleep = own_sleep and call_observer.wrap_async_function(own_sleep, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "power_control.Computer.sleep", on = on(), result = result } --: is(call, Computer_sleep)
				return call
			end) or nil,
			hibernate = own_hibernate and call_observer.wrap_async_function(own_hibernate, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "power_control.Computer.hibernate", on = on(), result = result } --: is(call, Computer_hibernate)
				return call
			end) or nil,
			keep_awake = own_keep_awake and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_keep_awake(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Hold(watcher), watcher.began, function(result)
				local call = { does = "power_control.Computer.keep_awake", on = on(), given = given_noted, result = result } --: is(call, Computer_keep_awake)
				return call
			end)(told)
		end or nil,
			follow = own_follow and call_observer.observe_subscription(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "power_control.Computer.follow", on = on(), heard = heard } --: is(call, Computer_follow)
				return call
			end) or nil,
		} --: is(wrapped, power_control.Computer)
		kept[1] = wrapped
		Computer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Computer(_)
	--: is(_, power_control.Computer)
	--: returns(String)
	return "Computer"
end
function walks.Computer(value, visitor)
	--: is(value, power_control.Computer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Computer
	if take then take(value) end
end

function M.Hold(value, watcher)
	--: is(value, power_control.Hold)
	--: is(watcher, Watcher)
	--: returns(power_control.Hold)
	return kinds.Hold(watcher).wrap(value)
end

function M.Computer(value, watcher)
	--: is(value, power_control.Computer)
	--: is(watcher, Watcher)
	--: returns(power_control.Computer)
	return kinds.Computer(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "power_control.Hold.let_go" then
		walks.Hold(call.on, visitor)
	elseif call.does == "power_control.Computer.turn_off" then
		walks.Computer(call.on, visitor)
	elseif call.does == "power_control.Computer.restart" then
		walks.Computer(call.on, visitor)
	elseif call.does == "power_control.Computer.sleep" then
		walks.Computer(call.on, visitor)
	elseif call.does == "power_control.Computer.hibernate" then
		walks.Computer(call.on, visitor)
	elseif call.does == "power_control.Computer.keep_awake" then
		walks.Computer(call.on, visitor)
		call_observer.walk_result(walks.Hold)(call.result, visitor)
	else
		walks.Computer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "power_control.Hold.let_go" then
		return texts.Hold(call.on) .. ": let_go()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "power_control.Computer.turn_off" then
		return texts.Computer(call.on) .. ": turn_off()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "power_control.Computer.restart" then
		return texts.Computer(call.on) .. ": restart()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "power_control.Computer.sleep" then
		return texts.Computer(call.on) .. ": sleep()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "power_control.Computer.hibernate" then
		return texts.Computer(call.on) .. ": hibernate()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "power_control.Computer.keep_awake" then
		return texts.Computer(call.on) .. ": keep_awake(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Hold)(call.result)
	else
		return texts.Computer(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.Happening)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
