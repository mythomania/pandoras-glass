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
--: Contrast = { find_share = results.ReadOnly(Function({ results.ResultCallback(Number) }, { Running })), change = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { Running })) }
--: ScreenLight = { screen_name = String, plug_name = Optional(String), find_brightness = results.ReadOnly(Function({ results.ResultCallback(Number) }, { Running })), change_brightness = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { Running })), contrast = Optional(Contrast), follow = Optional(results.ReadOnly(Function({ results.EventListener(Number) }, { Running }))) }
--: ScreenLights = { list = results.ReadOnly(Function({ results.ResultCallback(List(ScreenLight)) }, { Running })) }

return {}
