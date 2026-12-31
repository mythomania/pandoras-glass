-- From lua/power/power_supply.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local power_supply = require("power.power_supply")
local results = require("results")
local call_observer = require("call_observer")

--: PowerSupply_find_state = { does = "power_supply.PowerSupply.find_state", on = power_supply.PowerSupply, result = Optional(results.Result(power_supply.PowerState)) }
--: PowerSupply_follow = { does = "power_supply.PowerSupply.follow", on = power_supply.PowerSupply, heard = Optional(call_observer.SubscriptionEvent(power_supply.PowerState)) }
--: Call = OneOf(PowerSupply_find_state, PowerSupply_follow)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { PowerSupply = Optional(Function({ power_supply.PowerSupply }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local PowerSupply_originals = weak_map() --: is(PowerSupply_originals, Map(power_supply.PowerSupply, power_supply.PowerSupply))

function kinds.Charging(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(power_supply.Charging, power_supply.Charging))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Charging(value)
	--: is(value, power_supply.Charging)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Battery(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(power_supply.Battery, power_supply.Battery))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Battery(value)
	--: is(value, power_supply.Battery)
	--: returns(String)
	return call_observer.format_record("Battery", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("charge", call_observer.text_from_number(value.charge)) .. call_observer.format_field("charging_state", texts.Charging(value.charging_state)) .. call_observer.format_field("health", call_observer.create_optional_formatter(call_observer.text_from_number)(value.health)) .. call_observer.format_field("seconds_left", call_observer.create_optional_formatter(call_observer.text_from_number)(value.seconds_left)))
end

function kinds.PowerState(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(power_supply.PowerState, power_supply.PowerState))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PowerState(value)
	--: is(value, power_supply.PowerState)
	--: returns(String)
	return call_observer.format_record("PowerState", call_observer.format_field("is_plugged_in", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_plugged_in)) .. call_observer.format_field("batteries", call_observer.create_list_formatter(texts.Battery)(value.batteries)))
end

function kinds.PowerSupply(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(power_supply.PowerSupply, power_supply.PowerSupply))
	local function unwrap(value)
		--: is(value, power_supply.PowerSupply)
		--: returns(power_supply.PowerSupply)
		return PowerSupply_originals[value] or value
	end
	local function wrap(value)
		--: is(value, power_supply.PowerSupply)
		--: returns(power_supply.PowerSupply)
		local own_find_state = value.find_state
		local own_follow = value.follow
		local kept = {} --: is(kept, List(power_supply.PowerSupply))
		local function on() return kept[1] or value end
		local wrapped = {
			find_state = call_observer.wrap_async_function(own_find_state, kinds.PowerState(watcher), watcher.began, function(result)
				local call = { does = "power_supply.PowerSupply.find_state", on = on(), result = result } --: is(call, PowerSupply_find_state)
				return call
			end),
			follow = own_follow and call_observer.observe_subscription(own_follow, kinds.PowerState(watcher), watcher.began, function(heard)
				local call = { does = "power_supply.PowerSupply.follow", on = on(), heard = heard } --: is(call, PowerSupply_follow)
				return call
			end) or nil,
		} --: is(wrapped, power_supply.PowerSupply)
		kept[1] = wrapped
		PowerSupply_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PowerSupply(_)
	--: is(_, power_supply.PowerSupply)
	--: returns(String)
	return "PowerSupply"
end
function walks.PowerSupply(value, visitor)
	--: is(value, power_supply.PowerSupply)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PowerSupply
	if take then take(value) end
end

function M.PowerSupply(value, watcher)
	--: is(value, power_supply.PowerSupply)
	--: is(watcher, Watcher)
	--: returns(power_supply.PowerSupply)
	return kinds.PowerSupply(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "power_supply.PowerSupply.find_state" then
		walks.PowerSupply(call.on, visitor)
	else
		walks.PowerSupply(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "power_supply.PowerSupply.find_state" then
		return texts.PowerSupply(call.on) .. ": find_state()" .. call_observer.create_result_formatter(texts.PowerState)(call.result)
	else
		return texts.PowerSupply(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.PowerState)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
