-- Display lists: drawing recorded in logical coordinates and replayed onto
-- a surface (draw.raster) at an origin and scale, clipped. A list knows the
-- bounds of everything it draws, so damage can be computed without
-- replaying it, and replaying skips what lies outside the clip.
--
-- Rectangles are x, y, w, h; colors 0xAARRGGBB.
--
-- All that a look can say (docs/screens.md, "What the window draws today") comes from
-- two of its operations: a shape filled with a paint, and a group, another list that
-- is turned, cut, let through or blended as a whole.
local affines = require("draw.affine")
local bends = require("draw.distortion")
local blends = require("draw.blend")
local boxes = require("draw.bounding_box_index")
local fonts = require("text.fonts")
local outlines = require("text.glyph_rasterizer")
local filters = require("draw.filter")
local images = require("text.glyphs")
local layouts = require("text.layout")
local on_processor = require("draw.cpu_painter")
local painters = require("draw.painter")
local pixel_images = require("draw.pixel_image")
local raster = require("draw.raster")
local harfbuzz = require("text.harfbuzz")
local movables = require("draw.movable_group")
local covers = require("draw.shape_coverage")
local paints = require("draw.gradients_and_images")
local shapes = require("draw.shape")

local floor, ceil, min, max, huge = math.floor, math.ceil, math.min, math.max, math.huge
local sin, cos, abs, sqrt = math.sin, math.cos, math.abs, math.sqrt

--: Layout = { size = Number, lines = List(layouts.Line), ink = Method({}, { fonts.Box }) }
--: WithFontSize = { size = Number }
--: extends(layouts.Layout, WithFontSize)
--: Rect = { x = Number, y = Number, width = Number, height = Number }
--: TextColorOverride = { color = Number, recolored_rects = List(Rect) }
--: local Colored = layouts.ColoredRange
--: local Glyphs = images.M
-- Recorded operations, each with its bounds x0, y0, x1, y1.
--: Fill = { discriminator = "fill", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, width = Number, height = Number, color = Number }
--: RoundRect = { discriminator = "round_rect", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, width = Number, height = Number, r = Number, fill = Optional(Number), bw = Number, border = Optional(Number) }
--: Stroke = { discriminator = "stroke", x0 = Number, y0 = Number, x1 = Number, y1 = Number, points = List(Number), t = Number, color = Number }
--: Text = { discriminator = "text", x0 = Number, y0 = Number, x1 = Number, y1 = Number, layout = Layout, x = Number, y = Number, color = Number, color_override = Optional(TextColorOverride), halo = Optional(Halo) }
-- An outline around letters that keeps them readable on any background. wide: its width relative to the text size.
--: Halo = { color = Number, width_em = Number }
-- size: its layout's.
--: TextLine = { discriminator = "line", x0 = Number, y0 = Number, x1 = Number, y1 = Number, size = Number, line = layouts.DrawableLine, x = Number, y = Number, color = Number, color_override = Optional(TextColorOverride), colors = Optional(List(Colored)), halo = Optional(Halo) }
--: Picture = { discriminator = "image", x0 = Number, y0 = Number, x1 = Number, y1 = Number, image = pixel_images.PixelImage, x = Number, y = Number, is_opaque = Boolean }
--: local Affine = harfbuzz.Affine
--: local Painter = painters.Painter
--: Paint = OneOf(Number, paints.Paint)
--: Shape = { discriminator = "shape", x0 = Number, y0 = Number, x1 = Number, y1 = Number, shape = shapes.Shape, paint = Paint }
-- map: nil: identity. movable: x0 and so on are then the bounds that it can't leave.
--: Group = { discriminator = "group", x0 = Number, y0 = Number, x1 = Number, y1 = Number, contents = DisplayListContent, blends = Boolean, is_open = Boolean, x = Number, y = Number, map = Optional(Affine), movable = Optional(movables.MovableTransform), solid = Number, blend = String, clip_shape = Optional(shapes.Shape), what = painters.ContentIdentity }
-- at: as draw.distortion has it, in logical pixels
--: MapToSource = Function({ Number, Number }, { Number, Number })
--: DistortedGroup = { discriminator = "bent", x0 = Number, y0 = Number, x1 = Number, y1 = Number, contents = DisplayListContent, map_to_source = MapToSource, is_moving = Boolean }
-- edge: the content's box, in logical pixels; beyond it, its outermost pixels go on
--: FilteredGroup = { discriminator = "filtered", x0 = Number, y0 = Number, x1 = Number, y1 = Number, contents = DisplayListContent, filter = filters.ImageFilter, content_rect = Rect }
--: DrawingOperation = OneOf(Fill, RoundRect, Stroke, Text, TextLine, Picture, Shape, Group, DistortedGroup, FilteredGroup)
--: extends(Fill, boxes.BoundingBox); extends(RoundRect, boxes.BoundingBox); extends(Stroke, boxes.BoundingBox); extends(Text, boxes.BoundingBox); extends(TextLine, boxes.BoundingBox); extends(Picture, boxes.BoundingBox); extends(Shape, boxes.BoundingBox); extends(Group, boxes.BoundingBox); extends(DistortedGroup, boxes.BoundingBox); extends(FilteredGroup, boxes.BoundingBox)
-- The content of a list, shared by all lists that contain it. is_closed: nothing can be added. what: identity for painters that cache its rendering. tree: over the operations, once there
-- are many. has_opaque: it or a list in it has an image that is known to be opaque.
--: DisplayListContent = { ops = List(DrawingOperation), x0 = Number, y0 = Number, x1 = Number, y1 = Number, is_closed = Boolean, what = painters.ContentIdentity, tree = Optional(boxes.BoundingBoxIndex), has_opaque = Boolean }
-- The properties of a group besides its list. map: { a, b, c, d, e, f }, as in CSS's matrix().
--: GroupOptions = { translation_xy = Optional(List(Number)), clip_rect = Optional(Rect), map = Optional(List(Number)), movable = Optional(movables.MovableTransform), opacity = Optional(Number), blend_mode = Optional(String), clip_shape = Optional(shapes.Shape) }

local M = {}

-- The glyph images as pictures.
local pictures = weak_map()
--: is(pictures, Map(outlines.Image, pixel_images.PixelImage))

-- Bounds for unlimited content, larger than any screen.
local FAR = 1e7
-- From so many device pixels on, a distorted group that is moving is drawn at half resolution by painters that are slow at it.
local LARGE = 400 * 400
-- The number of operations from which a list gets a tree.
local MANY = 48

local function nothing()
	--: returns(DisplayListContent)
	local ops = {}
	--: is(ops, List(DrawingOperation))
	return { ops = ops, x0 = huge, y0 = huge, x1 = -huge, y1 = -huge, is_closed = false, what = { discriminator = "what" }, tree = nil, has_opaque = false }
end

local DisplayList = {}
DisplayList.__index = DisplayList

function M.new()
	local contents = nothing()
	return setmetatable({ contents = contents, ops = contents.ops, x0 = huge, y0 = huge, x1 = -huge, y1 = -huge, blends = false }, DisplayList)
end

-- The two ends of a gradient at an angle (clockwise, 0 upward) through a box, as CSS
-- has them for linear-gradient: x0, y0, x1, y1.
function M.calculate_css_gradient_line(x, y, w, h, angle)
	local s, c = sin(angle), cos(angle)
	local half = (abs(w * s) + abs(h * c)) / 2
	return x + w / 2 - s * half, y + h / 2 + c * half, x + w / 2 + s * half, y + h / 2 - c * half
end

M.inset = shapes.inset_box

-- A group's map that turns by angle (clockwise) and scales around the point x, y.
function M.create_rotation_scale_affine(x, y, angle, across, down)
	local s, c = sin(angle), cos(angle)
	local a, b, e, d = c * across, s * across, -s * down, c * down
	return { a, b, e, d, x - a * x - e * y, y - b * x - d * y }
end

-- Returns a new state; the one passed in isn't changed.
function DisplayList:clear()
	local contents = nothing()
	self.contents, self.ops, self.x0, self.y0, self.x1, self.y1, self.blends = contents, contents.ops, huge, huge, -huge, -huge, false
end

local function close(self)
	--: is(self, DisplayList)
	--: returns(DisplayListContent)
	local own = self.contents
	if not own.is_closed then own.is_closed, own.x0, own.y0, own.x1, own.y1 = true, self.x0, self.y0, self.x1, self.y1 end
	return own
end

local function add(self, op)
	--: is(self, DisplayList)
	--: is(op, DrawingOperation)
	--: returns()
	if self.contents.is_closed then error("a list that was drawn or is in another one can't be added to", 0) end
	self.ops[#self.ops + 1] = op
	self.x0, self.y0 = min(self.x0, op.x0), min(self.y0, op.y0)
	self.x1, self.y1 = max(self.x1, op.x1), max(self.y1, op.y1)
end

-- Records ---------------------------------------------------------------

function DisplayList:fill(x, y, w, h, color)
	if w <= 0 or h <= 0 then return end
	add(self, { discriminator = "fill", x0 = x, y0 = y, x1 = x + w, y1 = y + h, x = x, y = y, width = w, height = h, color = color })
end

-- Corner radius r; fill or border may be nil; border width bw.
function DisplayList:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(bw, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	if w <= 0 or h <= 0 then return end
	add(self, { discriminator = "round_rect", x0 = x, y0 = y, x1 = x + w, y1 = y + h, x = x, y = y, width = w, height = h,
		r = r, fill = fill, bw = bw or 0, border = border })
end

-- A polyline of width t through { x1, y1, x2, y2, ... }.
function DisplayList:stroke(points, t, color)
	--: is(points, List(Number))
	--: returns()
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	for i, v in ipairs(points) do
		if i % 2 == 1 then
			x0, x1 = min(x0, v), max(x1, v)
		else
			y0, y1 = min(y0, v), max(y1, v)
		end
	end
	if x0 > x1 then return end
	add(self, { discriminator = "stroke", x0 = x0 - t / 2, y0 = y0 - t / 2, x1 = x1 + t / 2, y1 = y1 + t / 2,
		points = points, t = t, color = color })
end

-- The maximum extent of a halo in logical pixels. At small scales it's drawn wider than its nominal width.
local function beyond(halo, size)
	--: is(halo, Optional(Halo)); is(size, Number)
	--: returns(Number)
	return halo and halo.width_em * size * 1.5 + 2 or 0
end

-- A text layout (text.layout) with its top-left at (x, y). over (or nil):
-- { color, rects = { { x, y, w, h }, ... } in the layout's coordinates, as
-- its selection_rects gives them }: the text within them is drawn in that color,
-- for selections. halo (or nil): not drawn while the text is rotated or skewed.
function DisplayList:text(layout, x, y, color, over, halo)
	--: is(layout, Layout)
	--: is(over, Optional(TextColorOverride))
	--: is(halo, Optional(Halo))
	--: returns()
	local ink, more = layout:ink(), beyond(halo, layout.size)
	if ink.x0 > ink.x1 then return end
	add(self, { discriminator = "text", x0 = x + ink.x0 - more, y0 = y + ink.y0 - more, x1 = x + ink.x1 + more, y1 = y + ink.y1 + more,
		layout = layout, x = x, y = y, color = color, color_override = over, halo = halo })
end

-- One line of a text layout with its origin (line.x, line.top in the
-- layout) at (x, y); over as for text, its rectangles relative to (x, y).
-- colors: non-overlapping ranges with other colors, in text order. A glyph
-- has the color at the start of its cluster. over takes precedence.
function DisplayList:text_line(layout, line, x, y, color, over, colors, halo)
	--: is(layout, WithFontSize)
	--: is(line, layouts.DrawableLine)
	--: is(over, Optional(TextColorOverride))
	--: is(colors, Optional(List(Colored)))
	--: is(halo, Optional(Halo))
	--: returns()
	local ink, more = layouts.line_ink(line, layout.size), beyond(halo, layout.size)
	if ink.x0 > ink.x1 then return end
	add(self, { discriminator = "line", x0 = x + ink.x0 - more, y0 = y + ink.y0 - more, x1 = x + ink.x1 + more, y1 = y + ink.y1 + more,
		size = layout.size, line = line, x = x, y = y, color = color, color_override = over, colors = colors, halo = halo })
end

-- An image { px, w, h } of premultiplied pixels drawn one image pixel per
-- device pixel, top-left at (x, y); w and h are its logical size at scale. is_opaque: none of its pixels is transparent, which makes
-- drawing it faster.
function DisplayList:image(img, x, y, w, h, is_opaque)
	--: is(img, pixel_images.PixelImage)
	--: is(is_opaque, Optional(Boolean))
	--: returns()
	add(self, { discriminator = "image", x0 = x, y0 = y, x1 = x + w, y1 = y + h, image = img, x = x, y = y, is_opaque = is_opaque or false })
	if is_opaque then self.contents.has_opaque = true end
end

-- A shape (draw.shape) filled with a color or a paint (draw.gradients_and_images).
function DisplayList:shape(shape, paint)
	--: is(shape, shapes.Shape)
	--: is(paint, Paint)
	--: returns()
	local x0, y0, x1, y1 = shapes.calculate_bounds(shape)
	if x0 >= x1 or y0 >= y1 then return end
	add(self, { discriminator = "shape", x0 = x0, y0 = y0, x1 = x1, y1 = y1, shape = shape, paint = paint })
end

-- Draws a list as a whole:
--   at      { x, y }: at this origin. Unlike with a map, its boxes are still
--           rounded to whole pixels
--   within  { x, y, w, h }: clips to this box
--   map     a transformation { a, b, c, d, e, f }: x to a x + c y + e and
--           y to b x + d y + f
--   movable a transformation that can change (draw.movable_group); whoever displays the
--           list must be notified. An enclosing group limits how far it moves
--   cut     clips to a shape, before all of the above
--   solid   opacity, from 0 to 1
--   blend   as CSS's mix-blend-mode: "multiply",
--           "screen", "overlay", "darken", "lighten", "color_dodge",
--           "color_burn", "hard_light", "soft_light", "difference",
--           "exclusion", "hue", "saturation", "color" or "luminosity"
-- Blending inside a group only affects the content of that group, unless the
-- group has nothing but at and within. A list can be drawn by itself and be in
-- several groups, but nothing can be added to it afterwards.
function DisplayList:group(list, as)
	--: is(list, DisplayList)
	--: is(as, GroupOptions)
	--: returns()
	local within, at, movable = as.clip_rect, as.translation_xy, as.movable
	local solid, blend, cut, m = min(1, as.opacity or 1), as.blend_mode or "normal", as.clip_shape, as.map
	local is_open = not (cut or m or movable) and solid >= 1 and blend == "normal"
	if within then
		if cut then error("a group has a cut or a box to be within", 0) end
		local box = { x = within.x, y = within.y, width = within.width, height = within.height }
		--: is(box, shapes.Shape)
		cut = box
	end
	if blend ~= "normal" and not blends.separable_functions_by_mode[blend] and not blends.non_separable_functions_by_mode[blend] then
		error(("there is no blending %q"):format(blend), 0)
	end
	local x0, y0, x1, y1 = list.x0, list.y0, list.x1, list.y1
	if cut then
		local a, b, c, d = shapes.calculate_bounds(cut)
		x0, y0, x1, y1 = max(x0, a), max(y0, b), min(x1, c), min(y1, d)
	end
	if solid <= 0 or x0 >= x1 or y0 >= y1 then return end
	local map = nil
	if m then
		local a, b, c, d, e, f = m[1], m[2], m[3], m[4], m[5], m[6]
		if not (a and b and c and d and e and f) then error("a map has six numbers", 0) end
		map = { a = a, b = b, c = c, d = d, e = e, f = f }
		--: is(map, Affine)
		x0, y0, x1, y1 = affines.transform_bounds(map, x0, y0, x1, y1)
	end
	if m and movable then error("a group has a map or a movable", 0) end
	if movable then x0, y0, x1, y1 = -FAR, -FAR, FAR, FAR end
	local x, y = at and at[1] or 0, at and at[2] or 0
	if blend ~= "normal" or is_open and list.blends then self.blends = true end
	add(self, { discriminator = "group", x0 = x0 + x, y0 = y0 + y, x1 = x1 + x, y1 = y1 + y, contents = close(list), blends = list.blends, is_open = is_open, x = x, y = y, map = map,
		movable = movable, solid = solid, blend = blend, clip_shape = cut, what = (cut or solid < 1) and { discriminator = "what" } or list.contents.what })
	if list.contents.has_opaque then self.contents.has_opaque = true end
end

-- Draws a list distorted, within a box. at(x, y) -> u, v: the point of the list that is shown at x, y (draw.distortion). is_moving: it changes with each frame, so it may be less sharp
function DisplayList:distorted_group(list, box, at, is_moving)
	--: is(list, DisplayList); is(box, Rect); is(at, MapToSource); is(is_moving, Boolean)
	--: returns()
	if box.width <= 0 or box.height <= 0 or list.x0 >= list.x1 or list.y0 >= list.y1 then return end
	add(self, { discriminator = "bent", x0 = box.x, y0 = box.y, x1 = box.x + box.width, y1 = box.y + box.height, contents = close(list), map_to_source = at, is_moving = is_moving })
end

-- Draws what a list shows in a box, blurred or with other colors (draw.filter). edge: the box of the list's content, beyond which its outermost pixels go on.
function DisplayList:filtered_group(list, box, how, edge)
	--: is(list, DisplayList); is(box, Rect); is(how, filters.ImageFilter); is(edge, Rect)
	--: returns()
	if box.width <= 0 or box.height <= 0 or list.x0 >= list.x1 or list.y0 >= list.y1 then return end
	add(self, { discriminator = "filtered", x0 = box.x, y0 = box.y, x1 = box.x + box.width, y1 = box.y + box.height, contents = close(list), filter = how, content_rect = edge })
end

-- Device pixels that what is drawn within a logical box at origin (ox, oy)
-- and scale stays within, a pixel being allowed for antialiasing and
-- rounding.
local function device_box(x0, y0, x1, y1, ox, oy, scale)
	return floor((ox + x0) * scale) - 1, floor((oy + y0) * scale) - 1,
		ceil((ox + x1) * scale) + 1, ceil((oy + y1) * scale) + 1
end

-- Device pixel bounds of everything drawn at logical origin (ox, oy) and
-- scale: x0, y0, x1, y1, or nil when nothing is.
function DisplayList:get_device_bounds(ox, oy, scale)
	if #self.ops == 0 then return nil end
	return device_box(self.x0, self.y0, self.x1, self.y1, ox, oy, scale)
end

-- Replay ----------------------------------------------------------------

local function round(v) return floor(v + 0.5) end

-- The device pixels x0, y0, x1, y1 of a logical rectangle.
local function device_rect(x, y, w, h, scale)
	return round(x * scale), round(y * scale), round((x + w) * scale), round((y + h) * scale)
end

local function color_at(colors, cp)
	--: is(colors, List(Colored))
	--: is(cp, Number)
	--: returns(Optional(Number))
	local from, to = 1, #colors
	while from <= to do
		local middle = floor((from + to) / 2)
		local colored_range = colors[middle]
		if not colored_range then return nil end
		if cp < colored_range.first_code_point_index then to = middle - 1 elseif cp > colored_range.last_code_point_index then from = middle + 1 else return colored_range.color end
	end
	return nil
end

-- The glyphs of a layout line at px pixels per em, with its origin at logical
-- (x, y). far: nil, or the halo's width in device pixels, to draw the halo instead.
local function draw_line(on, glyphs, line, px, x, y, scale, usual, colors, far)
	--: is(on, Painter)
	--: is(glyphs, Glyphs)
	--: is(line, layouts.DrawableLine)
	--: is(usual, Number)
	--: is(colors, Optional(List(Colored)))
	--: is(far, Optional(Number))
	--: returns()
	local ink, more = layouts.line_ink(line, px / scale), far and far * 1.5 + 2 or 0
	if (y + ink.y0) * scale - 1 - more >= on.y1 or (y + ink.y1) * scale + 1 + more <= on.y0 then return end
	local by = round((y + line.ascent) * scale)
	for _, run in ipairs(line.glyph_runs) do
		local pen, unit = run.x, px / run.face.units
		for _, g in ipairs(run.glyphs) do
			local box, shift = layouts.glyph_ink(run.face, g.gid), g.shift
			local at = (x + (shift and pen + shift.x or pen)) * scale
			-- Two pixels more than the outline for the image's own margins.
			if at + box.x0 * unit - 2 - more < on.x1 and at + box.x1 * unit + 2 + more > on.x0 then
				local color = colors and color_at(colors, run.base + g.cp) or usual
				local m, whole = glyphs.get_glyph_image(run.face, g.gid, px, at, color)
				if far then m = glyphs.get_halo_mask(m, far) end
				local left, top = whole + m.left, by + (shift and round(shift.y * scale) or 0) - m.top
				if m.px then
					on:image(m.px, m.w, m.h, left, top)
				elseif m.alpha then
					on:mask(m, left, top, color)
				end
			end
			pen = pen + g.adv
		end
	end
end

-- Draws one line of a layout at (x, y), or all of them.
-- wide: nil, or the halo's width, to draw the halo instead of the letters.
local function draw_lines(on, glyphs, op, x, y, scale, color, is_over, width)
	--: is(on, Painter)
	--: is(glyphs, Glyphs)
	--: is(op, OneOf(Text, TextLine))
	--: is(width, Optional(Number))
	--: returns()
	if op.discriminator == "line" then
		draw_line(on, glyphs, op.line, op.size * scale, x, y, scale, color, not is_over and op.colors or nil, width and width * op.size * scale)
		return
	end
	local layout = op.layout
	for _, line in ipairs(layout.lines) do
		draw_line(on, glyphs, line, layout.size * scale, x + line.x, y + line.top, scale, color, nil, width and width * layout.size * scale)
	end
end

-- Draws the text, and then again in over.color clipped to each of over's rectangles, within the current clip.
local function draw_text(on, glyphs, op, ox, oy, scale)
	--: is(on, Painter)
	--: is(glyphs, Glyphs)
	--: is(op, OneOf(Text, TextLine))
	--: returns()
	local over, halo = op.color_override, op.halo
	-- All halos first, as they would cover neighboring letters.
	if halo then draw_lines(on, glyphs, op, ox, oy, scale, halo.color, true, halo.width_em) end
	draw_lines(on, glyphs, op, ox, oy, scale, op.color, false)
	if not over then return end
	local a, b, c, d = on.x0, on.y0, on.x1, on.y1
	for _, r in ipairs(over.recolored_rects) do
		local x0, y0, x1, y1 = device_rect(ox + r.x, oy + r.y, r.width, r.height, scale)
		on:clip(max(a, x0), max(b, y0), min(c, x1), min(d, y1))
		if on.x0 < on.x1 and on.y0 < on.y1 then draw_lines(on, glyphs, op, ox, oy, scale, over.color, true) end
	end
	on:clip(a, b, c, d)
end

-- The box in device pixels of what is within x0, y0, x1, y1 in list coordinates, drawn at place.
local function box_at(place, x0, y0, x1, y1)
	--: is(place, painters.ContentPlacement)
	--: returns(Number, Number, Number, Number)
	local a, b, c, d = affines.transform_bounds(place.to_device, x0, y0, x1, y1)
	return floor(a) - 1, floor(b) - 1, ceil(c) + 1, ceil(d) + 1
end

-- Draws the glyphs of a transformed line whose origin is at (x, y): outlines are rasterized
-- under the transformation, and colored glyphs are transformed as pictures.
local function draw_bent_line(on, glyphs, line, size, x, y, place, usual, colors)
	--: is(on, Painter)
	--: is(glyphs, Glyphs)
	--: is(line, layouts.DrawableLine)
	--: is(place, painters.ContentPlacement)
	--: is(usual, Number)
	--: is(colors, Optional(List(Colored)))
	--: returns()
	local by = place.to_device
	local k, base = sqrt(abs(by.a * by.d - by.b * by.c)), y + line.ascent
	if k == 0 then return end
	for _, run in ipairs(line.glyph_runs) do
		local face, pen, unit = run.face, x + run.x, size / run.face.units
		for _, g in ipairs(run.glyphs) do
			local box, shift = layouts.glyph_ink(face, g.gid), g.shift
			local at, down = shift and pen + shift.x or pen, shift and base + shift.y or base
			local x0, y0, x1, y1 = box_at(place, at + box.x0 * unit, down - box.y1 * unit, at + box.x1 * unit, down - box.y0 * unit)
			if x0 < on.x1 and x1 > on.x0 and y0 < on.y1 and y1 > on.y0 then
				local color = colors and color_at(colors, run.base + g.cp) or usual
				if face.color and face.font:color_kind(g.gid) then
					local m = glyphs.get_glyph_image(face, g.gid, size * k, 0, color)
					if m.px and m.w > 0 and m.h > 0 then
						local image = pictures[m]
						if not image then
							local new = { pixels = m.px, width = m.w, height = m.h }
							--: is(new, pixel_images.PixelImage)
							image = new
							pictures[m] = new
						end
						local left, top, w, h = at + m.left / k, down - m.top / k, m.w / k, m.h / k
						shapes.draw_shape(on, { x = left, y = top, width = w, height = h }, { discriminator = "picture", image = image, x = left, y = top, width = w, height = h }, place)
					end
				else
					local contours = face.font:outline(g.gid)
					if contours and #contours > 0 then
						local source = shapes.create_outline_coverage(on, contours, affines.multiply(by, { a = unit, b = 0, c = 0, d = -unit, e = at, f = down }),
							box.x0, box.y0, box.x1, box.y1)
						on:fill_coverage_with_color(source, color)
					end
				end
			end
			pen = pen + g.adv
		end
	end
end

local draw = {}

-- Whether nothing of a source lies in the part that is drawn. false: it may.
local function misses(source, on)
	--: is(source, covers.Coverage)
	--: is(on, Painter)
	--: returns(Boolean)
	local is = source.shape_parameters
	if is.discriminator == "hole" then return misses(is.source, on) end
	return is.bounds.x0 >= on.x1 or is.bounds.x1 <= on.x0 or is.bounds.y0 >= on.y1 or is.bounds.y1 <= on.y0
end

-- Calls contents with a surface whose result is composited with cut, opacity `solid` and blending,
-- within the device box x0, y0, x1, y1. blends: the content blends within itself; is_open: or with the background.
local function draw_whole(on, x0, y0, x1, y1, place, cut, solid, blend, blends, is_open, depth, contents)
	--: is(on, Painter)
	--: is(place, painters.ContentPlacement)
	--: is(cut, Optional(shapes.Shape))
	--: is(blends, Boolean)
	--: is(is_open, Boolean)
	--: is(contents, Function({ Painter }, {}))
	--: returns()
	local a, b, c, d = on.x0, on.y0, on.x1, on.y1
	x0, y0, x1, y1 = max(a, x0), max(b, y0), min(c, x1), min(d, y1)
	if x0 >= x1 or y0 >= y1 then return end
	on:clip(x0, y0, x1, y1)
	local source = nil
	if cut then source = shapes.create_shape_coverage(on, cut, place) end
	local is = source and source.shape_parameters
	if is and is.discriminator == "hole" then
		-- A hole that is elsewhere leaves nothing out. Windows have several, such as those for the controls around them.
		if misses(is.hole, on) then source = is.source end
	else
		-- Without a hole.
	end
	if source and source.shape_parameters.discriminator == "box" then
		-- A cut of whole pixels without round corners is a clip.
		local r, at = source.shape_parameters.corner_radii, source.shape_parameters.bounds
		if r.top_left_x + r.top_right_x + r.bottom_right_x + r.bottom_left_x == 0 and at.x0 % 1 == 0 and at.y0 % 1 == 0 and at.x1 % 1 == 0 and at.y1 % 1 == 0 then
			on:clip(max(x0, at.x0), max(y0, at.y0), min(x1, at.x1), min(y1, at.y1))
			source, cut = nil, nil
		end
	end
	if on.x0 >= on.x1 or on.y0 >= on.y1 then
		-- Nothing is visible.
	elseif not source and not cut and solid >= 1 and blend == "normal" and (is_open or not blends) then
		contents(on)
	elseif source or not cut then
		on:draw_composited_group({ clip_coverage = source, opacity = solid, blend_mode = blend, is_isolated = blends and not is_open, blends_with_backdrop = blends and is_open, nesting_depth = depth }, contents)
	end
	on:clip(a, b, c, d)
end

-- place, with its origin moved to x, y.
local function moved(place, x, y)
	--: is(place, painters.ContentPlacement)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(painters.ContentPlacement)
	local snap = place.pixel_alignment
	if snap then return shapes.create_aligned_placement(snap.origin_x + x, snap.origin_y + y, snap.scale) end
	return { to_device = affines.multiply(place.to_device, { a = 1, b = 0, c = 0, d = 1, e = x, f = y }), pixel_alignment = nil }
end

-- The current place of a movable. While it's only moved and zoomed, it's rendered at that scale instead of transformed.
local function put(place, movable)
	--: is(place, painters.ContentPlacement)
	--: is(movable, movables.MovableTransform)
	--: returns(painters.ContentPlacement)
	local map, snap = movable.affine, place.pixel_alignment
	if snap and not movable.is_moving and map.b == 0 and map.c == 0 and map.a == map.d and map.a > 0 then
		return shapes.create_aligned_placement((snap.origin_x + map.e) / map.a, (snap.origin_y + map.f) / map.a, snap.scale * map.a)
	end
	return { to_device = affines.multiply(place.to_device, map), pixel_alignment = nil }
end

local function draw_group(on, op, place, glyphs, depth)
	--: is(on, Painter)
	--: is(op, Group)
	--: is(place, painters.ContentPlacement)
	--: is(glyphs, Glyphs)
	--: returns()
	local x0, y0, x1, y1 = box_at(place, op.x0, op.y0, op.x1, op.y1)
	local inner, map, movable, own = place, op.map, op.movable, op.contents
	if op.x ~= 0 or op.y ~= 0 then inner = moved(inner, op.x, op.y) end
	if map then inner = { to_device = affines.multiply(inner.to_device, map), pixel_alignment = nil } end
	if movable then
		local function contents(on, at)
			--: is(on, Painter)
			--: is(at, painters.ContentPlacement)
			local a, b, c, d = box_at(at, own.x0, own.y0, own.x1, own.y1)
			local was_moving, was_resizing_or_rotating = on.is_content_moving, on.is_content_resizing_or_rotating
			on.is_content_moving, on.is_content_resizing_or_rotating = was_moving or movable.is_moving, was_resizing_or_rotating or movable.is_resizing_or_rotating
			draw_whole(on, a, b, c, d, at, op.clip_shape, op.solid, op.blend, op.blends, op.is_open, depth, function(on)
				--: is(on, Painter)
				draw.contents(on, own, at, glyphs, depth + 1)
			end)
			on.is_content_moving, on.is_content_resizing_or_rotating = was_moving, was_resizing_or_rotating
		end
		--: is(contents, painters.DrawContent)
		local at = put(inner, movable)
		-- A blended result depends on its background, so it can't be cached.
		if op.blend ~= "normal" then return contents(on, at) end
		on:draw_movable_group(movable, op.what, affines.multiply(inner.to_device, movable.affine), not movable.is_moving and at or nil, own.x0, own.y0, own.x1, own.y1, contents)
		return
	end
	draw_whole(on, x0, y0, x1, y1, inner, op.clip_shape, op.solid, op.blend, op.blends, op.is_open, depth, function(on)
		--: is(on, Painter)
		draw.contents(on, own, inner, glyphs, depth + 1)
	end)
end

local function draw_distorted(on, op, place, glyphs, depth)
	--: is(on, Painter)
	--: is(op, DistortedGroup)
	--: is(place, painters.ContentPlacement)
	--: is(glyphs, Glyphs)
	--: returns()
	local own, by, snap, back = op.contents, place.to_device, place.pixel_alignment, affines.invert(place.to_device)
	if not back then return end
	local x0, y0, x1, y1 = box_at(place, op.x0, op.y0, op.x1, op.y1)
	local a, b, c, d = box_at(place, own.x0, own.y0, own.x1, own.y1)
	local is_coarse = op.is_moving and on.is_slow_at_distortion and (x1 - x0) * (y1 - y0) > LARGE
	local bend = bends(function(x, y)
		local u, v = op.map_to_source(back.a * x + back.c * y + back.e, back.b * x + back.d * y + back.f)
		return by.a * u + by.c * v + by.e, by.b * u + by.d * v + by.f
	end, { x0 = a, y0 = b, x1 = c, y1 = d }, max(x0, on.x0), max(y0, on.y0), min(x1, on.x1), min(y1, on.y1), is_coarse)
	if not bend then return end
	on:draw_distorted_group(bend, is_coarse, function(on, level)
		--: is(on, Painter); is(level, bends.DistortionLevel)
		local large, there = level.scale, nil --: is(there, Optional(painters.ContentPlacement))
		if snap then there = shapes.create_aligned_placement(snap.origin_x - level.x / (snap.scale * large), snap.origin_y - level.y / (snap.scale * large), snap.scale * large) end
		local was_moving, was_resizing_or_rotating = on.is_content_moving, on.is_content_resizing_or_rotating
		on.is_content_moving, on.is_content_resizing_or_rotating = was_moving or op.is_moving, was_resizing_or_rotating or op.is_moving
		draw.contents(on, own, there or { to_device = affines.multiply({ a = large, b = 0, c = 0, d = large, e = -level.x, f = -level.y }, by), pixel_alignment = nil }, glyphs, depth + 1)
		on.is_content_moving, on.is_content_resizing_or_rotating = was_moving, was_resizing_or_rotating
	end)
end

-- Turned content is filtered like any other, but skewed content only approximately.
local function draw_filtered(on, op, place, glyphs, depth)
	--: is(on, Painter)
	--: is(op, FilteredGroup)
	--: is(place, painters.ContentPlacement)
	--: is(glyphs, Glyphs)
	--: returns()
	local own, by, snap, edge = op.contents, place.to_device, place.pixel_alignment, op.content_rect
	-- Without the pixel that box_at allows on each side: a row that isn't in the box would be seen as a line.
	local a, b, c, d = affines.transform_bounds(by, op.x0, op.y0, op.x1, op.y1)
	local left, top = round(a), round(b)
	local x0, y0, x1, y1 = max(left, on.x0), max(top, on.y0), min(round(c), on.x1), min(round(d), on.y1)
	if x0 >= x1 or y0 >= y1 then return end
	local e, f, g, h = affines.transform_bounds(by, edge.x, edge.y, edge.x + edge.width, edge.y + edge.height)
	local plan = filters.create_filter_plan(op.filter, sqrt(abs(by.a * by.d - by.b * by.c)), x0, y0, x1, y1, { x0 = e, y0 = f, x1 = g, y1 = h }, left, top)
	on:draw_filtered_group(plan, x0, y0, x1, y1, function(on)
		--: is(on, Painter)
		local large, first = plan.content_scale, plan.content_area
		local there = { to_device = affines.multiply({ a = large, b = 0, c = 0, d = large, e = -first.x, f = -first.y }, by), pixel_alignment = nil } --: is(there, painters.ContentPlacement)
		if snap then there = shapes.create_aligned_placement(snap.origin_x - first.x / (snap.scale * large), snap.origin_y - first.y / (snap.scale * large), snap.scale * large) end
		draw.contents(on, own, there, glyphs, depth + 1)
	end)
end

-- draw_op for places that aren't just an origin and a scale.
local function draw_bent(on, op, place, glyphs, depth)
	--: is(on, Painter)
	--: is(op, DrawingOperation)
	--: is(place, painters.ContentPlacement)
	--: is(glyphs, Glyphs)
	--: returns()
	local by = place.to_device
	if op.discriminator == "fill" then
		shapes.draw_shape(on, { x = op.x, y = op.y, width = op.width, height = op.height }, op.color, place)
	elseif op.discriminator == "round_rect" then
		local r, bw, border, fill = max(0, min(op.r, op.width / 2, op.height / 2)), op.bw, op.border, op.fill
		if not border then bw = 0 end
		if fill then
			shapes.draw_shape(on, { x = op.x + bw, y = op.y + bw, width = op.width - 2 * bw, height = op.height - 2 * bw, corner_radius = max(0, r - bw) }, fill, place)
		end
		if border and bw > 0 then shapes.draw_shape(on, { x = op.x, y = op.y, width = op.width, height = op.height, corner_radius = r, border = bw }, border, place) end
	elseif op.discriminator == "stroke" then
		local device, p = {}, op.points
		for i = 1, #p - 1, 2 do
			local x, y = p[i] or 0, p[i + 1] or 0
			device[i], device[i + 1] = by.a * x + by.c * y + by.e, by.b * x + by.d * y + by.f
		end
		-- The line width stays uniform, also when skewed.
		on:stroke(device, op.t * sqrt(abs(by.a * by.d - by.b * by.c)), op.color)
	elseif op.discriminator == "text" or op.discriminator == "line" then
		if by.b == 0 and by.c == 0 and by.a == by.d and by.a > 0 then
			-- For pure scaling, it's rendered at the new scale.
			draw_text(on, glyphs, op, op.x + by.e / by.a, op.y + by.f / by.a, by.a)
			return
		end
		local function lines(on, color, is_over)
			--: is(on, Painter)
			--: is(is_over, Boolean)
			--: returns()
			if op.discriminator == "line" then
				draw_bent_line(on, glyphs, op.line, op.size, op.x, op.y, place, color, not is_over and op.colors or nil)
			else
				for _, line in ipairs(op.layout.lines) do
					draw_bent_line(on, glyphs, line, op.layout.size, op.x + line.x, op.y + line.top, place, color, nil)
				end
			end
		end
		lines(on, op.color, false)
		local other = op.color_override
		if not other then return end
		for _, r in ipairs(other.recolored_rects) do
			local cut = { x = op.x + r.x, y = op.y + r.y, width = r.width, height = r.height }
			--: is(cut, shapes.Shape)
			local x0, y0, x1, y1 = box_at(place, op.x + r.x, op.y + r.y, op.x + r.x + r.width, op.y + r.y + r.height)
			draw_whole(on, x0, y0, x1, y1, place, cut, 1, "normal", false, true, depth, function(on) lines(on, other.color, true) end)
		end
	elseif op.discriminator == "image" then
		local w, h = op.x1 - op.x0, op.y1 - op.y0
		shapes.draw_shape(on, { x = op.x, y = op.y, width = w, height = h }, { discriminator = "picture", image = op.image, x = op.x, y = op.y, width = w, height = h }, place)
	elseif op.discriminator == "shape" then
		shapes.draw_shape(on, op.shape, op.paint, place)
	elseif op.discriminator == "bent" then
		draw_distorted(on, op, place, glyphs, depth)
	elseif op.discriminator == "filtered" then
		draw_filtered(on, op, place, glyphs, depth)
	else
		draw_group(on, op, place, glyphs, depth)
	end
end

-- place: the origin and scale as a place, if it already exists.
local function draw_op(on, op, place, ox, oy, scale, glyphs, depth)
	--: is(on, Painter)
	--: is(op, DrawingOperation)
	--: is(place, Optional(painters.ContentPlacement))
	--: is(glyphs, Glyphs)
	--: returns()
	if op.discriminator == "fill" then
		local x0, y0, x1, y1 = device_rect(ox + op.x, oy + op.y, op.width, op.height, scale)
		on:fill(x0, y0, x1 - x0, y1 - y0, op.color)
	elseif op.discriminator == "round_rect" then
		local x0, y0, x1, y1 = device_rect(ox + op.x, oy + op.y, op.width, op.height, scale)
		on:round_rect(x0, y0, x1 - x0, y1 - y0, op.r * scale, op.fill, op.bw * scale, op.border)
	elseif op.discriminator == "stroke" then
		local device = {}
		for i, v in ipairs(op.points) do device[i] = ((i % 2 == 1 and ox or oy) + v) * scale end
		on:stroke(device, op.t * scale, op.color)
	elseif op.discriminator == "text" or op.discriminator == "line" then
		draw_text(on, glyphs, op, ox + op.x, oy + op.y, scale)
	elseif op.discriminator == "image" then
		on:image(op.image.pixels, op.image.width, op.image.height, round((ox + op.x) * scale), round((oy + op.y) * scale), op.is_opaque)
	elseif op.discriminator == "shape" then
		shapes.draw_shape(on, op.shape, op.paint, place or shapes.create_aligned_placement(ox, oy, scale))
	elseif op.discriminator == "bent" then
		draw_distorted(on, op, place or shapes.create_aligned_placement(ox, oy, scale), glyphs, depth)
	elseif op.discriminator == "filtered" then
		draw_filtered(on, op, place or shapes.create_aligned_placement(ox, oy, scale), glyphs, depth)
	else
		draw_group(on, op, place or shapes.create_aligned_placement(ox, oy, scale), glyphs, depth)
	end
end

local function tree_of(own)
	--: is(own, DisplayListContent)
	--: returns(Optional(boxes.BoundingBoxIndex))
	local tree = own.tree
	if not tree and #own.ops >= MANY then
		local each = {}
		--: is(each, List(boxes.BoundingBox))
		for index, op in ipairs(own.ops) do each[index] = op end
		tree = boxes(each)
		own.tree = tree
	end
	return tree
end

local function draw_ops(on, own, place, ox, oy, scale, glyphs, depth)
	--: is(on, Painter)
	--: is(own, DisplayListContent)
	--: is(place, Optional(painters.ContentPlacement))
	--: is(glyphs, Glyphs)
	--: returns()
	local ops, tree = own.ops, tree_of(own)
	-- The clip in list coordinates, plus the pixels that device_box allows.
	local a, b, c, d = (on.x0 - 2) / scale - ox, (on.y0 - 2) / scale - oy, (on.x1 + 2) / scale - ox, (on.y1 + 2) / scale - oy
	local index = 1
	--: is(index, Optional(Number))
	while index do
		if tree then index = tree:find_next_candidate(index, a, b, c, d) end
		local op = index and ops[index]
		if not index or not op then return end
		local x0, y0, x1, y1 = device_box(op.x0, op.y0, op.x1, op.y1, ox, oy, scale)
		if x0 < on.x1 and x1 > on.x0 and y0 < on.y1 and y1 > on.y0 then draw_op(on, op, place, ox, oy, scale, glyphs, depth) end
		index = index + 1
	end
end

-- Draws the content of a list at place, nested in depth - 1 groups.
function draw.contents(on, own, place, glyphs, depth)
	--: is(on, Painter)
	--: is(own, DisplayListContent)
	--: is(place, painters.ContentPlacement)
	--: is(glyphs, Glyphs)
	local snap = place.pixel_alignment
	if snap then return draw_ops(on, own, place, snap.origin_x, snap.origin_y, snap.scale, glyphs, depth) end
	local back = affines.invert(place.to_device)
	if not back then return end
	local a, b, c, d = affines.transform_bounds(back, on.x0 - 2, on.y0 - 2, on.x1 + 2, on.y1 + 2)
	local ops, tree, index = own.ops, tree_of(own), 1
	--: is(index, Optional(Number))
	while index do
		if tree then index = tree:find_next_candidate(index, a, b, c, d) end
		local op = index and ops[index]
		if not index or not op then return end
		local x0, y0, x1, y1 = box_at(place, op.x0, op.y0, op.x1, op.y1)
		if x0 < on.x1 and x1 > on.x0 and y0 < on.y1 and y1 > on.y0 then draw_bent(on, op, place, glyphs, depth) end
		index = index + 1
	end
end

-- The rows of the device pixels a, b, c, d in which every pixel is overwritten by an opaque image that is drawn at a whole pixel: from, to. None if to <= from.
local function overwritten(own, ox, oy, scale, a, b, c, d)
	--: is(own, DisplayListContent)
	--: is(ox, Number); is(oy, Number); is(scale, Number); is(a, Number); is(b, Number); is(c, Number); is(d, Number)
	--: returns(Number, Number)
	local from, to = b, b
	if not own.has_opaque then return from, to end
	local function found(top, bottom)
		top, bottom = max(b, top), min(d, bottom)
		if bottom - top > to - from then from, to = top, bottom end
	end
	for _, op in ipairs(own.ops) do
		if op.discriminator == "image" then
			local x, y = round((ox + op.x) * scale), round((oy + op.y) * scale)
			if op.is_opaque and x <= a and x + op.image.width >= c then found(y, y + op.image.height) end
		elseif op.discriminator == "group" and not op.map and not op.movable and op.solid >= 1 and op.blend == "normal" then
			local x, y, cut, top, bottom = ox + op.x, oy + op.y, op.clip_shape, b, d
			if cut then
				local x0, y0, w, h, r = cut.x, cut.y, cut.width, cut.height, cut.corner_radius or 0
				if not (x0 and y0 and w and h) or cut.corners or cut.blur or cut.border or cut.hole or (x + x0) * scale > a or (x + x0 + w) * scale < c then continue end
				-- Between the round corners, with a pixel for their rounding.
				local less = r > 0 and 1 or 0
				top, bottom = ceil((y + y0 + r) * scale) + less, floor((y + y0 + h - r) * scale) - less
			end
			local first, last = overwritten(op.contents, x, y, scale, a, b, c, d)
			found(max(first, top), min(last, bottom))
		else
			-- Anything else is only drawn over what was there.
		end
	end
	return from, to
end

-- The rows from, to of the device pixels x0, y0, x1, y1 where nothing of what was there can be seen after the list is drawn, as far as that's easy to
-- tell. Its origin is at 0, 0.
function DisplayList:find_overwritten_rows(x0, y0, x1, y1, scale) return overwritten(close(self), 0, 0, scale, x0, y0, x1, y1) end

-- Draws the list with a painter (draw.painter, its clip already set) with its
-- origin at logical (ox, oy), scale device pixels per logical pixel. glyphs:
-- the glyph images (text.glyphs) text is drawn with.
function DisplayList:draw_with_painter(on, ox, oy, scale, glyphs)
	--: is(on, Painter)
	--: is(glyphs, Glyphs)
	--: returns()
	-- Most lists don't need a place, and every frame replays all of them.
	draw_ops(on, close(self), nil, ox, oy, scale, glyphs, 1)
end

-- The same onto surface s (clip already set).
function DisplayList:draw_on_surface(s, ox, oy, scale, glyphs)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	--: returns()
	self:draw_with_painter(on_processor(s), ox, oy, scale, glyphs)
end

return M
