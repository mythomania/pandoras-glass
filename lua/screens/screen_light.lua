-- How bright a screen is, and what else its own knobs do. That is apart from how screens are arranged, as whoever may do one needn't be able to do the other: a laptop's
-- panel is dimmed by the kernel, a monitor over its cable, and both are arranged by whatever draws the desktop.
--
--   ScreenLights: list(told): each screen whose light can be changed
--   ScreenLight:
--     screen_name: as people know it. plug_name: the one it's on, as screens.screens calls it, such as "DP-1"; nil if nobody knows
--     find_brightness(told), change_brightness(share, told): from 0, as dark as it gets, which can be off, to 1. It's rounded to what the screen can do
--     contrast: the same for that, nil where there is none. A screen that is on a cable can take a second for each of these
--     follow(follower): the brightness, whoever changed it. nil if it can only be looked at again
local results = require("results")

--: local Running = results.Running
--: Contrast = { find_share = Function({ results.Told(Number) }, { Running }), change = Function({ Number, results.Told(results.Nothing) }, { Running }) }
--: ScreenLight = { screen_name = String, plug_name = Optional(String), find_brightness = Function({ results.Told(Number) }, { Running }), change_brightness = Function({ Number, results.Told(results.Nothing) }, { Running }), contrast = Optional(Contrast), follow = Optional(Function({ results.Follower(Number) }, { Running })) }
--: ScreenLights = { list = Function({ results.Told(List(ScreenLight)) }, { Running }) }

return {}
