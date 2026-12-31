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
local distortion = require("draw.distortion")
local blend_functions = require("draw.blend")
local bounding_box_index = require("draw.bounding_box_index")
local fonts = require("text.fonts")
local outlines = require("text.glyph_rasterizer")
local filter = require("draw.filter")
local glyph_images = require("text.glyphs")
local layouts = require("text.layout")
local cpu_painter = require("draw.cpu_painter")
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
--: local ColoredRange = layouts.ColoredRange
--: local GlyphImages = glyph_images.M
-- Recorded operations, each with its bounds x0, y0, x1, y1.
--: Fill = { discriminator = "fill", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, width = Number, height = Number, color = Number }
--: RoundRect = { discriminator = "round_rect", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, width = Number, height = Number, r = Number, fill = Optional(Number), bw = Number, border = Optional(Number) }
--: Stroke = { discriminator = "stroke", x0 = Number, y0 = Number, x1 = Number, y1 = Number, points = List(Number), t = Number, color = Number }
--: Text = { discriminator = "text", x0 = Number, y0 = Number, x1 = Number, y1 = Number, layout = Layout, x = Number, y = Number, color = Number, color_override = Optional(TextColorOverride), halo = Optional(Halo) }
-- An outline around letters that keeps them readable on any background. wide: its width relative to the text size.
--: Halo = { color = Number, width_em = Number }
-- size: its layout's.
--: TextLine = { discriminator = "line", x0 = Number, y0 = Number, x1 = Number, y1 = Number, size = Number, line = layouts.DrawableLine, x = Number, y = Number, color = Number, color_override = Optional(TextColorOverride), colors = Optional(List(ColoredRange)), halo = Optional(Halo) }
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
--: FilteredGroup = { discriminator = "filtered", x0 = Number, y0 = Number, x1 = Number, y1 = Number, contents = DisplayListContent, filter = filter.ImageFilter, content_rect = Rect }
--: DrawingOperation = OneOf(Fill, RoundRect, Stroke, Text, TextLine, Picture, Shape, Group, DistortedGroup, FilteredGroup)
--: extends(Fill, bounding_box_index.BoundingBox); extends(RoundRect, bounding_box_index.BoundingBox); extends(Stroke, bounding_box_index.BoundingBox); extends(Text, bounding_box_index.BoundingBox); extends(TextLine, bounding_box_index.BoundingBox); extends(Picture, bounding_box_index.BoundingBox); extends(Shape, bounding_box_index.BoundingBox); extends(Group, bounding_box_index.BoundingBox); extends(DistortedGroup, bounding_box_index.BoundingBox); extends(FilteredGroup, bounding_box_index.BoundingBox)
-- The content of a list, shared by all lists that contain it. is_closed: nothing can be added. what: identity for painters that cache its rendering. tree: over the operations, once there
-- are many. has_opaque: it or a list in it has an image that is known to be opaque.
--: DisplayListContent = { ops = List(DrawingOperation), x0 = Number, y0 = Number, x1 = Number, y1 = Number, is_closed = Boolean, what = painters.ContentIdentity, tree = Optional(bounding_box_index.BoundingBoxIndex), has_opaque = Boolean }
-- The properties of a group besides its list. map: { a, b, c, d, e, f }, as in CSS's matrix().
--: GroupOptions = { translation_xy = Optional(List(Number)), clip_rect = Optional(Rect), map = Optional(List(Number)), movable = Optional(movables.MovableTransform), opacity = Optional(Number), blend_mode = Optional(String), clip_shape = Optional(shapes.Shape) }

local M = {}

-- The glyph images as pictures.
local image_by_glyph_image = weak_map()
--: is(image_by_glyph_image, Map(outlines.Image, pixel_images.PixelImage))

-- Bounds for unlimited content, larger than any screen.
local UNLIMITED_EXTENT = 1e7
-- From so many device pixels on, a distorted group that is moving is drawn at half resolution by painters that are slow at it.
local MIN_PIXELS_FOR_COARSE_DISTORTION = 400 * 400
-- The number of operations from which a list gets a tree.
local MIN_OPERATIONS_FOR_INDEX = 48

local function create_empty_content()
	--: returns(DisplayListContent)
	local ops = {}
	--: is(ops, List(DrawingOperation))
	return { ops = ops, x0 = huge, y0 = huge, x1 = -huge, y1 = -huge, is_closed = false, what = { discriminator = "what" }, tree = nil, has_opaque = false }
end

local DisplayList = {}
DisplayList.__index = DisplayList

function M.new()
	local contents = create_empty_content()
	return setmetatable({ contents = contents, ops = contents.ops, x0 = huge, y0 = huge, x1 = -huge, y1 = -huge, blends = false }, DisplayList)
end

-- The two ends of a gradient at an angle (clockwise, 0 upward) through a box, as CSS
-- has them for linear-gradient: x0, y0, x1, y1.
function M.calculate_css_gradient_line(x, y, w, h, angle)
	local sine, cosine = sin(angle), cos(angle)
	local half_length = (abs(w * sine) + abs(h * cosine)) / 2
	return x + w / 2 - sine * half_length, y + h / 2 + cosine * half_length, x + w / 2 + sine * half_length, y + h / 2 - cosine * half_length
end

M.inset = shapes.inset_box

-- A group's map that turns by angle (clockwise) and scales around the point x, y.
function M.create_rotation_scale_affine(x, y, angle, across, down)
	local sine, cosine = sin(angle), cos(angle)
	local a, b, e, d = cosine * across, sine * across, -sine * down, cosine * down
	return { a, b, e, d, x - a * x - e * y, y - b * x - d * y }
end

-- Returns a new state; the one passed in isn't changed.
function DisplayList:clear()
	local contents = create_empty_content()
	self.contents, self.ops, self.x0, self.y0, self.x1, self.y1, self.blends = contents, contents.ops, huge, huge, -huge, -huge, false
end

local function close_content(self)
	--: is(self, DisplayList)
	--: returns(DisplayListContent)
	local content = self.contents
	if not content.is_closed then content.is_closed, content.x0, content.y0, content.x1, content.y1 = true, self.x0, self.y0, self.x1, self.y1 end
	return content
end

local function add_operation(self, operation)
	--: is(self, DisplayList)
	--: is(operation, DrawingOperation)
	--: returns()
	if self.contents.is_closed then error("a list that was drawn or is in another one can't be added to", 0) end
	self.ops[#self.ops + 1] = operation
	self.x0, self.y0 = min(self.x0, operation.x0), min(self.y0, operation.y0)
	self.x1, self.y1 = max(self.x1, operation.x1), max(self.y1, operation.y1)
end

-- Records ---------------------------------------------------------------

function DisplayList:fill(x, y, w, h, color)
	if w <= 0 or h <= 0 then return end
	add_operation(self, { discriminator = "fill", x0 = x, y0 = y, x1 = x + w, y1 = y + h, x = x, y = y, width = w, height = h, color = color })
end

-- Corner radius r; fill or border may be nil; border width bw.
function DisplayList:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(bw, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	if w <= 0 or h <= 0 then return end
	add_operation(self, { discriminator = "round_rect", x0 = x, y0 = y, x1 = x + w, y1 = y + h, x = x, y = y, width = w, height = h,
		r = r, fill = fill, bw = bw or 0, border = border })
end

-- A polyline of width t through { x1, y1, x2, y2, ... }.
function DisplayList:stroke(points, t, color)
	--: is(points, List(Number))
	--: returns()
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	for index, value in ipairs(points) do
		if index % 2 == 1 then
			x0, x1 = min(x0, value), max(x1, value)
		else
			y0, y1 = min(y0, value), max(y1, value)
		end
	end
	if x0 > x1 then return end
	add_operation(self, { discriminator = "stroke", x0 = x0 - t / 2, y0 = y0 - t / 2, x1 = x1 + t / 2, y1 = y1 + t / 2,
		points = points, t = t, color = color })
end

-- The maximum extent of a halo in logical pixels. At small scales it's drawn wider than its nominal width.
local function calculate_halo_reach(halo, size)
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
	local ink, halo_reach = layout:ink(), calculate_halo_reach(halo, layout.size)
	if ink.x0 > ink.x1 then return end
	add_operation(self, { discriminator = "text", x0 = x + ink.x0 - halo_reach, y0 = y + ink.y0 - halo_reach, x1 = x + ink.x1 + halo_reach, y1 = y + ink.y1 + halo_reach,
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
	--: is(colors, Optional(List(ColoredRange)))
	--: is(halo, Optional(Halo))
	--: returns()
	local ink, halo_reach = layouts.line_ink(line, layout.size), calculate_halo_reach(halo, layout.size)
	if ink.x0 > ink.x1 then return end
	add_operation(self, { discriminator = "line", x0 = x + ink.x0 - halo_reach, y0 = y + ink.y0 - halo_reach, x1 = x + ink.x1 + halo_reach, y1 = y + ink.y1 + halo_reach,
		size = layout.size, line = line, x = x, y = y, color = color, color_override = over, colors = colors, halo = halo })
end

-- An image { px, w, h } of premultiplied pixels drawn one image pixel per
-- device pixel, top-left at (x, y); w and h are its logical size at scale. is_opaque: none of its pixels is transparent, which makes
-- drawing it faster.
function DisplayList:image(img, x, y, w, h, is_opaque)
	--: is(img, pixel_images.PixelImage)
	--: is(is_opaque, Optional(Boolean))
	--: returns()
	add_operation(self, { discriminator = "image", x0 = x, y0 = y, x1 = x + w, y1 = y + h, image = img, x = x, y = y, is_opaque = is_opaque or false })
	if is_opaque then self.contents.has_opaque = true end
end

-- A shape (draw.shape) filled with a color or a paint (draw.gradients_and_images).
function DisplayList:shape(shape, paint)
	--: is(shape, shapes.Shape)
	--: is(paint, Paint)
	--: returns()
	local x0, y0, x1, y1 = shapes.calculate_bounds(shape)
	if x0 >= x1 or y0 >= y1 then return end
	add_operation(self, { discriminator = "shape", x0 = x0, y0 = y0, x1 = x1, y1 = y1, shape = shape, paint = paint })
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
	local clip_rect, translation_xy, movable = as.clip_rect, as.translation_xy, as.movable
	local opacity, blend_mode, clip_shape, matrix = min(1, as.opacity or 1), as.blend_mode or "normal", as.clip_shape, as.map
	local is_open = not (clip_shape or matrix or movable) and opacity >= 1 and blend_mode == "normal"
	if clip_rect then
		if clip_shape then error("a group has a cut or a box to be within", 0) end
		local clip_box = { x = clip_rect.x, y = clip_rect.y, width = clip_rect.width, height = clip_rect.height }
		--: is(clip_box, shapes.Shape)
		clip_shape = clip_box
	end
	if blend_mode ~= "normal" and not blend_functions.separable_functions_by_mode[blend_mode] and not blend_functions.non_separable_functions_by_mode[blend_mode] then
		error(("there is no blending %q"):format(blend_mode), 0)
	end
	local x0, y0, x1, y1 = list.x0, list.y0, list.x1, list.y1
	if clip_shape then
		local clip_x0, clip_y0, clip_x1, clip_y1 = shapes.calculate_bounds(clip_shape)
		x0, y0, x1, y1 = max(x0, clip_x0), max(y0, clip_y0), min(x1, clip_x1), min(y1, clip_y1)
	end
	if opacity <= 0 or x0 >= x1 or y0 >= y1 then return end
	local affine = nil
	if matrix then
		local a, b, c, d, e, f = matrix[1], matrix[2], matrix[3], matrix[4], matrix[5], matrix[6]
		if not (a and b and c and d and e and f) then error("a map has six numbers", 0) end
		affine = { a = a, b = b, c = c, d = d, e = e, f = f }
		--: is(affine, Affine)
		x0, y0, x1, y1 = affines.transform_bounds(affine, x0, y0, x1, y1)
	end
	if matrix and movable then error("a group has a map or a movable", 0) end
	if movable then x0, y0, x1, y1 = -UNLIMITED_EXTENT, -UNLIMITED_EXTENT, UNLIMITED_EXTENT, UNLIMITED_EXTENT end
	local x, y = translation_xy and translation_xy[1] or 0, translation_xy and translation_xy[2] or 0
	if blend_mode ~= "normal" or is_open and list.blends then self.blends = true end
	add_operation(self, { discriminator = "group", x0 = x0 + x, y0 = y0 + y, x1 = x1 + x, y1 = y1 + y, contents = close_content(list), blends = list.blends, is_open = is_open, x = x, y = y, map = affine,
		movable = movable, solid = opacity, blend = blend_mode, clip_shape = clip_shape, what = (clip_shape or opacity < 1) and { discriminator = "what" } or list.contents.what })
	if list.contents.has_opaque then self.contents.has_opaque = true end
end

-- Draws a list distorted, within a box. at(x, y) -> u, v: the point of the list that is shown at x, y (draw.distortion). is_moving: it changes with each frame, so it may be less sharp
function DisplayList:distorted_group(list, box, map_to_source, is_moving)
	--: is(list, DisplayList); is(box, Rect); is(map_to_source, MapToSource); is(is_moving, Boolean)
	--: returns()
	if box.width <= 0 or box.height <= 0 or list.x0 >= list.x1 or list.y0 >= list.y1 then return end
	add_operation(self, { discriminator = "bent", x0 = box.x, y0 = box.y, x1 = box.x + box.width, y1 = box.y + box.height, contents = close_content(list), map_to_source = map_to_source, is_moving = is_moving })
end

-- Draws what a list shows in a box, blurred or with other colors (draw.filter). edge: the box of the list's content, beyond which its outermost pixels go on.
function DisplayList:filtered_group(list, box, image_filter, content_rect)
	--: is(list, DisplayList); is(box, Rect); is(image_filter, filter.ImageFilter); is(content_rect, Rect)
	--: returns()
	if box.width <= 0 or box.height <= 0 or list.x0 >= list.x1 or list.y0 >= list.y1 then return end
	add_operation(self, { discriminator = "filtered", x0 = box.x, y0 = box.y, x1 = box.x + box.width, y1 = box.y + box.height, contents = close_content(list), filter = image_filter, content_rect = content_rect })
end

-- Device pixels that what is drawn within a logical box at origin (ox, oy)
-- and scale stays within, a pixel being allowed for antialiasing and
-- rounding.
local function calculate_device_bounds(x0, y0, x1, y1, origin_x, origin_y, scale)
	return floor((origin_x + x0) * scale) - 1, floor((origin_y + y0) * scale) - 1,
		ceil((origin_x + x1) * scale) + 1, ceil((origin_y + y1) * scale) + 1
end

-- Device pixel bounds of everything drawn at logical origin (ox, oy) and
-- scale: x0, y0, x1, y1, or nil when nothing is.
function DisplayList:get_device_bounds(ox, oy, scale)
	if #self.ops == 0 then return nil end
	return calculate_device_bounds(self.x0, self.y0, self.x1, self.y1, ox, oy, scale)
end

-- Replay ----------------------------------------------------------------

local function round(v) return floor(v + 0.5) end

-- The device pixels x0, y0, x1, y1 of a logical rectangle.
local function round_to_device_pixels(x, y, w, h, scale)
	return round(x * scale), round(y * scale), round((x + w) * scale), round((y + h) * scale)
end

local function find_color(colors, code_point_index)
	--: is(colors, List(ColoredRange))
	--: is(code_point_index, Number)
	--: returns(Optional(Number))
	local first, last = 1, #colors
	while first <= last do
		local middle = floor((first + last) / 2)
		local colored_range = colors[middle]
		if not colored_range then return nil end
		if code_point_index < colored_range.first_code_point_index then last = middle - 1 elseif code_point_index > colored_range.last_code_point_index then first = middle + 1 else return colored_range.color end
	end
	return nil
end

-- The glyphs of a layout line at px pixels per em, with its origin at logical
-- (x, y). far: nil, or the halo's width in device pixels, to draw the halo instead.
local function draw_line(painter, glyphs, line, px, x, y, scale, default_color, colors, halo_width)
	--: is(painter, Painter)
	--: is(glyphs, GlyphImages)
	--: is(line, layouts.DrawableLine)
	--: is(default_color, Number)
	--: is(colors, Optional(List(ColoredRange)))
	--: is(halo_width, Optional(Number))
	--: returns()
	local ink, halo_reach = layouts.line_ink(line, px / scale), halo_width and halo_width * 1.5 + 2 or 0
	if (y + ink.y0) * scale - 1 - halo_reach >= painter.y1 or (y + ink.y1) * scale + 1 + halo_reach <= painter.y0 then return end
	local baseline_y = round((y + line.ascent) * scale)
	for _, run in ipairs(line.glyph_runs) do
		local pen_x, pixels_per_font_unit = run.x, px / run.face.units
		for _, glyph in ipairs(run.glyphs) do
			local glyph_ink, shift = layouts.glyph_ink(run.face, glyph.gid), glyph.shift
			local glyph_x = (x + (shift and pen_x + shift.x or pen_x)) * scale
			-- Two pixels more than the outline for the image's own margins.
			if glyph_x + glyph_ink.x0 * pixels_per_font_unit - 2 - halo_reach < painter.x1 and glyph_x + glyph_ink.x1 * pixels_per_font_unit + 2 + halo_reach > painter.x0 then
				local color = colors and find_color(colors, run.base + glyph.cp) or default_color
				local glyph_image, pixel_x = glyphs.get_glyph_image(run.face, glyph.gid, px, glyph_x, color)
				if halo_width then glyph_image = glyphs.get_halo_mask(glyph_image, halo_width) end
				local left, top = pixel_x + glyph_image.left, baseline_y + (shift and round(shift.y * scale) or 0) - glyph_image.top
				if glyph_image.px then
					painter:image(glyph_image.px, glyph_image.w, glyph_image.h, left, top)
				elseif glyph_image.alpha then
					painter:mask(glyph_image, left, top, color)
				end
			end
			pen_x = pen_x + glyph.adv
		end
	end
end

-- Draws one line of a layout at (x, y), or all of them.
-- wide: nil, or the halo's width, to draw the halo instead of the letters.
local function draw_lines(painter, glyphs, operation, x, y, scale, color, is_single_color, halo_width_em)
	--: is(painter, Painter)
	--: is(glyphs, GlyphImages)
	--: is(operation, OneOf(Text, TextLine))
	--: is(halo_width_em, Optional(Number))
	--: returns()
	if operation.discriminator == "line" then
		draw_line(painter, glyphs, operation.line, operation.size * scale, x, y, scale, color, not is_single_color and operation.colors or nil, halo_width_em and halo_width_em * operation.size * scale)
		return
	end
	local layout = operation.layout
	for _, line in ipairs(layout.lines) do
		draw_line(painter, glyphs, line, layout.size * scale, x + line.x, y + line.top, scale, color, nil, halo_width_em and halo_width_em * layout.size * scale)
	end
end

-- Draws the text, and then again in over.color clipped to each of over's rectangles, within the current clip.
local function draw_text(painter, glyphs, operation, origin_x, origin_y, scale)
	--: is(painter, Painter)
	--: is(glyphs, GlyphImages)
	--: is(operation, OneOf(Text, TextLine))
	--: returns()
	local color_override, halo = operation.color_override, operation.halo
	-- All halos first, as they would cover neighboring letters.
	if halo then draw_lines(painter, glyphs, operation, origin_x, origin_y, scale, halo.color, true, halo.width_em) end
	draw_lines(painter, glyphs, operation, origin_x, origin_y, scale, operation.color, false)
	if not color_override then return end
	local clip_x0, clip_y0, clip_x1, clip_y1 = painter.x0, painter.y0, painter.x1, painter.y1
	for _, rect in ipairs(color_override.recolored_rects) do
		local x0, y0, x1, y1 = round_to_device_pixels(origin_x + rect.x, origin_y + rect.y, rect.width, rect.height, scale)
		painter:clip(max(clip_x0, x0), max(clip_y0, y0), min(clip_x1, x1), min(clip_y1, y1))
		if painter.x0 < painter.x1 and painter.y0 < painter.y1 then draw_lines(painter, glyphs, operation, origin_x, origin_y, scale, color_override.color, true) end
	end
	painter:clip(clip_x0, clip_y0, clip_x1, clip_y1)
end

-- The box in device pixels of what is within x0, y0, x1, y1 in list coordinates, drawn at place.
local function calculate_placed_bounds(placement, x0, y0, x1, y1)
	--: is(placement, painters.ContentPlacement)
	--: returns(Number, Number, Number, Number)
	local a, b, c, d = affines.transform_bounds(placement.to_device, x0, y0, x1, y1)
	return floor(a) - 1, floor(b) - 1, ceil(c) + 1, ceil(d) + 1
end

-- Draws the glyphs of a transformed line whose origin is at (x, y): outlines are rasterized
-- under the transformation, and colored glyphs are transformed as pictures.
local function draw_transformed_line(painter, glyphs, line, size, x, y, placement, default_color, colors)
	--: is(painter, Painter)
	--: is(glyphs, GlyphImages)
	--: is(line, layouts.DrawableLine)
	--: is(placement, painters.ContentPlacement)
	--: is(default_color, Number)
	--: is(colors, Optional(List(ColoredRange)))
	--: returns()
	local to_device = placement.to_device
	local device_scale, baseline_y = sqrt(abs(to_device.a * to_device.d - to_device.b * to_device.c)), y + line.ascent
	if device_scale == 0 then return end
	for _, run in ipairs(line.glyph_runs) do
		local face, pen_x, size_per_font_unit = run.face, x + run.x, size / run.face.units
		for _, glyph in ipairs(run.glyphs) do
			local glyph_ink, shift = layouts.glyph_ink(face, glyph.gid), glyph.shift
			local glyph_x, glyph_y = shift and pen_x + shift.x or pen_x, shift and baseline_y + shift.y or baseline_y
			local x0, y0, x1, y1 = calculate_placed_bounds(placement, glyph_x + glyph_ink.x0 * size_per_font_unit, glyph_y - glyph_ink.y1 * size_per_font_unit, glyph_x + glyph_ink.x1 * size_per_font_unit, glyph_y - glyph_ink.y0 * size_per_font_unit)
			if x0 < painter.x1 and x1 > painter.x0 and y0 < painter.y1 and y1 > painter.y0 then
				local color = colors and find_color(colors, run.base + glyph.cp) or default_color
				if face.color and face.font:color_kind(glyph.gid) then
					local glyph_image = glyphs.get_glyph_image(face, glyph.gid, size * device_scale, 0, color)
					if glyph_image.px and glyph_image.w > 0 and glyph_image.h > 0 then
						local image = image_by_glyph_image[glyph_image]
						if not image then
							local new_image = { pixels = glyph_image.px, width = glyph_image.w, height = glyph_image.h }
							--: is(new_image, pixel_images.PixelImage)
							image = new_image
							image_by_glyph_image[glyph_image] = new_image
						end
						local left, top, w, h = glyph_x + glyph_image.left / device_scale, glyph_y - glyph_image.top / device_scale, glyph_image.w / device_scale, glyph_image.h / device_scale
						shapes.draw_shape(painter, { x = left, y = top, width = w, height = h }, { discriminator = "picture", image = image, x = left, y = top, width = w, height = h }, placement)
					end
				else
					local contours = face.font:outline(glyph.gid)
					if contours and #contours > 0 then
						local source = shapes.create_outline_coverage(painter, contours, affines.multiply(to_device, { a = size_per_font_unit, b = 0, c = 0, d = -size_per_font_unit, e = glyph_x, f = glyph_y }),
							glyph_ink.x0, glyph_ink.y0, glyph_ink.x1, glyph_ink.y1)
						painter:fill_coverage_with_color(source, color)
					end
				end
			end
			pen_x = pen_x + glyph.adv
		end
	end
end

local drawing = {}

-- Whether nothing of a source lies in the part that is drawn. false: it may.
local function is_outside_clip(source, painter)
	--: is(source, covers.Coverage)
	--: is(painter, Painter)
	--: returns(Boolean)
	local shape_parameters = source.shape_parameters
	if shape_parameters.discriminator == "hole" then return is_outside_clip(shape_parameters.source, painter) end
	return shape_parameters.bounds.x0 >= painter.x1 or shape_parameters.bounds.x1 <= painter.x0 or shape_parameters.bounds.y0 >= painter.y1 or shape_parameters.bounds.y1 <= painter.y0
end

-- Calls contents with a surface whose result is composited with cut, opacity `solid` and blending,
-- within the device box x0, y0, x1, y1. blends: the content blends within itself; is_open: or with the background.
local function draw_composited(painter, x0, y0, x1, y1, placement, clip_shape, opacity, blend_mode, has_blending, blends_with_backdrop, nesting_depth, draw_contents)
	--: is(painter, Painter)
	--: is(placement, painters.ContentPlacement)
	--: is(clip_shape, Optional(shapes.Shape))
	--: is(has_blending, Boolean)
	--: is(blends_with_backdrop, Boolean)
	--: is(draw_contents, Function({ Painter }, {}))
	--: returns()
	local clip_x0, clip_y0, clip_x1, clip_y1 = painter.x0, painter.y0, painter.x1, painter.y1
	x0, y0, x1, y1 = max(clip_x0, x0), max(clip_y0, y0), min(clip_x1, x1), min(clip_y1, y1)
	if x0 >= x1 or y0 >= y1 then return end
	painter:clip(x0, y0, x1, y1)
	local source = nil
	if clip_shape then source = shapes.create_shape_coverage(painter, clip_shape, placement) end
	local shape_parameters = source and source.shape_parameters
	if shape_parameters and shape_parameters.discriminator == "hole" then
		-- A hole that is elsewhere leaves nothing out. Windows have several, such as those for the controls around them.
		if is_outside_clip(shape_parameters.hole, painter) then source = shape_parameters.source end
	else
		-- Without a hole.
	end
	if source and source.shape_parameters.discriminator == "box" then
		-- A cut of whole pixels without round corners is a clip.
		local corner_radii, bounds = source.shape_parameters.corner_radii, source.shape_parameters.bounds
		if corner_radii.top_left_x + corner_radii.top_right_x + corner_radii.bottom_right_x + corner_radii.bottom_left_x == 0 and bounds.x0 % 1 == 0 and bounds.y0 % 1 == 0 and bounds.x1 % 1 == 0 and bounds.y1 % 1 == 0 then
			painter:clip(max(x0, bounds.x0), max(y0, bounds.y0), min(x1, bounds.x1), min(y1, bounds.y1))
			source, clip_shape = nil, nil
		end
	end
	if painter.x0 >= painter.x1 or painter.y0 >= painter.y1 then
		-- Nothing is visible.
	elseif not source and not clip_shape and opacity >= 1 and blend_mode == "normal" and (blends_with_backdrop or not has_blending) then
		draw_contents(painter)
	elseif source or not clip_shape then
		painter:draw_composited_group({ clip_coverage = source, opacity = opacity, blend_mode = blend_mode, is_isolated = has_blending and not blends_with_backdrop, blends_with_backdrop = has_blending and blends_with_backdrop, nesting_depth = nesting_depth }, draw_contents)
	end
	painter:clip(clip_x0, clip_y0, clip_x1, clip_y1)
end

-- place, with its origin moved to x, y.
local function translate_placement(placement, x, y)
	--: is(placement, painters.ContentPlacement)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(painters.ContentPlacement)
	local pixel_alignment = placement.pixel_alignment
	if pixel_alignment then return shapes.create_aligned_placement(pixel_alignment.origin_x + x, pixel_alignment.origin_y + y, pixel_alignment.scale) end
	return { to_device = affines.multiply(placement.to_device, { a = 1, b = 0, c = 0, d = 1, e = x, f = y }), pixel_alignment = nil }
end

-- The current place of a movable. While it's only moved and zoomed, it's rendered at that scale instead of transformed.
local function apply_movable(placement, movable)
	--: is(placement, painters.ContentPlacement)
	--: is(movable, movables.MovableTransform)
	--: returns(painters.ContentPlacement)
	local affine, pixel_alignment = movable.affine, placement.pixel_alignment
	if pixel_alignment and not movable.is_moving and affine.b == 0 and affine.c == 0 and affine.a == affine.d and affine.a > 0 then
		return shapes.create_aligned_placement((pixel_alignment.origin_x + affine.e) / affine.a, (pixel_alignment.origin_y + affine.f) / affine.a, pixel_alignment.scale * affine.a)
	end
	return { to_device = affines.multiply(placement.to_device, affine), pixel_alignment = nil }
end

local function draw_group(painter, operation, placement, glyphs, nesting_depth)
	--: is(painter, Painter)
	--: is(operation, Group)
	--: is(placement, painters.ContentPlacement)
	--: is(glyphs, GlyphImages)
	--: returns()
	local x0, y0, x1, y1 = calculate_placed_bounds(placement, operation.x0, operation.y0, operation.x1, operation.y1)
	local content_placement, affine, movable, content = placement, operation.map, operation.movable, operation.contents
	if operation.x ~= 0 or operation.y ~= 0 then content_placement = translate_placement(content_placement, operation.x, operation.y) end
	if affine then content_placement = { to_device = affines.multiply(content_placement.to_device, affine), pixel_alignment = nil } end
	if movable then
		local function draw_contents(target_painter, movable_placement)
			--: is(target_painter, Painter)
			--: is(movable_placement, painters.ContentPlacement)
			local content_x0, content_y0, content_x1, content_y1 = calculate_placed_bounds(movable_placement, content.x0, content.y0, content.x1, content.y1)
			local was_moving, was_resizing_or_rotating = target_painter.is_content_moving, target_painter.is_content_resizing_or_rotating
			target_painter.is_content_moving, target_painter.is_content_resizing_or_rotating = was_moving or movable.is_moving, was_resizing_or_rotating or movable.is_resizing_or_rotating
			draw_composited(target_painter, content_x0, content_y0, content_x1, content_y1, movable_placement, operation.clip_shape, operation.solid, operation.blend, operation.blends, operation.is_open, nesting_depth, function(on)
				--: is(on, Painter)
				drawing.contents(on, content, movable_placement, glyphs, nesting_depth + 1)
			end)
			target_painter.is_content_moving, target_painter.is_content_resizing_or_rotating = was_moving, was_resizing_or_rotating
		end
		--: is(draw_contents, painters.DrawContent)
		local movable_placement = apply_movable(content_placement, movable)
		-- A blended result depends on its background, so it can't be cached.
		if operation.blend ~= "normal" then return draw_contents(painter, movable_placement) end
		painter:draw_movable_group(movable, operation.what, affines.multiply(content_placement.to_device, movable.affine), not movable.is_moving and movable_placement or nil, content.x0, content.y0, content.x1, content.y1, draw_contents)
		return
	end
	draw_composited(painter, x0, y0, x1, y1, content_placement, operation.clip_shape, operation.solid, operation.blend, operation.blends, operation.is_open, nesting_depth, function(on)
		--: is(on, Painter)
		drawing.contents(on, content, content_placement, glyphs, nesting_depth + 1)
	end)
end

local function draw_distorted(painter, operation, placement, glyphs, nesting_depth)
	--: is(painter, Painter)
	--: is(operation, DistortedGroup)
	--: is(placement, painters.ContentPlacement)
	--: is(glyphs, GlyphImages)
	--: returns()
	local content, to_device, pixel_alignment, from_device = operation.contents, placement.to_device, placement.pixel_alignment, affines.invert(placement.to_device)
	if not from_device then return end
	local x0, y0, x1, y1 = calculate_placed_bounds(placement, operation.x0, operation.y0, operation.x1, operation.y1)
	local content_x0, content_y0, content_x1, content_y1 = calculate_placed_bounds(placement, content.x0, content.y0, content.x1, content.y1)
	local is_coarse = operation.is_moving and painter.is_slow_at_distortion and (x1 - x0) * (y1 - y0) > MIN_PIXELS_FOR_COARSE_DISTORTION
	local distortion_plan = distortion(function(x, y)
		local u, v = operation.map_to_source(from_device.a * x + from_device.c * y + from_device.e, from_device.b * x + from_device.d * y + from_device.f)
		return to_device.a * u + to_device.c * v + to_device.e, to_device.b * u + to_device.d * v + to_device.f
	end, { x0 = content_x0, y0 = content_y0, x1 = content_x1, y1 = content_y1 }, max(x0, painter.x0), max(y0, painter.y0), min(x1, painter.x1), min(y1, painter.y1), is_coarse)
	if not distortion_plan then return end
	painter:draw_distorted_group(distortion_plan, is_coarse, function(on, level)
		--: is(on, Painter); is(level, distortion.DistortionLevel)
		local level_scale, level_placement = level.scale, nil --: is(level_placement, Optional(painters.ContentPlacement))
		if pixel_alignment then level_placement = shapes.create_aligned_placement(pixel_alignment.origin_x - level.x / (pixel_alignment.scale * level_scale), pixel_alignment.origin_y - level.y / (pixel_alignment.scale * level_scale), pixel_alignment.scale * level_scale) end
		local was_moving, was_resizing_or_rotating = on.is_content_moving, on.is_content_resizing_or_rotating
		on.is_content_moving, on.is_content_resizing_or_rotating = was_moving or operation.is_moving, was_resizing_or_rotating or operation.is_moving
		drawing.contents(on, content, level_placement or { to_device = affines.multiply({ a = level_scale, b = 0, c = 0, d = level_scale, e = -level.x, f = -level.y }, to_device), pixel_alignment = nil }, glyphs, nesting_depth + 1)
		on.is_content_moving, on.is_content_resizing_or_rotating = was_moving, was_resizing_or_rotating
	end)
end

-- Turned content is filtered like any other, but skewed content only approximately.
local function draw_filtered(painter, operation, placement, glyphs, nesting_depth)
	--: is(painter, Painter)
	--: is(operation, FilteredGroup)
	--: is(placement, painters.ContentPlacement)
	--: is(glyphs, GlyphImages)
	--: returns()
	local content, to_device, pixel_alignment, content_rect = operation.contents, placement.to_device, placement.pixel_alignment, operation.content_rect
	-- Without the pixel that box_at allows on each side: a row that isn't in the box would be seen as a line.
	local group_x0, group_y0, group_x1, group_y1 = affines.transform_bounds(to_device, operation.x0, operation.y0, operation.x1, operation.y1)
	local left, top = round(group_x0), round(group_y0)
	local x0, y0, x1, y1 = max(left, painter.x0), max(top, painter.y0), min(round(group_x1), painter.x1), min(round(group_y1), painter.y1)
	if x0 >= x1 or y0 >= y1 then return end
	local content_x0, content_y0, content_x1, content_y1 = affines.transform_bounds(to_device, content_rect.x, content_rect.y, content_rect.x + content_rect.width, content_rect.y + content_rect.height)
	local plan = filter.create_filter_plan(operation.filter, sqrt(abs(to_device.a * to_device.d - to_device.b * to_device.c)), x0, y0, x1, y1, { x0 = content_x0, y0 = content_y0, x1 = content_x1, y1 = content_y1 }, left, top)
	painter:draw_filtered_group(plan, x0, y0, x1, y1, function(on)
		--: is(on, Painter)
		local content_scale, content_area = plan.content_scale, plan.content_area
		local filter_placement = { to_device = affines.multiply({ a = content_scale, b = 0, c = 0, d = content_scale, e = -content_area.x, f = -content_area.y }, to_device), pixel_alignment = nil } --: is(filter_placement, painters.ContentPlacement)
		if pixel_alignment then filter_placement = shapes.create_aligned_placement(pixel_alignment.origin_x - content_area.x / (pixel_alignment.scale * content_scale), pixel_alignment.origin_y - content_area.y / (pixel_alignment.scale * content_scale), pixel_alignment.scale * content_scale) end
		drawing.contents(on, content, filter_placement, glyphs, nesting_depth + 1)
	end)
end

-- draw_op for places that aren't just an origin and a scale.
local function draw_transformed_operation(painter, operation, placement, glyphs, nesting_depth)
	--: is(painter, Painter)
	--: is(operation, DrawingOperation)
	--: is(placement, painters.ContentPlacement)
	--: is(glyphs, GlyphImages)
	--: returns()
	local to_device = placement.to_device
	if operation.discriminator == "fill" then
		shapes.draw_shape(painter, { x = operation.x, y = operation.y, width = operation.width, height = operation.height }, operation.color, placement)
	elseif operation.discriminator == "round_rect" then
		local radius, border_width, border, fill = max(0, min(operation.r, operation.width / 2, operation.height / 2)), operation.bw, operation.border, operation.fill
		if not border then border_width = 0 end
		if fill then
			shapes.draw_shape(painter, { x = operation.x + border_width, y = operation.y + border_width, width = operation.width - 2 * border_width, height = operation.height - 2 * border_width, corner_radius = max(0, radius - border_width) }, fill, placement)
		end
		if border and border_width > 0 then shapes.draw_shape(painter, { x = operation.x, y = operation.y, width = operation.width, height = operation.height, corner_radius = radius, border = border_width }, border, placement) end
	elseif operation.discriminator == "stroke" then
		local device_points, points = {}, operation.points
		for index = 1, #points - 1, 2 do
			local x, y = points[index] or 0, points[index + 1] or 0
			device_points[index], device_points[index + 1] = to_device.a * x + to_device.c * y + to_device.e, to_device.b * x + to_device.d * y + to_device.f
		end
		-- The line width stays uniform, also when skewed.
		painter:stroke(device_points, operation.t * sqrt(abs(to_device.a * to_device.d - to_device.b * to_device.c)), operation.color)
	elseif operation.discriminator == "text" or operation.discriminator == "line" then
		if to_device.b == 0 and to_device.c == 0 and to_device.a == to_device.d and to_device.a > 0 then
			-- For pure scaling, it's rendered at the new scale.
			draw_text(painter, glyphs, operation, operation.x + to_device.e / to_device.a, operation.y + to_device.f / to_device.a, to_device.a)
			return
		end
		local function draw_text_lines(on, color, is_single_color)
			--: is(on, Painter)
			--: is(is_single_color, Boolean)
			--: returns()
			if operation.discriminator == "line" then
				draw_transformed_line(on, glyphs, operation.line, operation.size, operation.x, operation.y, placement, color, not is_single_color and operation.colors or nil)
			else
				for _, line in ipairs(operation.layout.lines) do
					draw_transformed_line(on, glyphs, line, operation.layout.size, operation.x + line.x, operation.y + line.top, placement, color, nil)
				end
			end
		end
		draw_text_lines(painter, operation.color, false)
		local color_override = operation.color_override
		if not color_override then return end
		for _, rect in ipairs(color_override.recolored_rects) do
			local clip_shape = { x = operation.x + rect.x, y = operation.y + rect.y, width = rect.width, height = rect.height }
			--: is(clip_shape, shapes.Shape)
			local x0, y0, x1, y1 = calculate_placed_bounds(placement, operation.x + rect.x, operation.y + rect.y, operation.x + rect.x + rect.width, operation.y + rect.y + rect.height)
			draw_composited(painter, x0, y0, x1, y1, placement, clip_shape, 1, "normal", false, true, nesting_depth, function(on) draw_text_lines(on, color_override.color, true) end)
		end
	elseif operation.discriminator == "image" then
		local w, h = operation.x1 - operation.x0, operation.y1 - operation.y0
		shapes.draw_shape(painter, { x = operation.x, y = operation.y, width = w, height = h }, { discriminator = "picture", image = operation.image, x = operation.x, y = operation.y, width = w, height = h }, placement)
	elseif operation.discriminator == "shape" then
		shapes.draw_shape(painter, operation.shape, operation.paint, placement)
	elseif operation.discriminator == "bent" then
		draw_distorted(painter, operation, placement, glyphs, nesting_depth)
	elseif operation.discriminator == "filtered" then
		draw_filtered(painter, operation, placement, glyphs, nesting_depth)
	else
		draw_group(painter, operation, placement, glyphs, nesting_depth)
	end
end

-- place: the origin and scale as a place, if it already exists.
local function draw_operation(painter, operation, placement, origin_x, origin_y, scale, glyphs, nesting_depth)
	--: is(painter, Painter)
	--: is(operation, DrawingOperation)
	--: is(placement, Optional(painters.ContentPlacement))
	--: is(glyphs, GlyphImages)
	--: returns()
	if operation.discriminator == "fill" then
		local x0, y0, x1, y1 = round_to_device_pixels(origin_x + operation.x, origin_y + operation.y, operation.width, operation.height, scale)
		painter:fill(x0, y0, x1 - x0, y1 - y0, operation.color)
	elseif operation.discriminator == "round_rect" then
		local x0, y0, x1, y1 = round_to_device_pixels(origin_x + operation.x, origin_y + operation.y, operation.width, operation.height, scale)
		painter:round_rect(x0, y0, x1 - x0, y1 - y0, operation.r * scale, operation.fill, operation.bw * scale, operation.border)
	elseif operation.discriminator == "stroke" then
		local device_points = {}
		for index, value in ipairs(operation.points) do device_points[index] = ((index % 2 == 1 and origin_x or origin_y) + value) * scale end
		painter:stroke(device_points, operation.t * scale, operation.color)
	elseif operation.discriminator == "text" or operation.discriminator == "line" then
		draw_text(painter, glyphs, operation, origin_x + operation.x, origin_y + operation.y, scale)
	elseif operation.discriminator == "image" then
		painter:image(operation.image.pixels, operation.image.width, operation.image.height, round((origin_x + operation.x) * scale), round((origin_y + operation.y) * scale), operation.is_opaque)
	elseif operation.discriminator == "shape" then
		shapes.draw_shape(painter, operation.shape, operation.paint, placement or shapes.create_aligned_placement(origin_x, origin_y, scale))
	elseif operation.discriminator == "bent" then
		draw_distorted(painter, operation, placement or shapes.create_aligned_placement(origin_x, origin_y, scale), glyphs, nesting_depth)
	elseif operation.discriminator == "filtered" then
		draw_filtered(painter, operation, placement or shapes.create_aligned_placement(origin_x, origin_y, scale), glyphs, nesting_depth)
	else
		draw_group(painter, operation, placement or shapes.create_aligned_placement(origin_x, origin_y, scale), glyphs, nesting_depth)
	end
end

local function get_bounding_box_index(content)
	--: is(content, DisplayListContent)
	--: returns(Optional(bounding_box_index.BoundingBoxIndex))
	local bounding_boxes = content.tree
	if not bounding_boxes and #content.ops >= MIN_OPERATIONS_FOR_INDEX then
		local operation_bounds = {}
		--: is(operation_bounds, List(bounding_box_index.BoundingBox))
		for index, operation in ipairs(content.ops) do operation_bounds[index] = operation end
		bounding_boxes = bounding_box_index(operation_bounds)
		content.tree = bounding_boxes
	end
	return bounding_boxes
end

local function draw_operations(painter, content, placement, origin_x, origin_y, scale, glyphs, nesting_depth)
	--: is(painter, Painter)
	--: is(content, DisplayListContent)
	--: is(placement, Optional(painters.ContentPlacement))
	--: is(glyphs, GlyphImages)
	--: returns()
	local operations, bounding_boxes = content.ops, get_bounding_box_index(content)
	-- The clip in list coordinates, plus the pixels that device_box allows.
	local clip_x0, clip_y0, clip_x1, clip_y1 = (painter.x0 - 2) / scale - origin_x, (painter.y0 - 2) / scale - origin_y, (painter.x1 + 2) / scale - origin_x, (painter.y1 + 2) / scale - origin_y
	local index = 1
	--: is(index, Optional(Number))
	while index do
		if bounding_boxes then index = bounding_boxes:find_next_candidate(index, clip_x0, clip_y0, clip_x1, clip_y1) end
		local operation = index and operations[index]
		if not index or not operation then return end
		local x0, y0, x1, y1 = calculate_device_bounds(operation.x0, operation.y0, operation.x1, operation.y1, origin_x, origin_y, scale)
		if x0 < painter.x1 and x1 > painter.x0 and y0 < painter.y1 and y1 > painter.y0 then draw_operation(painter, operation, placement, origin_x, origin_y, scale, glyphs, nesting_depth) end
		index = index + 1
	end
end

-- Draws the content of a list at place, nested in depth - 1 groups.
function drawing.contents(painter, content, placement, glyphs, nesting_depth)
	--: is(painter, Painter)
	--: is(content, DisplayListContent)
	--: is(placement, painters.ContentPlacement)
	--: is(glyphs, GlyphImages)
	local pixel_alignment = placement.pixel_alignment
	if pixel_alignment then return draw_operations(painter, content, placement, pixel_alignment.origin_x, pixel_alignment.origin_y, pixel_alignment.scale, glyphs, nesting_depth) end
	local from_device = affines.invert(placement.to_device)
	if not from_device then return end
	local clip_x0, clip_y0, clip_x1, clip_y1 = affines.transform_bounds(from_device, painter.x0 - 2, painter.y0 - 2, painter.x1 + 2, painter.y1 + 2)
	local operations, bounding_boxes, index = content.ops, get_bounding_box_index(content), 1
	--: is(index, Optional(Number))
	while index do
		if bounding_boxes then index = bounding_boxes:find_next_candidate(index, clip_x0, clip_y0, clip_x1, clip_y1) end
		local operation = index and operations[index]
		if not index or not operation then return end
		local x0, y0, x1, y1 = calculate_placed_bounds(placement, operation.x0, operation.y0, operation.x1, operation.y1)
		if x0 < painter.x1 and x1 > painter.x0 and y0 < painter.y1 and y1 > painter.y0 then draw_transformed_operation(painter, operation, placement, glyphs, nesting_depth) end
		index = index + 1
	end
end

-- The rows of the device pixels a, b, c, d in which every pixel is overwritten by an opaque image that is drawn at a whole pixel: from, to. None if to <= from.
local function find_overwritten_rows_in_content(content, origin_x, origin_y, scale, region_x0, region_y0, region_x1, region_y1)
	--: is(content, DisplayListContent)
	--: is(origin_x, Number); is(origin_y, Number); is(scale, Number); is(region_x0, Number); is(region_y0, Number); is(region_x1, Number); is(region_y1, Number)
	--: returns(Number, Number)
	local first_row, end_row = region_y0, region_y0
	if not content.has_opaque then return first_row, end_row end
	local function keep_if_taller(top, bottom)
		top, bottom = max(region_y0, top), min(region_y1, bottom)
		if bottom - top > end_row - first_row then first_row, end_row = top, bottom end
	end
	for _, operation in ipairs(content.ops) do
		if operation.discriminator == "image" then
			local x, y = round((origin_x + operation.x) * scale), round((origin_y + operation.y) * scale)
			if operation.is_opaque and x <= region_x0 and x + operation.image.width >= region_x1 then keep_if_taller(y, y + operation.image.height) end
		elseif operation.discriminator == "group" and not operation.map and not operation.movable and operation.solid >= 1 and operation.blend == "normal" then
			local x, y, clip_shape, top, bottom = origin_x + operation.x, origin_y + operation.y, operation.clip_shape, region_y0, region_y1
			if clip_shape then
				local x0, y0, w, h, corner_radius = clip_shape.x, clip_shape.y, clip_shape.width, clip_shape.height, clip_shape.corner_radius or 0
				if not (x0 and y0 and w and h) or clip_shape.corners or clip_shape.blur or clip_shape.border or clip_shape.hole or (x + x0) * scale > region_x0 or (x + x0 + w) * scale < region_x1 then continue end
				-- Between the round corners, with a pixel for their rounding.
				local rounding_margin = corner_radius > 0 and 1 or 0
				top, bottom = ceil((y + y0 + corner_radius) * scale) + rounding_margin, floor((y + y0 + h - corner_radius) * scale) - rounding_margin
			end
			local content_first_row, content_end_row = find_overwritten_rows_in_content(operation.contents, x, y, scale, region_x0, region_y0, region_x1, region_y1)
			keep_if_taller(max(content_first_row, top), min(content_end_row, bottom))
		else
			-- Anything else is only drawn over what was there.
		end
	end
	return first_row, end_row
end

-- The rows from, to of the device pixels x0, y0, x1, y1 where nothing of what was there can be seen after the list is drawn, as far as that's easy to
-- tell. Its origin is at 0, 0.
function DisplayList:find_overwritten_rows(x0, y0, x1, y1, scale) return find_overwritten_rows_in_content(close_content(self), 0, 0, scale, x0, y0, x1, y1) end

-- Draws the list with a painter (draw.painter, its clip already set) with its
-- origin at logical (ox, oy), scale device pixels per logical pixel. glyphs:
-- the glyph images (text.glyphs) text is drawn with.
function DisplayList:draw_with_painter(painter, origin_x, origin_y, scale, glyphs)
	--: is(painter, Painter)
	--: is(glyphs, GlyphImages)
	--: returns()
	-- Most lists don't need a place, and every frame replays all of them.
	draw_operations(painter, close_content(self), nil, origin_x, origin_y, scale, glyphs, 1)
end

-- The same onto surface s (clip already set).
function DisplayList:draw_on_surface(surface, origin_x, origin_y, scale, glyphs)
	--: is(surface, raster.Surface)
	--: is(glyphs, GlyphImages)
	--: returns()
	self:draw_with_painter(cpu_painter(surface), origin_x, origin_y, scale, glyphs)
end

return M
