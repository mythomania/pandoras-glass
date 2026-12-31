-- The interface for drawing a list (draw.list), implemented for the processor
-- (draw.cpu_painter) and the graphics card (draw.gpu_painter). Both get the same
-- calls in device pixels, so positions are only calculated in draw.list and
-- draw.shape. This file only has the types.
--
--   on.x0, y0, x1, y1: the clip, in whole pixels; on.w: the width of the target
--   on:clip(x0, y0, x1, y1): sets the clip, within the target
--   on:fill, on:round_rect, on:stroke: as in draw.raster
--   on:mask(image, x, y, color), on:image(px, w, h, x, y, is_opaque): images of glyphs or
--     pictures whose top left corner is at a whole pixel. is_opaque: no pixel of it is transparent
--   on:color(source, color), on:paint(source, paint, by): fills what a source of
--     draw.shape_coverage covers. by: from device pixels to the paint's coordinates
--   on:whole(as, contents): composites a group. Calls contents with a painter, and
--     shows the result where as.source covers it, with opacity `solid`, or
--     blended, within the clip. alone: the group is isolated. open: its content
--     blends with the backdrop although it's clipped. depth: the nesting depth of
--     the group, counting itself
--   on:moving(movable, what, now, rest, x0, y0, x1, y1, contents): draws a movable
--     group. contents(painter, place) draws the visible part of the group as if it
--     were at place. A painter can draw it at a different place, keep the result, and
--     show that transformed. what: identifies the group; equal for equal contents.
--     now: from the group's coordinates to device pixels; rest: its place, or
--     nil while it's moving; x0 to y1: its bounds, in its own coordinates
--   on:bent(bend, is_coarse, contents): draws a distorted group (draw.distortion) within the clip. contents(painter, level) draws one of the bend's levels, whose first pixel is 0, 0 there. is_coarse: one result for two by two pixels is enough
--   on:filtered(plan, x0, y0, x1, y1, contents): draws a filtered group (draw.filter) at these pixels, which are the plan's target. contents(painter) draws the plan's first picture, whose first pixel is 0, 0 there
--   on.is_slow_at_distortion: whether distorting many pixels takes too long for each frame
--   on.is_content_moving, on.is_content_resizing_or_rotating: whether the current content is inside a movable
--     for which this is true (draw.movable_group)
--   on.cover: creates sources (draw.shape_coverage)
local bends = require("draw.distortion")
local covers = require("draw.shape_coverage")
local filters = require("draw.filter")
local memory = require("bind.memory")
local harfbuzz = require("text.harfbuzz")
local movables = require("draw.movable_group")
local outlines = require("text.glyph_rasterizer")
local paints = require("draw.gradients_and_images")

--: local Affine = harfbuzz.Affine
-- by: from the group's coordinates to device pixels. snap: set if boxes are to be aligned to whole pixels:
-- the origin in logical pixels, and the number of device pixels per logical pixel
--: PixelAlignment = { origin_x = Number, origin_y = Number, scale = Number }
--: ContentPlacement = { to_device = Affine, pixel_alignment = Optional(PixelAlignment) }
-- An object that stays the same as long as the contents do.
--: ContentIdentity = { discriminator = "what" }
--: DrawContent = Function({ Painter, ContentPlacement }, {})
--: CompositingOptions = { clip_coverage = Optional(covers.Coverage), opacity = Number, blend_mode = String, is_isolated = Boolean, blends_with_backdrop = Boolean, nesting_depth = Number }
--: Painter = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, width = Number, coverage_factory = covers.CoverageFactory, is_slow_at_distortion = Boolean, is_content_moving = Boolean, is_content_resizing_or_rotating = Boolean,
--:     clip = Method({ Number, Number, Number, Number }, {}),
--:     fill = Method({ Number, Number, Number, Number, Number }, {}),
--:     round_rect = Method({ Number, Number, Number, Number, Number, Optional(Number), Number, Optional(Number) }, {}),
--:     stroke = Method({ List(Number), Number, Number }, {}),
--:     mask = Method({ outlines.Image, Number, Number, Number }, {}),
--:     image = Method({ memory.UInt32s, Number, Number, Number, Number, Optional(Boolean) }, {}),
--:     fill_coverage_with_color = Method({ covers.Coverage, Number }, {}),
--:     fill_coverage_with_paint = Method({ covers.Coverage, paints.Paint, Affine }, {}),
--:     draw_composited_group = Method({ CompositingOptions, Function({ Painter }, {}) }, {}),
--:     draw_distorted_group = Method({ bends.Distortion, Boolean, Function({ Painter, bends.DistortionLevel }, {}) }, {}),
--:     draw_filtered_group = Method({ filters.FilterPlan, Number, Number, Number, Number, Function({ Painter }, {}) }, {}),
--:     draw_movable_group = Method({ movables.MovableTransform, ContentIdentity, Affine, Optional(ContentPlacement), Number, Number, Number, Number, DrawContent }, {}) }

return {}
