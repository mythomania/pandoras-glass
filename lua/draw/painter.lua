-- What draws a list (draw.list): the processor (draw.on_processor) or the
-- graphics card (draw.on_card). Both get the same calls in the same device
-- pixels, so where something lies is decided once, in draw.list and
-- draw.shape. Here are only the types.
--
--   on.x0, y0, x1, y1: the clip, in whole pixels; on.w: how many the target
--     has across
--   on:clip(x0, y0, x1, y1): sets it, within the target
--   on:fill, on:round_rect, on:stroke: as draw.raster has them
--   on:mask(image, x, y, color), on:image(px, w, h, x, y): images of glyphs or
--     pictures with their top left at a whole pixel
--   on:color(source, color), on:paint(source, paint, by): what a source of
--     draw.cover covers. by: from device pixels to the paint's coordinates
--   on:whole(as, contents): calls contents with a painter for what is seen as
--     a whole: only as far as as.source covers it, `solid` of it, or
--     blended, within the clip. alone: it blends within itself. depth: in how
--     many groups it is, and itself
--   on.cover: makes sources (draw.cover)
local covers = require("draw.cover")
local memory = require("bind.memory")
local harfbuzz = require("text.harfbuzz")
local outlines = require("text.outline")
local paints = require("draw.paint")

--: local Affine = harfbuzz.Affine
--: As = { source = Optional(covers.Source), solid = Number, blend = String, alone = Boolean, depth = Number }
--: Painter = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, w = Number, cover = covers.Cover,
--:     clip = Method({ Number, Number, Number, Number }, {}),
--:     fill = Method({ Number, Number, Number, Number, Number }, {}),
--:     round_rect = Method({ Number, Number, Number, Number, Number, Optional(Number), Number, Optional(Number) }, {}),
--:     stroke = Method({ List(Number), Number, Number }, {}),
--:     mask = Method({ outlines.Image, Number, Number, Number }, {}),
--:     image = Method({ memory.UInt32s, Number, Number, Number, Number }, {}),
--:     color = Method({ covers.Source, Number }, {}),
--:     paint = Method({ covers.Source, paints.Paint, Affine }, {}),
--:     whole = Method({ As, Function({ Painter }, {}) }, {}) }

return {}
