-- Popups, such as menus, which can extend beyond their window. window.window documents them: open_popup creates them. docs/screens.md, "Fingers, and popups", has the reasons.
local lists = require("draw.list")
local region = require("draw.region")

--: Rect = { x = Number, y = Number, w = Number, h = Number }
-- round: of its corners
--: Part = { x = Number, y = Number, w = Number, h = Number, round = Number }
--: Margin = { top = Number, right = Number, bottom = Number, left = Number }
-- room_after: how much of w, at the right, only counts for fitting it to the screen: the pointer goes to what is below (device pixels)
-- passes: the pointer goes to what is below all of it
--: Place = { rect = Rect, w = Number, h = Number, anchor = String, gravity = String, dx = Optional(Number), dy = Optional(Number), adjust = Optional(List(String)), grab = Optional(Boolean), translucent = Optional(Boolean), margin = Optional(Margin), room_after = Optional(Number), passes = Optional(Boolean) }
-- is_placed(): whether position() answers the place it was given last; not while the system still has to say where a moved one is
-- x0, y0, x1, y1, in device pixels
--: local Drawn = region.Rect
--: Popup = { w = Number, h = Number, scale = Number, margin = Margin, closed = Boolean, ready = Method({}, { Boolean }), show = Method({ lists.DisplayList, List(Drawn) }, {}), position = Method({}, { Number, Number }), is_placed = Method({}, { Boolean }), open_popup = Method({ Place }, { Optional(Popup), Optional(String) }), move = Method({ Place }, { Boolean }), blur = Method({ List(Part) }, { Boolean }), close = Method({}, {}) }

return {}
