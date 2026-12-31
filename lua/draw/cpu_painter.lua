-- A painter (draw.painter) that draws into a surface of draw.raster.
--
--   on_processor(s) -> painter; its clip is the surface's
local bends = require("draw.distortion")
local filters = require("draw.filter")
local covers = require("draw.shape_coverage")
local memory = require("bind.memory")
local harfbuzz = require("text.harfbuzz")
local outlines = require("text.glyph_rasterizer")
local painters = require("draw.painter")
local paints = require("draw.gradients_and_images")
local raster = require("draw.raster")
local scaled = require("draw.resampled_image")

--: local Affine = harfbuzz.Affine
--: local As = painters.CompositingOptions
--: local Painter = painters.Painter

local Processor = {}
Processor.__index = Processor

-- Each surface keeps its own: in a frame each list is drawn once for each rectangle that changed, mostly to draw nothing.
local function new(s)
	--: is(s, raster.Surface)
	--: returns(Painter)
	local on = s.painter
	if not on then
		on = setmetatable({ s = s, x0 = s.x0, y0 = s.y0, x1 = s.x1, y1 = s.y1, width = s.width, cover = s.cover, is_slow_at_distortion = true, is_content_moving = false, is_content_resizing_or_rotating = false }, Processor)
	end
	on.x0, on.y0, on.x1, on.y1 = s.x0, s.y0, s.x1, s.y1
	s.painter = on
	return on
end

function Processor:draw_movable_group(_, _, now, rest, _, _, _, _, contents)
	--: is(now, Affine)
	--: is(rest, Optional(painters.ContentPlacement))
	--: is(contents, painters.DrawContent)
	--: returns()
	local place = rest or { to_device = now, pixel_alignment = nil }
	--: is(place, painters.ContentPlacement)
	contents(self, place)
end

function Processor:clip(x0, y0, x1, y1)
	local s = self.s
	raster.set_clip(s, x0, y0, x1, y1)
	self.x0, self.y0, self.x1, self.y1 = s.x0, s.y0, s.x1, s.y1
end

function Processor:fill(x, y, w, h, color) raster.fill_rectangle(self.s, x, y, w, h, color) end

function Processor:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	raster.draw_rounded_rectangle(self.s, x, y, w, h, r, fill, bw, border)
end

function Processor:stroke(points, t, color)
	--: is(points, List(Number))
	--: returns()
	raster.draw_polyline(self.s, points, t, color)
end

function Processor:mask(image, x, y, color)
	--: is(image, outlines.Image)
	--: returns()
	if image.alpha then raster.draw_mask(self.s, image.alpha, image.w, image.h, x, y, color) end
end

function Processor:image(px, w, h, x, y, is_opaque)
	--: is(px, memory.UInt32s)
	--: is(is_opaque, Optional(Boolean))
	--: returns()
	raster.draw_image(self.s, px, w, h, x, y, is_opaque)
end

function Processor:fill_coverage_with_color(source, color)
	--: is(source, covers.Coverage)
	--: returns()
	raster.fill_coverage(self.s, source, self.x0, self.y0, self.x1, self.y1, color, nil)
end

function Processor:fill_coverage_with_paint(source, paint, by)
	--: is(source, covers.Coverage)
	--: is(paint, paints.Paint)
	--: is(by, Affine)
	--: returns()
	local s = self.s
	local where = { x0 = self.x0, y0 = self.y0, x1 = self.x1, y1 = self.y1, left = 0, top = 0, right = s.width, bottom = s.height,
		is_content_moving = self.is_content_moving, is_content_resizing_or_rotating = self.is_content_resizing_or_rotating, deferred_render_tasks = s.deferred_render_tasks }
	--: is(where, scaled.PaintRegion)
	local rows = raster.paints(s):rows(paint, by, where)
	if rows then raster.fill_coverage(self.s, source, self.x0, self.y0, self.x1, self.y1, 0, rows) end
end

function Processor:draw_composited_group(as, contents)
	--: is(as, As)
	--: is(contents, Function({ Painter }, {}))
	--: returns()
	local s, source, solid = self.s, as.clip_coverage, as.opacity
	local x0, y0, x1, y1 = self.x0, self.y0, self.x1, self.y1
	if as.blend_mode == "normal" and not as.is_isolated then
		if source or solid < 1 then
			local before = raster.get_group_surface(s, as.nesting_depth)
			raster.save_backdrop(s, before, source, solid, x0, y0, x1, y1)
			contents(self)
			raster.apply_coverage_since_backdrop(s, before, source, solid, x0, y0, x1, y1)
		else
			contents(self)
		end
	else
		local layer = raster.get_group_surface(s, as.nesting_depth)
		raster.set_clip(layer, x0, y0, x1, y1)
		raster.clear_rectangle(layer, x0, y0, x1, y1)
		layer.deferred_render_tasks = s.deferred_render_tasks
		local on = new(layer)
		on.is_content_moving, on.is_content_resizing_or_rotating = self.is_content_moving, self.is_content_resizing_or_rotating
		contents(on)
		on.is_content_moving, on.is_content_resizing_or_rotating = false, false
		raster.composite_layer(s, layer, as.blend_mode, source, solid, x0, y0, x1, y1)
	end
end

function Processor:draw_distorted_group(bend, is_coarse, contents)
	--: is(bend, bends.Distortion); is(is_coarse, Boolean); is(contents, Function({ Painter, bends.DistortionLevel }, {}))
	--: returns()
	local s = self.s
	for index, level in ipairs(bend.levels) do
		local from = raster.get_level_surface(s, level.width, level.height)
		raster.set_clip(from, 0, 0, level.width, level.height)
		raster.clear_rectangle(from, 0, 0, level.width, level.height)
		local on = new(from)
		on.is_content_moving, on.is_content_resizing_or_rotating = self.is_content_moving, self.is_content_resizing_or_rotating
		contents(on, level)
		on.is_content_moving, on.is_content_resizing_or_rotating = false, false
		raster.draw_distorted_level(s, from, bend, index, is_coarse and 2 or 1)
	end
end

function Processor:draw_filtered_group(plan, x0, y0, x1, y1, contents)
	--: is(plan, filters.FilterPlan); is(contents, Function({ Painter }, {}))
	--: returns()
	local s, first, passes = self.s, plan.content_area, plan.passes
	local w, h = first.width, first.height
	for index = 1, #passes - 1 do
		local pass = passes[index]
		if pass then w, h = math.max(w, pass.output_area.width), math.max(h, pass.output_area.height) end
	end
	-- Two pictures that take turns.
	local from = raster.get_level_surface(s, w, h)
	raster.set_clip(from, 0, 0, first.width, first.height)
	raster.clear_rectangle(from, 0, 0, first.width, first.height)
	local on, before = new(from), first
	on.is_content_moving, on.is_content_resizing_or_rotating = self.is_content_moving, self.is_content_resizing_or_rotating
	contents(on)
	on.is_content_moving, on.is_content_resizing_or_rotating = false, false
	local other_surface = #passes > 1 and raster.get_level_surface(from, w, h) or from
	for index, pass in ipairs(passes) do
		if index < #passes then
			raster.draw_filter_pass(other_surface, from, before, pass)
			from, other_surface, before = other_surface, from, pass.output_area
		else raster.draw_last_filter_pass(s, from, before, pass, plan, x0, y0, x1, y1) end
	end
end

--: extends(Processor, Painter)

return new
