-- Surfaces above a window that may reach beyond it, such as menus: window.window's open_popup makes them, and says what is in a Place and what a Popup does.
-- docs/screens.md, "Fingers, and popups", has the reasons.
local raster = require("draw.raster")
local region = require("draw.region")

--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: Margin = { top = Number, right = Number, bottom = Number, left = Number }
--: Place = { rect = Rect, w = Number, h = Number, anchor = String, gravity = String, dx = Optional(Number), dy = Optional(Number), adjust = Optional(List(String)), grab = Optional(Boolean), translucent = Optional(Boolean), margin = Optional(Margin) }
-- x0, y0, x1, y1, in device pixels
--: local Drawn = region.Rect
--: Popup = { w = Number, h = Number, scale = Number, margin = Margin, closed = Boolean, ready = Method({}, { Boolean }), buffer = Method({}, { Optional(raster.Surface) }), present = Method({ List(Drawn) }, {}), position = Method({}, { Number, Number }), open_popup = Method({ Place }, { Optional(Popup), Optional(String) }), move = Method({ Place }, { Boolean }), close = Method({}, {}) }

return {}
