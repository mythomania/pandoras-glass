-- A painter (draw.painter) that draws into a surface of draw.raster.
--
--   on_processor(s) -> painter; its clip is the surface's
local distortion = require("draw.distortion")
local filter = require("draw.filter")
local shape_coverage = require("draw.shape_coverage")
local memories = require("bind.memory")
local harfbuzz = require("text.harfbuzz")
local outlines = require("text.glyph_rasterizer")
local painter = require("draw.painter")
local gradients_and_images = require("draw.gradients_and_images")
local raster = require("draw.raster")
local resampled_image = require("draw.resampled_image")

--: local Affine = harfbuzz.Affine
--: local CompositingOptions = painter.CompositingOptions
--: local Painter = painter.Painter

local CpuPainter = {}
CpuPainter.__index = CpuPainter

-- Each surface keeps its own: in a frame each list is drawn once for each rectangle that changed, mostly to draw nothing.
local function get_surface_painter(surface)
	--: is(surface, raster.Surface)
	--: returns(Painter)
	local cached_painter = surface.painter
	if not cached_painter then
		cached_painter = setmetatable({ surface = surface, x0 = surface.x0, y0 = surface.y0, x1 = surface.x1, y1 = surface.y1, width = surface.width, coverage_factory = surface.coverage_factory, is_slow_at_distortion = true, is_content_moving = false, is_content_resizing_or_rotating = false }, CpuPainter)
	end
	cached_painter.x0, cached_painter.y0, cached_painter.x1, cached_painter.y1 = surface.x0, surface.y0, surface.x1, surface.y1
	surface.painter = cached_painter
	return cached_painter
end

function CpuPainter:draw_movable_group(_, _, to_device, placement_at_rest, _, _, _, _, draw_contents)
	--: is(to_device, Affine)
	--: is(placement_at_rest, Optional(painter.ContentPlacement))
	--: is(draw_contents, painter.DrawContent)
	--: returns()
	local placement = placement_at_rest or { to_device = to_device, pixel_alignment = nil }
	--: is(placement, painter.ContentPlacement)
	draw_contents(self, placement)
end

function CpuPainter:clip(x0, y0, x1, y1)
	local surface = self.surface
	raster.set_clip(surface, x0, y0, x1, y1)
	self.x0, self.y0, self.x1, self.y1 = surface.x0, surface.y0, surface.x1, surface.y1
end

function CpuPainter:fill(x, y, w, h, color) raster.fill_rectangle(self.surface, x, y, w, h, color) end

function CpuPainter:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	raster.draw_rounded_rectangle(self.surface, x, y, w, h, r, fill, bw, border)
end

function CpuPainter:stroke(points, t, color)
	--: is(points, List(Number))
	--: returns()
	raster.draw_polyline(self.surface, points, t, color)
end

function CpuPainter:mask(image, x, y, color)
	--: is(image, outlines.Image)
	--: returns()
	if image.alpha then raster.draw_mask(self.surface, image.alpha, image.w, image.h, x, y, color) end
end

function CpuPainter:image(px, w, h, x, y, is_opaque)
	--: is(px, memories.UInt32s)
	--: is(is_opaque, Optional(Boolean))
	--: returns()
	raster.draw_image(self.surface, px, w, h, x, y, is_opaque)
end

function CpuPainter:fill_coverage_with_color(source, color)
	--: is(source, shape_coverage.Coverage)
	--: returns()
	raster.fill_coverage(self.surface, source, self.x0, self.y0, self.x1, self.y1, color, nil)
end

function CpuPainter:fill_coverage_with_paint(source, paint, from_device)
	--: is(source, shape_coverage.Coverage)
	--: is(paint, gradients_and_images.Paint)
	--: is(from_device, Affine)
	--: returns()
	local surface = self.surface
	local region = { x0 = self.x0, y0 = self.y0, x1 = self.x1, y1 = self.y1, left = 0, top = 0, right = surface.width, bottom = surface.height,
		is_content_moving = self.is_content_moving, is_content_resizing_or_rotating = self.is_content_resizing_or_rotating, deferred_render_tasks = surface.deferred_render_tasks }
	--: is(region, resampled_image.PaintRegion)
	local paint_rows = raster.get_paint_renderer(surface):create_rows(paint, from_device, region)
	if paint_rows then raster.fill_coverage(self.surface, source, self.x0, self.y0, self.x1, self.y1, 0, paint_rows) end
end

function CpuPainter:draw_composited_group(options, draw_contents)
	--: is(options, CompositingOptions)
	--: is(draw_contents, Function({ Painter }, {}))
	--: returns()
	local surface, source, opacity = self.surface, options.clip_coverage, options.opacity
	local x0, y0, x1, y1 = self.x0, self.y0, self.x1, self.y1
	if options.blend_mode == "normal" and not options.is_isolated then
		if source or opacity < 1 then
			local backdrop = raster.get_group_surface(surface, options.nesting_depth)
			raster.save_backdrop(surface, backdrop, source, opacity, x0, y0, x1, y1)
			draw_contents(self)
			raster.apply_coverage_since_backdrop(surface, backdrop, source, opacity, x0, y0, x1, y1)
		else
			draw_contents(self)
		end
	else
		local layer = raster.get_group_surface(surface, options.nesting_depth)
		raster.set_clip(layer, x0, y0, x1, y1)
		raster.clear_rectangle(layer, x0, y0, x1, y1)
		layer.deferred_render_tasks = surface.deferred_render_tasks
		local layer_painter = get_surface_painter(layer)
		layer_painter.is_content_moving, layer_painter.is_content_resizing_or_rotating = self.is_content_moving, self.is_content_resizing_or_rotating
		draw_contents(layer_painter)
		layer_painter.is_content_moving, layer_painter.is_content_resizing_or_rotating = false, false
		raster.composite_layer(surface, layer, options.blend_mode, source, opacity, x0, y0, x1, y1)
	end
end

function CpuPainter:draw_distorted_group(distortion_plan, is_coarse, draw_contents)
	--: is(distortion_plan, distortion.Distortion); is(is_coarse, Boolean); is(draw_contents, Function({ Painter, distortion.DistortionLevel }, {}))
	--: returns()
	local surface = self.surface
	for index, level in ipairs(distortion_plan.levels) do
		local level_surface = raster.get_level_surface(surface, level.width, level.height)
		raster.set_clip(level_surface, 0, 0, level.width, level.height)
		raster.clear_rectangle(level_surface, 0, 0, level.width, level.height)
		local level_painter = get_surface_painter(level_surface)
		level_painter.is_content_moving, level_painter.is_content_resizing_or_rotating = self.is_content_moving, self.is_content_resizing_or_rotating
		draw_contents(level_painter, level)
		level_painter.is_content_moving, level_painter.is_content_resizing_or_rotating = false, false
		raster.draw_distorted_level(surface, level_surface, distortion_plan, index, is_coarse and 2 or 1)
	end
end

function CpuPainter:draw_filtered_group(plan, x0, y0, x1, y1, draw_contents)
	--: is(plan, filter.FilterPlan); is(draw_contents, Function({ Painter }, {}))
	--: returns()
	local surface, content_area, passes = self.surface, plan.content_area, plan.passes
	local width, height = content_area.width, content_area.height
	for index = 1, #passes - 1 do
		local pass = passes[index]
		if pass then width, height = math.max(width, pass.output_area.width), math.max(height, pass.output_area.height) end
	end
	-- Two pictures that take turns.
	local source_surface = raster.get_level_surface(surface, width, height)
	raster.set_clip(source_surface, 0, 0, content_area.width, content_area.height)
	raster.clear_rectangle(source_surface, 0, 0, content_area.width, content_area.height)
	local source_painter, source_area = get_surface_painter(source_surface), content_area
	source_painter.is_content_moving, source_painter.is_content_resizing_or_rotating = self.is_content_moving, self.is_content_resizing_or_rotating
	draw_contents(source_painter)
	source_painter.is_content_moving, source_painter.is_content_resizing_or_rotating = false, false
	local other_surface = #passes > 1 and raster.get_level_surface(source_surface, width, height) or source_surface
	for index, pass in ipairs(passes) do
		if index < #passes then
			raster.draw_filter_pass(other_surface, source_surface, source_area, pass)
			source_surface, other_surface, source_area = other_surface, source_surface, pass.output_area
		else raster.draw_last_filter_pass(surface, source_surface, source_area, pass, plan, x0, y0, x1, y1) end
	end
end

--: extends(CpuPainter, Painter)

return get_surface_painter
