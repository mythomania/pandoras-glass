-- The interface of what draws the frames of a surface. wayland.buffers implements it.
--
--   available(w, h) -> whether draw can be called, which requires a buffer of that size that the compositor doesn't use
--   draw(list, changed, w, h, scale, done): list and changed: as in window.window's show. w, h: device pixels. done(buffer, rects) is called when the
--     frame is finished, immediately or in a later poll: the wl_buffer, and the parts that differ from the previous frame
--   begin_later(): from now on, slow work for the CPU (draw.resampled_image's Later) isn't done while drawing, but in go_on
--   go_on(now_ms): does some of it, for a few ms
--   has_later(): whether there is some left
--   is_made(): whether all of it is finished, so that drawing again will show it
--   close(): done isn't called anymore
local lists = require("draw.display_list")
local region = require("draw.region")

--: Done = Function({ Number, List(region.PixelBounds) }, {})
--: Pictures = { available = Method({ Number, Number }, { Boolean }), draw = Method({ lists.DisplayList, List(region.PixelBounds), Number, Number, Number, Done }, {}), close = Method({}, {}),
--:     begin_later = Method({}, {}), go_on = Method({ Function({}, { Number }) }, {}), has_later = Method({}, { Boolean }), is_made = Method({}, { Boolean }) }

return {}
