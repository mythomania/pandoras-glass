-- What systemd runs, in a computer of its own: tests/running_checks.lua. The service is busy, and is started again if it ends by itself.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local IMPLS, CHECKS = {}, require("running_checks")

function IMPLS.systemd(world)
	local system = surroundings.system_bus(world, support)
	local function make(text) support.run(60, "sh", "-c", 'printf "$1" > /run/systemd/system/busy.service && systemctl daemon-reload && systemctl restart busy', "sh", text) end
	make("[Unit]\nStartLimitIntervalSec=0\n[Service]\nRestart=always\nExecStart=/bin/sh -c 'while :; do :; done'\n")
	world.also_close(function() support.run(60, "systemctl", "stop", "busy") end)
	return { programs = require("running.systemd")(world.tools, system.bus.service("org.freedesktop.systemd1")), find = function(list)
		for _, one in ipairs(list) do if one.name == "busy" then return one end end
	end }
end

-- A folder with a shell in it, and no image that would have to be fetched.
local function container(world, script)
	world.commands = require("linux.commands")({ c = support.libc, memory = support.memory, socket = world.sockets, now_ms = support.now_ms, environment = { "HOME=" .. world.home, "PATH=/run/current-system/sw/bin" } })
	local own = world.directory()
	local ok, said = support.run(100, "sh", "-c", [[mkdir "$1/bin" "$1/proc" "$1/dev" "$1/sys" "$1/etc" "$1/run" && cp "$SHELL_ALONE" "$1/bin/sh" && podman run --detach --rm --name busy --network none --rootfs "$1" /bin/sh -c "$2"]], "sh", own.path, script)
	assert(ok, said)
	world.also_close(function() support.run(60, "podman", "rm", "--force", "--time", "0", "busy") end)
	return { programs = require("running.podman")({ tools = world.tools, program = assert(world.commands.open("/run/current-system/sw/bin/podman")), place = world.commands.place(world.home, "write"), environment = {} }), find = function(list)
		for _, one in ipairs(list) do if one.name == "busy" then return one end end
	end }
end
function IMPLS.podman(world) return container(world, "trap 'exit 0' TERM; while :; do :; done") end
function IMPLS.podman_that_ignores_it(world)
	local own = container(world, "while :; do :; done")
	own.stubborn = true
	return own
end

return neighbors.each(support, IMPLS, CHECKS)
