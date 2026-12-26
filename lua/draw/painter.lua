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
--     blended, within the clip. alone: it blends within itself. open: what
--     is in it blends with what is behind it, though it's cut. depth: in how
--     many groups it is, and itself
--   on:moving(movable, what, now, rest, x0, y0, x1, y1, contents): draws a movable
--     group. contents(painter, place) draws all that is seen of it if it lies at
--     place. A painter can have it drawn at another one, keep that, and show it
--     moved. what: says which group it is; the same contents have the same.
--     now: from the group's coordinates to device pixels; rest: its place, or
--     nil while it's moving; x0 to y1: it's all in there, in its coordinates
--   on.is_going_on, on.is_bending: whether what is drawn now lies in a movable of
--     which this is so (draw.movable)
--   on.cover: makes sources (draw.cover)
local covers = require("draw.cover")
local memory = require("bind.memory")
local harfbuzz = require("text.harfbuzz")
local movables = require("draw.movable")
local outlines = require("text.outline")
local paints = require("draw.paint")

--: local Affine = harfbuzz.Affine
-- by: from its own coordinates to device pixels. snap: how it lies there, if boxes in it are to be
-- fitted to whole pixels: its origin in logical pixels, and how many device pixels one is
--: Snap = { ox = Number, oy = Number, scale = Number }
--: Place = { by = Affine, snap = Optional(Snap) }
-- One that stays as long as the contents do.
--: What = { is = "what" }
--: Contents = Function({ Painter, Place }, {})
--: As = { source = Optional(covers.Source), solid = Number, blend = String, alone = Boolean, open = Boolean, depth = Number }
--: Painter = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, w = Number, cover = covers.Cover, is_going_on = Boolean, is_bending = Boolean,
--:     clip = Method({ Number, Number, Number, Number }, {}),
--:     fill = Method({ Number, Number, Number, Number, Number }, {}),
--:     round_rect = Method({ Number, Number, Number, Number, Number, Optional(Number), Number, Optional(Number) }, {}),
--:     stroke = Method({ List(Number), Number, Number }, {}),
--:     mask = Method({ outlines.Image, Number, Number, Number }, {}),
--:     image = Method({ memory.UInt32s, Number, Number, Number, Number }, {}),
--:     color = Method({ covers.Source, Number }, {}),
--:     paint = Method({ covers.Source, paints.Paint, Affine }, {}),
--:     whole = Method({ As, Function({ Painter }, {}) }, {}),
--:     moving = Method({ movables.Movable, What, Affine, Optional(Place), Number, Number, Number, Number, Contents }, {}) }

return {}
