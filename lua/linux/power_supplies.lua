-- What power.kernel_supply reads, from this computer's kernel.
--
--   supplies(tools, machine, events) -> { look, listen }: as power.kernel_supply has them. machine: linux.proc_and_sys's. events: that of linux.netlink
local kernel_supply = require("power.kernel_supply")
local machines = require("linux.proc_and_sys")
local results = require("results")

--: local Supply = kernel_supply.KernelPowerSupply
--: Machine = { devices = Function({ String }, { List(String) }), look = Function({ String }, { Map(String, machines.Reading) }) }

return function(tools, machine, events)
	--: is(tools, results.EventLoop)
	--: is(machine, Machine)
	--: is(events, Function({ Function({ String, String, Map(String, String) }, {}) }, { Optional(Function({}, {})), Optional(String) }))
	local function look(told)
		--: is(told, results.ResultCallback(List(Supply)))
		--: returns(results.Operation)
		local all = {} --: is(all, List(Supply))
		for _, name in ipairs(machine.devices("power_supply")) do
			local texts, numbers = {}, {}
			--: is(texts, Map(String, String)); is(numbers, Map(String, Number))
			for file, reading in pairs(machine.look("/sys/class/power_supply/" .. name)) do
				texts[file], numbers[file] = reading.text, reading.value
			end
			all[#all + 1] = { name = name, texts = texts, numbers = numbers }
		end
		return results.deliver_later(tools, told, results.success(all))
	end
	return { look = look, listen = function(changed)
		-- Without it, nothing is heard, as for a program that may not.
		return events(function(action, _, facts) if action == "lost" or facts.SUBSYSTEM == "power_supply" then changed() end end) or function() end
	end }
end
