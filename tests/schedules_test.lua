-- Services and tasks that need no computer of their own: tests/service_checks.lua with runit, tests/task_checks.lua with cron. Those of systemd are in tests/vm/schedules_test.lua.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local SERVICES = {}

function SERVICES.runit(world)
	local own, sv = world.directory(), world.need("sv", "SV_PROGRAM")
	local shell = world.need("bash", "BASH_PROGRAM")
	local function make(name, text) assert(support.run(60, "sh", "-c", 'mkdir "$1" && printf "#!%s\n%s\n" "$3" "$2" > "$1/run" && chmod +x "$1/run" && touch "$1/down"', "sh", own.path .. "/" .. name, text, shell)) end
	make("good", "exec " .. world.need("sleep", "SLEEP_PROGRAM") .. " 100000")
	make("bad", "exit 1")
	local program = surroundings.start(world, shell, { "-c", 'export PATH="$1"; exec runsvdir "$2"', "sh", sv:match("^(.*)/"), own.path }, {})
	world.run(function() return support.files.status(own.path .. "/good/supervise/ok") and support.files.status(own.path .. "/bad/supervise/ok") end, program.said)
	world.also_close(function() for _, name in ipairs({ "good", "bad" }) do support.run(60, "sh", "-c", 'SVDIR="$1" "$2" -w 10 force-shutdown "$3"', "sh", own.path, sv, name) end end)
	return { services = require("schedules.runit_services")({ tools = world.tools, program = assert(world.commands.open(sv)), place = world.commands.place(own.path, "write"), folder = world.folder(own.path) }), good = "good", bad = "bad" }
end
function SERVICES.runit_watched(world)
	local own = SERVICES.runit(world)
	own.services = require("schedules.service_watched").Services(own.services, world.watcher)
	return own
end

return neighbors.each(support, SERVICES, require("service_checks"))
