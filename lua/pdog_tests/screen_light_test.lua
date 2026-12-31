-- Monitors over their cable, with a stand-in for ddcutil that has two of them, one of which doesn't listen: no test may speak to a real one. The panel that the kernel dims is in
-- tests/vm/screen_light_test.lua.
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local running = require("repositories.command_queue")
local support = ...

-- --terse --bus N getvcp CODE ... | --bus N setvcp CODE VALUE
local STAND_IN = [[
local own = arg[0]:match("^(.*/)")
local function write(name, how, text)
	local file = assert(io.open(own .. name, how))
	file:write(text, "\n")
	file:close()
end
-- Only one of those that run at once can rename it.
if not os.rename(own .. "free", own .. "busy") then
	write("broken", "a", "two at once")
	os.exit(1)
end
local words, bus, is_next = {}, nil, false
for _, one in ipairs(arg) do
	if is_next then bus, is_next = one, false
	elseif one == "--bus" then is_next = true
	elseif one:find("^%-%-bus=") then bus = one:sub(7)
	elseif one ~= "--terse" and one ~= "-t" then words[#words + 1] = one end
end
write("said", "a", bus .. " " .. table.concat(words, " "))
if bus ~= "7" then print("DDC communication failed for monitor on bus /dev/i2c-" .. bus)
elseif words[1] == "getvcp" then
	for i = 2, #words do
		local file = assert(io.open(own .. words[i]))
		print("VCP " .. words[i] .. " C " .. file:read("*l") .. " 100")
		file:close()
	end
else write(words[2], "w", words[3]) end
assert(os.rename(own .. "busy", own .. "free"))
os.exit(bus == "7" and 0 or 1)
]]

local function monitors(world)
	local own = world.directory()
	own.write("ddcutil", "#!" .. assert(support.files.realpath(support.root)) .. "/bin/luajit\n" .. STAND_IN)
	own.write("free", "")
	own.write("10", "50")
	own.write("12", "70")
	assert(support.run(10, "chmod", "+x", own.path .. "/ddcutil"))
	-- For what the stand-in itself starts.
	local _, path = support.run(10, "printenv", "PATH")
	local runner = running.new({ event_loop = world.tools, program = assert(world.commands.open(own.path .. "/ddcutil")), working_directory = world.commands.create_path_capability(own.path, "write"), environment = { "PATH=" .. path }, is_busy_message = function() return false end })
	local cables = { { plug_name = "DP-1", screen_name = "Deaf", i2c_bus_number = 6 }, { plug_name = "DP-2", screen_name = "Made up", i2c_bus_number = 7 } }
	return { lights = require("screens.ddc_brightness_controls").create_brightness_controls(runner, function(told) return results.deliver_later(world.tools, told, results.success(cables)) end), plug_name = "DP-2", count = 2, find = function(all)
		for _, one in ipairs(all) do if one.plug_name == "DP-2" then return one end end
	end, set = function(level) own.write("10", tostring(level)) end, own = own }
end

local IMPLS, CHECKS = { monitors = monitors }, {}
function IMPLS.monitors_watched(world)
	local own = monitors(world)
	own.lights = require("screens.brightness_control_observer").BrightnessControls(own.lights, world.watcher)
	return own
end
for name, check in pairs(require("pdog_tests.screen_light_checks")) do CHECKS[name] = check end

function CHECKS.listing_speaks_to_none(world, own, eq)
	local all = world.value(own.lights.list)
	eq(#all, 2)
	eq(support.files.stat(own.own.path .. "/said"), nil)
	-- The one that doesn't listen.
	local deaf = all[1]
	eq(deaf.screen_name, "Deaf")
	eq(world.ask(deaf.read_brightness).discriminator, "failed")
	eq(world.ask(function(told) return deaf.change_brightness(0.5, told) end).discriminator, "failed")
	-- Nobody else was spoken to for that.
	eq(support.files.read_file(own.own.path .. "/said"):find("7 ", 1, true), nil)
end
function CHECKS.contrast(world, own, eq)
	local light = own.find(world.value(own.lights.list))
	eq(light.screen_name, "Made up")
	eq(world.value(light.contrast_control.read_contrast), 0.7)
	world.value(function(told) return light.contrast_control.change_contrast(0.6, told) end)
	eq(world.value(light.contrast_control.read_contrast), 0.6)
end
function CHECKS.one_at_a_time(world, own, eq)
	local light = own.find(world.value(own.lights.list))
	local count = 0
	for i = 1, 5 do light.change_brightness(i / 10, function(result)
		eq(result.discriminator, "done")
		count = count + 1
	end) end
	world.run(function() return count == 5 end)
	eq(world.value(light.read_brightness), 0.5)
	eq(support.files.stat(own.own.path .. "/broken"), nil)
end

return neighbors.each(support, IMPLS, CHECKS)
