-- What holds for each impl of lua/screens/brightness_control.lua. own: { lights, count: how many it lists, find(list): the one that is meant, set(level): from outside, as when somebody turns the knob, 0 to 100; plug_name }
local CHECKS = {}

local function near(a, b) assert(math.abs(a - b) < 0.006, a .. " instead of " .. b) end

function CHECKS.brightness(world, own, eq)
	local all = world.value(own.lights.list)
	eq(#all, own.count)
	local light = own.find(all)
	own.set(80)
	near(world.value(light.read_brightness), 0.8)
	world.value(function(told) return light.change_brightness(0.25, told) end)
	near(world.value(light.read_brightness), 0.25)
	world.value(function(told) return light.change_brightness(1, told) end)
	eq(world.value(light.read_brightness), 1)
	eq(world.ask(function(told) return light.change_brightness(1.1, told) end).discriminator, "failed")
	if not light.subscribe_to_changes then return end
	local heard = {}
	local running = light.subscribe_to_changes({ on_started = function() end, on_interrupted = error, on_event = function(share) heard[#heard + 1] = share end })
	world.run(function() return heard[1] end)
	own.set(40)
	world.run(function() return math.abs(heard[#heard] - 0.4) < 0.006 end)
	running.cancel()
end

return CHECKS
