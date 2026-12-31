-- The interface for the brightness and the contrast of screens. It's separate from arranging them (screens.screens), because whoever may do
-- one needn't be able to do the other.
local results = require("results")

--: local Operation = results.Operation
--: ContrastControl = {
--:   read_contrast = results.ReadOnly(Function({ results.ResultCallback(Number) }, { Operation })),
--:   change_contrast = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { Operation })),
--: }
-- Brightness and contrast are from 0 to 1, and are rounded to what the screen supports. A brightness of 0 can turn the light off.
-- Each operation can take a second for a monitor on a cable. It fails if the monitor doesn't support it or doesn't answer.
-- plug_name: what screens.screens calls the screen, such as "DP-1". nil if it's unknown.
-- contrast_control: nil if the screen can't have one.
-- subscribe_to_changes: reports the brightness, whoever changed it. nil if changes aren't reported, so that it has to be read again.
--: BrightnessControl = {
--:   screen_name = String, plug_name = Optional(String),
--:   read_brightness = results.ReadOnly(Function({ results.ResultCallback(Number) }, { Operation })),
--:   change_brightness = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { Operation })),
--:   contrast_control = Optional(ContrastControl),
--:   subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(Number) }, { Operation }))),
--: }
-- list: doesn't access any screen, so a listed one may still not answer.
--: BrightnessControls = { list = results.ReadOnly(Function({ results.ResultCallback(List(BrightnessControl)) }, { Operation })) }

return {}
