-- Renders any region of an svg.scene at any scale.
--
-- Shapes are antialiased by coverage and composited one by one. As in browsers, the background is slightly visible between shapes that only
-- touch each other.
local affine = require("draw.affine")
local bounding_box_indexes = require("draw.bounding_box_index")
local cover = require("svg.polygon_coverage")
local filters = require("svg.filters")
local harfbuzz = require("text.harfbuzz")
local layering = require("svg.pixel_layers")
local memories = require("bind.memory")
local paths = require("svg.paths")
local svg_scene = require("svg.scene")
local stroke = require("svg.stroke")

local M = {}

--: local Affine = harfbuzz.AffineTransform
--: local BoundingBox = bounding_box_indexes.BoundingBox
--: local Clip = svg_scene.ClipPath
--: local Gradient = svg_scene.SvgGradient
--: local Group = svg_scene.SceneGroup
--: local Layer = layering.PixelLayer
--: local Node = svg_scene.SceneNode
--: local Paint = svg_scene.SvgPaint
--: local Pattern = svg_scene.SvgPattern
--: local Shape = svg_scene.SceneShape
-- The pixels of the target that may be painted. region_coverage: How much of each pixel is visible, or nil if all of them are entirely
-- visible. It covers at least these pixels.
--: ClippedRegion = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, region_coverage = Optional(Layer) }
-- paint_source(y, start_x, end_x): Writes the premultiplied RGBA colors of the pixels from start_x to before end_x to
-- ScenePainter.row_colors.
--: PaintSource = Function({ Number, Number, Number }, {})

local abs, ceil, floor, max, min, sqrt = math.abs, math.ceil, math.floor, math.max, math.min, math.sqrt

local CURVE_TOLERANCE_PIXELS = 0.05
-- MAX_LAYER_BYTES: For all layers that are in use at the same time.
-- MAX_FILTER_PIXELS, MAX_TILE_PIXELS: Filters and pattern tiles that need more pixels are rendered at a lower resolution.
local MAX_LAYER_BYTES, MAX_FILTER_PIXELS, MAX_TILE_PIXELS = 2 ^ 29, 2 ^ 21, 2 ^ 20
-- Thinner strokes are drawn with this width and proportionally lower opacity.
local MIN_STROKE_WIDTH_PIXELS = 0.25
local GRADIENT_STEPS = 1024
-- The limit for nested patterns and masks, because each level can multiply the work.
local MAX_NESTING_DEPTH = 12

local IDENTITY = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } --: is(IDENTITY, Affine)

local ScenePainter = {}
ScenePainter.__index = ScenePainter

-- bgra_bytes: Four bytes per pixel, premultiplied by alpha.
--: EmbeddedImageLevel = { width = Number, height = Number, bgra_bytes = memories.Bytes }

-- embedded_images: By data URL. Images that aren't in it are left out.
function M.create_scene_painter(memory, scene, embedded_images)
	--: is(memory, memories.Memory); is(scene, svg_scene.SvgScene); is(embedded_images, Map(String, EmbeddedImageLevel))
	--: returns(ScenePainter)
	local image_levels_by_url, gradient_colors = {}, {} --: is(image_levels_by_url, Map(String, List(EmbeddedImageLevel))); is(gradient_colors, Map(Gradient, memories.Floats))
	return setmetatable({ memory = memory, scene = scene, embedded_images = embedded_images, image_levels_by_url = image_levels_by_url, gradient_colors = gradient_colors, layer_pool = layering.create_pixel_layer_pool(memory, MAX_LAYER_BYTES), row_colors = memory.Floats(4), scene_scale = 1, nesting_depth = 0 }, ScenePainter)
end

local function get_scales(transform)
	--: is(transform, Affine)
	--: returns(Number, Number)
	return sqrt(transform.a * transform.a + transform.b * transform.b), sqrt(transform.c * transform.c + transform.d * transform.d)
end

local function create_bounding_box_transform(box)
	--: is(box, BoundingBox)
	--: returns(Affine)
	return { a = box.x1 - box.x0, b = 0, c = 0, d = box.y1 - box.y0, e = box.x0, f = box.y0 }
end

-- Returns the part of the region that a transformed box touches, or nil if there is none. margin: Extends the box, in pixels.
local function find_visible_region(region, box, transform, margin)
	--: is(region, ClippedRegion); is(box, Optional(BoundingBox)); is(transform, Affine); is(margin, Number)
	--: returns(Optional(ClippedRegion))
	if not box then return nil end
	local x0, y0, x1, y1 = affine.transform_bounds(transform, box.x0, box.y0, box.x1, box.y1)
	-- NaN.
	if not (x0 == x0 and y0 == y0 and x1 == x1 and y1 == y1) then return nil end
	local left, top, right, bottom = max(region.x0, floor(max(-1e9, x0) - margin)), max(region.y0, floor(max(-1e9, y0) - margin)), min(region.x1, ceil(min(1e9, x1) + margin)), min(region.y1, ceil(min(1e9, y1) + margin))
	if left >= right or top >= bottom then return nil end
	return { x0 = left, y0 = top, x1 = right, y1 = bottom, region_coverage = region.region_coverage }
end

-- Sources -------------------------------------------------------------------

function ScenePainter:get_gradient_colors(gradient)
	--: is(gradient, Gradient)
	--: returns(memories.Floats)
	local cached_colors = self.gradient_colors[gradient]
	if cached_colors then return cached_colors end
	local colors, stops, stop_index = self.memory.Floats(4 * (GRADIENT_STEPS + 1)), gradient.stops, 1
	for i = 0, GRADIENT_STEPS do
		local offset = i / GRADIENT_STEPS
		local stop, next_stop = stops[stop_index], stops[stop_index + 1]
		while next_stop and next_stop.stop_offset <= offset do
			stop_index = stop_index + 1
			stop, next_stop = next_stop, stops[stop_index + 1]
		end
		if stop then
			local red, green, blue, alpha = stop.red, stop.green, stop.blue, stop.alpha
			if next_stop and offset > stop.stop_offset and next_stop.stop_offset > stop.stop_offset then
				local fraction = (offset - stop.stop_offset) / (next_stop.stop_offset - stop.stop_offset)
				red, green, blue, alpha = red + (next_stop.red - red) * fraction, green + (next_stop.green - green) * fraction, blue + (next_stop.blue - blue) * fraction, alpha + (next_stop.alpha - alpha) * fraction
			end
			colors:set(4 * i, red * alpha) colors:set(4 * i + 1, green * alpha) colors:set(4 * i + 2, blue * alpha) colors:set(4 * i + 3, alpha)
		end
	end
	self.gradient_colors[gradient] = colors
	return colors
end

function ScenePainter:create_gradient_source(gradient, box, transform)
	--: is(gradient, Gradient); is(box, BoundingBox); is(transform, Affine)
	--: returns(Optional(PaintSource))
	local gradient_transform = transform
	if gradient.uses_bounding_box_units then
		if not (box.x1 > box.x0 and box.y1 > box.y0) then return nil end
		gradient_transform = affine.multiply(gradient_transform, create_bounding_box_transform(box))
	end
	local inverse_transform = paths.invert_with_relative_tolerance(affine.multiply(gradient_transform, gradient.transform))
	if not inverse_transform then
		return nil
	end
	local colors, row_colors, spread_method = self:get_gradient_colors(gradient), self.row_colors, gradient.spread_method
	local a, b, c, d, e, f = inverse_transform.a, inverse_transform.b, inverse_transform.c, inverse_transform.d, inverse_transform.e, inverse_transform.f
	local function set_color(row_offset, offset)
		--: is(row_offset, Number); is(offset, Number)
		--: returns()
		if spread_method == "repeat" then offset = offset - floor(offset) elseif spread_method == "reflect" then
			offset = offset - 2 * floor(offset / 2)
			if offset > 1 then offset = 2 - offset end
		end
		-- NaN gets the last color.
		local color_index = 4 * floor((offset < 0 and 0 or offset < 1 and offset or 1) * GRADIENT_STEPS + 0.5)
		row_colors:set(row_offset, colors:get(color_index)) row_colors:set(row_offset + 1, colors:get(color_index + 1)) row_colors:set(row_offset + 2, colors:get(color_index + 2)) row_colors:set(row_offset + 3, colors:get(color_index + 3))
	end
	if not gradient.is_radial then
		local x1, y1, dx, dy = gradient.gradient_start_x, gradient.gradient_start_y, gradient.gradient_end_x - gradient.gradient_start_x, gradient.gradient_end_y - gradient.gradient_start_y
		local length_squared = dx * dx + dy * dy
		if length_squared == 0 then return function(_, start_x, end_x) for x = start_x, end_x - 1 do set_color(4 * (x - start_x), 1) end end end
		dx, dy = dx / length_squared, dy / length_squared
		return function(y, start_x, end_x)
			local row_offset = (c * (y + 0.5) + e - x1) * dx + (d * (y + 0.5) + f - y1) * dy
			local offset_per_pixel = a * dx + b * dy
			for x = start_x, end_x - 1 do set_color(4 * (x - start_x), row_offset + (x + 0.5) * offset_per_pixel) end
		end
	end
	local center_x, center_y, radius, focal_radius = gradient.gradient_end_x, gradient.gradient_end_y, gradient.end_radius, gradient.start_radius
	local focal_x, focal_y = gradient.focal_x, gradient.focal_y
	if radius <= 0 then return function(_, start_x, end_x) for x = start_x, end_x - 1 do set_color(4 * (x - start_x), 1) end end end
	-- A focal point outside the circle is moved to its edge.
	local focal_distance = sqrt((focal_x - center_x) ^ 2 + (focal_y - center_y) ^ 2)
	local max_focal_distance = max(0, radius - focal_radius) * 0.999
	if focal_distance > max_focal_distance then
		local factor = focal_distance > 0 and max_focal_distance / focal_distance or 0
		focal_x, focal_y = center_x + (focal_x - center_x) * factor, center_y + (focal_y - center_y) * factor
	end
	-- The circles between that around the focus and the outer one: |p - (f + t (c - f))| = fr + t (r - fr).
	local center_dx, center_dy, radius_difference = center_x - focal_x, center_y - focal_y, radius - focal_radius
	local quadratic_a = center_dx * center_dx + center_dy * center_dy - radius_difference * radius_difference
	return function(y, start_x, end_x)
		for x = start_x, end_x - 1 do
			local px, py = a * (x + 0.5) + c * (y + 0.5) + e - focal_x, b * (x + 0.5) + d * (y + 0.5) + f - focal_y
			local quadratic_b, quadratic_c = px * center_dx + py * center_dy + focal_radius * radius_difference, px * px + py * py - focal_radius * focal_radius
			local offset = 1
			if abs(quadratic_a) < 1e-12 then offset = quadratic_b ~= 0 and quadratic_c / (2 * quadratic_b) or 1 else
				local discriminant = quadratic_b * quadratic_b - quadratic_a * quadratic_c
				-- quadratic_a is negative, because the focal circle is inside the end circle.
				if discriminant >= 0 then offset = (quadratic_b - sqrt(discriminant)) / quadratic_a end
			end
			set_color(4 * (x - start_x), offset)
		end
	end
end

-- Samples a layer with bilinear interpolation. inverse_transform: From the target to the layer. is_repeated: Whether the layer is tiled.
function ScenePainter:create_layer_source(layer, inverse_transform, is_repeated)
	--: is(layer, Layer); is(inverse_transform, Affine); is(is_repeated, Boolean)
	--: returns(PaintSource)
	local values, width, height, row_colors = layer.values, layer.width, layer.height, self.row_colors
	local a, b, c, d, e, f = inverse_transform.a, inverse_transform.b, inverse_transform.c, inverse_transform.d, inverse_transform.e, inverse_transform.f
	return function(y, start_x, end_x)
		for x = start_x, end_x - 1 do
			local source_x, source_y = a * (x + 0.5) + c * (y + 0.5) + e - 0.5, b * (x + 0.5) + d * (y + 0.5) + f - 0.5
			local left_column, top_row = floor(source_x), floor(source_y)
			local right_weight, bottom_weight = source_x - left_column, source_y - top_row
			local right_column, bottom_row = left_column + 1, top_row + 1
			if is_repeated then left_column, top_row, right_column, bottom_row = left_column % width, top_row % height, right_column % width, bottom_row % height
			else left_column, top_row, right_column, bottom_row = max(0, min(width - 1, left_column)), max(0, min(height - 1, top_row)), max(0, min(width - 1, right_column)), max(0, min(height - 1, bottom_row)) end
			local top_left, top_right, bottom_left, bottom_right, offset = 4 * (top_row * width + left_column), 4 * (top_row * width + right_column), 4 * (bottom_row * width + left_column), 4 * (bottom_row * width + right_column), 4 * (x - start_x)
			for channel = 0, 3 do row_colors:set(offset + channel, (values:get(top_left + channel) * (1 - right_weight) + values:get(top_right + channel) * right_weight) * (1 - bottom_weight) + (values:get(bottom_left + channel) * (1 - right_weight) + values:get(bottom_right + channel) * right_weight) * bottom_weight) end
		end
	end
end

-- Samples an embedded image. If it is reduced, a mipmap level is used, so that no pixel is skipped.
function ScenePainter:create_image_source(image, transform)
	--: is(image, svg_scene.SceneImage); is(transform, Affine)
	--: returns(Optional(PaintSource))
	local original_level = self.embedded_images[image.data_url]
	if not original_level then return nil end
	local scale_x, scale_y = get_scales(affine.multiply(transform, { a = image.width / original_level.width, b = 0, c = 0, d = image.height / original_level.height, e = 0, f = 0 }))
	local image_levels = self.image_levels_by_url[image.data_url] or { original_level }
	local level_index, scale = 1, min(1, max(scale_x, scale_y))
	while scale < 0.5 do
		scale, level_index = scale * 2, level_index + 1
		local previous_level = image_levels[level_index - 1]
		if not previous_level or previous_level.width == 1 and previous_level.height == 1 then
			level_index = level_index - 1
			break
		end
		if not image_levels[level_index] then
			local width, height = max(1, floor(previous_level.width / 2)), max(1, floor(previous_level.height / 2))
			local bytes, previous_bytes = self.memory.Bytes(4 * width * height), previous_level.bgra_bytes
			for y = 0, height - 1 do
				local y0, y1 = min(previous_level.height - 1, 2 * y) * previous_level.width, min(previous_level.height - 1, 2 * y + 1) * previous_level.width
				for x = 0, width - 1 do
					local x0, x1 = min(previous_level.width - 1, 2 * x), min(previous_level.width - 1, 2 * x + 1)
					for k = 0, 3 do bytes:set(4 * (y * width + x) + k, floor((previous_bytes:get(4 * (y0 + x0) + k) + previous_bytes:get(4 * (y0 + x1) + k) + previous_bytes:get(4 * (y1 + x0) + k) + previous_bytes:get(4 * (y1 + x1) + k) + 2) / 4)) end
				end
			end
			local new_level = { width = width, height = height, bgra_bytes = bytes } --: is(new_level, EmbeddedImageLevel)
			image_levels[level_index] = new_level
		end
	end
	self.image_levels_by_url[image.data_url] = image_levels
	local image_level = image_levels[level_index]
	if not image_level then return nil end
	local inverse_transform = paths.invert_with_relative_tolerance(affine.multiply(transform, { a = image.width / image_level.width, b = 0, c = 0, d = image.height / image_level.height, e = 0, f = 0 }))
	if not inverse_transform then return nil end
	local bytes, width, height, row_colors = image_level.bgra_bytes, image_level.width, image_level.height, self.row_colors
	local a, b, c, d, e, f, is_pixelated = inverse_transform.a, inverse_transform.b, inverse_transform.c, inverse_transform.d, inverse_transform.e, inverse_transform.f, image.is_pixelated and scale >= 1
	return function(y, start_x, end_x)
		for x = start_x, end_x - 1 do
			local source_x, source_y = a * (x + 0.5) + c * (y + 0.5) + e - 0.5, b * (x + 0.5) + d * (y + 0.5) + f - 0.5
			if is_pixelated then source_x, source_y = floor(source_x + 0.5), floor(source_y + 0.5) end
			local column, row = floor(source_x), floor(source_y)
			local right_weight, bottom_weight = source_x - column, source_y - row
			local left_column, top_row, right_column, bottom_row = max(0, min(width - 1, column)), max(0, min(height - 1, row)), max(0, min(width - 1, column + 1)), max(0, min(height - 1, row + 1))
			local top_left, top_right, bottom_left, bottom_right, offset = 4 * (top_row * width + left_column), 4 * (top_row * width + right_column), 4 * (bottom_row * width + left_column), 4 * (bottom_row * width + right_column), 4 * (x - start_x)
			for channel = 0, 3 do
				-- From BGRA to RGBA.
				local component = (bytes:get(top_left + channel) * (1 - right_weight) + bytes:get(top_right + channel) * right_weight) * (1 - bottom_weight) + (bytes:get(bottom_left + channel) * (1 - right_weight) + bytes:get(bottom_right + channel) * right_weight) * bottom_weight
				row_colors:set(offset + (channel == 3 and 3 or 2 - channel), component / 255)
			end
		end
	end
end

-- Painting --------------------------------------------------------------------

-- Paints the covered pixels with paint_source, or with the color if that is nil. alpha applies to both.
function ScenePainter:fill_coverage(coverage, is_even_odd, region, target, red, green, blue, alpha, paint_source)
	--: is(coverage, cover.PolygonCoverage); is(is_even_odd, Boolean); is(region, ClippedRegion); is(target, Layer); is(red, Number); is(green, Number); is(blue, Number); is(alpha, Number); is(paint_source, Optional(PaintSource))
	--: returns()
	local values, target_width, region_coverage, row_colors = target.values, target.width, region.region_coverage, self.row_colors
	local premultiplied_red, premultiplied_green, premultiplied_blue = red * alpha, green * alpha, blue * alpha
	coverage:visit_covered_rows(is_even_odd, function(y, row_coverage, start_x, end_x)
		local target_offset, first_coverage_index = 4 * ((y - target.y0) * target_width + start_x - target.x0), start_x - coverage.x0
		local mask_values, mask_offset = region_coverage and region_coverage.values, region_coverage and (y - region_coverage.y0) * region_coverage.width + start_x - region_coverage.x0 or 0
		if paint_source then
			paint_source(y, start_x, end_x)
			for i = 0, end_x - start_x - 1 do
				local pixel_coverage = row_coverage:get(first_coverage_index + i) * alpha
				if mask_values then pixel_coverage = pixel_coverage * mask_values:get(mask_offset + i) end
				if pixel_coverage > 0 then
					local pixel_offset, color_offset = target_offset + 4 * i, 4 * i
					local remaining_backdrop = 1 - row_colors:get(color_offset + 3) * pixel_coverage
					values:set(pixel_offset, values:get(pixel_offset) * remaining_backdrop + row_colors:get(color_offset) * pixel_coverage) values:set(pixel_offset + 1, values:get(pixel_offset + 1) * remaining_backdrop + row_colors:get(color_offset + 1) * pixel_coverage)
					values:set(pixel_offset + 2, values:get(pixel_offset + 2) * remaining_backdrop + row_colors:get(color_offset + 2) * pixel_coverage) values:set(pixel_offset + 3, values:get(pixel_offset + 3) * remaining_backdrop + row_colors:get(color_offset + 3) * pixel_coverage)
				end
			end
			return
		end
		for i = 0, end_x - start_x - 1 do
			local pixel_coverage = row_coverage:get(first_coverage_index + i)
			if mask_values then pixel_coverage = pixel_coverage * mask_values:get(mask_offset + i) end
			if pixel_coverage > 0 then
				local pixel_offset, remaining_backdrop = target_offset + 4 * i, 1 - alpha * pixel_coverage
				values:set(pixel_offset, values:get(pixel_offset) * remaining_backdrop + premultiplied_red * pixel_coverage) values:set(pixel_offset + 1, values:get(pixel_offset + 1) * remaining_backdrop + premultiplied_green * pixel_coverage) values:set(pixel_offset + 2, values:get(pixel_offset + 2) * remaining_backdrop + premultiplied_blue * pixel_coverage) values:set(pixel_offset + 3, values:get(pixel_offset + 3) * remaining_backdrop + alpha * pixel_coverage)
			end
		end
	end)
end

function ScenePainter:paint_coverage(coverage, is_even_odd, region, target, paint, bounding_box, transform, alpha)
	--: is(coverage, cover.PolygonCoverage); is(is_even_odd, Boolean); is(region, ClippedRegion); is(target, Layer); is(paint, Paint); is(bounding_box, BoundingBox); is(transform, Affine); is(alpha, Number)
	--: returns()
	local total_alpha = paint.alpha * alpha
	if self.row_colors:size() < 4 * (region.x1 - region.x0) then self.row_colors = self.memory.Floats(4 * (region.x1 - region.x0)) end
	if paint.gradient then
		local gradient = paint.gradient
		local paint_source = gradient and self:create_gradient_source(gradient, bounding_box, transform)
		if paint_source then self:fill_coverage(coverage, is_even_odd, region, target, 0, 0, 0, total_alpha, paint_source) end
	elseif paint.pattern then
		local pattern = paint.pattern
		local layer = pattern and self:create_pattern_layer(pattern, bounding_box, transform, region)
		if layer then
			self:fill_coverage(coverage, is_even_odd, region, target, 0, 0, 0, total_alpha, self:create_layer_source(layer, { a = 1, b = 0, c = 0, d = 1, e = -layer.x0, f = -layer.y0 }, false))
			self.layer_pool:release_layer(layer)
		end
	else self:fill_coverage(coverage, is_even_odd, region, target, paint.red, paint.green, paint.blue, total_alpha, nil) end
end

function ScenePainter:paint_shape(shape, transform, region, target, alpha)
	--: is(shape, Shape); is(transform, Affine); is(region, ClippedRegion); is(target, Layer); is(alpha, Number)
	--: returns()
	local visible_region = find_visible_region(region, shape.ink_box, transform, 1)
	if not visible_region then return end
	local coverage = cover.create_polygon_coverage(self.memory, visible_region.x0, visible_region.y0, visible_region.x1, visible_region.y1)
	local function paint_fill()
		local paint = shape.fill
		if not paint then return end
		coverage:clear()
		for _, subpath in ipairs(paths.flatten_path(shape.path, transform, CURVE_TOLERANCE_PIXELS)) do coverage:add_polygon(subpath.points) end
		self:paint_coverage(coverage, shape.is_even_odd, visible_region, target, paint, shape.bounding_box, transform, alpha)
	end
	local function paint_stroke()
		local shape_stroke = shape.stroke
		if not shape_stroke then return end
		coverage:clear()
		local scale_x, scale_y = get_scales(transform)
		local scale = max(1e-12, sqrt(abs(transform.a * transform.d - transform.b * transform.c)))
		if shape_stroke.is_non_scaling then scale = self.scene_scale end
		local width, alpha_factor = shape_stroke.stroke_width, 1
		if width * scale < MIN_STROKE_WIDTH_PIXELS then width, alpha_factor = MIN_STROKE_WIDTH_PIXELS / scale, width * scale / MIN_STROKE_WIDTH_PIXELS end
		local subpaths = paths.flatten_path(shape.path, shape_stroke.is_non_scaling and transform or IDENTITY, shape_stroke.is_non_scaling and CURVE_TOLERANCE_PIXELS or CURVE_TOLERANCE_PIXELS / max(1e-12, scale_x, scale_y))
		local dash_lengths, stroke_scale = shape_stroke.dash_lengths, shape_stroke.is_non_scaling and scale or 1 --: is(dash_lengths, List(Number))
		if stroke_scale ~= 1 then
			dash_lengths = {}
			for i, dash_length in ipairs(shape_stroke.dash_lengths) do dash_lengths[i] = dash_length * stroke_scale end
		end
		for _, polygon in ipairs(stroke.create_stroke_polygons(subpaths, { stroke_width = width * stroke_scale, line_cap = shape_stroke.line_cap, line_join = shape_stroke.line_join, miter_limit = shape_stroke.miter_limit, dash_lengths = dash_lengths, dash_offset = shape_stroke.dash_offset * stroke_scale, tolerance = shape_stroke.is_non_scaling and CURVE_TOLERANCE_PIXELS or CURVE_TOLERANCE_PIXELS / max(1e-12, scale_x, scale_y) })) do
			if not shape_stroke.is_non_scaling then
				for i = 1, #polygon - 1, 2 do
					local x, y = polygon[i] or 0, polygon[i + 1] or 0
					polygon[i], polygon[i + 1] = transform.a * x + transform.c * y + transform.e, transform.b * x + transform.d * y + transform.f
				end
			end
			coverage:add_polygon(polygon)
		end
		self:paint_coverage(coverage, false, visible_region, target, shape_stroke.paint, shape.bounding_box, transform, alpha * alpha_factor)
	end
	if shape.paints_stroke_first then
		paint_stroke()
		paint_fill()
	else
		paint_fill()
		paint_stroke()
	end
end

function ScenePainter:paint_image(image, transform, region, target, alpha)
	--: is(image, svg_scene.SceneImage); is(transform, Affine); is(region, ClippedRegion); is(target, Layer); is(alpha, Number)
	--: returns()
	local visible_region = find_visible_region(region, image.ink_box, transform, 1)
	if not visible_region then return end
	if self.row_colors:size() < 4 * (visible_region.x1 - visible_region.x0) then self.row_colors = self.memory.Floats(4 * (visible_region.x1 - visible_region.x0)) end
	local image_source = self:create_image_source(image, transform)
	if not image_source then return end
	local coverage = cover.create_polygon_coverage(self.memory, visible_region.x0, visible_region.y0, visible_region.x1, visible_region.y1)
	for _, subpath in ipairs(paths.flatten_path(paths.create_rectangle_path(0, 0, image.width, image.height, 0, 0), transform, 1)) do coverage:add_polygon(subpath.points) end
	self:fill_coverage(coverage, false, visible_region, target, 0, 0, 0, alpha, image_source)
end

-- Clipping --------------------------------------------------------------------

-- Adds the coverage of the shapes to a coverage layer. Where several shapes cover a pixel, p and q become p + q - p * q.
function ScenePainter:add_node_coverage(content_nodes, transform, region, destination)
	--: is(content_nodes, List(Node)); is(transform, Affine); is(region, ClippedRegion); is(destination, Layer)
	--: returns()
	for _, node in ipairs(content_nodes) do
		if node.discriminator == "shape" then
			local visible_region = find_visible_region(region, node.bounding_box, transform, 1)
			if visible_region then
				local coverage, region_coverage = cover.create_polygon_coverage(self.memory, visible_region.x0, visible_region.y0, visible_region.x1, visible_region.y1), visible_region.region_coverage
				for _, subpath in ipairs(paths.flatten_path(node.path, transform, CURVE_TOLERANCE_PIXELS)) do coverage:add_polygon(subpath.points) end
				coverage:visit_covered_rows(node.is_even_odd, function(y, row_coverage, start_x, end_x)
					local destination_offset, first_coverage_index = (y - destination.y0) * destination.width + start_x - destination.x0, start_x - coverage.x0
					local mask_offset = region_coverage and (y - region_coverage.y0) * region_coverage.width + start_x - region_coverage.x0 or 0
					for i = 0, end_x - start_x - 1 do
						local pixel_coverage, previous_coverage = row_coverage:get(first_coverage_index + i), destination.values:get(destination_offset + i)
						if region_coverage then pixel_coverage = pixel_coverage * region_coverage.values:get(mask_offset + i) end
						destination.values:set(destination_offset + i, previous_coverage + pixel_coverage - previous_coverage * pixel_coverage)
					end
				end)
			end
		elseif node.discriminator == "group" then
			local node_transform = affine.multiply(transform, node.transform)
			local clipped_region, temporary_layers = self:clip_group_region(node, node_transform, region)
			if clipped_region then self:add_node_coverage(node.content_nodes, node_transform, clipped_region, destination) end
			for _, layer in ipairs(temporary_layers) do self.layer_pool:release_layer(layer) end
		else end
	end
end

-- Returns the rectangle if the nodes are a single one that covers whole pixels, or otherwise nil. Clipping with it needs no coverage layer.
local function find_pixel_aligned_rectangle(content_nodes, transform)
	--: is(content_nodes, List(Node)); is(transform, Affine)
	--: returns(Optional(ClippedRegion))
	local node = content_nodes[1]
	if #content_nodes ~= 1 or not node or node.discriminator ~= "shape" then return nil end
	local path = node.path
	if #path ~= 13 or path[4] ~= paths.LINE_TO or path[7] ~= paths.LINE_TO or path[10] ~= paths.LINE_TO or path[13] ~= paths.CLOSE_PATH or abs(transform.b) + abs(transform.c) > 1e-9 then return nil end
	local x0, y0, x1, y1 = path[2] or 0, path[3] or 0, path[8] or 0, path[9] or 0
	if not (path[5] == x1 and path[6] == y0 and path[11] == x0 and path[12] == y1) and not (path[5] == x0 and path[6] == y1 and path[11] == x1 and path[12] == y0) then return nil end
	local left, top, right, bottom = affine.transform_bounds(transform, min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1))
	local function is_pixel_aligned(coordinate)
		--: is(coordinate, Number)
		--: returns(Boolean)
		return abs(coordinate - floor(coordinate + 0.5)) < 0.02
	end
	if not (is_pixel_aligned(left) and is_pixel_aligned(top) and is_pixel_aligned(right) and is_pixel_aligned(bottom)) then return nil end
	return { x0 = floor(left + 0.5), y0 = floor(top + 0.5), x1 = floor(right + 0.5), y1 = floor(bottom + 0.5), region_coverage = nil }
end

-- Intersects the region with a clip path. Returns nil if nothing is left. Appends the layers that the result uses to temporary_layers, and
-- the caller releases them after painting.
-- bounding_box: That of the clipped object, or nil if it has none.
function ScenePainter:clip_region(clip_path, bounding_box, transform, region, temporary_layers)
	--: is(clip_path, Clip); is(bounding_box, Optional(BoundingBox)); is(transform, Affine); is(region, ClippedRegion); is(temporary_layers, List(Layer))
	--: returns(Optional(ClippedRegion))
	local clip_transform = transform
	if clip_path.uses_bounding_box_units then
		if not bounding_box then return nil end
		clip_transform = affine.multiply(clip_transform, create_bounding_box_transform(bounding_box))
	end
	clip_transform = affine.multiply(clip_transform, clip_path.transform)
	local clip_box = nil --: is(clip_box, Optional(BoundingBox))
	for _, node in ipairs(clip_path.content_nodes) do
		local node_box = nil --: is(node_box, Optional(BoundingBox))
		if node.discriminator == "group" then node_box = svg_scene.transform_box(node.transform, node.bounding_box) else node_box = node.bounding_box end
		local previous_box = clip_box
		if node_box and previous_box then clip_box = { x0 = min(previous_box.x0, node_box.x0), y0 = min(previous_box.y0, node_box.y0), x1 = max(previous_box.x1, node_box.x1), y1 = max(previous_box.y1, node_box.y1) } elseif node_box then clip_box = node_box end
	end
	local clipped_region = find_visible_region(region, clip_box, clip_transform, 0)
	if not clipped_region then return nil end
	local pixel_rectangle = find_pixel_aligned_rectangle(clip_path.content_nodes, clip_transform)
	if pixel_rectangle then
		clipped_region.x0, clipped_region.y0, clipped_region.x1, clipped_region.y1 = max(clipped_region.x0, pixel_rectangle.x0), max(clipped_region.y0, pixel_rectangle.y0), min(clipped_region.x1, pixel_rectangle.x1), min(clipped_region.y1, pixel_rectangle.y1)
		if clipped_region.x0 >= clipped_region.x1 or clipped_region.y0 >= clipped_region.y1 then return nil end
	else
		local clip_coverage, outer_coverage = self.layer_pool:allocate_coverage_layer(clipped_region.x0, clipped_region.y0, clipped_region.x1, clipped_region.y1), region.region_coverage
		temporary_layers[#temporary_layers + 1] = clip_coverage
		self:add_node_coverage(clip_path.content_nodes, clip_transform, { x0 = clipped_region.x0, y0 = clipped_region.y0, x1 = clipped_region.x1, y1 = clipped_region.y1, region_coverage = nil }, clip_coverage)
		if outer_coverage then
			for y = clipped_region.y0, clipped_region.y1 - 1 do
				local clip_offset, outer_offset = (y - clipped_region.y0) * clip_coverage.width, (y - outer_coverage.y0) * outer_coverage.width + clipped_region.x0 - outer_coverage.x0
				for x = 0, clip_coverage.width - 1 do clip_coverage.values:set(clip_offset + x, clip_coverage.values:get(clip_offset + x) * outer_coverage.values:get(outer_offset + x)) end
			end
		end
		clipped_region.region_coverage = clip_coverage
	end
	local nested_clip_path = clip_path.clip_path
	if nested_clip_path then return self:clip_region(nested_clip_path, bounding_box, transform, clipped_region, temporary_layers) end
	return clipped_region
end

-- Intersects the region with the clip path of a group and the viewport that it is cut off at. The caller releases the returned layers after
-- painting. transform: That of the contents of the group.
function ScenePainter:clip_group_region(group, transform, region)
	--: is(group, Group); is(transform, Affine); is(region, ClippedRegion)
	--: returns(Optional(ClippedRegion), List(Layer))
	local temporary_layers, clipped_region = {}, region --: is(temporary_layers, List(Layer)); is(clipped_region, Optional(ClippedRegion))
	local overflow_clip_box, ink_box, clip_path = group.overflow_clip_box, group.ink_box, group.clip_path
	if overflow_clip_box and ink_box and (ink_box.x0 < overflow_clip_box.x0 or ink_box.y0 < overflow_clip_box.y0 or ink_box.x1 > overflow_clip_box.x1 or ink_box.y1 > overflow_clip_box.y1) then
		local clip_shape = { discriminator = "shape", path = paths.create_rectangle_path(overflow_clip_box.x0, overflow_clip_box.y0, overflow_clip_box.x1 - overflow_clip_box.x0, overflow_clip_box.y1 - overflow_clip_box.y0, 0, 0), bounding_box = overflow_clip_box, ink_box = overflow_clip_box, fill = nil, is_even_odd = false, stroke = nil, paints_stroke_first = false } --: is(clip_shape, Shape)
		clipped_region = self:clip_region({ uses_bounding_box_units = false, transform = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }, content_nodes = { clip_shape }, clip_path = nil }, nil, transform, region, temporary_layers)
	end
	local region_after_overflow = clipped_region
	if clip_path and region_after_overflow then clipped_region = self:clip_region(clip_path, group.bounding_box, transform, region_after_overflow, temporary_layers) end
	return clipped_region, temporary_layers
end

-- Patterns, masks, groups -------------------------------------------------------

-- Returns a layer of the region that is filled with the pattern, or nil if there is nothing to paint.
function ScenePainter:create_pattern_layer(pattern, bounding_box, transform, region)
	--: is(pattern, Pattern); is(bounding_box, BoundingBox); is(transform, Affine); is(region, ClippedRegion)
	--: returns(Optional(Layer))
	if self.nesting_depth >= MAX_NESTING_DEPTH then return nil end
	local x, y, width, height = pattern.x, pattern.y, pattern.width, pattern.height
	local box_width, box_height = bounding_box.x1 - bounding_box.x0, bounding_box.y1 - bounding_box.y0
	if pattern.uses_bounding_box_units then
		if not (box_width > 0 and box_height > 0) then return nil end
		x, y, width, height = bounding_box.x0 + x * box_width, bounding_box.y0 + y * box_height, width * box_width, height * box_height
	end
	local pattern_transform = affine.multiply(affine.multiply(transform, pattern.transform), { a = 1, b = 0, c = 0, d = 1, e = x, f = y })
	local inverse_transform = paths.invert_with_relative_tolerance(pattern_transform)
	if not inverse_transform or not (width > 0 and height > 0) then return nil end
	local content_transform, view_box = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }, pattern.view_box --: is(content_transform, Affine)
	if view_box then content_transform = svg_scene.create_view_box_transform(view_box, width, height)
	elseif pattern.content_uses_bounding_box_units then content_transform = { a = box_width, b = 0, c = 0, d = box_height, e = 0, f = 0 }
	else content_transform = { a = 1, b = 0, c = 0, d = 1, e = -x, f = -y } end
	self.nesting_depth = self.nesting_depth + 1
	local x0, y0, x1, y1 = affine.transform_bounds(inverse_transform, region.x0, region.y0, region.x1, region.y1)
	local first_column, first_row, last_column, last_row = floor(x0 / width), floor(y0 / height), ceil(x1 / width) - 1, ceil(y1 / height) - 1
	local pattern_layer = self.layer_pool:allocate_rgba_layer(region.x0, region.y0, region.x1, region.y1)
	local tile_box = { x0 = 0, y0 = 0, x1 = width, y1 = height } --: is(tile_box, BoundingBox)
	local content_group = { discriminator = "group", transform = content_transform, content_nodes = pattern.content_nodes, opacity = 1, blend_mode = "normal", is_isolated = false, clip_path = nil, mask = nil, filters = {}, overflow_clip_box = nil, bounding_box = nil, ink_box = nil } --: is(content_group, Group)
	for _, node in ipairs(pattern.content_nodes) do
		local node_ink_box = nil --: is(node_ink_box, Optional(BoundingBox))
		if node.discriminator == "group" then node_ink_box = svg_scene.transform_box(node.transform, node.ink_box) else node_ink_box = node.ink_box end
		local previous_ink_box = content_group.ink_box
		if node_ink_box and previous_ink_box then content_group.ink_box = { x0 = min(previous_ink_box.x0, node_ink_box.x0), y0 = min(previous_ink_box.y0, node_ink_box.y0), x1 = max(previous_ink_box.x1, node_ink_box.x1), y1 = max(previous_ink_box.y1, node_ink_box.y1) } elseif node_ink_box then content_group.ink_box = node_ink_box end
	end
	local tile_group = { discriminator = "group", transform = pattern_transform, content_nodes = { content_group }, opacity = 1, blend_mode = "normal", is_isolated = false, clip_path = nil, mask = nil, filters = {}, overflow_clip_box = pattern.clips_overflow and tile_box or nil, bounding_box = nil, ink_box = svg_scene.transform_box(content_transform, content_group.ink_box) } --: is(tile_group, Group)
	local layer_region = { x0 = region.x0, y0 = region.y0, x1 = region.x1, y1 = region.y1, region_coverage = nil } --: is(layer_region, ClippedRegion)
	local scale_x, scale_y = get_scales(pattern_transform)
	if (last_column - first_column + 1) * (last_row - first_row + 1) <= 9 then
		for row = first_row, last_row do
			for column = first_column, last_column do
				tile_group.transform = affine.multiply(pattern_transform, { a = 1, b = 0, c = 0, d = 1, e = column * width, f = row * height })
				self:paint_group(tile_group, IDENTITY, layer_region, pattern_layer, 1)
			end
		end
	else
		local tile_width, tile_height = max(1, ceil(width * scale_x)), max(1, ceil(height * scale_y))
		local reduction = min(1, sqrt(MAX_TILE_PIXELS / (tile_width * tile_height)))
		tile_width, tile_height = max(1, floor(tile_width * reduction)), max(1, floor(tile_height * reduction))
		local tile_layer = self.layer_pool:allocate_rgba_layer(0, 0, tile_width, tile_height)
		local tile_transform = { a = tile_width / width, b = 0, c = 0, d = tile_height / height, e = 0, f = 0 } --: is(tile_transform, Affine)
		tile_group.transform = tile_transform
		local tile_region = { x0 = 0, y0 = 0, x1 = tile_width, y1 = tile_height, region_coverage = nil } --: is(tile_region, ClippedRegion)
		self:paint_group(tile_group, IDENTITY, tile_region, tile_layer, 1)
		if self.row_colors:size() < 4 * (region.x1 - region.x0) then self.row_colors = self.memory.Floats(4 * (region.x1 - region.x0)) end
		local tile_source, row_colors = self:create_layer_source(tile_layer, affine.multiply(tile_transform, inverse_transform), true), self.row_colors
		for row_y = region.y0, region.y1 - 1 do
			tile_source(row_y, region.x0, region.x1)
			pattern_layer.values:copy((row_y - region.y0) * pattern_layer.width * 4, row_colors, 0, pattern_layer.width * 4)
		end
		self.layer_pool:release_layer(tile_layer)
	end
	self.nesting_depth = self.nesting_depth - 1
	return pattern_layer
end

-- Multiplies the layer by the mask.
function ScenePainter:apply_mask(mask, bounding_box, transform, layer)
	--: is(mask, svg_scene.SceneMask); is(bounding_box, Optional(BoundingBox)); is(transform, Affine); is(layer, Layer)
	--: returns()
	local x, y, width, height, temporary_layers = mask.x, mask.y, mask.width, mask.height, {} --: is(temporary_layers, List(Layer))
	if (mask.uses_bounding_box_units or mask.content_uses_bounding_box_units) and not bounding_box or self.nesting_depth >= MAX_NESTING_DEPTH then return end
	if mask.uses_bounding_box_units and bounding_box then x, y, width, height = bounding_box.x0 + x * (bounding_box.x1 - bounding_box.x0), bounding_box.y0 + y * (bounding_box.y1 - bounding_box.y0), width * (bounding_box.x1 - bounding_box.x0), height * (bounding_box.y1 - bounding_box.y0) end
	self.nesting_depth = self.nesting_depth + 1
	local mask_layer = self.layer_pool:allocate_rgba_layer(layer.x0, layer.y0, layer.x1, layer.y1)
	local layer_region = { x0 = layer.x0, y0 = layer.y0, x1 = layer.x1, y1 = layer.y1, region_coverage = nil } --: is(layer_region, ClippedRegion)
	local mask_region = find_visible_region(layer_region, { x0 = x, y0 = y, x1 = x + width, y1 = y + height }, transform, 0)
	local clip_path = mask.clip_path
	if mask_region and clip_path then mask_region = self:clip_region(clip_path, bounding_box, transform, mask_region, temporary_layers) end
	if mask_region then self:paint_nodes(mask.content_nodes, mask.content_uses_bounding_box_units and bounding_box and affine.multiply(transform, create_bounding_box_transform(bounding_box)) or transform, mask_region, mask_layer) end
	local nested_mask = mask.mask
	if nested_mask then self:apply_mask(nested_mask, bounding_box, transform, mask_layer) end
	local mask_values, layer_values = mask_layer.values, layer.values
	for i = 0, 4 * (layer.width * layer.height - 1), 4 do
		local mask_value = mask.is_alpha_mask and mask_values:get(i + 3) or 0.2126 * mask_values:get(i) + 0.7152 * mask_values:get(i + 1) + 0.0722 * mask_values:get(i + 2)
		if mask_value < 1 then for index = i, i + 3 do layer_values:set(index, layer_values:get(index) * mask_value) end end
	end
	for _, temporary_layer in ipairs(temporary_layers) do self.layer_pool:release_layer(temporary_layer) end
	self.layer_pool:release_layer(mask_layer)
	self.nesting_depth = self.nesting_depth - 1
end

-- Composites a layer onto the target.
function ScenePainter:composite_layer(layer, target, region, alpha, blend_mode)
	--: is(layer, Layer); is(target, Layer); is(region, ClippedRegion); is(alpha, Number); is(blend_mode, String)
	--: returns()
	local source, destination, region_coverage = layer.values, target.values, region.region_coverage
	for y = layer.y0, layer.y1 - 1 do
		local source_offset, destination_offset = 4 * (y - layer.y0) * layer.width, 4 * ((y - target.y0) * target.width + layer.x0 - target.x0)
		if region_coverage or alpha < 1 then
			local mask_offset = region_coverage and (y - region_coverage.y0) * region_coverage.width + layer.x0 - region_coverage.x0 or 0
			for i = 0, layer.width - 1 do
				local factor = region_coverage and region_coverage.values:get(mask_offset + i) * alpha or alpha
				if factor < 1 then for index = source_offset + 4 * i, source_offset + 4 * i + 3 do source:set(index, source:get(index) * factor) end end
			end
		end
		if blend_mode ~= "normal" then filters.blend_pixels(source:subarray(source_offset, 4 * layer.width), destination:subarray(destination_offset, 4 * layer.width), 0, layer.width, blend_mode) else
			for i = 0, 4 * (layer.width - 1), 4 do
				local source_alpha = source:get(source_offset + i + 3)
				if source_alpha > 0 then for index = i, i + 3 do destination:set(destination_offset + index, destination:get(destination_offset + index) * (1 - source_alpha) + source:get(source_offset + index)) end end
			end
		end
	end
end

-- Returns a layer of the region with the filtered group, or nil if there is nothing to paint.
function ScenePainter:create_filtered_layer(group, transform, region)
	--: is(group, Group); is(transform, Affine); is(region, ClippedRegion)
	--: returns(Optional(Layer))
	local scale_x, scale_y = get_scales(transform)
	local influence_radius = 0
	for _, filter in ipairs(group.filters) do influence_radius = influence_radius + filters.calculate_influence_radius_px(filter.filter_primitives, scale_x, scale_y) end
	influence_radius = min(influence_radius, 1e9)
	local influencing_region = { x0 = region.x0 - ceil(influence_radius), y0 = region.y0 - ceil(influence_radius), x1 = region.x1 + ceil(influence_radius), y1 = region.y1 + ceil(influence_radius), region_coverage = nil } --: is(influencing_region, ClippedRegion)
	local bounding_box, input_box = group.bounding_box, group.ink_box --: is(input_box, Optional(BoundingBox))
	-- The input of a filter can be larger than its output.
	for _, node in ipairs(group.content_nodes) do
		local node_ink_box = nil --: is(node_ink_box, Optional(BoundingBox))
		if node.discriminator == "group" then node_ink_box = svg_scene.transform_box(node.transform, node.ink_box) else node_ink_box = node.ink_box end
		local previous_box = input_box
		if node_ink_box and previous_box then input_box = { x0 = min(previous_box.x0, node_ink_box.x0), y0 = min(previous_box.y0, node_ink_box.y0), x1 = max(previous_box.x1, node_ink_box.x1), y1 = max(previous_box.y1, node_ink_box.y1) } end
	end
	local input_region = find_visible_region(influencing_region, input_box, transform, 2)
	if not input_region then return nil end
	local reduction = min(1, sqrt(MAX_FILTER_PIXELS / ((input_region.x1 - input_region.x0) * (input_region.y1 - input_region.y0))))
	local x0, y0, layer_width, layer_height = input_region.x0, input_region.y0, max(1, ceil((input_region.x1 - input_region.x0) * reduction)), max(1, ceil((input_region.y1 - input_region.y0) * reduction))
	local layer_transform = affine.multiply({ a = reduction, b = 0, c = 0, d = reduction, e = -x0 * reduction, f = -y0 * reduction }, transform)
	local layer = self.layer_pool:allocate_rgba_layer(0, 0, layer_width, layer_height)
	self:paint_nodes(group.content_nodes, layer_transform, { x0 = 0, y0 = 0, x1 = layer_width, y1 = layer_height, region_coverage = nil }, layer)
	for _, filter in ipairs(group.filters) do
		local x, y, width, height = filter.x, filter.y, filter.width, filter.height
		if filter.uses_bounding_box_units and bounding_box then x, y, width, height = bounding_box.x0 + x * (bounding_box.x1 - bounding_box.x0), bounding_box.y0 + y * (bounding_box.y1 - bounding_box.y0), width * (bounding_box.x1 - bounding_box.x0), height * (bounding_box.y1 - bounding_box.y0) end
		local reference_box = bounding_box or { x0 = x, y0 = y, x1 = x + width, y1 = y + height } --: is(reference_box, BoundingBox)
		local base_x0, base_y0, base_x1, base_y1 = affine.transform_bounds(layer_transform, reference_box.x0, reference_box.y0, reference_box.x1, reference_box.y1)
		local pixels_per_unit_x, pixels_per_unit_y = scale_x * reduction, scale_y * reduction
		if filter.content_uses_bounding_box_units then pixels_per_unit_x, pixels_per_unit_y = base_x1 - base_x0, base_y1 - base_y0 end
		local origin_x, origin_y = layer_transform.e, layer_transform.f
		if filter.content_uses_bounding_box_units then origin_x, origin_y = base_x0, base_y0 end
		local filtered_layer = filters.apply_filter(self.layer_pool, layer, filter.filter_primitives, { pixels_per_unit_x = pixels_per_unit_x, pixels_per_unit_y = pixels_per_unit_y, uses_bounding_box_units = filter.content_uses_bounding_box_units, reference_x = origin_x, reference_y = origin_y, reference_width = base_x1 - base_x0, reference_height = base_y1 - base_y0 })
		self.layer_pool:release_layer(layer)
		layer = filtered_layer
		-- Clears what is outside the filter region.
		if not filter.ink_outset then
			local left, top, right, bottom = affine.transform_bounds(layer_transform, x, y, x + width, y + height)
			local start_x, start_y, end_x, end_y = floor(left + 0.5), floor(top + 0.5), floor(right + 0.5), floor(bottom + 0.5)
			for row = 0, layer_height - 1 do
				if row < start_y or row >= end_y then layer.values:fill(4 * row * layer_width, 4 * layer_width, 0) else
					if start_x > 0 then layer.values:fill(4 * row * layer_width, 4 * min(layer_width, start_x), 0) end
					if end_x < layer_width then layer.values:fill(4 * (row * layer_width + max(0, end_x)), 4 * (layer_width - max(0, end_x)), 0) end
				end
			end
		end
	end
	local output_layer = self.layer_pool:allocate_rgba_layer(region.x0, region.y0, region.x1, region.y1)
	local start_x, end_x = max(region.x0, input_region.x0), min(region.x1, input_region.x1)
	if end_x > start_x then
		if self.row_colors:size() < 4 * (end_x - start_x) then self.row_colors = self.memory.Floats(4 * (end_x - start_x)) end
		local layer_source, row_colors = self:create_layer_source(layer, { a = reduction, b = 0, c = 0, d = reduction, e = -x0 * reduction, f = -y0 * reduction }, false), self.row_colors
		for y = max(region.y0, input_region.y0), min(region.y1, input_region.y1) - 1 do
			local output_offset = 4 * ((y - output_layer.y0) * output_layer.width + start_x - output_layer.x0)
			if reduction == 1 then output_layer.values:copy(output_offset, layer.values, 4 * ((y - y0) * layer_width + start_x - x0), 4 * (end_x - start_x)) else
				layer_source(y, start_x, end_x)
				output_layer.values:copy(output_offset, row_colors, 0, 4 * (end_x - start_x))
			end
		end
	end
	self.layer_pool:release_layer(layer)
	return output_layer
end

function ScenePainter:paint_group(group, parent_transform, parent_region, target, alpha)
	--: is(group, Group); is(parent_transform, Affine); is(parent_region, ClippedRegion); is(target, Layer); is(alpha, Number)
	--: returns()
	local transform = affine.multiply(parent_transform, group.transform)
	local visible_region = find_visible_region(parent_region, group.ink_box, transform, 1)
	if not visible_region then return end
	local region, temporary_layers = self:clip_group_region(group, transform, visible_region)
	if region then
		local first_node, group_alpha = group.content_nodes[1], group.opacity * alpha
		local mask = group.mask
		-- The group opacity can be applied directly if nothing in the group overlaps.
		local has_no_overlap = #group.content_nodes == 1 and first_node ~= nil and (first_node.discriminator == "image" or first_node.discriminator == "shape" and not (first_node.fill and first_node.stroke))
		if group.blend_mode == "normal" and not mask and #group.filters == 0 and not group.is_isolated and (group_alpha == 1 or has_no_overlap) then
			for _, node in ipairs(group.content_nodes) do
				if node.discriminator == "group" then self:paint_group(node, transform, region, target, group_alpha) elseif node.discriminator == "shape" then self:paint_shape(node, transform, region, target, group_alpha) else self:paint_image(node, transform, region, target, group_alpha) end
			end
		else
			local layer = nil --: is(layer, Optional(Layer))
			if #group.filters > 0 then layer = self:create_filtered_layer(group, transform, region) else
				local group_layer = self.layer_pool:allocate_rgba_layer(region.x0, region.y0, region.x1, region.y1)
				self:paint_nodes(group.content_nodes, transform, { x0 = region.x0, y0 = region.y0, x1 = region.x1, y1 = region.y1, region_coverage = nil }, group_layer)
				layer = group_layer
			end
			local finished_layer = layer
			if finished_layer then
				if mask then self:apply_mask(mask, group.bounding_box, transform, finished_layer) end
				self:composite_layer(finished_layer, target, region, group_alpha, group.blend_mode)
				self.layer_pool:release_layer(finished_layer)
			end
		end
	end
	for _, temporary_layer in ipairs(temporary_layers) do self.layer_pool:release_layer(temporary_layer) end
end

function ScenePainter:paint_nodes(content_nodes, transform, region, target)
	--: is(content_nodes, List(Node)); is(transform, Affine); is(region, ClippedRegion); is(target, Layer)
	--: returns()
	for _, node in ipairs(content_nodes) do
		if node.discriminator == "group" then self:paint_group(node, transform, region, target, 1) elseif node.discriminator == "shape" then self:paint_shape(node, transform, region, target, 1) else self:paint_image(node, transform, region, target, 1) end
	end
end

-- Renders width x height pixels into destination: blue, green, red and alpha, one byte each, not premultiplied. x, y: The upper left
-- corner, in units of the scene.
function ScenePainter:draw_region(x, y, scale_x, scale_y, width, height, destination)
	--: is(x, Number); is(y, Number); is(scale_x, Number); is(scale_y, Number); is(width, Number); is(height, Number); is(destination, memories.Bytes)
	--: returns()
	self.scene_scale, self.nesting_depth, self.layer_pool = sqrt(scale_x * scale_y), 0, layering.create_pixel_layer_pool(self.memory, MAX_LAYER_BYTES)
	local layer = self.layer_pool:allocate_rgba_layer(0, 0, width, height)
	self:paint_group(self.scene.group, { a = scale_x, b = 0, c = 0, d = scale_y, e = -x * scale_x, f = -y * scale_y }, { x0 = 0, y0 = 0, x1 = width, y1 = height, region_coverage = nil }, layer, 1)
	local values = layer.values
	for i = 0, 4 * (width * height - 1), 4 do
		local alpha = values:get(i + 3)
		if alpha > 0 then
			local factor = 255 / alpha
			destination:set(i, floor(max(0, min(255, values:get(i + 2) * factor)) + 0.5)) destination:set(i + 1, floor(max(0, min(255, values:get(i + 1) * factor)) + 0.5))
			destination:set(i + 2, floor(max(0, min(255, values:get(i) * factor)) + 0.5)) destination:set(i + 3, floor(min(1, alpha) * 255 + 0.5))
		else
			destination:set(i, 0) destination:set(i + 1, 0) destination:set(i + 2, 0) destination:set(i + 3, 0)
		end
	end
end

M.ScenePainter = ScenePainter

return M
