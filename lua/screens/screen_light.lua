-- How bright a screen is, and what else its own knobs do. That is apart from how screens are arranged, as whoever may do one needn't be able to do the other: a laptop's
-- panel is dimmed by the kernel, a monitor over its cable, and both are arranged by whatever draws the desktop.
--
--   ScreenLights: list(told): each screen whose light may be changed. No screen is spoken to for this: a monitor may not listen, which only shows when it's asked for something
--   ScreenLight:
--     screen_name: as people know it. plug_name: the one it's on, as screens.screens calls it, such as "DP-1"; nil if nobody knows
--     find_brightness(told), change_brightness(share, told): from 0, as dark as it gets, which can be off, to 1. It's rounded to what the screen can do
--     contrast: the same for that, nil where there surely is none. A screen that is on a cable can take a second for each of these. They fail if it doesn't have that or doesn't listen
--     follow(follower): the brightness, whoever changed it. nil if it can only be looked at again
local results = require("results")

--: local Running = results.Operation
--: ContrastControl = { read_contrast = results.ReadOnly(Function({ results.ResultCallback(Number) }, { Running })), change_contrast = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { Running })) }
--: BrightnessControl = { screen_name = String, plug_name = Optional(String), read_brightness = results.ReadOnly(Function({ results.ResultCallback(Number) }, { Running })), change_brightness = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { Running })), contrast_control = Optional(ContrastControl), subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(Number) }, { Running }))) }
--: BrightnessControls = { list = results.ReadOnly(Function({ results.ResultCallback(List(BrightnessControl)) }, { Running })) }

return {}
