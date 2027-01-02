-- A computer that can be put to sleep and turned off: this one, or a virtual one.
--
--   Computer:
--     turn_off(told), restart(told): programs are asked to end first. done once it has begun, for the computer that this runs on, as there is no later. For another one, once it is off, or on again
--     sleep(told): done once it woke up again. nil if it can't. hibernate(told): the same, but it needs no power meanwhile
--     Each of these is "not now" if somebody keeps it from that, and why says who
--     keep_awake(why, told): it doesn't go to sleep, nor turns off, by itself: tells the Hold. nil where that can't be done
--     follow(follower): "goes to sleep" just before, "woke up", "turns off". nil where nobody says so
--   Hold: let_go(told). It's let go when the program ends, too
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
local Hold = {} --: is_interface(Hold)
function Hold.let_go(on_hold_let_go_result)
	--: is(on_hold_let_go_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
--: Happening = OneOf("goes to sleep", "woke up", "turns off")
local Computer = {} --: is_interface(Computer)
function Computer.turn_off(on_computer_turn_off_result)
	--: is(on_computer_turn_off_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Computer.restart(on_computer_restart_result)
	--: is(on_computer_restart_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
Computer.sleep = {} --: is_interface_field(Computer.sleep, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Computer.hibernate = {} --: is_interface_field(Computer.hibernate, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Computer.keep_awake = {} --: is_interface_field(Computer.keep_awake, Optional(Function({ String, results.ResultCallback(Hold) }, { Running })))
Computer.follow = {} --: is_interface_field(Computer.follow, Optional(Function({ results.EventListener(Happening) }, { Running })))

local power_control_interface_function_effects = {
	[Hold.let_go] = { is_safe_to_repeat = true },
	[Computer.turn_off] = { is_safe_to_repeat = true },
	[Computer.follow] = { changes_nothing_observable = true },
}
--: is(power_control_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Hold = Hold, Computer = Computer, power_control_interface_function_effects = power_control_interface_function_effects }
