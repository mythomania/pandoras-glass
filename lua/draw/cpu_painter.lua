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
--: local As = painters.As
--: local Painter = painters.Painter

local Processor = {}
Processor.__index = Processor

-- Each surface keeps its own: in a frame each list is drawn once for each rectangle that changed, mostly to draw nothing.
local function new(s)
	--: is(s, raster.Surface)
	--: returns(Painter)
	local on = s.painter
	if not on then
		on = setmetatable({ s = s, x0 = s.x0, y0 = s.y0, x1 = s.x1, y1 = s.y1, w = s.w, cover = s.cover, is_slow = true, is_going_on = false, is_bending = false }, Processor)
	end
	on.x0, on.y0, on.x1, on.y1 = s.x0, s.y0, s.x1, s.y1
	s.painter = on
	return on
end

function Processor:moving(_, _, now, rest, _, _, _, _, contents)
	--: is(now, Affine)
	--: is(rest, Optional(painters.Place))
	--: is(contents, painters.Contents)
	--: returns()
	local place = rest or { by = now, snap = nil }
	--: is(place, painters.Place)
	contents(self, place)
end

function Processor:clip(x0, y0, x1, y1)
	local s = self.s
	raster.clip(s, x0, y0, x1, y1)
	self.x0, self.y0, self.x1, self.y1 = s.x0, s.y0, s.x1, s.y1
end

function Processor:fill(x, y, w, h, color) raster.fill(self.s, x, y, w, h, color) end

function Processor:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	raster.round_rect(self.s, x, y, w, h, r, fill, bw, border)
end

function Processor:stroke(points, t, color)
	--: is(points, List(Number))
	--: returns()
	raster.stroke(self.s, points, t, color)
end

function Processor:mask(image, x, y, color)
	--: is(image, outlines.Image)
	--: returns()
	if image.alpha then raster.mask(self.s, image.alpha, image.w, image.h, x, y, color) end
end

function Processor:image(px, w, h, x, y, is_opaque)
	--: is(px, memory.UInt32s)
	--: is(is_opaque, Optional(Boolean))
	--: returns()
	raster.image(self.s, px, w, h, x, y, is_opaque)
end

function Processor:color(source, color)
	--: is(source, covers.Source)
	--: returns()
	raster.paint(self.s, source, self.x0, self.y0, self.x1, self.y1, color, nil)
end

function Processor:paint(source, paint, by)
	--: is(source, covers.Source)
	--: is(paint, paints.Paint)
	--: is(by, Affine)
	--: returns()
	local s = self.s
	local where = { x0 = self.x0, y0 = self.y0, x1 = self.x1, y1 = self.y1, left = 0, top = 0, right = s.w, bottom = s.h,
		is_going_on = self.is_going_on, is_bending = self.is_bending, later = s.deferred_render_tasks }
	--: is(where, scaled.Where)
	local rows = raster.paints(s):rows(paint, by, where)
	if rows then raster.paint(self.s, source, self.x0, self.y0, self.x1, self.y1, 0, rows) end
end

function Processor:whole(as, contents)
	--: is(as, As)
	--: is(contents, Function({ Painter }, {}))
	--: returns()
	local s, source, solid = self.s, as.source, as.solid
	local x0, y0, x1, y1 = self.x0, self.y0, self.x1, self.y1
	if as.blend == "normal" and not as.alone then
		if source or solid < 1 then
			local before = raster.spare(s, as.depth)
			raster.save_backdrop(s, before, source, solid, x0, y0, x1, y1)
			contents(self)
			raster.lessen(s, before, source, solid, x0, y0, x1, y1)
		else
			contents(self)
		end
	else
		local layer = raster.spare(s, as.depth)
		raster.clip(layer, x0, y0, x1, y1)
		raster.clear(layer, x0, y0, x1, y1)
		layer.deferred_render_tasks = s.deferred_render_tasks
		local on = new(layer)
		on.is_going_on, on.is_bending = self.is_going_on, self.is_bending
		contents(on)
		on.is_going_on, on.is_bending = false, false
		raster.compose(s, layer, as.blend, source, solid, x0, y0, x1, y1)
	end
end

function Processor:bent(bend, is_coarse, contents)
	--: is(bend, bends.Bend); is(is_coarse, Boolean); is(contents, Function({ Painter, bends.Level }, {}))
	--: returns()
	local s = self.s
	for index, level in ipairs(bend.levels) do
		local from = raster.level(s, level.w, level.h)
		raster.clip(from, 0, 0, level.w, level.h)
		raster.clear(from, 0, 0, level.w, level.h)
		local on = new(from)
		on.is_going_on, on.is_bending = self.is_going_on, self.is_bending
		contents(on, level)
		on.is_going_on, on.is_bending = false, false
		raster.bent(s, from, bend, index, is_coarse and 2 or 1)
	end
end

function Processor:filtered(plan, x0, y0, x1, y1, contents)
	--: is(plan, filters.Plan); is(contents, Function({ Painter }, {}))
	--: returns()
	local s, first, passes = self.s, plan.first, plan.passes
	local w, h = first.w, first.h
	for index = 1, #passes - 1 do
		local pass = passes[index]
		if pass then w, h = math.max(w, pass.to.w), math.max(h, pass.to.h) end
	end
	-- Two pictures that take turns.
	local from = raster.level(s, w, h)
	raster.clip(from, 0, 0, first.w, first.h)
	raster.clear(from, 0, 0, first.w, first.h)
	local on, before = new(from), first
	on.is_going_on, on.is_bending = self.is_going_on, self.is_bending
	contents(on)
	on.is_going_on, on.is_bending = false, false
	local other_surface = #passes > 1 and raster.level(from, w, h) or from
	for index, pass in ipairs(passes) do
		if index < #passes then
			raster.draw_filter_pass(other_surface, from, before, pass)
			from, other_surface, before = other_surface, from, pass.to
		else raster.filtered(s, from, before, pass, plan, x0, y0, x1, y1) end
	end
end

--: extends(Processor, Painter)

return new
