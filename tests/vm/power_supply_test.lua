-- The power of a computer whose battery the kernel's module test_power makes up, as UPower and as the kernel tell it.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...

local IMPLS, CHECKS = {}, {}
function IMPLS.upower(world)
	return require("power.upower")(world.tools, surroundings.system_bus(world, support).bus.service("org.freedesktop.UPower"))
end
function IMPLS.kernel(world)
	local options = { c = support.libc, memory = support.memory, socket = world.sockets, facts = support.read(support.root .. "/data/kernel/facts.tsv"), read = function() return nil end }
	local own = require("linux.supplies")(world.tools, require("linux.machine")(options), require("linux.netlink")(options).events)
	return require("power.kernel_supply").supply(world.tools, own.look, own.listen)
end
for _, name in ipairs({ "upower", "kernel" }) do
	IMPLS[name .. "_watched"] = function(world) return require("power.power_supply_watched").PowerSupply(IMPLS[name](world), world.watcher) end
end

local function set(what, value)
	local file = assert(support.run(10, "sh", "-c", 'echo "$2" > "/sys/module/test_power/parameters/$1"', "sh", what, value))
	return file
end

function CHECKS.a_battery(world, supply, eq)
	set("battery_status", "discharging")
	set("battery_capacity", "40")
	set("ac_online", "off")
	set("usb_online", "off")
	world.run(function()
		local state = world.value(supply.find_state)
		local battery = state.batteries[1]
		return #state.batteries == 1 and math.abs(battery.charge - 0.4) < 0.001 and battery.now == "discharging" and state.is_plugged_in == false
	end)
	local heard = {}
	local running = supply.follow({ started = function(gap) eq(gap.can_have_missed_some, false) end, interrupted = function(why) error(why) end, heard = function(state) heard[#heard + 1] = state end })
	world.run(function() return heard[1] end)
	set("battery_capacity", "39")
	world.run(function() return math.abs(heard[#heard].batteries[1].charge - 0.39) < 0.001 end)
	-- Not "charging": test_power has a current that flows out all the time, and UPower believes that more.
	set("battery_status", "full")
	set("battery_capacity", "100")
	set("ac_online", "on")
	world.run(function() return heard[#heard].is_plugged_in and heard[#heard].batteries[1].now == "full" end)
	running.stop()
end

return neighbors.each(support, IMPLS, CHECKS)
