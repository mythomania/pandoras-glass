-- What shapes are filled with, apart from single colors: gradients, images and video frames. Calculates their pixels row by row.
-- All paints are immutable. Colors in paints are 0xAARRGGBB, not premultiplied. Pixels are premultiplied 0xAARRGGBB.
local bit = require("bit")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local externally_rendered_images = require("draw.externally_rendered_image")
local video_frame_planes = require("draw.video_frame_planes")
local resampled_images = require("draw.resampled_image")
local resampling = require("draw.resampling")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, ceil, min, max, sqrt, atan2, abs, pi = math.floor, math.ceil, math.min, math.max, math.sqrt, math.atan2, math.abs, math.pi

--: local Affine = harfbuzz.AffineTransform
--: local Pixels = memories.UInt32s
-- Pairs of a position from 0 to 1, never decreasing, and a color. Colors are interpolated premultiplied and in sRGB, as in CSS
-- (Images 3, 3.4.2).
--: ColorStops = List({ Number, Number })
-- is_repeating: the gradient repeats beyond its ends, instead of keeping the colors of the ends.
-- From one point to the other.
--: LinearGradient = {
--:   discriminator = "linear", x0 = Number, y0 = Number, x1 = Number, y1 = Number, color_stops = ColorStops, is_repeating = Optional(Boolean),
--: }
-- From the center to the ellipse with these radii.
--: RadialGradient = {
--:   discriminator = "radial", x = Number, y = Number, radius_x = Number, radius_y = Number, color_stops = ColorStops,
--:   is_repeating = Optional(Boolean),
--: }
-- Clockwise around the center. angle: where it starts, in radians. 0 is up.
--: ConicGradient = { discriminator = "conic", x = Number, y = Number, angle = Number, color_stops = ColorStops }
-- Draws the image in this box.
-- is_tiled: without insets, repeats the box in all directions. With insets, repeats the parts between the corners a whole number of times
--   instead of stretching them.
-- nine_slice_insets: top, right, bottom, left: the widths of the image's edges, in its pixels. The corners between them keep their shape.
-- nine_slice_border_widths: in the same order, the widths at which the edges are drawn. An edge without an inset isn't drawn.
-- scaling: ignored for tiled images and those with insets.
--: ImagePaint = {
--:   discriminator = "image", image = pixel_images.PixelImage, x = Number, y = Number, width = Number, height = Number,
--:   is_tiled = Optional(Boolean), nine_slice_insets = Optional(List(Number)), nine_slice_border_widths = Optional(List(Number)),
--:   scaling = Optional(resampling.Scaling),
--: }
--: local ImagePyramidPaint = resampled_images.ImagePyramidPaint
-- An opaque frame as the decoder returned it. next_planes: the frame that is likely drawn in its place next, if known, so that a painter
-- can prepare it.
--: VideoFramePaint = {
--:   discriminator = "video_frame", planes = video_frame_planes.VideoFramePlanes, next_planes = Optional(video_frame_planes.VideoFramePlanes),
--:   x = Number, y = Number, width = Number, height = Number, scaling = Optional(resampling.Scaling),
--: }
-- The latest frame of the image, scaled to the destination rectangle.
--: ExternallyRenderedImagePaint = {
--:   discriminator = "externally_rendered_image", externally_rendered_image = externally_rendered_images.ExternallyRenderedImage,
--:   destination_x = Number, destination_y = Number, destination_width = Number, destination_height = Number,
--: }
--: Paint = OneOf(LinearGradient, RadialGradient, ConicGradient, ImagePaint, ImagePyramidPaint, VideoFramePaint, ExternallyRenderedImagePaint)
-- write_row(y, out, x0, x1): writes pixels x0 to x1 of row y to out[x]. x1 isn't included.
-- is_opaque: whether all pixels of the last row are opaque. nil: unknown.
--: PaintRows = { is_opaque = Optional(Boolean), write_row = Method({ Number, Pixels, Number, Number }, {}) }
-- Plans are what is needed to calculate the pixels, for callers that do it themselves. from_device: from device pixels to units of the
-- gradient or to the coordinates of the paint.
-- position_at_origin, position_per_pixel_x, position_per_pixel_y: the position in the gradient at device pixel 0, 0, and how much it
-- changes per pixel.
--: LinearGradientPlan = {
--:   discriminator = "linear", color_table = GradientColorTable, position_at_origin = Number, position_per_pixel_x = Number, position_per_pixel_y = Number,
--:   is_repeating = Boolean,
--: }
--: RadialGradientPlan = { discriminator = "radial", color_table = GradientColorTable, from_device = Affine, is_repeating = Boolean }
--: ConicGradientPlan = { discriminator = "conic", color_table = GradientColorTable, from_device = Affine, angle = Number }
-- image: already reduced to the size at which it's drawn, if that is smaller.
--: ImagePlan = {
--:   discriminator = "image", from_device = Affine, image = pixel_images.PixelImage, horizontal_sections = List(ImageSection),
--:   vertical_sections = List(ImageSection), is_tiled = Boolean,
--: }
--: local ScaledImagePlan = resampled_images.ScaledImagePlan
--: PaintPlan = OneOf(LinearGradientPlan, RadialGradientPlan, ConicGradientPlan, ImagePlan, ScaledImagePlan)
--: local PaintRegion = resampled_images.PaintRegion

--: extends(resampled_images.UncachedRows, PaintRows); extends(resampled_images.CachedRows, PaintRows)

local PaintRenderer = {}
PaintRenderer.__index = PaintRenderer

-- Gradients -----------------------------------------------------------------------------

-- colors: in equal steps from position `start` on. first_position, last_position: the positions of the first and last color stop, between
-- which it repeats.
--: GradientColorTable = {
--:   colors = Pixels, colors_per_unit = Number, start = Number, color_count = Number, first_position = Number, last_position = Number,
--: }

local function pack_pixel(red, green, blue, alpha)
	--: is(red, Number); is(green, Number); is(blue, Number); is(alpha, Number)
	--: returns(Number)
	return bor(lshift(floor(alpha + 0.5), 24), lshift(floor(red + 0.5), 16), lshift(floor(green + 0.5), 8), floor(blue + 0.5))
end

local function create_color_table(memory, stops, colors_per_unit)
	--: is(memory, memories.Memory)
	--: is(stops, ColorStops)
	--: is(colors_per_unit, Number)
	--: returns(Optional(GradientColorTable))
	local premultiplied_stops = {}
	--: is(premultiplied_stops, List({ Number, Number, Number, Number, Number }))
	for index, stop in ipairs(stops) do
		local color = stop[2]
		local alpha = rshift(color, 24)
		premultiplied_stops[index] = { stop[1], band(rshift(color, 16), 255) * alpha / 255, band(rshift(color, 8), 255) * alpha / 255, band(color, 255) * alpha / 255, alpha }
	end
	local first, last = premultiplied_stops[1], premultiplied_stops[#premultiplied_stops]
	if not first or not last then return nil end
	local start, finish = min(0, first[1]), max(1, last[1])
	local color_count = ceil((finish - start) * colors_per_unit)
	local colors = memory.UInt32s(color_count)
	local next_index, previous_stop, next_stop = 1, first, first
	for index = 0, color_count - 1 do
		local position = start + (index + 0.5) / colors_per_unit
		while next_stop and position >= next_stop[1] do
			next_index, previous_stop = next_index + 1, next_stop
			next_stop = premultiplied_stops[next_index] or nil
		end
		if next_stop and previous_stop ~= next_stop and next_index > 1 then
			local fraction = (position - previous_stop[1]) / (next_stop[1] - previous_stop[1])
			colors:set(index, pack_pixel(previous_stop[2] + (next_stop[2] - previous_stop[2]) * fraction, previous_stop[3] + (next_stop[3] - previous_stop[3]) * fraction, previous_stop[4] + (next_stop[4] - previous_stop[4]) * fraction,
				previous_stop[5] + (next_stop[5] - previous_stop[5]) * fraction))
		else
			colors:set(index, pack_pixel(previous_stop[2], previous_stop[3], previous_stop[4], previous_stop[5]))
		end
	end
	return { colors = colors, colors_per_unit = colors_per_unit, start = start, color_count = color_count, first_position = first[1], last_position = last[1] }
end

-- unit_pixels: the length of the gradient in device pixels.
function PaintRenderer:get_color_table(paint, stops, unit_pixels)
	--: is(paint, Paint)
	--: is(stops, ColorStops)
	--: is(unit_pixels, Number)
	--: returns(Optional(GradientColorTable))
	local colors_per_unit = 256
	while colors_per_unit < 8192 and colors_per_unit < 4 * unit_pixels do colors_per_unit = colors_per_unit * 2 end
	local known = self.color_table_by_paint[paint]
	if known and known.colors_per_unit == colors_per_unit then return known end
	local color_table = create_color_table(self.memory, stops, colors_per_unit)
	if color_table then self.color_table_by_paint[paint] = color_table end
	return color_table
end

-- Returns the index in color_table.colors of a position in the gradient.
local function find_color_index(color_table, position, is_repeating)
	--: is(color_table, GradientColorTable); is(position, Number); is(is_repeating, Boolean)
	--: returns(Number)
	if is_repeating then
		local span = color_table.last_position - color_table.first_position
		if span <= 0 then return color_table.color_count - 1 end
		local unit = (position - color_table.first_position) / span
		position = color_table.first_position + (unit - floor(unit)) * span
	end
	return max(0, min(color_table.color_count - 1, floor((position - color_table.start) * color_table.colors_per_unit)))
end

local LinearRows = {}
LinearRows.__index = LinearRows

function LinearRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local color_table, step_x, is_repeating = self.plan.color_table, self.plan.position_per_pixel_x, self.plan.is_repeating
	local colors, row_start = color_table.colors, self.plan.position_at_origin + self.plan.position_per_pixel_y * (y + 0.5) + step_x * 0.5
	-- The whole row has the same color.
	if abs(step_x) * (x1 - x0) * color_table.colors_per_unit < 1e-6 then
		out:fill(x0, x1 - x0, colors:get(find_color_index(color_table, row_start + step_x * x0, is_repeating)))
	elseif is_repeating then
		for x = x0, x1 - 1 do out:set(x, colors:get(find_color_index(color_table, row_start + step_x * x, true))) end
	else
		local first_index, index_step, last_index = (row_start - color_table.start) * color_table.colors_per_unit, step_x * color_table.colors_per_unit, color_table.color_count - 1
		for x = x0, x1 - 1 do out:set(x, colors:get(max(0, min(last_index, floor(first_index + index_step * x))))) end
	end
end

--: extends(LinearRows, PaintRows)

local RadialRows = {}
RadialRows.__index = RadialRows

function RadialRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local color_table, from_device, is_repeating = self.plan.color_table, self.plan.from_device, self.plan.is_repeating
	local colors = color_table.colors
	local start_x, start_y = from_device.a * 0.5 + from_device.c * (y + 0.5) + from_device.e, from_device.b * 0.5 + from_device.d * (y + 0.5) + from_device.f
	for x = x0, x1 - 1 do
		local paint_x, paint_y = start_x + from_device.a * x, start_y + from_device.b * x
		out:set(x, colors:get(find_color_index(color_table, sqrt(paint_x * paint_x + paint_y * paint_y), is_repeating)))
	end
end

--: extends(RadialRows, PaintRows)

local ConicRows = {}
ConicRows.__index = ConicRows

function ConicRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local color_table, from_device, angle = self.plan.color_table, self.plan.from_device, self.plan.angle
	local colors = color_table.colors
	local start_x, start_y = from_device.a * 0.5 + from_device.c * (y + 0.5) + from_device.e, from_device.b * 0.5 + from_device.d * (y + 0.5) + from_device.f
	for x = x0, x1 - 1 do
		local turn = (atan2(start_x + from_device.a * x, -(start_y + from_device.b * x)) - angle) / (2 * pi)
		out:set(x, colors:get(find_color_index(color_table, turn - floor(turn), false)))
	end
end

--: extends(ConicRows, PaintRows)

-- Images -----------------------------------------------------------------------------------

-- A section in one direction: box_from to box_to of the box shows image_from to image_to of the image, repeat_count times.
--: ImageSection = { box_from = Number, box_to = Number, image_from = Number, image_to = Number, repeat_count = Number }

local function create_section(box_from, box_to, image_from, image_to, repeat_count)
	local section = { box_from = box_from, box_to = box_to, image_from = image_from, image_to = image_to, repeat_count = repeat_count }
	--: is(section, ImageSection)
	return section
end

-- Returns the sections in one direction. first_inset, last_inset: the widths of the edges in the image. first_border_width,
-- last_border_width: the widths at which they're drawn. middle_scale: how much the part between them is enlarged when it's repeated. nil:
-- it's stretched.
local function create_sections(box_start, box_length, image_length, first_inset, last_inset, first_border_width, last_border_width, middle_scale)
	--: is(middle_scale, Optional(Number))
	--: is(box_start, Number); is(box_length, Number); is(image_length, Number); is(first_inset, Number); is(last_inset, Number)
	--: is(first_border_width, Number); is(last_border_width, Number)
	--: returns(List(ImageSection))
	if first_inset <= 0 then first_border_width = 0 end
	if last_inset <= 0 then last_border_width = 0 end
	local border_scale = min(1, box_length / max(first_border_width + last_border_width, 1e-9))
	first_border_width, last_border_width = first_border_width * border_scale, last_border_width * border_scale
	local middle_from, middle_to = box_start + first_border_width, box_start + box_length - last_border_width
	local repeat_count = 1
	if middle_scale and middle_scale > 0 and image_length > first_inset + last_inset then repeat_count = max(1, floor((middle_to - middle_from) / ((image_length - first_inset - last_inset) * middle_scale) + 0.5)) end
	local sections = {}
	--: is(sections, List(ImageSection))
	if first_border_width > 0 and first_inset > 0 then sections[#sections + 1] = create_section(box_start, middle_from, 0, first_inset, 1) end
	if middle_to > middle_from and image_length > first_inset + last_inset then sections[#sections + 1] = create_section(middle_from, middle_to, first_inset, image_length - last_inset, repeat_count) end
	if last_border_width > 0 and last_inset > 0 then sections[#sections + 1] = create_section(middle_to, box_start + box_length, image_length - last_inset, image_length, 1) end
	return sections
end

-- Reduces the image pixels of each section to as many as the device shows. scale: device pixels per unit of the box.
-- Returns sections whose box is in the original image and whose image is the reduced one, whether anything is reduced, and the new number
-- of pixels.
local function shrink_sections(sections, scale)
	--: is(sections, List(ImageSection))
	--: is(scale, Number)
	--: returns(List(ImageSection), Boolean, Number)
	local shrunk_sections, has_shrunk, pixel_count = {}, false, 0
	--: is(shrunk_sections, List(ImageSection))
	for section_index, section in ipairs(sections) do
		local original_count = section.image_to - section.image_from
		local wanted_count = max(1, ceil((section.box_to - section.box_from) / section.repeat_count * scale - 1e-6))
		local new_count = min(original_count, wanted_count)
		if new_count < original_count then has_shrunk = true end
		shrunk_sections[section_index] = create_section(section.image_from, section.image_to, pixel_count, pixel_count + new_count, 1)
		pixel_count = pixel_count + new_count
	end
	return shrunk_sections, has_shrunk, pixel_count
end

-- Each new pixel is the mean of the area that it covers. shrunk_columns, shrunk_rows: as returned by shrink_sections.
local function shrink_image(memory, image, shrunk_columns, width, shrunk_rows, height)
	--: is(memory, memories.Memory)
	--: is(image, pixel_images.PixelImage)
	--: is(shrunk_columns, List(ImageSection))
	--: is(shrunk_rows, List(ImageSection))
	--: is(width, Number); is(height, Number)
	--: returns(pixel_images.PixelImage)
	-- Horizontally first, then vertically.
	local channels, image_pixels = memory.Floats(4 * width * image.height), image.pixels
	for _, section in ipairs(shrunk_columns) do
		local step = (section.box_to - section.box_from) / (section.image_to - section.image_from)
		for column_offset = 0, section.image_to - section.image_from - 1 do
			local covered_from, covered_to = section.box_from + column_offset * step, section.box_from + (column_offset + 1) * step
			for y = 0, image.height - 1 do
				local alpha, red, green, blue = 0, 0, 0, 0
				for x = floor(covered_from), min(image.width, ceil(covered_to - 1e-9)) - 1 do
					local share, pixel = (min(x + 1, covered_to) - max(x, covered_from)) / step, image_pixels:get(y * image.width + x)
					alpha, red = alpha + rshift(pixel, 24) * share, red + band(rshift(pixel, 16), 255) * share
					green, blue = green + band(rshift(pixel, 8), 255) * share, blue + band(pixel, 255) * share
				end
				local offset = 4 * (y * width + section.image_from + column_offset)
				channels:set(offset, red) channels:set(offset + 1, green) channels:set(offset + 2, blue) channels:set(offset + 3, alpha)
			end
		end
	end
	local pixels = memory.UInt32s(width * height)
	for _, section in ipairs(shrunk_rows) do
		local step = (section.box_to - section.box_from) / (section.image_to - section.image_from)
		for row_offset = 0, section.image_to - section.image_from - 1 do
			local covered_from, covered_to = section.box_from + row_offset * step, section.box_from + (row_offset + 1) * step
			for x = 0, width - 1 do
				local alpha, red, green, blue = 0, 0, 0, 0
				for y = floor(covered_from), min(image.height, ceil(covered_to - 1e-9)) - 1 do
					local share, offset = (min(y + 1, covered_to) - max(y, covered_from)) / step, 4 * (y * width + x)
					red, green = red + channels:get(offset) * share, green + channels:get(offset + 1) * share
					blue, alpha = blue + channels:get(offset + 2) * share, alpha + channels:get(offset + 3) * share
				end
				pixels:set((section.image_from + row_offset) * width + x, pack_pixel(red, green, blue, alpha))
			end
		end
	end
	return { pixels = pixels, width = width, height = height }
end

local MAX_SIZES_PER_IMAGE = 6
--: CachedImageSizes = List({ String, pixel_images.PixelImage })

function PaintRenderer:get_shrunk_image(image, shrunk_columns, width, shrunk_rows, height)
	--: is(image, pixel_images.PixelImage)
	--: is(shrunk_columns, List(ImageSection))
	--: is(shrunk_rows, List(ImageSection))
	--: is(width, Number); is(height, Number)
	--: returns(pixel_images.PixelImage)
	local key_parts = {}
	for _, sections in ipairs({ shrunk_columns, shrunk_rows }) do
		for _, section in ipairs(sections) do key_parts[#key_parts + 1] = section.box_from .. "," .. section.box_to .. "," .. section.image_to end
		key_parts[#key_parts + 1] = "/"
	end
	local key, cached_sizes = table.concat(key_parts, " "), self.cached_sizes_by_image[image] or {}
	--: is(cached_sizes, CachedImageSizes)
	for _, cached_size in ipairs(cached_sizes) do
		if cached_size[1] == key then return cached_size[2] end
	end
	local shrunk_image = shrink_image(self.memory, image, shrunk_columns, width, shrunk_rows, height)
	table.insert(cached_sizes, 1, { key, shrunk_image })
	cached_sizes[MAX_SIZES_PER_IMAGE + 1] = nil
	self.cached_sizes_by_image[image] = cached_sizes
	return shrunk_image
end

-- Returns the two pixels of the image between whose centers a position in the box is, and the weight of the second one, from 0 to 256.
local function find_image_pixels(sections, position, is_tiled)
	--: is(sections, List(ImageSection))
	--: is(is_tiled, Boolean)
	--: is(position, Number)
	--: returns(Number, Number, Number)
	local first, last = sections[1], sections[#sections]
	if not first or not last then return 0, 0, 0 end
	if is_tiled then
		local length = last.box_to - first.box_from
		position = position - floor((position - first.box_from) / length) * length
	end
	local section = first
	for _, candidate in ipairs(sections) do
		if position >= candidate.box_from then section = candidate end
	end
	local pixel_count = section.image_to - section.image_from
	local image_position = (position - section.box_from) / (section.box_to - section.box_from) * section.repeat_count
	-- Sections that repeat between insets have sharp ends, as in browsers.
	local is_wrapping = is_tiled and #sections == 1
	if section.repeat_count > 1 then image_position = image_position - max(0, min(section.repeat_count - 1, floor(image_position))) end
	image_position = image_position * pixel_count - 0.5
	-- Rounding errors can keep the center of a pixel from being exactly a whole number.
	local nearest_pixel = floor(image_position + 0.5)
	if abs(image_position - nearest_pixel) < 1e-6 then image_position = nearest_pixel end
	local first_pixel = floor(image_position)
	local weight, second_pixel = floor((image_position - first_pixel) * 256 + 0.5), first_pixel + 1
	if is_wrapping then
		first_pixel, second_pixel = first_pixel % pixel_count, second_pixel % pixel_count
	else
		first_pixel, second_pixel = max(0, min(pixel_count - 1, first_pixel)), max(0, min(pixel_count - 1, second_pixel))
	end
	return section.image_from + first_pixel, section.image_from + second_pixel, weight
end

-- The weights are from 0 to 256.
local function interpolate_pixels(color00, color10, color01, color11, weight_x, weight_y)
	local weight11 = rshift(weight_x * weight_y + 128, 8)
	local weight10, weight01 = weight_x - weight11, weight_y - weight11
	local weight00 = 256 - weight_x - weight01
	local red_blue = band(color00, 0xff00ff) * weight00 + band(color10, 0xff00ff) * weight10 + band(color01, 0xff00ff) * weight01 + band(color11, 0xff00ff) * weight11 + 0x800080
	local alpha_green = band(rshift(color00, 8), 0xff00ff) * weight00 + band(rshift(color10, 8), 0xff00ff) * weight10 + band(rshift(color01, 8), 0xff00ff) * weight01
		+ band(rshift(color11, 8), 0xff00ff) * weight11 + 0x800080
	return bor(band(rshift(red_blue, 8), 0xff00ff), band(alpha_green, 0xff00ff00))
end

-- For images that aren't rotated or skewed: the columns of the image for each device pixel are the same in every row.
local AxisAlignedImageRows = {}
AxisAlignedImageRows.__index = AxisAlignedImageRows

function AxisAlignedImageRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local from_device, image, left_columns, right_columns, column_weights = self.from_device, self.image, self.left_columns, self.right_columns, self.column_weights
	local pixels, width, first_x = image.pixels, image.width, self.first_x
	local upper_row, lower_row, row_weight = find_image_pixels(self.vertical_sections, from_device.d * (y + 0.5) + from_device.f, self.is_tiled)
	local upper_offset, lower_offset = upper_row * width, lower_row * width
	if row_weight == 0 and self.is_unscaled then
		for x = x0, x1 - 1 do out:set(x, pixels:get(upper_offset + left_columns:get(x - first_x))) end
	else
		for x = x0, x1 - 1 do
			local left_column, right_column = left_columns:get(x - first_x), right_columns:get(x - first_x)
			out:set(x, interpolate_pixels(pixels:get(upper_offset + left_column), pixels:get(upper_offset + right_column), pixels:get(lower_offset + left_column), pixels:get(lower_offset + right_column), column_weights:get(x - first_x), row_weight))
		end
	end
end

--: extends(AxisAlignedImageRows, PaintRows)

local TransformedImageRows = {}
TransformedImageRows.__index = TransformedImageRows

function TransformedImageRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local from_device, image, horizontal_sections, vertical_sections, is_tiled = self.from_device, self.image, self.horizontal_sections, self.vertical_sections, self.is_tiled
	local pixels, width = image.pixels, image.width
	local start_x, start_y = from_device.a * 0.5 + from_device.c * (y + 0.5) + from_device.e, from_device.b * 0.5 + from_device.d * (y + 0.5) + from_device.f
	local column_section, row_section = horizontal_sections[1], vertical_sections[1]
	if column_section and row_section and #horizontal_sections == 1 and #vertical_sections == 1 then
		-- The same as find_image_pixels, but faster, for images without sections.
		local step_x, step_y, height = column_section.image_to / (column_section.box_to - column_section.box_from), row_section.image_to / (row_section.box_to - row_section.box_from), image.height
		start_x, start_y = (start_x - column_section.box_from) * step_x - 0.5, (start_y - row_section.box_from) * step_y - 0.5
		step_x, step_y = from_device.a * step_x, from_device.b * step_y
		for x = x0, x1 - 1 do
			local image_x, image_y = start_x + step_x * x, start_y + step_y * x
			local left_column, upper_row = floor(image_x), floor(image_y)
			local column_weight, row_weight = floor((image_x - left_column) * 256 + 0.5), floor((image_y - upper_row) * 256 + 0.5)
			local right_column, lower_row = left_column + 1, upper_row + 1
			if is_tiled then
				left_column, right_column, upper_row, lower_row = left_column % width, right_column % width, upper_row % height, lower_row % height
			else
				left_column, right_column, upper_row, lower_row = max(0, min(width - 1, left_column)), max(0, min(width - 1, right_column)), max(0, min(height - 1, upper_row)), max(0, min(height - 1, lower_row))
			end
			out:set(x, interpolate_pixels(pixels:get(upper_row * width + left_column), pixels:get(upper_row * width + right_column), pixels:get(lower_row * width + left_column), pixels:get(lower_row * width + right_column), column_weight, row_weight))
		end
		return
	end
	for x = x0, x1 - 1 do
		local left_column, right_column, column_weight = find_image_pixels(horizontal_sections, start_x + from_device.a * x, is_tiled)
		local upper_row, lower_row, row_weight = find_image_pixels(vertical_sections, start_y + from_device.b * x, is_tiled)
		out:set(x, interpolate_pixels(pixels:get(upper_row * width + left_column), pixels:get(upper_row * width + right_column), pixels:get(lower_row * width + left_column), pixels:get(lower_row * width + right_column), column_weight, row_weight))
	end
end

--: extends(TransformedImageRows, PaintRows)

-- Returns nil if the image has no visible pixels.
function PaintRenderer:create_image_plan(paint, from_device)
	--: is(paint, ImagePaint)
	--: is(from_device, Affine)
	--: returns(Optional(ImagePlan))
	local image, insets, border_widths = paint.image, paint.nine_slice_insets or {}, paint.nine_slice_border_widths or {}
	local top, right, bottom, left = insets[1] or 0, insets[2] or 0, insets[3] or 0, insets[4] or 0
	local top_width, right_width, bottom_width, left_width = border_widths[1] or 0, border_widths[2] or 0, border_widths[3] or 0, border_widths[4] or 0
	-- The part between two corners is scaled like the edge that it belongs to (CSS Backgrounds 3, 6.2).
	local has_no_insets = top + right + bottom + left == 0
	local column_scale = paint.is_tiled and not has_no_insets and (top > 0 and top_width / top or bottom > 0 and bottom_width / bottom or 1) or nil
	local row_scale = paint.is_tiled and not has_no_insets and (left > 0 and left_width / left or right > 0 and right_width / right or 1) or nil
	local horizontal_sections = create_sections(paint.x, paint.width, image.width, left, right, left_width, right_width, column_scale)
	local vertical_sections = create_sections(paint.y, paint.height, image.height, top, bottom, top_width, bottom_width, row_scale)
	-- from_device is inverted here: the size of a unit of the box in device pixels is needed.
	local determinant = abs(from_device.a * from_device.d - from_device.b * from_device.c)
	local shrunk_columns, has_fewer_columns, width = shrink_sections(horizontal_sections, sqrt(from_device.c * from_device.c + from_device.d * from_device.d) / determinant)
	local shrunk_rows, has_fewer_rows, height = shrink_sections(vertical_sections, sqrt(from_device.a * from_device.a + from_device.b * from_device.b) / determinant)
	if width == 0 or height == 0 then return nil end
	if has_fewer_columns or has_fewer_rows then
		image = self:get_shrunk_image(image, shrunk_columns, width, shrunk_rows, height)
		for section_index, shrunk_section in ipairs(shrunk_columns) do
			local section = horizontal_sections[section_index]
			if section then horizontal_sections[section_index] = create_section(section.box_from, section.box_to, shrunk_section.image_from, shrunk_section.image_to, section.repeat_count) end
		end
		for section_index, shrunk_section in ipairs(shrunk_rows) do
			local section = vertical_sections[section_index]
			if section then vertical_sections[section_index] = create_section(section.box_from, section.box_to, shrunk_section.image_from, shrunk_section.image_to, section.repeat_count) end
		end
	end
	local is_tiled = paint.is_tiled and has_no_insets or false
	return { discriminator = "image", from_device = from_device, image = image, horizontal_sections = horizontal_sections, vertical_sections = vertical_sections, is_tiled = is_tiled }
end

local function create_image_rows(memory, plan, x0, x1)
	--: is(memory, memories.Memory)
	--: is(plan, ImagePlan)
	--: is(x0, Number); is(x1, Number)
	--: returns(PaintRows)
	local from_device, image, horizontal_sections, vertical_sections, is_tiled = plan.from_device, plan.image, plan.horizontal_sections, plan.vertical_sections, plan.is_tiled
	-- The faster one only handles images that are parallel to the device's axes.
	if from_device.b ~= 0 or from_device.c ~= 0 then
		return setmetatable({ from_device = from_device, image = image, horizontal_sections = horizontal_sections, vertical_sections = vertical_sections, is_tiled = is_tiled }, TransformedImageRows)
	end
	local column_count = max(1, x1 - x0)
	local left_columns, right_columns, column_weights, is_unscaled = memory.Int32s(column_count), memory.Int32s(column_count), memory.Int32s(column_count), true
	for x = 0, column_count - 1 do
		local left_column, right_column, weight = find_image_pixels(horizontal_sections, from_device.a * (x0 + x + 0.5) + from_device.e, is_tiled)
		left_columns:set(x, left_column) right_columns:set(x, right_column) column_weights:set(x, weight)
		if weight ~= 0 then is_unscaled = false end
	end
	return setmetatable({ from_device = from_device, image = image, vertical_sections = vertical_sections, is_tiled = is_tiled, left_columns = left_columns, right_columns = right_columns, column_weights = column_weights, is_unscaled = is_unscaled,
		first_x = x0 }, AxisAlignedImageRows)
end

-- Returns the paint for draw.resampled_image, or nil if this module draws it.
local function create_scaled_paint(paint)
	--: is(paint, ImagePaint)
	--: returns(Optional(resampled_images.ScaledImagePaint))
	if not paint.scaling or paint.is_tiled or paint.nine_slice_insets then return nil end
	return { discriminator = "image", image = paint.image, x = paint.x, y = paint.y, width = paint.width, height = paint.height, scaling = paint.scaling }
end

-- The image has the size at which it's drawn. x, y: its top left corner, in device pixels.
--: UnscaledImagePlan = { discriminator = "unscaled", image = pixel_images.PixelImage, x = Number, y = Number }
-- Converts a whole frame to an image with this width and height.
--: ConvertVideoFrame = Function({ Number, Number }, { pixel_images.PixelImage })
-- Returns a paint with the converted image, and the image's top left corner in device pixels if it has the size at which it's drawn.
-- Returns nil if nothing is visible.
local function convert_video_frame_paint(paint, from_device, region, convert)
	--: is(paint, VideoFramePaint); is(from_device, Affine); is(region, PaintRegion); is(convert, ConvertVideoFrame)
	--: returns(Optional(resampled_images.ScaledImagePaint), Optional(Number), Optional(Number))
	if paint.width <= 0 or paint.height <= 0 then return nil end
	local scaling, is_sideways = paint.scaling or resampling.linear, paint.planes.clockwise_quarter_turns % 2 == 1
	local width, height = is_sideways and paint.planes.height or paint.planes.width, is_sideways and paint.planes.width or paint.planes.height
	-- Frame pixels per device pixel.
	local frame_pixels_per_column, frame_pixels_per_row = sqrt(from_device.a * from_device.a + from_device.c * from_device.c) * width / paint.width, sqrt(from_device.b * from_device.b + from_device.d * from_device.d) * height / paint.height
	local converted_width, converted_height, left, top = 0, 0, nil, 0 --: is(left, Optional(Number))
	converted_width, converted_height = video_frame_planes.calculate_converted_size(paint.planes, min(frame_pixels_per_column, frame_pixels_per_row) / 2 ^ scaling.source_oversampling_log2)
	-- Converts directly to the drawn size if the conversion averages pixels in the same way as the scaling. While the size is changing,
	-- that would need a new image for every frame.
	if scaling == resampling.linear and not region.is_content_resizing_or_rotating and from_device.a > 0 and from_device.d > 0 and from_device.b == 0 and from_device.c == 0 and min(frame_pixels_per_column, frame_pixels_per_row) >= 1 and max(frame_pixels_per_column, frame_pixels_per_row) <= video_frame_planes.MAX_AVERAGED_PIXELS then
		local x, y, drawn_width, drawn_height = (paint.x - from_device.e) / from_device.a, (paint.y - from_device.f) / from_device.d, paint.width / from_device.a, paint.height / from_device.d
		local is_whole = true
		for _, value in ipairs({ x, y, drawn_width, drawn_height }) do is_whole = is_whole and abs(value - floor(value + 0.5)) < 1e-6 end
		if is_whole then converted_width, converted_height, left, top = floor(drawn_width + 0.5), floor(drawn_height + 0.5), floor(x + 0.5), floor(y + 0.5) end
	end
	return { discriminator = "image", image = convert(converted_width, converted_height), x = paint.x, y = paint.y, width = paint.width, height = paint.height, scaling = scaling, has_unreadable_pixels = true }, left, top
end

function PaintRenderer:plan_video_frame(paint, from_device, region, convert)
	-- The pixels of what `convert` returns aren't read, so it can return an image without readable ones. Returns nil if nothing is visible.
	--: is(paint, VideoFramePaint); is(from_device, Affine); is(region, PaintRegion)
	--: is(convert, ConvertVideoFrame)
	--: returns(Optional(OneOf(ScaledImagePlan, UnscaledImagePlan)))
	local image_paint, x, y = convert_video_frame_paint(paint, from_device, region, convert)
	if image_paint and x and y then return { discriminator = "unscaled", image = image_paint.image, x = x, y = y } end
	return image_paint and self.scaler:create_plan(image_paint, from_device, region) or nil
end

-- Plans the painting of an image whose pixels are only on the graphics card. Returns nil if nothing is visible.
function PaintRenderer:plan_gpu_image(paint, image, from_device, region)
	--: is(paint, ExternallyRenderedImagePaint); is(image, pixel_images.PixelImage); is(from_device, Affine); is(region, PaintRegion)
	--: returns(Optional(OneOf(ScaledImagePlan, UnscaledImagePlan)))
	if paint.destination_width <= 0 or paint.destination_height <= 0 then return nil end
	local x, y = (paint.destination_x - from_device.e) / from_device.a, (paint.destination_y - from_device.f) / from_device.d
	if from_device.b == 0 and from_device.c == 0 and abs(paint.destination_width / from_device.a - image.width) < 1e-6
		and abs(paint.destination_height / from_device.d - image.height) < 1e-6
		and abs(x - floor(x + 0.5)) < 1e-6 and abs(y - floor(y + 0.5)) < 1e-6 then
		return { discriminator = "unscaled", image = image, x = floor(x + 0.5), y = floor(y + 0.5) }
	end
	local scaled_paint = { discriminator = "image", image = image, x = paint.destination_x, y = paint.destination_y, width = paint.destination_width, height = paint.destination_height,
		scaling = resampling.linear, has_unreadable_pixels = true }
	--: is(scaled_paint, resampled_images.ScaledImagePaint)
	return self.scaler:create_plan(scaled_paint, from_device, region)
end

-- Returns nil if there is no frame yet.
local function create_pixel_image_paint(paint)
	--: is(paint, ExternallyRenderedImagePaint)
	--: returns(Optional(ImagePaint))
	local pixel_image = paint.externally_rendered_image:find_pixel_image()
	if not pixel_image then return nil end
	return { discriminator = "image", image = pixel_image, x = paint.destination_x, y = paint.destination_y, width = paint.destination_width, height = paint.destination_height }
end

function PaintRenderer:convert_video_frame_on_cpu(paint, from_device, region)
	--: is(paint, VideoFramePaint); is(from_device, Affine); is(region, PaintRegion)
	--: returns(Optional(resampled_images.ScaledImagePaint))
	local image_paint = convert_video_frame_paint(paint, from_device, region, function(width, height)
		local known_image = self.converted_image_by_frame[paint.planes]
		if known_image and known_image.width == width and known_image.height == height then return known_image end
		local image = video_frame_planes.convert_to_image(self.memory, paint.planes, width, height)
		self.converted_image_by_frame[paint.planes] = image
		return image
	end)
	return image_paint
end

-- Returns nil if nothing is visible. from_device: from device pixels to the coordinates of the paint.
function PaintRenderer:create_plan(paint, from_device, region)
	--: is(paint, Paint)
	--: is(from_device, Affine)
	--: is(region, PaintRegion)
	--: returns(Optional(PaintPlan))
	if paint.discriminator == "image_pyramid" then return self.scaler:create_plan(paint, from_device, region) end
	if paint.discriminator == "video_frame" then
		local image_paint = self:convert_video_frame_on_cpu(paint, from_device, region)
		return image_paint and self.scaler:create_plan(image_paint, from_device, region) or nil
	end
	if paint.discriminator == "externally_rendered_image" then
		local image_paint = create_pixel_image_paint(paint)
		return image_paint and self:create_plan(image_paint, from_device, region) or nil
	end
	local scaled_paint = paint.discriminator == "image" and create_scaled_paint(paint)
	if scaled_paint then return self.scaler:create_plan(scaled_paint, from_device, region) end
	-- Approximately, device pixels per unit of the paint.
	local scale = 1 / sqrt(max(1e-12, abs(from_device.a * from_device.d - from_device.b * from_device.c)))
	if paint.discriminator == "linear" then
		local delta_x, delta_y = paint.x1 - paint.x0, paint.y1 - paint.y0
		local squared_length = delta_x * delta_x + delta_y * delta_y
		local color_table = self:get_color_table(paint, paint.color_stops, sqrt(squared_length) * scale)
		if not color_table then return nil end
		-- A gradient without a length has its last color everywhere (CSS Images 3, 3.4.3).
		if squared_length == 0 then delta_x, delta_y, squared_length = 0, 0, 1 end
		local position_at_origin = paint.x1 == paint.x0 and paint.y1 == paint.y0 and 1e9 or ((from_device.e - paint.x0) * delta_x + (from_device.f - paint.y0) * delta_y) / squared_length
		return { discriminator = "linear", color_table = color_table, position_at_origin = position_at_origin, position_per_pixel_x = (from_device.a * delta_x + from_device.b * delta_y) / squared_length, position_per_pixel_y = (from_device.c * delta_x + from_device.d * delta_y) / squared_length,
			is_repeating = paint.is_repeating or false }
	elseif paint.discriminator == "radial" then
		local radius_x, radius_y = max(1e-6, paint.radius_x), max(1e-6, paint.radius_y)
		local color_table = self:get_color_table(paint, paint.color_stops, max(radius_x, radius_y) * scale)
		if not color_table then return nil end
		return { discriminator = "radial", color_table = color_table, from_device = { a = from_device.a / radius_x, b = from_device.b / radius_y, c = from_device.c / radius_x, d = from_device.d / radius_y, e = (from_device.e - paint.x) / radius_x,
			f = (from_device.f - paint.y) / radius_y }, is_repeating = paint.is_repeating or false }
	elseif paint.discriminator == "conic" then
		local color_table = self:get_color_table(paint, paint.color_stops, 2000)
		if not color_table then return nil end
		return { discriminator = "conic", color_table = color_table, from_device = { a = from_device.a, b = from_device.b, c = from_device.c, d = from_device.d, e = from_device.e - paint.x, f = from_device.f - paint.y }, angle = paint.angle }
	else
		if paint.width <= 0 or paint.height <= 0 or paint.image.width <= 0 or paint.image.height <= 0 then return nil end
		return self:create_image_plan(paint, from_device)
	end
end

-- Returns nil if nothing is visible. The rows can be requested only for the region.
function PaintRenderer:create_rows(paint, from_device, region)
	--: is(paint, Paint)
	--: is(from_device, Affine)
	--: is(region, PaintRegion)
	--: returns(Optional(PaintRows))
	if paint.discriminator == "image_pyramid" then return self.scaler:create_rows(paint, from_device, region) end
	if paint.discriminator == "video_frame" then
		local image_paint = self:convert_video_frame_on_cpu(paint, from_device, region)
		return image_paint and self.scaler:create_rows(image_paint, from_device, region) or nil
	end
	if paint.discriminator == "externally_rendered_image" then
		local image_paint = create_pixel_image_paint(paint)
		return image_paint and self:create_rows(image_paint, from_device, region) or nil
	end
	local scaled_paint = paint.discriminator == "image" and create_scaled_paint(paint)
	if scaled_paint then return self.scaler:create_rows(scaled_paint, from_device, region) end
	local plan = self:create_plan(paint, from_device, region)
	if not plan or plan.discriminator == "scaled" then return nil end
	if plan.discriminator == "linear" then
		return setmetatable({ plan = plan }, LinearRows)
	end
	if plan.discriminator == "radial" then return setmetatable({ plan = plan }, RadialRows) end
	if plan.discriminator == "conic" then return setmetatable({ plan = plan }, ConicRows) end
	return create_image_rows(self.memory, plan, region.x0, region.x1)
end

local M = {}

function M.new(memory)
	--: is(memory, memories.Memory)
	--: returns(PaintRenderer)
	local color_table_by_paint, cached_sizes_by_image = weak_map(), weak_map()
	--: is(color_table_by_paint, Map(Paint, GradientColorTable))
	--: is(cached_sizes_by_image, Map(pixel_images.PixelImage, CachedImageSizes))
	local converted_image_by_frame = weak_map() --: is(converted_image_by_frame, Map(video_frame_planes.VideoFramePlanes, pixel_images.PixelImage))
	return setmetatable({ memory = memory, converted_image_by_frame = converted_image_by_frame, color_table_by_paint = color_table_by_paint, cached_sizes_by_image = cached_sizes_by_image, scaler = resampled_images.new(memory) }, PaintRenderer)
end

return M
