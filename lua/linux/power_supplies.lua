-- The kernel's power supplies, for power.kernel_supply.
local kernel_supply = require("power.kernel_supply")
local netlink = require("linux.netlink")
local proc_and_sys = require("linux.proc_and_sys")
local results = require("results")

--: local KernelPowerSupply = kernel_supply.KernelPowerSupply
-- subscribe_to_changes: The callback also runs if events were lost. Returns a function that unsubscribes. If this program can't receive the
--   events, the callback never runs.
--: KernelPowerSupplies = { read_power_supplies = Function({ results.ResultCallback(List(KernelPowerSupply)) }, { results.Operation }), subscribe_to_changes = Function({ Function({}, {}) }, { Function({}, {}) }) }

local M = {}

function M.create_kernel_power_supplies(event_loop, kernel_info, subscribe_to_device_events)
	--: is(event_loop, results.EventLoop)
	--: is(kernel_info, proc_and_sys.KernelInfo)
	--: is(subscribe_to_device_events, netlink.SubscribeToDeviceEvents)
	--: returns(KernelPowerSupplies)
	return { read_power_supplies = function(callback)
		--: is(callback, results.ResultCallback(List(KernelPowerSupply)))
		--: returns(results.Operation)
		local power_supplies = {} --: is(power_supplies, List(KernelPowerSupply))
		for _, device_name in ipairs(kernel_info.list_devices("power_supply")) do
			local texts, numbers = {}, {}
			--: is(texts, Map(String, String)); is(numbers, Map(String, Number))
			for attribute_name, attribute in pairs(kernel_info.read_attributes("/sys/class/power_supply/" .. device_name)) do
				texts[attribute_name], numbers[attribute_name] = attribute.text, attribute.value
			end
			power_supplies[#power_supplies + 1] = { name = device_name, texts = texts, numbers = numbers }
		end
		return results.deliver_later(event_loop, callback, results.success(power_supplies))
	end, subscribe_to_changes = function(callback)
		--: is(callback, Function({}, {}))
		return subscribe_to_device_events(function(action, _, properties) if action == "lost" or properties.SUBSYSTEM == "power_supply" then callback() end end) or function() end
	end }
end

return M
