-- Who makes the pictures of a surface: the processor (wayland.buffers) or the
-- graphics card (wayland.card_pictures). Here are only the types.
--
--   available(w, h) -> whether draw can be called: the compositor hasn't got
--     all buffers of that size
--   draw(list, changed, w, h, scale, done): list and changed as
--     window.window's show has them; w, h: device pixels. done(buffer,
--     rects) is called once the picture is there, at once or in a later
--     poll: the wl_buffer, and what of it is other than the last one
--   close(): done isn't called any more
local lists = require("draw.list")
local region = require("draw.region")

--: Done = Function({ Number, List(region.Rect) }, {})
--: Pictures = { available = Method({ Number, Number }, { Boolean }), draw = Method({ lists.DisplayList, List(region.Rect), Number, Number, Number, Done }, {}), close = Method({}, {}) }

return {}
