-- systemd_services(tools, service) -> the schedules.service.Services that systemd looks after. service: org.freedesktop.systemd1, as for running.systemd_units
--
-- Each is a schedules.systemd_service. What systemd knows but what is no service of anybody's is in the list, too: parts of starting the computer, for instance.
local results = require("results")
local schedules = require("schedules.service")
local services = require("dbus.service")
local systemd_service = require("schedules.systemd_service")

return function(tools, service)
	--: is(tools, results.Tools)
	--: is(service, services.Service)
	local made = systemd_service.new(tools, service)

	return { list = function(told)
		--: is(told, results.Told(List(schedules.Service)))
		local steps = results.steps()
		made.units.list(steps, "*.service", told, function(all)
			local own = {} --: is(own, List(schedules.Service))
			for i, one in ipairs(all) do own[i] = made.of(one) end
			told(results.done(own))
		end)
		return steps.running
	end }
end
