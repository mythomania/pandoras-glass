-- From lua/power/power_supply.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local power_supply = require("power.power_supply")
local results = require("results")
local watching = require("watching")

--: PowerSupply_find_state = { does = "power_supply.PowerSupply.find_state", on = power_supply.PowerSupply, result = Optional(results.Result(power_supply.PowerState)) }
--: PowerSupply_follow = { does = "power_supply.PowerSupply.follow", on = power_supply.PowerSupply, heard = Optional(watching.Heard(power_supply.PowerState)) }
--: Call = OneOf(PowerSupply_find_state, PowerSupply_follow)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { PowerSupply = Optional(Function({ power_supply.PowerSupply }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local PowerSupply_originals = weak_map() --: is(PowerSupply_originals, Map(power_supply.PowerSupply, power_supply.PowerSupply))

function kinds.Charging(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Charging, { Watcher }, { watching.Kind(power_supply.Charging, power_supply.Charging) })
function texts.Charging(value)
	--: is(value, power_supply.Charging)
	return watching.quoted(value)
end

function kinds.Battery(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Battery, { Watcher }, { watching.Kind(power_supply.Battery, power_supply.Battery) })
function texts.Battery(value)
	--: is(value, power_supply.Battery)
	return watching.fields("Battery", watching.field("name", watching.quoted(value.name)) .. watching.field("charge", watching.number_text(value.charge)) .. watching.field("now", texts.Charging(value.now)) .. watching.field("health", watching.optional_text(watching.number_text)(value.health)) .. watching.field("seconds_left", watching.optional_text(watching.number_text)(value.seconds_left)))
end

function kinds.PowerState(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PowerState, { Watcher }, { watching.Kind(power_supply.PowerState, power_supply.PowerState) })
function texts.PowerState(value)
	--: is(value, power_supply.PowerState)
	return watching.fields("PowerState", watching.field("is_plugged_in", watching.optional_text(watching.boolean_text)(value.is_plugged_in)) .. watching.field("batteries", watching.list_text(texts.Battery)(value.batteries)))
end

function kinds.PowerSupply(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, power_supply.PowerSupply)
		return PowerSupply_originals[value] or value
	end
	--: is_function(unwrap, { power_supply.PowerSupply }, { power_supply.PowerSupply })
	local function wrap(value)
		--: is(value, power_supply.PowerSupply)
		local own_find_state = value.find_state
		local own_follow = value.follow
		local kept = {} --: is(kept, List(power_supply.PowerSupply))
		local function on() return kept[1] or value end
		local wrapped = {
			find_state = watching.called(own_find_state, kinds.PowerState(watcher), watcher.began, function(result)
				local call = { does = "power_supply.PowerSupply.find_state", on = on(), result = result } --: is(call, PowerSupply_find_state)
				return call
			end),
			follow = own_follow and watching.followed(own_follow, kinds.PowerState(watcher), watcher.began, function(heard)
				local call = { does = "power_supply.PowerSupply.follow", on = on(), heard = heard } --: is(call, PowerSupply_follow)
				return call
			end) or nil,
		} --: is(wrapped, power_supply.PowerSupply)
		kept[1] = wrapped
		PowerSupply_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { power_supply.PowerSupply }, { power_supply.PowerSupply })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.PowerSupply, { Watcher }, { watching.Kind(power_supply.PowerSupply, power_supply.PowerSupply) })
function texts.PowerSupply(_)
	--: is(_, power_supply.PowerSupply)
	return "PowerSupply"
end
function walks.PowerSupply(value, visitor)
	--: is(value, power_supply.PowerSupply)
	--: is(visitor, Visitor)
	local take = visitor.PowerSupply
	if take then take(value) end
end

function M.PowerSupply(value, watcher)
	--: is(value, power_supply.PowerSupply)
	--: is(watcher, Watcher)
	return kinds.PowerSupply(watcher).wrap(value)
end
--: is_function(M.PowerSupply, { power_supply.PowerSupply, Watcher }, { power_supply.PowerSupply })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "power_supply.PowerSupply.find_state" then
		walks.PowerSupply(call.on, visitor)
	else
		walks.PowerSupply(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "power_supply.PowerSupply.find_state" then
		return texts.PowerSupply(call.on) .. ": find_state()" .. watching.result_text(texts.PowerState)(call.result)
	else
		return texts.PowerSupply(call.on) .. ": follow()" .. watching.heard_text(texts.PowerState)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
