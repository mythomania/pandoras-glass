-- What makes the pictures of a surface (wayland.buffers). Here are only the types.
--
--   available(w, h) -> whether draw can be called: the compositor hasn't got
--     all buffers of that size
--   draw(list, changed, w, h, scale, done): list and changed as
--     window.window's show has them; w, h: device pixels. done(buffer,
--     rects) is called once the picture is there, at once or in a later
--     poll: the wl_buffer, and what of it is other than the last one
--   begin_later(): from now on, what takes the processor longer (draw.scaled's
--     Later) isn't made while a picture is drawn, but by
--   go_on(now_ms): makes some of it, for a few ms
--   has_later(): whether there's some
--   is_made(): whether all of it is, and is seen once a picture is drawn again
--   close(): done isn't called any more
local lists = require("draw.list")
local region = require("draw.region")

--: Done = Function({ Number, List(region.Rect) }, {})
--: Pictures = { available = Method({ Number, Number }, { Boolean }), draw = Method({ lists.DisplayList, List(region.Rect), Number, Number, Number, Done }, {}), close = Method({}, {}),
--:     begin_later = Method({}, {}), go_on = Method({ Function({}, { Number }) }, {}), has_later = Method({}, { Boolean }), is_made = Method({}, { Boolean }) }

return {}
