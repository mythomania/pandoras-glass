-- The services and tasks of systemd, in a computer of its own: tests/service_checks.lua and tests/task_checks.lua. NixOS lets nobody say what is started with the computer but its
-- configuration, so here the folder for that is another one.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local SERVICES = {}

local function units(world)
	local system = surroundings.system_bus(world, support)
	assert(support.run(60, "sh", "-c", [[if [ -L /etc/systemd/system ]; then
	from=$(realpath /etc/systemd/system); rm /etc/systemd/system; mkdir /etc/systemd/system; cp -r "$from"/. /etc/systemd/system/; chmod -R u+w /etc/systemd/system; fi
	printf '[Service]\nExecStart=/bin/sh -c "while read line; do :; done < /dev/zero"\n[Install]\nWantedBy=multi-user.target\n' > /etc/systemd/system/good.service
	systemctl daemon-reload; systemctl reset-failed; systemctl disable good]]))
	return system.bus.service("org.freedesktop.systemd1")
end
function SERVICES.systemd(world) return { services = require("schedules.systemd_services")(world.tools, units(world)), good = "good", bad = "breaks", broken = "fails" } end
function SERVICES.systemd_watched(world)
	local own = SERVICES.systemd(world)
	own.services = require("schedules.service_watched").Services(own.services, world.watcher)
	return own
end

return neighbors.each(support, SERVICES, require("service_checks"))
