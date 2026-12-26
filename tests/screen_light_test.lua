-- Monitors over their cable, with a stand-in for ddcutil that has two of them, one of which doesn't listen: no test may speak to a real one. The panel that the kernel dims is in
-- tests/vm/screen_light_test.lua.
local neighbors = require("neighbors")
local results = require("results")
local running = require("repositories.running")
local support = ...

local STAND_IN = [[#!/bin/sh
# --terse --bus N getvcp CODE ... | --bus N setvcp CODE VALUE
cd "${0%/*}"
mkdir busy || { echo "two at once" >> broken; exit 1; }
for one; do case $one in --terse|-t) ;; --bus) next=1;; --bus=*) bus=${one#--bus=};; *) if [ "${next:-}" ]; then bus=$one next=; else rest="$rest $one"; fi;; esac; done
set -- $rest
status=0
echo "$bus $*" >> said
if [ "$bus" != 7 ]; then echo "DDC communication failed for monitor on bus /dev/i2c-$bus"; status=1
elif [ "$1" = getvcp ]; then shift; for code; do echo "VCP $code C $(cat "$code") 100"; done
else echo "$3" > "$2"; fi
rmdir busy
exit $status
]]

local function monitors(world)
	local own = world.directory()
	own.write("ddcutil", STAND_IN)
	own.write("10", "50")
	own.write("12", "70")
	assert(support.run(10, "chmod", "+x", own.path .. "/ddcutil"))
	-- For what the stand-in itself starts.
	local _, path = support.run(10, "printenv", "PATH")
	local runner = running.new({ tools = world.tools, program = assert(world.commands.open(own.path .. "/ddcutil")), place = world.commands.place(own.path, "write"), environment = { "PATH=" .. path }, is_busy = function() return false end })
	local cables = { { plug_name = "DP-1", screen_name = "Deaf", bus = 6 }, { plug_name = "DP-2", screen_name = "Made up", bus = 7 } }
	return { lights = require("screens.cable_lights")(runner, function(told) return results.later(world.tools, told, results.done(cables)) end), plug_name = "DP-2", count = 2, find = function(all)
		for _, one in ipairs(all) do if one.plug_name == "DP-2" then return one end end
	end, set = function(level) own.write("10", tostring(level)) end, own = own }
end

local IMPLS, CHECKS = { monitors = monitors }, {}
function IMPLS.monitors_watched(world)
	local own = monitors(world)
	own.lights = require("screens.screen_light_watched").ScreenLights(own.lights, world.watcher)
	return own
end
for name, check in pairs(require("screen_light_checks")) do CHECKS[name] = check end

function CHECKS.listing_speaks_to_none(world, own, eq)
	local all = world.value(own.lights.list)
	eq(#all, 2)
	eq(support.files.stat(own.own.path .. "/said"), nil)
	-- The one that doesn't listen.
	local deaf = all[1]
	eq(deaf.screen_name, "Deaf")
	eq(world.ask(deaf.find_brightness).is, "failed")
	eq(world.ask(function(told) return deaf.change_brightness(0.5, told) end).is, "failed")
	-- Nobody else was spoken to for that.
	eq(support.files.read_file(own.own.path .. "/said"):find("7 ", 1, true), nil)
end
function CHECKS.contrast(world, own, eq)
	local light = own.find(world.value(own.lights.list))
	eq(light.screen_name, "Made up")
	eq(world.value(light.contrast.find_share), 0.7)
	world.value(function(told) return light.contrast.change(0.6, told) end)
	eq(world.value(light.contrast.find_share), 0.6)
end
function CHECKS.one_at_a_time(world, own, eq)
	local light = own.find(world.value(own.lights.list))
	local count = 0
	for i = 1, 5 do light.change_brightness(i / 10, function(result)
		eq(result.is, "done")
		count = count + 1
	end) end
	world.run(function() return count == 5 end)
	eq(world.value(light.find_brightness), 0.5)
	eq(support.files.stat(own.own.path .. "/broken"), nil)
end

return neighbors.each(support, IMPLS, CHECKS)
