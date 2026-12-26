-- From lua/power/power_supply.lua. Made by tools/watched/write.lua: don't change it here.
local power_supply = require("power.power_supply")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local PowerSupply_originals = weak_map() --: is(PowerSupply_originals, Map(power_supply.PowerSupply, power_supply.PowerSupply))

function kinds.Charging(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, power_supply.Charging)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, power_supply.Charging)
		return value
	end, unwrap = function(value)
		--: is(value, power_supply.Charging)
		return value
	end }
end
--: is_function(kinds.Charging, { Watcher }, { watching.Kind(power_supply.Charging) })

function kinds.Battery(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, power_supply.Battery)
		return "Battery { name = " .. watching.text(watcher, "Battery.name").describe(value.name) .. ", charge = " .. watching.number.describe(value.charge) .. ", now = " .. kinds.Charging(watcher).describe(value.now) .. ", health = " .. watching.optional(watching.number).describe(value.health) .. ", seconds_left = " .. watching.optional(watching.number).describe(value.seconds_left) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Battery, { Watcher }, { watching.Kind(power_supply.Battery) })

function kinds.PowerState(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, power_supply.PowerState)
		return "PowerState { is_plugged_in = " .. watching.optional(watching.boolean).describe(value.is_plugged_in) .. ", batteries = " .. watching.list(kinds.Battery(watcher)).describe(value.batteries) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.PowerState, { Watcher }, { watching.Kind(power_supply.PowerState) })

function kinds.PowerSupply(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "PowerSupply"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, power_supply.PowerSupply)
		return PowerSupply_originals[value] or value
	end, wrap = function(value)
		--: is(value, power_supply.PowerSupply)
		local function on() return describe() end
		local wrapped = {
			find_state = watching.called(watcher, on, "find_state", value.find_state, kinds.PowerState(watcher)),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, kinds.PowerState(watcher)) or nil,
		} --: is(wrapped, power_supply.PowerSupply)
		PowerSupply_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.PowerSupply, { Watcher }, { watching.Kind(power_supply.PowerSupply) })

function M.PowerSupply(value, watcher)
	--: is(value, power_supply.PowerSupply)
	--: is(watcher, Watcher)
	return kinds.PowerSupply(watcher).wrap(value)
end
--: is_function(M.PowerSupply, { power_supply.PowerSupply, Watcher }, { power_supply.PowerSupply })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
