-- The current positions of the windows of all programs, on desktops that provide them. Wayland itself doesn't.
--
--   Stands:
--     look(told): told(standing), or told(nil) if it couldn't be read
--     focus(tag, x, y): gives that window the keyboard focus. x, y: the current position of the pointer, which must not change
--     changed(hear): hear() is called from then on whenever the desktop tells that windows opened, closed, changed their order or their workspace. It doesn't tell when one is moved or resized.
--       The function is nil if the desktop doesn't tell
--     pointer(told): told(x, y): the position of the pointer, or nil if it couldn't be read. The function is nil if the desktop doesn't provide it
--     set_hidden(is_hidden, done): all windows of this program go away, or come back as they were: each on its workspace, at its place, the one used last with the keyboard.
--       done(whether it worked). They stay open meanwhile. The function is nil if the desktop doesn't provide it
--     keeps_press: while a button is held, pointer positions are relative to where the surface was when it was pressed, not to its current position
--     popups_above: windows' popups are above surfaces that are pinned "above all"
--     animates_gaps: a pinned surface is animated when its gaps change, and pointer positions are relative to where it is during the animation
--   Standing: screens; windows: the visible ones, from back to front
--   Stand: tag: as in window.window; nil: it belongs to another program or has none. x, y, w, h: its content, without the desktop's borders
--
-- All in logical pixels, in the coordinate space shared by all screens.

--: DesktopScreen = { name = String, x = Number, y = Number, w = Number, h = Number }
--: DesktopWindow = { tag = Optional(String), x = Number, y = Number, w = Number, h = Number }
--: DesktopSnapshot = { screens = List(DesktopScreen), windows = List(DesktopWindow) }
--: DesktopWindowService = { subscribe_to_window_changes = Optional(Function({ Function({}, {}) }, {})), set_hidden = Optional(Function({ Boolean, Function({ Boolean }, {}) }, {})), read_pointer_position = Optional(Function({ Function({ Optional(Number), Number }, {}) }, {})), read_desktop_snapshot = Function({ Function({ Optional(DesktopSnapshot) }, {}) }, {}), focus_window = Function({ String, Number, Number }, {}), has_press_relative_pointer_positions = Boolean, has_popups_above_pinned_windows = Boolean, animates_gap_changes = Boolean }

return {}
