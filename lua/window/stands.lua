-- Where the windows of all programs are now, on desktops that tell. Wayland itself has no word for it.
--
--   Stands:
--     look(told): told(standing); nil: it couldn't be read
--     focus(tag, x, y): that window gets the keyboard. x, y: where the pointer is, which stays there
--     keeps_press: while a button is held, positions of the pointer count from where the surface was when it was pressed, and not from where it is now
--     popups_above: popups of windows lie over what is pinned "above all"
--   Standing: screens; windows: those that are visible, from back to front
--   Stand: tag: as window.window has it; nil: another program's, or one without. x, y, w, h: its content, without borders of the desktop's
--
-- All in logical pixels, in the space that all screens share.

--: Screen = { name = String, x = Number, y = Number, w = Number, h = Number }
--: Stand = { tag = Optional(String), x = Number, y = Number, w = Number, h = Number }
--: Standing = { screens = List(Screen), windows = List(Stand) }
--: Stands = { look = Function({ Function({ Optional(Standing) }, {}) }, {}), focus = Function({ String, Number, Number }, {}), keeps_press = Boolean, popups_above = Boolean }

return {}
