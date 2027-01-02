-- The interface for the brightness and the contrast of screens. It's separate from arranging them (screens.screens), because whoever may do
-- one needn't be able to do the other.
local results = require("results")

--: local Operation = results.Operation
local ContrastControl = {} --: is_interface(ContrastControl)
function ContrastControl.read_contrast(on_contrast_control_read_contrast_result)
	--: is(on_contrast_control_read_contrast_result, results.ResultCallback(Number))
	--: returns(Operation)
end
function ContrastControl.change_contrast(new_contrast_level, on_contrast_control_change_contrast_result)
	--: is(new_contrast_level, Number)
	--: is(on_contrast_control_change_contrast_result, results.ResultCallback(results.NoValue))
	--: returns(Operation)
end
-- Brightness and contrast are from 0 to 1, and are rounded to what the screen supports. A brightness of 0 can turn the light off.
-- Each operation can take a second for a monitor on a cable. It fails if the monitor doesn't support it or doesn't answer.
-- plug_name: what screens.screens calls the screen, such as "DP-1". nil if it's unknown.
-- contrast_control: nil if the screen can't have one.
-- subscribe_to_changes: reports the brightness, whoever changed it. nil if changes aren't reported, so that it has to be read again.
local BrightnessControl = {} --: is_interface(BrightnessControl)
BrightnessControl.screen_name = {} --: is_interface_field(BrightnessControl.screen_name, String)
BrightnessControl.plug_name = {} --: is_interface_field(BrightnessControl.plug_name, Optional(String))
function BrightnessControl.read_brightness(on_brightness_control_read_brightness_result)
	--: is(on_brightness_control_read_brightness_result, results.ResultCallback(Number))
	--: returns(Operation)
end
function BrightnessControl.change_brightness(new_brightness_level, on_brightness_control_change_brightness_result)
	--: is(new_brightness_level, Number)
	--: is(on_brightness_control_change_brightness_result, results.ResultCallback(results.NoValue))
	--: returns(Operation)
end
BrightnessControl.contrast_control = {} --: is_interface_field(BrightnessControl.contrast_control, Optional(ContrastControl))
BrightnessControl.subscribe_to_changes = {} --: is_interface_field(BrightnessControl.subscribe_to_changes, Optional(Function({ results.EventListener(Number) }, { Operation })))
-- list: doesn't access any screen, so a listed one may still not answer.
local BrightnessControls = {} --: is_interface(BrightnessControls)
function BrightnessControls.list(on_brightness_controls_list_result)
	--: is(on_brightness_controls_list_result, results.ResultCallback(List(BrightnessControl)))
	--: returns(Operation)
end

local brightness_control_interface_function_effects = {
	[ContrastControl.read_contrast] = { changes_nothing_observable = true },
	[ContrastControl.change_contrast] = { is_safe_to_repeat = true },
	[BrightnessControl.read_brightness] = { changes_nothing_observable = true },
	[BrightnessControl.change_brightness] = { is_safe_to_repeat = true },
	[BrightnessControl.subscribe_to_changes] = { changes_nothing_observable = true },
	[BrightnessControls.list] = { changes_nothing_observable = true },
}
--: is(brightness_control_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { ContrastControl = ContrastControl, BrightnessControl = BrightnessControl, BrightnessControls = BrightnessControls, brightness_control_interface_function_effects = brightness_control_interface_function_effects }
