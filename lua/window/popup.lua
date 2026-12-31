-- Popups, such as menus, which can extend beyond their window. Created by open_popup of a window or a popup. docs/screens.md, "Fingers, and
-- popups", has the reasons.
local display_list = require("draw.display_list")
local region = require("draw.region")

--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: RoundedRect = { x = Number, y = Number, w = Number, h = Number, corner_radius_px = Number }
--: Margin = { top = Number, right = Number, bottom = Number, left = Number }
-- In device pixels of the window.
-- rect: The anchor rectangle, relative to the window or popup that opens this one.
-- w, h: The preferred size.
-- anchor: A point of rect: "center", "top", "bottom", "left", "right", "top_left", "top_right", "bottom_left" or "bottom_right".
-- gravity: The direction from that point in which the popup extends, with the same names. A menu below a button has the anchor
--   "bottom_left" and the gravity "bottom_right".
-- dx, dy: An additional offset to the right and down.
-- constraint_adjustments: What to do if there isn't enough space, in this order: "flip_x", "flip_y" (use the other side), "slide_x",
--   "slide_y", "resize_x", "resize_y". Default: nothing.
-- grab: For menus: a press outside of the program closes the popup. It has to be opened in response to a button, key or touch, and by the
--   window or the newest popup with a grab.
-- is_translucent: The content has transparent parts.
-- margin: Additional space for a shadow, which makes the popup translucent. rect, w and h don't include it. Presses in it go to whatever is
--   below.
-- reserved_right_px: The part of w, at the right, that only counts when the popup is fitted to the screen. The pointer goes to whatever is
--   below it.
-- is_pointer_transparent: The pointer goes to whatever is below the whole popup.
-- can_span_monitors: For what belongs along the window or around the pointer, such as a toolbar or a marking menu: if the window lies on
--   several monitors, the popup may lie across them as well. Only "slide_x" and "slide_y" apply then. Without it, the popup is on the
--   monitor of its anchor.
--   Has no effect where the desktop doesn't report the positions of windows.
--: PopupPlacement = { rect = Rect, w = Number, h = Number, anchor = String, gravity = String, dx = Optional(Number), dy = Optional(Number), constraint_adjustments = Optional(List(String)), grab = Optional(Boolean), is_translucent = Optional(Boolean), margin = Optional(Margin), reserved_right_px = Optional(Number), is_pointer_transparent = Optional(Boolean), can_span_monitors = Optional(Boolean) }
--: local PixelRect = region.PixelBounds
-- w, h, scale, can_draw_frame() and present_frame(list, changed_rects) are as for a window. can_draw_frame() returns false until the first
-- "resize" event, which sets the size including the margin.
-- margin: The actual margin, in device pixels.
-- is_popup_closed: Closed by close() or by the system ("popup_done").
-- get_position(): Returns the x and y of the top left corner relative to the window's, in the window's device pixels.
-- is_placed(): Returns whether get_position() is already the position that results from the last move().
-- predict_position(placement): Returns what get_position() will return after move(placement), or nil if only the desktop can tell.
-- open_popup(placement): Opens a popup that belongs to this one. Returns nil and the error if it failed.
-- move(placement): Changes the position or size, which a "resize" event reports. grab can't be changed. Returns whether it's supported.
-- set_background_blur(rects): Blurs what is behind these parts of the popup, where they are outside of the window, from the next frame on,
--   if the desktop supports it. In logical pixels from the top left corner. Returns whether this changed anything.
-- close(): Also closes the popups that belong to this one. Sends no events for them.
--: Popup = { w = Number, h = Number, scale = Number, margin = Margin, is_popup_closed = Boolean, can_draw_frame = Method({}, { Boolean }), present_frame = Method({ display_list.DisplayList, List(PixelRect) }, {}), get_position = Method({}, { Number, Number }), is_placed = Method({}, { Boolean }), predict_position = Method({ PopupPlacement }, { Optional(Number), Number }), open_popup = Method({ PopupPlacement }, { Optional(Popup), Optional(String) }), move = Method({ PopupPlacement }, { Boolean }), set_background_blur = Method({ List(RoundedRect) }, { Boolean }), close = Method({}, {}) }

return {}
