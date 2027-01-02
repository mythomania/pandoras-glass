-- The current positions of the windows of all programs, on desktops that provide them. Wayland itself doesn't.
-- All positions and sizes are in logical pixels, in the coordinate space shared by all screens.

--: DesktopScreen = { name = String, x = Number, y = Number, width = Number, height = Number }
-- tag: As in window.window; nil if the window belongs to another program or has none. x, y, w, h: The content, without the borders that the
-- desktop draws.
--: DesktopWindow = { tag = Optional(String), x = Number, y = Number, width = Number, height = Number }
-- windows: The visible windows, from back to front.
--: DesktopSnapshot = { screens = List(DesktopScreen), windows = List(DesktopWindow) }
-- Functions are nil if the desktop doesn't support them.
-- read_desktop_snapshot(callback): Calls callback(snapshot), or callback(nil) if it couldn't be read.
-- focus_window(tag, x, y): Gives the window the keyboard focus. x, y: The current position of the pointer, which must not change.
-- subscribe_to_window_changes(callback): Calls callback() from then on whenever windows open, close, or change their order or workspace.
--   Not when a window is moved or resized.
-- read_pointer_position(callback): Calls callback(x, y), or callback(nil) if it couldn't be read.
-- set_windows_hidden(is_hidden, callback): Hides all windows of this program without closing them, or shows them again on their workspaces,
--   at their positions, with the last used one focused. Calls callback(has_succeeded).
-- has_press_relative_pointer_positions: While a button is pressed, pointer positions are relative to where the surface was when it was
--   pressed, not to its current position.
-- has_popups_above_pinned_windows: The popups of windows are above windows that are pinned "above all".
-- animates_gap_changes: Changing the gaps of a pinned window is animated, and pointer positions are relative to its position during the
--   animation.
local DesktopWindowService = {} --: is_interface(DesktopWindowService)
DesktopWindowService.subscribe_to_window_changes = {} --: is_interface_field(DesktopWindowService.subscribe_to_window_changes, Optional(Function({ Function({}, {}) }, {})))
DesktopWindowService.set_windows_hidden = {} --: is_interface_field(DesktopWindowService.set_windows_hidden, Optional(Function({ Boolean, Function({ Boolean }, {}) }, {})))
DesktopWindowService.read_pointer_position = {} --: is_interface_field(DesktopWindowService.read_pointer_position, Optional(Function({ Function({ Optional(Number), Number }, {}) }, {})))
function DesktopWindowService.read_desktop_snapshot(on_snapshot)
	--: is(on_snapshot, Function({ Optional(DesktopSnapshot) }, {}))
	--: returns()
end
function DesktopWindowService.focus_window(window_tag, pointer_x, pointer_y)
	--: is(window_tag, String); is(pointer_x, Number); is(pointer_y, Number)
	--: returns()
end
DesktopWindowService.has_press_relative_pointer_positions = {} --: is_interface_field(DesktopWindowService.has_press_relative_pointer_positions, Boolean)
DesktopWindowService.has_popups_above_pinned_windows = {} --: is_interface_field(DesktopWindowService.has_popups_above_pinned_windows, Boolean)
DesktopWindowService.animates_gap_changes = {} --: is_interface_field(DesktopWindowService.animates_gap_changes, Boolean)

return { DesktopWindowService = DesktopWindowService }
