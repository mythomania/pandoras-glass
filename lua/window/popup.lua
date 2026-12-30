-- Popups, such as menus, which can extend beyond their window. window.window documents them: open_popup creates them. docs/screens.md, "Fingers, and popups", has the reasons.
local lists = require("draw.list")
local region = require("draw.region")

--: Rect = { x = Number, y = Number, w = Number, h = Number }
-- round: of its corners
--: RoundedRect = { x = Number, y = Number, w = Number, h = Number, corner_radius_px = Number }
--: Margin = { top = Number, right = Number, bottom = Number, left = Number }
-- room_after: how much of w, at the right, only counts for fitting it to the screen: the pointer goes to what is below (device pixels)
-- passes: the pointer goes to what is below all of it
--: PopupPlacement = { rect = Rect, w = Number, h = Number, anchor = String, gravity = String, dx = Optional(Number), dy = Optional(Number), constraint_adjustments = Optional(List(String)), grab = Optional(Boolean), translucent = Optional(Boolean), margin = Optional(Margin), room_after = Optional(Number), is_pointer_transparent = Optional(Boolean) }
-- is_placed(): whether position() answers the place it was given last; not while the system still has to say where a moved one is
-- x0, y0, x1, y1, in device pixels
--: local Drawn = region.Rect
--: Popup = { w = Number, h = Number, scale = Number, margin = Margin, closed = Boolean, ready = Method({}, { Boolean }), present_frame = Method({ lists.DisplayList, List(Drawn) }, {}), get_position = Method({}, { Number, Number }), is_placed = Method({}, { Boolean }), open_popup = Method({ PopupPlacement }, { Optional(Popup), Optional(String) }), move = Method({ PopupPlacement }, { Boolean }), blur = Method({ List(RoundedRect) }, { Boolean }), close = Method({}, {}) }

return {}
