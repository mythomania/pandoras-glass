-- Drawing into a pixel surface: fills, rounded rectangles with borders,
-- strokes, glyph coverage masks, images and copies within the surface,
-- all clipped to the surface's clip rectangle; and the rows calculated by draw.shape_coverage
-- and draw.gradients_and_images.
--
-- A surface is created with raster.new. px: rows of stride pixels,
-- premultiplied 0xAARRGGBB; [x0, x1) x [y0, y1): the clip rectangle in
-- whole pixels; nearest: used by stroke: for each pixel of the current row, the squared
-- distance from its center to the nearest segment; covers,
-- colors: the row being painted; spares: surfaces of the same size
-- for drawing groups (raster.spare); level: for the content of distorted groups (raster.level); later: as in draw.resampled_image's Where. Coordinates are
-- device pixels. Colors are 0xAARRGGBB with straight (not premultiplied)
-- alpha; an alpha below 0xff blends.
local bit = require("bit")
local distortions = require("draw.distortion")
local filters = require("draw.filter")
local blends = require("draw.blend")
local shape_coverages = require("draw.shape_coverage")
local paints = require("draw.gradients_and_images")
local memories = require("bind.memory")
local painters = require("draw.painter")
local scaled = require("draw.resampled_image")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, ceil, min, max, sqrt, abs = math.floor, math.ceil, math.min, math.max, math.sqrt, math.abs
local huge = math.huge

--: local Pixels = memories.UInt32s
--: Surface = { pixels = Pixels, width = Number, height = Number, stride = Number, x0 = Number, y0 = Number, x1 = Number, y1 = Number, nearest_squared_distances = memories.Doubles, coverage_row = memories.Doubles, color_row = Pixels, coverage_factory = shape_coverages.CoverageFactory, memory = memories.Memory, group_surfaces = Map(Number, Surface), level_surface = Optional(Surface), painter = Optional(painters.Painter), deferred_render_tasks = Optional(List(scaled.DeferredRenderTask)) }

local M = {}

--: local FilterPass = filters.FilterPass
--: local FilterPlan = filters.FilterPlan

-- A surface of w x h pixels that are in px, with the clip covering all of it. new: the functions of bind.memory. px can be replaced
-- by as many others.
function M.wrap_pixels(memory_functions, pixels, width, height)
	--: is(memory_functions, memories.Memory)
	--: is(pixels, Pixels)
	--: is(width, Number); is(height, Number)
	--: returns(Surface)
	local group_surfaces = {}
	--: is(group_surfaces, Map(Number, Surface))
	local surface = { pixels = pixels, width = width, height = height, stride = width, x0 = 0, y0 = 0, x1 = width, y1 = height, nearest_squared_distances = memory_functions.Doubles(width),
		coverage_row = memory_functions.Doubles(width), color_row = memory_functions.UInt32s(width), coverage_factory = shape_coverages.new(memory_functions, width), memory = memory_functions, group_surfaces = group_surfaces, level_surface = nil, painter = nil, deferred_render_tasks = nil }
	--: is(surface, Surface)
	return surface
end

-- The same with memory of its own.
function M.memory(new, width, height)
	--: is(new, memories.Memory)
	--: returns(Surface)
	return M.wrap_pixels(new, new.UInt32s(width * height), width, height)
end

-- The Paints for each memory. Their caches of paints and images are shared by
-- all its surfaces.
local paint_renderer_by_memory = weak_map()
--: is(paint_renderer_by_memory, Map(memories.Memory, paints.PaintRenderer))

function M.get_paint_renderer(surface)
	--: is(surface, Surface)
	--: returns(paints.PaintRenderer)
	local renderer = paint_renderer_by_memory[surface.memory]
	if not renderer then
		renderer = paints.new(surface.memory)
		paint_renderer_by_memory[surface.memory] = renderer
	end
	return renderer
end

-- A surface as large as s, for drawing a group with nesting depth `depth`. It still has its
-- previous content. Pixels have the same positions as in s, so that anything drawn there
-- looks exactly the same.
function M.get_group_surface(surface, nesting_depth)
	--: is(surface, Surface)
	--: is(nesting_depth, Number)
	--: returns(Surface)
	local group_surface = surface.group_surfaces[nesting_depth]
	if not group_surface then
		group_surface = M.memory(surface.memory, surface.width, surface.height)
		group_surface.group_surfaces = surface.group_surfaces
		surface.group_surfaces[nesting_depth] = group_surface
	end
	return group_surface
end

-- A surface of at least w x h pixels for one level of a distorted group (draw.distortion), with whatever it had before.
function M.get_level_surface(surface, min_width, min_height)
	--: is(surface, Surface)
	--: is(min_width, Number); is(min_height, Number)
	--: returns(Surface)
	local level_surface = surface.level_surface
	if not level_surface or level_surface.width < min_width or level_surface.height < min_height then
		-- In steps, so that it isn't made again for each size while something is dragged.
		level_surface = M.memory(surface.memory, ceil(max(min_width, level_surface and level_surface.width or 0) / 256) * 256, ceil(max(min_height, level_surface and level_surface.height or 0) / 256) * 256)
		surface.level_surface = level_surface
	end
	return level_surface
end

-- Sets the clip to the intersection of the surface and the rectangle
-- [x0, x1) x [y0, y1) (whole pixels); returns the previous clip.
function M.set_clip(surface, x0, y0, x1, y1)
	--: is(surface, Surface)
	--: returns(Number, Number, Number, Number)
	local previous_x0, previous_y0, previous_x1, previous_y1 = surface.x0, surface.y0, surface.x1, surface.y1
	surface.x0, surface.y0 = max(0, x0), max(0, y0)
	surface.x1, surface.y1 = min(surface.width, x1), min(surface.height, y1)
	return previous_x0, previous_y0, previous_x1, previous_y1
end

-- Mixes a/255 of pixel c with the rest of pixel d, both premultiplied.
local function mix_pixels(destination, source, source_share)
	local destination_share = 255 - source_share
	local red_blue = band(source, 0xff00ff) * source_share + band(destination, 0xff00ff) * destination_share + 0x800080
	red_blue = band(rshift(red_blue + band(rshift(red_blue, 8), 0xff00ff), 8), 0xff00ff)
	local alpha_green = band(rshift(source, 8), 0xff00ff) * source_share + band(rshift(destination, 8), 0xff00ff) * destination_share + 0x800080
	return bor(red_blue, band(alpha_green + band(rshift(alpha_green, 8), 0xff00ff), 0xff00ff00))
end

-- Pixel d with color c (0xRRGGBB part used) over it at coverage a
-- (0..255).
local function blend_color(destination, color, opacity) return mix_pixels(destination, bor(color, 0xff000000), opacity) end

-- Pixel d with pixel c over it, both premultiplied: c + d * (1 - its alpha).
local function composite_pixel(destination, source)
	local destination_share = 255 - rshift(source, 24)
	local red_blue = band(destination, 0xff00ff) * destination_share + 0x800080
	red_blue = band(rshift(red_blue + band(rshift(red_blue, 8), 0xff00ff), 8), 0xff00ff)
	local alpha_green = band(rshift(destination, 8), 0xff00ff) * destination_share + 0x800080
	alpha_green = band(alpha_green + band(rshift(alpha_green, 8), 0xff00ff), 0xff00ff00)
	return bor(band(source, 0xff00ff) + red_blue, band(source, 0xff00ff00) + alpha_green)
end

local function get_alpha(color)
	return band(rshift(color, 24), 0xff)
end

-- Fills the rectangle with its edges rounded to whole pixels.
function M.fill_rectangle(surface, x, y, width, height, color)
	--: is(surface, Surface)
	--: returns()
	local x0, y0 = max(surface.x0, floor(x + 0.5)), max(surface.y0, floor(y + 0.5))
	local x1, y1 = min(surface.x1, floor(x + width + 0.5)), min(surface.y1, floor(y + height + 0.5))
	if x0 >= x1 or y0 >= y1 then return end
	local pixels, stride = surface.pixels, surface.stride
	local color_alpha = get_alpha(color)
	if color_alpha == 255 then
		local opaque_color = bor(color, 0xff000000)
		for row_y = y0, y1 - 1 do
			local row_offset = row_y * stride
			pixels:fill(row_offset + x0, x1 - x0, opaque_color)
		end
	elseif color_alpha > 0 then
		for row_y = y0, y1 - 1 do
			local row_offset = row_y * stride
			for offset = row_offset + x0, row_offset + x1 - 1 do pixels:set(offset, blend_color(pixels:get(offset), color, color_alpha)) end
		end
	end
end

-- Coverage (0..1) of a pixel whose center is at signed distance d from an
-- edge, negative inside.
local function coverage_from_signed_distance(signed_distance)
	if signed_distance <= -0.5 then return 1 end
	if signed_distance >= 0.5 then return 0 end
	return 0.5 - signed_distance
end

-- One pixel of a rounded rectangle (see round_rect), at offsets qx, qy
-- from the edges of its inner rectangle.
local function blend_edge_pixel(pixels, offset, beyond_x, beyond_y, radius, border_width, fill, fill_alpha, border, border_alpha)
	--: is(pixels, Pixels)
	--: returns()
	-- Signed distance to the edge, negative inside.
	local outside_x, outside_y = max(beyond_x, 0), max(beyond_y, 0)
	local signed_distance = sqrt(outside_x * outside_x + outside_y * outside_y) + min(max(beyond_x, beyond_y), 0) - radius
	local shape_coverage = coverage_from_signed_distance(signed_distance)
	if shape_coverage <= 0 then return end
	local inner_coverage = border_width > 0 and coverage_from_signed_distance(signed_distance + border_width) or 1
	if fill_alpha > 0 and inner_coverage > 0 then
		local opacity = floor(inner_coverage * shape_coverage * fill_alpha + 0.5)
		if opacity > 0 then pixels:set(offset, blend_color(pixels:get(offset), fill, opacity)) end
	end
	if border_alpha > 0 and inner_coverage < 1 then
		local opacity = floor((shape_coverage - inner_coverage * shape_coverage) * border_alpha + 0.5)
		if opacity > 0 then pixels:set(offset, blend_color(pixels:get(offset), border, opacity)) end
	end
end

-- A rectangle with corners of radius r, antialiased, filled with fill
-- (nil: none) and with a border of width bw inside its edge in
-- border (nil or bw 0: none).
function M.draw_rounded_rectangle(surface, x, y, width, height, corner_radius, fill, border_width, border)
	--: is(surface, Surface)
	--: is(corner_radius, Optional(Number))
	--: is(fill, Optional(Number))
	--: is(border_width, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	border_width = (border and border_width) or 0
	-- No color is the same as a transparent one.
	fill, border = fill or 0, border or 0
	corner_radius = max(0, min(corner_radius or 0, width / 2, height / 2))
	local x0, y0 = max(surface.x0, floor(x)), max(surface.y0, floor(y))
	local x1, y1 = min(surface.x1, ceil(x + width)), min(surface.y1, ceil(y + height))
	if x0 >= x1 or y0 >= y1 then return end
	local pixels, stride = surface.pixels, surface.stride
	local fill_alpha, border_alpha = get_alpha(fill), get_alpha(border)
	local center_x, center_y, inner_half_width, inner_half_height = x + width / 2, y + height / 2, width / 2 - corner_radius, height / 2 - corner_radius
	-- Pixels with qx and qy up to lim lie inside the border and are fully
	-- covered by the fill; the others get their coverage from the distance.
	local max_filled_beyond = min(0, corner_radius - border_width - 0.5)
	local opaque_fill = fill_alpha == 255 and bor(fill, 0xff000000)
	for pixel_y = y0, y1 - 1 do
		local row_offset = pixel_y * stride
		local beyond_y = abs(pixel_y + 0.5 - center_y) - inner_half_height
		local filled_x0, filled_x1 = x1, x1
		if beyond_y <= max_filled_beyond then
			filled_x0 = max(x0, ceil(center_x - inner_half_width - max_filled_beyond - 0.5))
			filled_x1 = max(filled_x0, min(x1, floor(center_x + inner_half_width + max_filled_beyond - 0.5) + 1))
			if fill_alpha > 0 then
				for offset = row_offset + filled_x0, row_offset + filled_x1 - 1 do pixels:set(offset, opaque_fill or blend_color(pixels:get(offset), fill, fill_alpha)) end
			end
		end
		for pixel_x = x0, min(filled_x0, x1) - 1 do
			blend_edge_pixel(pixels, row_offset + pixel_x, abs(pixel_x + 0.5 - center_x) - inner_half_width, beyond_y, corner_radius, border_width, fill, fill_alpha, border, border_alpha)
		end
		for pixel_x = filled_x1, x1 - 1 do
			blend_edge_pixel(pixels, row_offset + pixel_x, abs(pixel_x + 0.5 - center_x) - inner_half_width, beyond_y, corner_radius, border_width, fill, fill_alpha, border, border_alpha)
		end
	end
end

-- The x range of the points at height y within r of segment
-- (ax, ay)-(bx, by), empty (low > high) when there are none.
local function find_x_range_near_segment(start_x, start_y, end_x, end_y, radius, y)
	local low, high = huge, -huge
	local from_start, from_end = y - start_y, y - end_y
	if abs(from_start) <= radius then
		local half_chord = sqrt(radius * radius - from_start * from_start)
		low, high = start_x - half_chord, start_x + half_chord
	end
	if abs(from_end) <= radius then
		local half_chord = sqrt(radius * radius - from_end * from_end)
		low, high = min(low, end_x - half_chord), max(high, end_x + half_chord)
	end
	-- The two edges parallel to the segment, r to either side.
	local delta_x, delta_y = end_x - start_x, end_y - start_y
	local length = sqrt(delta_x * delta_x + delta_y * delta_y)
	if length > 0 and delta_y ~= 0 then
		for side = -radius, radius, 2 * radius do
			local position = (from_start - side * delta_x / length) / delta_y
			if position >= 0 and position <= 1 then
				local x = start_x - side * delta_y / length + position * delta_x
				low, high = min(low, x), max(high, x)
			end
		end
	end
	return low, high
end

-- top, bottom: the vertical extent of the segment; first, last: its pixels in the current
-- row.
--: Segment = { start_x = Number, start_y = Number, end_x = Number, end_y = Number, top = Number, bottom = Number, first_pixel_x = Number, last_pixel_x = Number }

-- An antialiased polyline of width t through points { x1, y1, x2, y2, ... }
-- with round joins and ends. A segment of length 0 is a dot.
function M.draw_polyline(surface, points, line_width, color)
	--: is(surface, Surface)
	--: is(points, List(Number))
	--: returns()
	local radius = line_width / 2 + 0.5
	local start_x, start_y = points[1], points[2]
	if not (start_x and start_y) then return end
	-- Sorted by their tops.
	local segments = {}
	--: is(segments, List(Segment))
	local top, bottom = huge, -huge
	for i = 3, max(3, #points), 2 do
		local end_x, end_y = points[i] or start_x, points[i + 1] or start_y
		local segment = { start_x = start_x, start_y = start_y, end_x = end_x, end_y = end_y, top = min(start_y, end_y) - radius, bottom = max(start_y, end_y) + radius,
			first_pixel_x = 0, last_pixel_x = 0 }
		--: is(segment, Segment)
		segments[#segments + 1] = segment
		top, bottom = min(top, segment.top), max(bottom, segment.bottom)
		start_x, start_y = end_x, end_y
	end
	table.sort(segments, function(segment, other) return segment.top < other.top end)
	local pixels, stride, nearest_squared_distances = surface.pixels, surface.stride, surface.nearest_squared_distances
	local color_alpha = get_alpha(color)
	local active_segments, started_count = {}, 0 -- the first count segments were active
	for pixel_y = max(surface.y0, floor(top)), min(surface.y1, ceil(bottom)) - 1 do
		local center_y = pixel_y + 0.5
		local next_segment = segments[started_count + 1]
		while next_segment and next_segment.top <= center_y do
			active_segments[#active_segments + 1] = next_segment
			started_count = started_count + 1
			next_segment = segments[started_count + 1]
		end
		local has_ended_segment = false
		local x0, x1 = huge, -huge
		for _, segment in ipairs(active_segments) do
			if segment.bottom < center_y then
				has_ended_segment = true
			else
				local low, high = find_x_range_near_segment(segment.start_x, segment.start_y, segment.end_x, segment.end_y, radius, center_y)
				segment.first_pixel_x, segment.last_pixel_x = max(surface.x0, ceil(low - 0.5)), min(surface.x1 - 1, floor(high - 0.5))
				if segment.first_pixel_x <= segment.last_pixel_x then x0, x1 = min(x0, segment.first_pixel_x), max(x1, segment.last_pixel_x) end
			end
		end
		if has_ended_segment then
			local remaining_segments = {}
			for _, segment in ipairs(active_segments) do
				if segment.bottom >= center_y then remaining_segments[#remaining_segments + 1] = segment end
			end
			active_segments = remaining_segments
		end
		if x0 <= x1 then
			nearest_squared_distances:fill(x0, x1 - x0 + 1, huge)
			for _, segment in ipairs(active_segments) do
				local segment_x, segment_y = segment.start_x, segment.start_y
				local delta_x, delta_y = segment.end_x - segment_x, segment.end_y - segment_y
				local squared_length = delta_x * delta_x + delta_y * delta_y
				local inverse_squared_length = squared_length > 0 and 1 / squared_length or 0
				for pixel_x = segment.first_pixel_x, segment.last_pixel_x do
					local center_x = pixel_x + 0.5
					local position = max(0, min(1, ((center_x - segment_x) * delta_x + (center_y - segment_y) * delta_y) * inverse_squared_length))
					local distance_x, distance_y = segment_x + position * delta_x - center_x, segment_y + position * delta_y - center_y
					local squared_distance = distance_x * distance_x + distance_y * distance_y
					if squared_distance < nearest_squared_distances:get(pixel_x) then nearest_squared_distances:set(pixel_x, squared_distance) end
				end
			end
			local row_offset = pixel_y * stride
			for pixel_x = x0, x1 do
				local opacity = floor(coverage_from_signed_distance(sqrt(nearest_squared_distances:get(pixel_x)) - line_width / 2) * color_alpha + 0.5)
				if opacity > 0 then pixels:set(row_offset + pixel_x, blend_color(pixels:get(row_offset + pixel_x), color, opacity)) end
			end
		end
	end
end

-- Draws a coverage mask of w by h pixels (cov: one byte per pixel) with its top-left at
-- whole pixel (x, y).
function M.draw_mask(surface, mask, width, height, x, y, color)
	--: is(surface, Surface)
	--: is(mask, memories.Bytes)
	--: returns()
	local x0, y0 = max(surface.x0, x), max(surface.y0, y)
	local x1, y1 = min(surface.x1, x + width), min(surface.y1, y + height)
	if x0 >= x1 or y0 >= y1 then return end
	local pixels, stride = surface.pixels, surface.stride
	local color_alpha = get_alpha(color)
	for pixel_y = y0, y1 - 1 do
		local mask_offset = (pixel_y - y) * width - x
		local row_offset = pixel_y * stride
		for pixel_x = x0, x1 - 1 do
			local opacity = mask:get(mask_offset + pixel_x)
			if opacity > 0 then
				-- Leaves a unchanged if ca is 255.
				opacity = rshift(opacity * color_alpha + 255, 8)
				pixels:set(row_offset + pixel_x, blend_color(pixels:get(row_offset + pixel_x), color, opacity))
			end
		end
	end
end

-- An image of w by h pixels (src: premultiplied 0xAARRGGBB) with its top-left at whole pixel (x, y), composited over the
-- surface. is_opaque: none of its pixels is transparent.
function M.draw_image(surface, image_pixels, width, height, x, y, is_opaque)
	--: is(surface, Surface)
	--: is(image_pixels, Pixels)
	--: is(is_opaque, Optional(Boolean))
	--: returns()
	local x0, y0 = max(surface.x0, x), max(surface.y0, y)
	local x1, y1 = min(surface.x1, x + width), min(surface.y1, y + height)
	if x0 >= x1 or y0 >= y1 then return end
	local pixels, stride = surface.pixels, surface.stride
	if is_opaque then
		for pixel_y = y0, y1 - 1 do pixels:copy(pixel_y * stride + x0, image_pixels, (pixel_y - y) * width + x0 - x, x1 - x0) end
		return
	end
	for pixel_y = y0, y1 - 1 do
		local image_offset = (pixel_y - y) * width - x
		local row_offset = pixel_y * stride
		for pixel_x = x0, x1 - 1 do
			-- Also where it's opaque or empty: telling those apart takes longer than calculating them.
			pixels:set(row_offset + pixel_x, composite_pixel(pixels:get(row_offset + pixel_x), image_pixels:get(image_offset + pixel_x)))
		end
	end
end

-- Draws the premultiplied color c over the pixel at `at`, with coverage k (0 to 255).
local function composite_with_coverage(pixels, offset, color, coverage_byte)
	--: is(pixels, Pixels)
	--: returns()
	if coverage_byte < 255 then color = mix_pixels(0, color, coverage_byte) end
	if rshift(color, 24) == 255 then pixels:set(offset, color) elseif color ~= 0 then pixels:set(offset, composite_pixel(pixels:get(offset), color)) end
end

-- Fills what source (draw.shape_coverage) covers within the rectangle [x0, x1) x [y0, y1) of whole pixels, with color, or with the colors of
-- rows (draw.gradients_and_images).
function M.fill_coverage(surface, coverage, x0, y0, x1, y1, color, paint_rows)
	--: is(surface, Surface)
	--: is(coverage, shape_coverages.Coverage)
	--: is(paint_rows, Optional(paints.PaintRows))
	--: returns()
	x0, y0, x1, y1 = max(surface.x0, x0), max(surface.y0, y0), min(surface.x1, x1), min(surface.y1, y1)
	local color_alpha = get_alpha(color)
	if x0 >= x1 or y0 >= y1 or not paint_rows and color_alpha == 0 then return end
	local pixels, stride, coverage_row, color_row = surface.pixels, surface.stride, surface.coverage_row, surface.color_row
	for y = y0, y1 - 1 do
		local covered_x0, covered_x1, even_x0, even_x1, even_coverage = coverage:write_row(y, coverage_row, x0, x1)
		local row_offset = y * stride
		if covered_x0 >= covered_x1 then
			-- The row is empty.
		elseif paint_rows then
			paint_rows:write_row(y, color_row, covered_x0, covered_x1)
			-- Most of a picture is copied as it is.
			local done_x0, done_x1 = covered_x1, covered_x1
			if paint_rows.is_opaque and even_coverage * 255 >= 254.5 and even_x1 > even_x0 then
				done_x0, done_x1 = even_x0, even_x1
				pixels:copy(row_offset + even_x0, color_row, even_x0, even_x1 - even_x0)
			end
			if done_x0 == covered_x1 and even_coverage * 255 >= 254.5 and even_x1 > even_x0 then
				-- Without the coverage, which is the same for all of them.
				done_x0, done_x1 = even_x0, even_x1
				for x = even_x0, even_x1 - 1 do pixels:set(row_offset + x, composite_pixel(pixels:get(row_offset + x), color_row:get(x))) end
			end
			for x = covered_x0, done_x0 - 1 do composite_with_coverage(pixels, row_offset + x, color_row:get(x), floor((x >= even_x0 and x < even_x1 and even_coverage or coverage_row:get(x)) * 255 + 0.5)) end
			for x = done_x1, covered_x1 - 1 do composite_with_coverage(pixels, row_offset + x, color_row:get(x), floor(coverage_row:get(x) * 255 + 0.5)) end
		else
			for x = covered_x0, even_x0 - 1 do
				local opacity = floor(coverage_row:get(x) * color_alpha + 0.5)
				if opacity > 0 then pixels:set(row_offset + x, blend_color(pixels:get(row_offset + x), color, opacity)) end
			end
			local even_opacity = floor(even_coverage * color_alpha + 0.5)
			if even_opacity == 255 then
				pixels:fill(row_offset + even_x0, even_x1 - even_x0, bor(color, 0xff000000))
			elseif even_opacity > 0 then
				for x = row_offset + even_x0, row_offset + even_x1 - 1 do pixels:set(x, blend_color(pixels:get(x), color, even_opacity)) end
			end
			for x = even_x1, covered_x1 - 1 do
				local opacity = floor(coverage_row:get(x) * color_alpha + 0.5)
				if opacity > 0 then pixels:set(row_offset + x, blend_color(pixels:get(row_offset + x), color, opacity)) end
			end
		end
	end
end

-- Groups -----------------------------------------------------------------------

-- Makes the rectangle fully transparent.
function M.clear_rectangle(surface, x0, y0, x1, y1)
	--: is(surface, Surface)
	--: returns()
	x0, y0, x1, y1 = max(surface.x0, x0), max(surface.y0, y0), min(surface.x1, x1), min(surface.y1, y1)
	if x0 >= x1 then return end
	for y = y0, y1 - 1 do surface.pixels:fill(y * surface.stride + x0, x1 - x0, 0) end
end

-- Saves to the surface `before` what M.lessen needs later. The rectangle must lie within the clip.
function M.save_backdrop(surface, backdrop, coverage, opacity, x0, y0, x1, y1)
	--: is(surface, Surface)
	--: is(backdrop, Surface)
	--: is(coverage, Optional(shape_coverages.Coverage))
	--: returns()
	local pixels, backdrop_pixels = surface.pixels, backdrop.pixels
	for y = y0, y1 - 1 do
		local row_offset, skipped_x0, skipped_x1 = y * surface.stride, x1, x1
		if coverage and opacity >= 1 then
			local _, _, even_x0, even_x1, even_coverage = coverage:write_row(y, surface.coverage_row, x0, x1)
			if even_coverage >= 1 and even_x0 < even_x1 then skipped_x0, skipped_x1 = even_x0, even_x1 end
		end
		if skipped_x0 > x0 then backdrop_pixels:copy(row_offset + x0, pixels, row_offset + x0, skipped_x0 - x0) end
		if x1 > skipped_x1 then backdrop_pixels:copy(row_offset + skipped_x1, pixels, row_offset + skipped_x1, x1 - skipped_x1) end
	end
end

-- Applies the coverage of source and the opacity `solid` to everything that was drawn since M.keep, and restores the
-- rest. The result is the same as drawing it on a separate surface and then drawing that
-- one onto s.
function M.apply_coverage_since_backdrop(surface, backdrop, coverage, opacity, x0, y0, x1, y1)
	--: is(surface, Surface)
	--: is(backdrop, Surface)
	--: is(coverage, Optional(shape_coverages.Coverage))
	--: returns()
	local pixels, backdrop_pixels, coverage_row = surface.pixels, backdrop.pixels, surface.coverage_row
	for y = y0, y1 - 1 do
		local row_offset = y * surface.stride
		local covered_x0, covered_x1, even_x0, even_x1, even_coverage = x0, x1, x0, x1, 1
		if coverage then covered_x0, covered_x1, even_x0, even_x1, even_coverage = coverage:write_row(y, coverage_row, x0, x1) end
		if covered_x0 >= covered_x1 then covered_x0, covered_x1, even_x0, even_x1 = x1, x1, x1, x1 end
		if covered_x0 > x0 then pixels:copy(row_offset + x0, backdrop_pixels, row_offset + x0, covered_x0 - x0) end
		if x1 > covered_x1 then pixels:copy(row_offset + covered_x1, backdrop_pixels, row_offset + covered_x1, x1 - covered_x1) end
		for x = covered_x0, even_x0 - 1 do pixels:set(row_offset + x, mix_pixels(backdrop_pixels:get(row_offset + x), pixels:get(row_offset + x), floor(coverage_row:get(x) * opacity * 255 + 0.5))) end
		local even_opacity = floor(even_coverage * opacity * 255 + 0.5)
		if even_opacity < 255 then
			for x = row_offset + even_x0, row_offset + even_x1 - 1 do pixels:set(x, mix_pixels(backdrop_pixels:get(x), pixels:get(x), even_opacity)) end
		end
		for x = even_x1, covered_x1 - 1 do pixels:set(row_offset + x, mix_pixels(backdrop_pixels:get(row_offset + x), pixels:get(row_offset + x), floor(coverage_row:get(x) * opacity * 255 + 0.5))) end
	end
end

-- One component of the result, from the source, the backdrop and the blended color, each weighted by how much of it is visible.
local function compose_channel(source_only_share, source, backdrop_only_share, backdrop, shared_share, blended)
	return floor((source_only_share * source + backdrop_only_share * backdrop + shared_share * max(0, min(1, blended))) * 255 + 0.5)
end

-- Compositing 1, 5.1 and 9: blends the layer's pixel c, with opacity k (0 to 1), over d.
local function blend_pixel(destination, source, opacity, blend_channel, blend_colors)
	--: is(blend_channel, Optional(blends.SeparableBlendFunction))
	--: is(blend_colors, Optional(blends.NonSeparableBlendFunction))
	--: returns(Number)
	local source_alpha, backdrop_alpha = rshift(source, 24), rshift(destination, 24)
	if source_alpha == 0 or opacity <= 0 then return destination end
	local source_red, source_green, source_blue = band(rshift(source, 16), 255) / source_alpha, band(rshift(source, 8), 255) / source_alpha, band(source, 255) / source_alpha
	local backdrop_red, backdrop_green, backdrop_blue = 0, 0, 0
	if backdrop_alpha > 0 then backdrop_red, backdrop_green, backdrop_blue = band(rshift(destination, 16), 255) / backdrop_alpha, band(rshift(destination, 8), 255) / backdrop_alpha, band(destination, 255) / backdrop_alpha end
	local red, green, blue = source_red, source_green, source_blue
	if blend_channel then
		red, green, blue = blend_channel(backdrop_red, source_red), blend_channel(backdrop_green, source_green), blend_channel(backdrop_blue, source_blue)
	elseif blend_colors then
		red, green, blue = blend_colors(backdrop_red, backdrop_green, backdrop_blue, source_red, source_green, source_blue)
	end
	local source_opacity, backdrop_opacity = source_alpha / 255 * opacity, backdrop_alpha / 255
	local source_only_share, backdrop_only_share, shared_share = source_opacity * (1 - backdrop_opacity), backdrop_opacity * (1 - source_opacity), source_opacity * backdrop_opacity
	return bor(lshift(floor((source_opacity + backdrop_opacity - source_opacity * backdrop_opacity) * 255 + 0.5), 24), lshift(compose_channel(source_only_share, source_red, backdrop_only_share, backdrop_red, shared_share, red), 16),
		lshift(compose_channel(source_only_share, source_green, backdrop_only_share, backdrop_green, shared_share, green), 8), compose_channel(source_only_share, source_blue, backdrop_only_share, backdrop_blue, shared_share, blue))
end

-- Draws the rectangle of layer onto s where source covers it, with opacity `solid`. mode: a name from draw.blend,
-- or "normal".
function M.composite_layer(surface, layer, blend_mode, coverage, opacity, x0, y0, x1, y1)
	--: is(surface, Surface)
	--: is(layer, Surface)
	--: is(blend_mode, String)
	--: is(coverage, Optional(shape_coverages.Coverage))
	--: returns()
	local pixels, layer_pixels, coverage_row = surface.pixels, layer.pixels, surface.coverage_row
	local blend_channel, blend_colors = blends.separable_functions_by_mode[blend_mode], blends.non_separable_functions_by_mode[blend_mode]
	local is_normal = not blend_channel and not blend_colors
	for y = y0, y1 - 1 do
		local row_offset = y * surface.stride
		local covered_x0, covered_x1, even_x0, even_x1, even_coverage = x0, x1, x0, x1, 1
		if coverage then covered_x0, covered_x1, even_x0, even_x1, even_coverage = coverage:write_row(y, coverage_row, x0, x1) end
		for x = covered_x0, covered_x1 - 1 do
			local color = layer_pixels:get(row_offset + x)
			if color ~= 0 then
				local pixel_opacity = (x >= even_x0 and x < even_x1 and even_coverage or coverage_row:get(x)) * opacity
				if is_normal then
					local opacity_byte = floor(pixel_opacity * 255 + 0.5)
					pixels:set(row_offset + x, composite_pixel(pixels:get(row_offset + x), opacity_byte < 255 and mix_pixels(0, color, opacity_byte) or color))
				else
					pixels:set(row_offset + x, blend_pixel(pixels:get(row_offset + x), color, pixel_opacity, blend_channel, blend_colors))
				end
			end
		end
	end
end

-- Draws the cells of a distorted group that use its index-th level, which is drawn on `from`. size: 1, or 2 for one result for two by two pixels
function M.draw_distorted_level(surface, level_surface, distortion, level_index, pixel_size)
	--: is(surface, Surface); is(level_surface, Surface); is(distortion, distortions.Distortion); is(level_index, Number); is(pixel_size, Number)
	--: returns()
	local level = distortion.levels[level_index]
	if not level then return end
	local pixels, level_pixels, stride, level_stride, cell_size = surface.pixels, level_surface.pixels, surface.stride, level_surface.stride, distortion.cell_size
	local corner_us, corner_vs, level_index_by_cell, column_count = distortion.corner_us, distortion.corner_vs, distortion.level_index_by_cell, distortion.column_count
	local scale, level_x, level_y, level_width, level_height = level.scale, level.x + 0.5, level.y + 0.5, level.width, level.height
	-- It begins at the same pixels whatever the clip is.
	local x0, x1, y1 = max(level.left, surface.x0 - surface.x0 % pixel_size), min(level.right, surface.x1), min(level.bottom, surface.y1)
	for y = max(level.top, surface.y0 - surface.y0 % pixel_size), y1 - 1, pixel_size do
		local cell_y = (y + pixel_size / 2 - distortion.y) / cell_size
		local row = floor(cell_y)
		local fraction_y = cell_y - row
		for x = x0, x1 - 1, pixel_size do
			local cell_x = (x + pixel_size / 2 - distortion.x) / cell_size
			local column = floor(cell_x)
			if level_index_by_cell[row * column_count + column + 1] == level_index then
				local fraction_x, corner = cell_x - column, row * (column_count + 1) + column + 1
				local corner_below = corner + column_count + 1
				local top_left, top_right, bottom_left, bottom_right = corner_us[corner] or 0, corner_us[corner + 1] or 0, corner_us[corner_below] or 0, corner_us[corner_below + 1] or 0
				local u = top_left + (top_right - top_left) * fraction_x
				u = (u + (bottom_left + (bottom_right - bottom_left) * fraction_x - u) * fraction_y) * scale - level_x
				top_left, top_right, bottom_left, bottom_right = corner_vs[corner] or 0, corner_vs[corner + 1] or 0, corner_vs[corner_below] or 0, corner_vs[corner_below + 1] or 0
				local v = top_left + (top_right - top_left) * fraction_x
				v = (v + (bottom_left + (bottom_right - bottom_left) * fraction_x - v) * fraction_y) * scale - level_y
				-- In 256ths, so that what isn't distorted stays as sharp as it was.
				u, v = floor(u * 256 + 0.5), floor(v * 256 + 0.5)
				local whole_u, whole_v = rshift(u, 8), rshift(v, 8)
				-- Beside the level there is nothing, and its margin is empty as well.
				if u >= 0 and v >= 0 and whole_u + 1 < level_width and whole_v + 1 < level_height then
					local offset, weight_u, weight_v = whole_v * level_stride + whole_u, band(u, 255), band(v, 255)
					local color00, color10, color01, color11 = level_pixels:get(offset), level_pixels:get(offset + 1), level_pixels:get(offset + level_stride), level_pixels:get(offset + level_stride + 1)
					local red_blue_top = band(rshift(band(color00, 0xff00ff) * (256 - weight_u) + band(color10, 0xff00ff) * weight_u, 8), 0xff00ff)
					local red_blue_bottom = band(rshift(band(color01, 0xff00ff) * (256 - weight_u) + band(color11, 0xff00ff) * weight_u, 8), 0xff00ff)
					local alpha_green_top = band(rshift(band(rshift(color00, 8), 0xff00ff) * (256 - weight_u) + band(rshift(color10, 8), 0xff00ff) * weight_u, 8), 0xff00ff)
					local alpha_green_bottom = band(rshift(band(rshift(color01, 8), 0xff00ff) * (256 - weight_u) + band(rshift(color11, 8), 0xff00ff) * weight_u, 8), 0xff00ff)
					local color = bor(band(rshift(red_blue_top * (256 - weight_v) + red_blue_bottom * weight_v, 8), 0xff00ff), band(alpha_green_top * (256 - weight_v) + alpha_green_bottom * weight_v, 0xff00ff00))
					if color ~= 0 then
						if pixel_size == 1 then pixels:set(y * stride + x, composite_pixel(pixels:get(y * stride + x), color))
						else
							for pixel_y = max(y, surface.y0), min(y + pixel_size, y1) - 1 do
								for pixel_x = max(x, surface.x0), min(x + pixel_size, x1) - 1 do pixels:set(pixel_y * stride + pixel_x, composite_pixel(pixels:get(pixel_y * stride + pixel_x), color)) end
							end
						end
					end
				end
			end
		end
	end
end

-- Filters (draw.filter) -----------------------------------------------------------------------------------------------

-- A row of a pass: into `out`, from its pixel `to` on, for pixels x0 to x1 of row y of the pass's grid. from: what the pass before made, `before`.
local function write_filter_row(target_row, target_offset, source_surface, source_area, pass, y, x0, x1)
	--: is(target_row, Pixels); is(target_offset, Number); is(source_surface, Surface); is(source_area, filters.FilterImageArea); is(pass, FilterPass); is(y, Number); is(x0, Number); is(x1, Number)
	--: returns()
	local pixels, stride, samples, source_pixels_per_pixel, sampling_bounds = source_surface.pixels, source_surface.stride, pass.samples, pass.source_pixels_per_pixel, pass.sampling_bounds
	-- The first and last pixel that a sample may take, from the corner of `from`.
	local left, top = max(0, floor(sampling_bounds.x0) - source_area.x), max(0, floor(sampling_bounds.y0) - source_area.y)
	local right, bottom = max(left, min(source_area.width, ceil(sampling_bounds.x1) - source_area.x) - 1), max(top, min(source_area.height, ceil(sampling_bounds.y1) - source_area.y) - 1)
	local has_whole_offsets = source_pixels_per_pixel == 1
	for sample_index = 1, #samples, 3 do has_whole_offsets = has_whole_offsets and (samples[sample_index] or 0) % 1 == 0 and (samples[sample_index + 1] or 0) % 1 == 0 end
	for x = x0, x1 - 1 do
		local alpha_sum, red, green, blue = 0, 0, 0, 0
		if has_whole_offsets then
			local u, v = x - source_area.x, y - source_area.y
			for sample_index = 1, #samples, 3 do
				local weight = samples[sample_index + 2] or 0
				local color = pixels:get(max(top, min(bottom, v + (samples[sample_index + 1] or 0))) * stride + max(left, min(right, u + (samples[sample_index] or 0))))
				alpha_sum, red, green, blue = alpha_sum + rshift(color, 24) * weight, red + band(rshift(color, 16), 255) * weight, green + band(rshift(color, 8), 255) * weight, blue + band(color, 255) * weight
			end
		else
			local u, v = (x + 0.5) * source_pixels_per_pixel - source_area.x - 0.5, (y + 0.5) * source_pixels_per_pixel - source_area.y - 0.5
			for sample_index = 1, #samples, 3 do
				local sample_u, sample_v, weight = max(left, min(right, u + (samples[sample_index] or 0))), max(top, min(bottom, v + (samples[sample_index + 1] or 0))), samples[sample_index + 2] or 0
				local whole_u, whole_v = floor(sample_u), floor(sample_v)
				local fraction_u, fraction_v, offset = sample_u - whole_u, sample_v - whole_v, whole_v * stride + whole_u
				local right_step, down_step = whole_u < right and 1 or 0, whole_v < bottom and stride or 0
				local color00, color10, color01, color11 = pixels:get(offset), pixels:get(offset + right_step), pixels:get(offset + down_step), pixels:get(offset + down_step + right_step)
				local weight00, weight10, weight01, weight11 = (1 - fraction_u) * (1 - fraction_v) * weight, fraction_u * (1 - fraction_v) * weight, (1 - fraction_u) * fraction_v * weight, fraction_u * fraction_v * weight
				alpha_sum = alpha_sum + rshift(color00, 24) * weight00 + rshift(color10, 24) * weight10 + rshift(color01, 24) * weight01 + rshift(color11, 24) * weight11
				red = red + band(rshift(color00, 16), 255) * weight00 + band(rshift(color10, 16), 255) * weight10 + band(rshift(color01, 16), 255) * weight01 + band(rshift(color11, 16), 255) * weight11
				green = green + band(rshift(color00, 8), 255) * weight00 + band(rshift(color10, 8), 255) * weight10 + band(rshift(color01, 8), 255) * weight01 + band(rshift(color11, 8), 255) * weight11
				blue = blue + band(color00, 255) * weight00 + band(color10, 255) * weight10 + band(color01, 255) * weight01 + band(color11, 255) * weight11
			end
		end
		target_row:set(target_offset + x - x0, bor(lshift(floor(alpha_sum + 0.5), 24), lshift(floor(red + 0.5), 16), lshift(floor(green + 0.5), 8), floor(blue + 0.5)))
	end
end

-- Draws a pass into a surface, beginning at its first pixel.
function M.draw_filter_pass(surface, source_surface, source_area, pass)
	--: is(surface, Surface); is(source_surface, Surface); is(source_area, filters.FilterImageArea); is(pass, FilterPass)
	--: returns()
	local output_area = pass.output_area
	for y = 0, output_area.height - 1 do write_filter_row(surface.pixels, y * surface.stride, source_surface, source_area, pass, output_area.y + y, output_area.x, output_area.x + output_area.width) end
end

-- The same for one channel, from 0 to 1, not premultiplied.
local function clamp_to_unit(value) return max(0, min(1, value)) end

-- Of the noise at a pixel, from -0.5 to 0.5. The shader calculates the same.
local function calculate_noise(x, y)
	local seed = (x * 1619 + y * 31337) % 65536
	return floor((seed * seed * 15731 + seed * 789221 + 1376312589) % 2 ^ 32 / 65536) % 256 / 255 - 0.5
end

-- Draws the last pass over what is there, and changes its colors before that.
function M.draw_last_filter_pass(surface, source_surface, source_area, pass, plan, x0, y0, x1, y1)
	--: is(surface, Surface); is(source_surface, Surface); is(source_area, filters.FilterImageArea); is(pass, FilterPass); is(plan, FilterPlan)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns()
	local pixels, color_row, color, noise = surface.pixels, surface.color_row, plan.color, plan.noise
	for y = max(y0, surface.y0), min(y1, surface.y1) - 1 do
		local drawn_x0, drawn_x1 = max(x0, surface.x0), min(x1, surface.x1)
		write_filter_row(color_row, drawn_x0, source_surface, source_area, pass, y, drawn_x0, drawn_x1)
		for x = drawn_x0, drawn_x1 - 1 do
			local pixel = color_row:get(x)
			local alpha = rshift(pixel, 24)
			if alpha > 0 and (color or noise) then
				local red, green, blue = band(rshift(pixel, 16), 255) / alpha, band(rshift(pixel, 8), 255) / alpha, band(pixel, 255) / alpha
				if color then
					-- In the order and with the clamping of CSS's filter functions.
					local bright, strong = color.brightness, color.contrast
					red, green, blue = clamp_to_unit((clamp_to_unit(red * bright) - 0.5) * strong + 0.5), clamp_to_unit((clamp_to_unit(green * bright) - 0.5) * strong + 0.5), clamp_to_unit((clamp_to_unit(blue * bright) - 0.5) * strong + 0.5)
					local gray, full = 0.2126 * red + 0.7152 * green + 0.0722 * blue, color.saturation
					red, green, blue = clamp_to_unit(gray + (red - gray) * full), clamp_to_unit(gray + (green - gray) * full), clamp_to_unit(gray + (blue - gray) * full)
				end
				if noise then
					local by = calculate_noise(x - plan.noise_origin_x, y - plan.noise_origin_y) * noise.peak_to_peak_amplitude
					red, green, blue = clamp_to_unit(red + by), clamp_to_unit(green + by), clamp_to_unit(blue + by)
				end
				pixel = bor(lshift(alpha, 24), lshift(floor(red * alpha + 0.5), 16), lshift(floor(green * alpha + 0.5), 8), floor(blue * alpha + 0.5))
			end
			if alpha > 0 then pixels:set(y * surface.stride + x, composite_pixel(pixels:get(y * surface.stride + x), pixel)) end
		end
	end
end

-- Moves the pixels of rectangle (x, y, w, h) (whole pixels, within the
-- surface) by (dx, dy), ignoring the clip. Pixels that are moved outside of it are
-- dropped, and uncovered ones keep their old values.
function M.copy(s, x, y, w, h, dx, dy)
	--: is(s, Surface)
	--: returns()
	local sx0, sy0 = max(x, x - dx), max(y, y - dy)
	local sx1, sy1 = min(x + w, x + w - dx), min(y + h, y + h - dy)
	if sx0 >= sx1 or sy0 >= sy1 then return end
	local px, stride = s.pixels, s.stride
	local first, last, step = sy0, sy1 - 1, 1
	if dy > 0 then first, last, step = sy1 - 1, sy0, -1 end
	for yy = first, last, step do
		local from, to = yy * stride, (yy + dy) * stride + dx
		px:copy(to + sx0, px, from + sx0, sx1 - sx0)
	end
end

return M
