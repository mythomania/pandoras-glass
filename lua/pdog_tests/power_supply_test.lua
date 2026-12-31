-- What a laptop's kernel says about its power, made up: this computer's own isn't looked at. tests/vm/power_supply_test.lua has the real kernel and UPower.
local kernel_supply = require("power.kernel_supply")
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local support = ...
local eq = support.eq
local M = {}

function M.a_laptop_that_is_made_up()
	local world = neighbors.new(support)
	local supplies = {
		{ name = "BAT0", texts = { type = "Battery", status = "Discharging", model_name = "Made up", scope = "System" }, numbers = { present = 1, energy_now = 25, energy_full = 50, energy_full_design = 100, power_now = 10, capacity = 50 } },
		{ name = "BAT1", texts = { type = "Battery", status = "Unknown" }, numbers = { present = 0 } },
		{ name = "AC", texts = { type = "Mains" }, numbers = { online = 0 } },
		{ name = "hidpp_battery_0", texts = { type = "Battery", status = "Discharging", scope = "Device" }, numbers = { capacity = 7, online = 1 } },
	}
	local changed
	local supply = kernel_supply.supply(world.tools, function(told) return results.deliver_later(world.tools, told, results.success(supplies)) end, function(f) changed = f return function() changed = nil end end)
	supply = require("power.power_supply_observer").PowerSupply(supply, world.watcher)
	local state = world.value(supply.find_state)
	eq(state.is_plugged_in, false)
	eq(#state.batteries, 1)
	local battery = state.batteries[1]
	eq(("%s %s %s %s %d"):format(battery.name, battery.charge, battery.charging_state, battery.health, battery.seconds_left), "Made up 0.5 discharging 0.5 9000")
	local heard = {}
	local running = supply.follow({ on_started = function() end, on_interrupted = function(why) error(why) end, on_event = function(now) heard[#heard + 1] = now end })
	world.run(function() return heard[1] end)
	-- Nothing that anybody could see.
	changed()
	supplies[1].numbers.capacity, supplies[3].numbers.online, supplies[1].texts.status = 51, 1, "Charging"
	changed()
	world.run(function() return heard[2] end)
	eq(heard[2].is_plugged_in, true)
	eq(heard[2].batteries[1].charging_state, "charging")
	running.cancel()
	eq(changed, nil)
	world.close()
end

return M
