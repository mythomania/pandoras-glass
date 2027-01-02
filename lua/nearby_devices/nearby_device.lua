-- Devices that aren't plugged in but near, and that belong to a computer once both agreed to that, such as headphones, a mouse, a phone.
--
--   NearbyDevices:
--     list(told): those that belong to it, and those that were found
--     look_around(follower): each Device that is there, as long as it isn't stopped. It costs power and disturbs what is connected
--     radio: turning it on and off. nil if that can't be done
--   NearbyDevice: as it was when it was told
--     what: such as "headphones", nil if nobody knows. charge: of its battery, from 0 to 1, nil if nobody knows. belongs_here: whether it was paired
--     pair(told): it belongs to this computer from then on. nil if it does already. connect(told): done once it can be used. disconnect(told): it still belongs here. forget(told): it doesn't any more
--   Pairing: "compare": both show a code, and a person says whether it's the same: go_on(whether, told). "type there": the code has to be typed in on the device; go_on(told) then waits
--     for that. "type here": the device has a code, on it or on paper: go_on(code, told). A pairing that nobody goes on with is
--     given up by the device after a while
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Paired = { discriminator = "paired" }
local Compare = {} --: is_interface(Compare)
Compare.discriminator = {} --: is_interface_field(Compare.discriminator, "compare")
Compare.code = {} --: is_interface_field(Compare.code, String)
function Compare.go_on(do_pairing_codes_match, on_compare_go_on_result)
	--: is(do_pairing_codes_match, Boolean)
	--: is(on_compare_go_on_result, results.ResultCallback(Pairing))
	--: returns(Running)
end
local TypeThere = {} --: is_interface(TypeThere)
TypeThere.discriminator = {} --: is_interface_field(TypeThere.discriminator, "type there")
TypeThere.code = {} --: is_interface_field(TypeThere.code, String)
function TypeThere.go_on(on_type_there_go_on_result)
	--: is(on_type_there_go_on_result, results.ResultCallback(Pairing))
	--: returns(Running)
end
local TypeHere = {} --: is_interface(TypeHere)
TypeHere.discriminator = {} --: is_interface_field(TypeHere.discriminator, "type here")
function TypeHere.go_on(typed_pairing_code, on_type_here_go_on_result)
	--: is(typed_pairing_code, String)
	--: is(on_type_here_go_on_result, results.ResultCallback(Pairing))
	--: returns(Running)
end
--: Pairing = OneOf(Paired, Compare, TypeThere, TypeHere)
local NearbyDevice = {} --: is_interface(NearbyDevice)
NearbyDevice.name = {} --: is_interface_field(NearbyDevice.name, String)
NearbyDevice.what = {} --: is_interface_field(NearbyDevice.what, Optional(String))
NearbyDevice.belongs_here = {} --: is_interface_field(NearbyDevice.belongs_here, Boolean)
NearbyDevice.is_connected = {} --: is_interface_field(NearbyDevice.is_connected, Boolean)
NearbyDevice.charge = {} --: is_interface_field(NearbyDevice.charge, Optional(Number))
NearbyDevice.pair = {} --: is_interface_field(NearbyDevice.pair, Optional(Function({ results.ResultCallback(Pairing) }, { Running })))
NearbyDevice.connect = {} --: is_interface_field(NearbyDevice.connect, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
NearbyDevice.disconnect = {} --: is_interface_field(NearbyDevice.disconnect, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
NearbyDevice.forget = {} --: is_interface_field(NearbyDevice.forget, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
local Radio = {} --: is_interface(Radio)
function Radio.find_whether_on(on_radio_find_whether_on_result)
	--: is(on_radio_find_whether_on_result, results.ResultCallback(Boolean))
	--: returns(Running)
end
function Radio.change(should_radio_be_on, on_radio_change_result)
	--: is(should_radio_be_on, Boolean)
	--: is(on_radio_change_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
local NearbyDevices = {} --: is_interface(NearbyDevices)
function NearbyDevices.list(on_nearby_devices_list_result)
	--: is(on_nearby_devices_list_result, results.ResultCallback(List(NearbyDevice)))
	--: returns(Running)
end
function NearbyDevices.look_around(nearby_devices_look_around_event_listener)
	--: is(nearby_devices_look_around_event_listener, results.EventListener(NearbyDevice))
	--: returns(Running)
end
NearbyDevices.radio = {} --: is_interface_field(NearbyDevices.radio, Optional(Radio))

local nearby_device_interface_function_effects = {
	[NearbyDevice.connect] = { is_safe_to_repeat = true },
	[NearbyDevice.disconnect] = { is_safe_to_repeat = true },
	[NearbyDevice.forget] = { is_safe_to_repeat = true },
	[Radio.find_whether_on] = { changes_nothing_observable = true },
	[Radio.change] = { is_safe_to_repeat = true },
	[NearbyDevices.list] = { changes_nothing_observable = true },
}
--: is(nearby_device_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Compare = Compare, TypeThere = TypeThere, TypeHere = TypeHere, NearbyDevice = NearbyDevice, Radio = Radio, NearbyDevices = NearbyDevices, nearby_device_interface_function_effects = nearby_device_interface_function_effects }
