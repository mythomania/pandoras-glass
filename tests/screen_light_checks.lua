-- What holds for each impl of lua/screens/screen_light.lua. own: { lights, set(level): from outside, as when somebody turns the knob, 0 to 100; plug_name }
local CHECKS = {}

local function near(a, b) assert(math.abs(a - b) < 0.006, a .. " instead of " .. b) end

function CHECKS.brightness(world, own, eq)
	local all = world.value(own.lights.list)
	eq(#all, 1)
	local light = all[1]
	eq(light.plug_name, own.plug_name)
	own.set(80)
	near(world.value(light.find_brightness), 0.8)
	world.value(function(told) return light.change_brightness(0.25, told) end)
	near(world.value(light.find_brightness), 0.25)
	world.value(function(told) return light.change_brightness(1, told) end)
	eq(world.value(light.find_brightness), 1)
	eq(world.ask(function(told) return light.change_brightness(1.1, told) end).is, "failed")
	if not light.follow then return end
	local heard = {}
	local running = light.follow({ started = function() end, interrupted = error, heard = function(share) heard[#heard + 1] = share end })
	world.run(function() return heard[1] end)
	own.set(40)
	world.run(function() return math.abs(heard[#heard] - 0.4) < 0.006 end)
	running.stop()
end

return CHECKS
