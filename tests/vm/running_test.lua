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

return neighbors.each(support, IMPLS, CHECKS)
