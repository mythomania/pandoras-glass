-- Paints box fragments into a display list, like browsers.
local harfbuzz = require("text.harfbuzz")
local inline_formatting = require("pages.inline_formatting")
local formula_layout = require("pages.formulas.formula_layout")
local text_layout = require("text.layout")
local display_lists = require("draw.display_list")
local paints = require("draw.paint")
local pixel_images = require("draw.pixel_image")
local box_fragments = require("pages.box_fragments")
local properties = require("pages.properties")
local shapes = require("draw.shape")
local styles = require("pages.styles")
local dom_tree = require("pages.dom_tree")

local M = {}

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

--: local Style = properties.Style
--: local BorderSide = properties.BorderSide
--: local Element = dom_tree.Element
--: local BoxFragment = box_fragments.BoxFragment
--: local DisplayList = display_lists.DisplayList
-- A range of a text block with another background, such as the selection. text_color: nil if it stays the same.
--: Highlight = { start_byte = Number, end_byte = Number, background_color = Number, text_color = Optional(Number) }
-- get_image: nil if it isn't available (yet). get_highlights, get_text_colors: get a text block index. The ranges of get_text_colors have
-- to be sorted and must not overlap. element_without_background: the one whose background is painted on the canvas.
--: TextColorRange = { start_byte = Number, end_byte = Number, color = Number }
--: Options = { get_image = Function({ Element }, { Optional(pixel_images.PixelImage) }), get_formula_layout = Function({ Element, Style }, { formula_layout.FormulaLayout }), get_highlights = Function({ Number }, { List(Highlight) }), get_text_colors = Optional(Function({ Number }, { Optional(List(TextColorRange)) })), text_halo = Optional(display_lists.Halo), element_without_background = Optional(Element) }
--: is_data_type(Options)

local function get_alpha(color) return floor(color / 0x1000000) end

-- Returns the darker or lighter color for 3D border styles, like Chromium.
local function get_shaded_color(color, is_darker)
	--: is(color, Number); is(is_darker, Boolean)
	--: returns(Number)
	local red, green, blue = floor(color / 0x10000) % 256, floor(color / 0x100) % 256, color % 256
	local alpha_bits, value = floor(color / 0x1000000) * 0x1000000, max(red, green, blue) / 255
	if value == 0 then return alpha_bits + (is_darker and 0x545454 or 0xA8A8A8) end
	if not is_darker and value + 0.33 > 1 then return color end
	local factor = is_darker and max(0, value - 0.33) / value or (value + 0.33) / value
	return alpha_bits + floor(red * factor + 0.5) * 0x10000 + floor(green * factor + 0.5) * 0x100 + floor(blue * factor + 0.5)
end

-- Returns the horizontal and vertical radius of each corner, clockwise from the top left, or nil if all are 0. Radii that don't fit are
-- scaled down together (CSS Backgrounds 3, 4.5).
local function get_corner_radii(style, width, height, has_left_edge, has_right_edge, has_top_edge, has_bottom_edge)
	--: is(style, Style); is(width, Number); is(height, Number); is(has_left_edge, Boolean); is(has_right_edge, Boolean); is(has_top_edge, Boolean); is(has_bottom_edge, Boolean)
	--: returns(Optional(List(Number)))
	local function get_radii(corner_radius, is_present)
		--: is(corner_radius, properties.CornerRadius); is(is_present, Boolean)
		--: returns(Number, Number)
		if not is_present then return 0, 0 end
		local horizontal, vertical = max(0, box_fragments.resolve_length(corner_radius.horizontal, width)), max(0, box_fragments.resolve_length(corner_radius.vertical, height))
		if horizontal == 0 or vertical == 0 then return 0, 0 end
		return horizontal, vertical
	end
	local top_left_x, top_left_y = get_radii(style.border_top_left_radius, has_left_edge and has_top_edge)
	local top_right_x, top_right_y = get_radii(style.border_top_right_radius, has_right_edge and has_top_edge)
	local bottom_right_x, bottom_right_y = get_radii(style.border_bottom_right_radius, has_right_edge and has_bottom_edge)
	local bottom_left_x, bottom_left_y = get_radii(style.border_bottom_left_radius, has_left_edge and has_bottom_edge)
	if top_left_x + top_right_x + bottom_right_x + bottom_left_x == 0 then return nil end
	local factor = 1
	if top_left_x + top_right_x > width then factor = min(factor, width / (top_left_x + top_right_x)) end
	if bottom_left_x + bottom_right_x > width then factor = min(factor, width / (bottom_left_x + bottom_right_x)) end
	if top_left_y + bottom_left_y > height then factor = min(factor, height / (top_left_y + bottom_left_y)) end
	if top_right_y + bottom_right_y > height then factor = min(factor, height / (top_right_y + bottom_right_y)) end
	return { top_left_x * factor, top_left_y * factor, top_right_x * factor, top_right_y * factor, bottom_right_x * factor, bottom_right_y * factor, bottom_left_x * factor, bottom_left_y * factor }
end

local function create_polygon(points)
	--: is(points, List(Number))
	--: returns(shapes.Shape)
	local contour = {}
	--: is(contour, harfbuzz.GlyphContour)
	for i = 1, #points, 2 do
		local point = { points[i] or 0, points[i + 1] or 0, 1 }
		--: is(point, harfbuzz.OutlinePoint)
		contour[#contour + 1] = point
	end
	return { path = { contour } }
end

-- edge_widths: top, right, bottom, left.
local function create_inset_shape(x, y, width, height, corners, edge_widths)
	--: is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(corners, Optional(List(Number))); is(edge_widths, List(Number))
	--: returns(shapes.Shape)
	local top, right, bottom, left = edge_widths[1] or 0, edge_widths[2] or 0, edge_widths[3] or 0, edge_widths[4] or 0
	local inner_corners = nil
	--: is(inner_corners, Optional(List(Number)))
	if corners then
		inner_corners = {}
		local edge_width_by_radius = { left, top, right, top, right, bottom, left, bottom }
		for i, value in ipairs(corners) do inner_corners[i] = max(0, value - (edge_width_by_radius[i] or 0)) end
	end
	return { x = x + left, y = y + top, width = max(0, width - left - right), height = max(0, height - top - bottom), corners = inner_corners }
end

-- Draws a dashed or dotted line. cross_position: the top of a horizontal line, or the left edge of a vertical one.
local function draw_patterned_line(display_list, line_style, line_start, line_end, cross_position, thickness, color, is_horizontal)
	--: is(display_list, DisplayList); is(line_style, String); is(line_start, Number); is(line_end, Number); is(cross_position, Number); is(thickness, Number); is(color, Number); is(is_horizontal, Boolean)
	--: returns()
	local line_length = line_end - line_start
	local function draw_dash(dash_start, length)
		--: is(dash_start, Number); is(length, Number)
		--: returns()
		if is_horizontal then display_list:fill(dash_start, cross_position, length, thickness, color) else display_list:fill(cross_position, dash_start, thickness, length, color) end
	end
	if line_length <= 0 or thickness <= 0 then return end
	-- Returns the number of dashes and the gap between them, so that the line ends with a dash and the gap is closest to the wanted one
	-- (Chromium's StyledStrokeData).
	local function fit_dashes(total_length, dash_length, gap)
		--: is(total_length, Number); is(dash_length, Number); is(gap, Number)
		--: returns(Number, Number)
		local lower_count = max(1, floor((total_length + gap) / (dash_length + gap)))
		local larger_gap, smaller_gap = lower_count > 1 and (total_length - lower_count * dash_length) / (lower_count - 1) or math.huge, (total_length - (lower_count + 1) * dash_length) / lower_count
		if smaller_gap <= 0 or abs(larger_gap - gap) < abs(smaller_gap - gap) then return lower_count, larger_gap end
		return lower_count + 1, smaller_gap
	end
	if line_style == "dotted" and thickness > 2 then
		-- Circles, with the first and last at the ends of the line.
		if line_length <= thickness then
			display_list:shape({ x = is_horizontal and line_start or cross_position, y = is_horizontal and cross_position or line_start, width = thickness, height = thickness, corner_radius = thickness / 2 }, color)
			return
		end
		local count, interval = fit_dashes(line_length - thickness, 0, 2 * thickness)
		for i = 0, count - 1 do
			local dot_start = line_start + i * interval
			display_list:shape({ x = is_horizontal and dot_start or cross_position, y = is_horizontal and cross_position or dot_start, width = thickness, height = thickness, corner_radius = thickness / 2 }, color)
		end
		return
	end
	local dash_length = line_style == "dotted" and thickness or thickness <= 2 and 3 * thickness or 2 * thickness
	local gap = line_style == "dotted" and thickness or thickness <= 2 and 2 * thickness or thickness
	if line_length <= 2 * dash_length then return draw_dash(line_start, line_length) end
	local count, dash_gap = fit_dashes(line_length, dash_length, gap)
	if count == 1 then return draw_dash(line_start, line_length) end
	for i = 0, count - 1 do draw_dash(line_start + i * (dash_length + dash_gap), dash_length) end
end

local function get_border_color(border_side, style)
	--: is(border_side, BorderSide); is(style, Style)
	--: returns(Number)
	return border_side.color or style.color
end

-- Returns the colors of the outer and the inner half. side_index: 1 top, 2 right, 3 bottom, 4 left.
local function get_3d_border_colors(line_style, color, side_index)
	--: is(line_style, String); is(color, Number); is(side_index, Number)
	--: returns(Number, Number)
	local is_lit = side_index == 2 or side_index == 3
	if line_style == "inset" or line_style == "groove" then return get_shaded_color(color, not is_lit), get_shaded_color(color, is_lit) end
	return get_shaded_color(color, is_lit), get_shaded_color(color, not is_lit)
end

local function draw_border(display_list, style, x, y, width, height, corners, has_left_edge, has_right_edge, has_top_edge, has_bottom_edge)
	--: is(display_list, DisplayList); is(style, Style); is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(corners, Optional(List(Number))); is(has_left_edge, Boolean); is(has_right_edge, Boolean); is(has_top_edge, Boolean); is(has_bottom_edge, Boolean)
	--: returns()
	local sides = { style.border_top, style.border_right, style.border_bottom, style.border_left }
	local is_present = { has_top_edge, has_right_edge, has_bottom_edge, has_left_edge }
	local widths, first_side, is_uniform = {}, nil, true
	--: is(widths, List(Number)); is(first_side, Optional(BorderSide))
	for i, side in ipairs(sides) do
		widths[i] = is_present[i] and box_fragments.get_used_border_width(side) or 0
		if (widths[i] or 0) > 0 then
			if first_side and (get_border_color(first_side, style) ~= get_border_color(side, style) or side.style ~= first_side.style) then is_uniform = false end
			first_side = first_side or side
		end
	end
	if not first_side then return end
	local color = get_border_color(first_side, style)
	if is_uniform and first_side.style == "solid" then
		if get_alpha(color) > 0 then display_list:shape({ x = x, y = y, width = width, height = height, corners = corners, border = widths }, color) end
		return
	end
	local top_width, right_width, bottom_width, left_width = widths[1] or 0, widths[2] or 0, widths[3] or 0, widths[4] or 0
	if not corners and max(top_width, right_width, bottom_width, left_width) < 1.5 then
		-- The joins at the corners aren't visible in borders this thin, so rectangles are enough.
		local function draw_thin_side(side_index, border_side, line_x, line_y, line_width, line_height)
			--: is(side_index, Number); is(border_side, BorderSide); is(line_x, Number); is(line_y, Number); is(line_width, Number); is(line_height, Number)
			--: returns()
			local side_color, line_style = get_border_color(border_side, style), border_side.style
			if get_alpha(side_color) == 0 or line_width <= 0 or line_height <= 0 then return end
			if line_style == "dashed" or line_style == "dotted" then
				if side_index % 2 == 1 then draw_patterned_line(display_list, line_style, line_x, line_x + line_width, line_y, line_height, side_color, true) else draw_patterned_line(display_list, line_style, line_y, line_y + line_height, line_x, line_width, side_color, false) end
				return
			end
			if line_style == "groove" or line_style == "ridge" or line_style == "inset" or line_style == "outset" then side_color = get_3d_border_colors(line_style == "groove" and "ridge" or line_style == "ridge" and "groove" or line_style, side_color, side_index) end
			display_list:fill(line_x, line_y, line_width, line_height, side_color)
		end
		draw_thin_side(4, style.border_left, x, y, left_width, height)
		draw_thin_side(2, style.border_right, x + width - right_width, y, right_width, height)
		draw_thin_side(1, style.border_top, x, y, width, top_width)
		draw_thin_side(3, style.border_bottom, x, y + height - bottom_width, width, bottom_width)
		return
	end
	-- The area of each side, with diagonal joins at the corners.
	local side_areas = {
		create_polygon({ x, y, x + width, y, x + width - right_width, y + top_width, x + left_width, y + top_width }), create_polygon({ x + width, y, x + width, y + height, x + width - right_width, y + height - bottom_width, x + width - right_width, y + top_width }),
		create_polygon({ x, y + height, x + left_width, y + height - bottom_width, x + width - right_width, y + height - bottom_width, x + width, y + height }), create_polygon({ x, y, x + left_width, y + top_width, x + left_width, y + height - bottom_width, x, y + height }),
	}
	for side_index, side in ipairs(sides) do
		local side_width, side_color = widths[side_index] or 0, get_border_color(side, style)
		local side_area = side_areas[side_index]
		if side_width > 0 and get_alpha(side_color) > 0 and side_area then
			local line_style, side_display_list = side.style, display_lists.new()
			local function draw_ring(start_fraction, end_fraction, ring_color)
				--: is(start_fraction, Number); is(end_fraction, Number); is(ring_color, Number)
				--: returns()
				-- Draws a part of the border's width. The fractions count from the outer edge.
				local outer_shape = create_inset_shape(x, y, width, height, corners, { top_width * start_fraction, right_width * start_fraction, bottom_width * start_fraction, left_width * start_fraction })
				side_display_list:shape({ x = outer_shape.x, y = outer_shape.y, width = outer_shape.width, height = outer_shape.height, corners = outer_shape.corners, border = { top_width * (end_fraction - start_fraction), right_width * (end_fraction - start_fraction), bottom_width * (end_fraction - start_fraction), left_width * (end_fraction - start_fraction) } }, ring_color)
			end
			if line_style == "double" and side_width >= 3 then
				draw_ring(0, 1 / 3, side_color)
				draw_ring(2 / 3, 1, side_color)
			elseif line_style == "groove" or line_style == "ridge" then
				local outer_color, inner_color = get_3d_border_colors(line_style, side_color, side_index)
				draw_ring(0, 0.5, outer_color)
				draw_ring(0.5, 1, inner_color)
			elseif line_style == "inset" or line_style == "outset" then
				local shaded_color = get_3d_border_colors(line_style, side_color, side_index)
				draw_ring(0, 1, shaded_color)
			elseif line_style == "dashed" or line_style == "dotted" then
				if side_index % 2 == 1 then draw_patterned_line(side_display_list, line_style, x, x + width, side_index == 1 and y or y + height - bottom_width, side_width, side_color, true) else draw_patterned_line(side_display_list, line_style, y, y + height, side_index == 4 and x or x + width - right_width, side_width, side_color, false) end
			else draw_ring(0, 1, side_color) end
			display_list:group(side_display_list, { clip_shape = (line_style == "dashed" or line_style == "dotted") and { x = x, y = y, width = width, height = height, corners = corners } or side_area })
		end
	end
end

-- Draws the background, border and shadows of a box fragment.
local function draw_box_decorations(display_list, style, x, y, width, height, has_left_edge, has_right_edge, has_top_edge, has_bottom_edge, skips_background)
	--: is(display_list, DisplayList); is(style, Style); is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(has_left_edge, Boolean); is(has_right_edge, Boolean); is(has_top_edge, Boolean); is(has_bottom_edge, Boolean); is(skips_background, Boolean)
	--: returns()
	local corners = get_corner_radii(style, width, height, has_left_edge, has_right_edge, has_top_edge, has_bottom_edge)
	for i = #style.box_shadows, 1, -1 do
		local shadow = style.box_shadows[i]
		if shadow and not shadow.is_inset then
			local shadow_color = shadow.color or style.color
			if get_alpha(shadow_color) > 0 then
				local spread = shadow.spread
				local shadow_corners = corners
				if corners and spread ~= 0 then
					shadow_corners = {}
					for index, value in ipairs(corners) do shadow_corners[index] = value > 0 and max(0, value + spread) or 0 end
				end
				if width + 2 * spread > 0 and height + 2 * spread > 0 then
					display_list:shape({ x = x + shadow.x - spread, y = y + shadow.y - spread, width = width + 2 * spread, height = height + 2 * spread, corners = shadow_corners, blur = shadow.blur > 0 and shadow.blur or nil, hole = { x = x, y = y, width = width, height = height, corners = corners } }, shadow_color)
				end
			end
		end
	end
	if not skips_background and get_alpha(style.background_color) > 0 then
		if corners then display_list:shape({ x = x, y = y, width = width, height = height, corners = corners }, style.background_color) else display_list:fill(x, y, width, height, style.background_color) end
	end
	for i = #style.box_shadows, 1, -1 do
		local shadow = style.box_shadows[i]
		if shadow and shadow.is_inset and get_alpha(shadow.color or style.color) > 0 then
			-- An inset shadow is what the area around the padding box casts into it.
			local border_widths = { has_top_edge and box_fragments.get_used_border_width(style.border_top) or 0, has_right_edge and box_fragments.get_used_border_width(style.border_right) or 0, has_bottom_edge and box_fragments.get_used_border_width(style.border_bottom) or 0, has_left_edge and box_fragments.get_used_border_width(style.border_left) or 0 }
			local padding_box = create_inset_shape(x, y, width, height, corners, border_widths)
			local unshadowed_area = create_inset_shape(padding_box.x or 0, padding_box.y or 0, padding_box.width or 0, padding_box.height or 0, padding_box.corners, { shadow.spread, shadow.spread, shadow.spread, shadow.spread })
			local shadow_display_list = display_lists.new()
			shadow_display_list:shape({ x = padding_box.x, y = padding_box.y, width = padding_box.width, height = padding_box.height, corners = padding_box.corners,
				hole = { x = (unshadowed_area.x or 0) + shadow.x, y = (unshadowed_area.y or 0) + shadow.y, width = unshadowed_area.width, height = unshadowed_area.height, corners = unshadowed_area.corners, blur = shadow.blur > 0 and shadow.blur or nil } }, shadow.color or style.color)
			display_list:group(shadow_display_list, { clip_shape = padding_box })
		end
	end
	draw_border(display_list, style, x, y, width, height, corners, has_left_edge, has_right_edge, has_top_edge, has_bottom_edge)
end

-- Text ------------------------------------------------------------------------------------------------------------------------

--: RecoloredHighlight = { rectangles = List(inline_formatting.Rectangle), text_color = Number }
--: Interval = { Number, Number }

-- Returns the horizontal intervals where glyphs cross the band between `top` and `bottom`, relative to the baseline, for
-- text-decoration-skip-ink.
local function find_ink_crossings(text_fragment, top, bottom)
	--: is(text_fragment, inline_formatting.TextFragment); is(top, Number); is(bottom, Number)
	--: returns(List(Interval))
	local intervals, glyph_run = {}, text_fragment.drawable_line.glyph_runs[1]
	--: is(intervals, List(Interval))
	if not glyph_run then return intervals end
	local scale, x = text_fragment.font_size / glyph_run.face.units_per_em, text_fragment.x
	for _, glyph in ipairs(glyph_run.glyphs) do
		local ink_box = text_layout.get_glyph_ink_box(glyph_run.face, glyph.glyph_id)
		if ink_box.y0 * scale < -top and ink_box.y1 * scale > -bottom then
			for _, contour in ipairs(glyph_run.face.harfbuzz_font:get_outline(glyph.glyph_id) or {}) do
				local left, right, previous_point = math.huge, -math.huge, contour[#contour]
				for _, point in ipairs(contour) do
					if previous_point then
						local start_x, start_y, end_x, end_y = previous_point[1] * scale, -previous_point[2] * scale, point[1] * scale, -point[2] * scale
						if start_y > end_y then start_x, start_y, end_x, end_y = end_x, end_y, start_x, start_y end
						if end_y >= top and start_y <= bottom then
							local start_fraction, end_fraction = end_y > start_y and max(0, (top - start_y) / (end_y - start_y)) or 0, end_y > start_y and min(1, (bottom - start_y) / (end_y - start_y)) or 1
							local first_x, second_x = start_x + (end_x - start_x) * start_fraction, start_x + (end_x - start_x) * end_fraction
							left, right = min(left, first_x, second_x), max(right, first_x, second_x)
						end
					end
					previous_point = point
				end
				if left < right then intervals[#intervals + 1] = { x + left, x + right } end
			end
		end
		x = x + glyph.advance
	end
	table.sort(intervals, function(first, second)
		--: is(first, Interval); is(second, Interval)
		return first[1] < second[1]
	end)
	return intervals
end

local function draw_text_decoration(display_list, text_fragment, text_decoration, x, y)
	--: is(display_list, DisplayList); is(text_fragment, inline_formatting.TextFragment); is(text_decoration, properties.TextDecoration); is(x, Number); is(y, Number)
	--: returns()
	local thickness = max(1, text_decoration.thickness or text_decoration.font_size / 10)
	local metrics = text_fragment.font.get_metrics(text_decoration.font_size)
	local offset_y = 0
	if text_decoration.line == "underline" then offset_y = text_decoration.offset and text_decoration.offset or max(1, math.ceil(thickness / 2))
	elseif text_decoration.line == "overline" then offset_y = -metrics.ascent - (text_decoration.offset or 0) - (text_decoration.style == "double" and thickness * 2 or 0)
	else offset_y = -metrics.ascent / 3 - thickness / 2 end
	-- Rounded down to whole pixels, but at least 1.
	thickness = max(1, floor(thickness))
	local segments = {}
	--: is(segments, List(Interval))
	local segment_start = text_fragment.x
	if text_decoration.line == "underline" then
		for _, ink_crossing in ipairs(find_ink_crossings(text_fragment, offset_y, offset_y + thickness)) do
			local clearance = min(thickness, 13)
			if ink_crossing[1] - clearance > segment_start then segments[#segments + 1] = { segment_start, ink_crossing[1] - clearance } end
			segment_start = max(segment_start, ink_crossing[2] + clearance)
		end
	end
	if text_fragment.x + text_fragment.width > segment_start then segments[#segments + 1] = { segment_start, text_fragment.x + text_fragment.width } end
	for _, segment in ipairs(segments) do
		local left, right, top = x + segment[1], x + segment[2], y + text_fragment.baseline + offset_y
		if text_decoration.style == "double" then
			display_list:fill(left, top, right - left, thickness, text_decoration.color)
			display_list:fill(left, top + thickness * 2, right - left, thickness, text_decoration.color)
		elseif text_decoration.style == "dotted" or text_decoration.style == "dashed" then draw_patterned_line(display_list, text_decoration.style, left, right, top, thickness, text_decoration.color, true)
		else display_list:fill(left, top, right - left, thickness, text_decoration.color) end
	end
end

-- Converts text colors to code point ranges of a text fragment.
local function list_colored_ranges(text_fragment, text_colors)
	--: is(text_fragment, inline_formatting.TextFragment); is(text_colors, List(TextColorRange))
	--: returns(List(text_layout.ColoredRange))
	local paragraph, colored_ranges = text_fragment.paragraph, {} --: is(colored_ranges, List(text_layout.ColoredRange))
	local low, high = 1, #text_colors + 1
	while low < high do
		local middle = floor((low + high) / 2)
		local text_color = text_colors[middle]
		if text_color and text_color.end_byte <= text_fragment.start_byte then low = middle + 1 else high = middle end
	end
	local code_point_index = text_fragment.first_code_point_index
	for i = low, #text_colors do
		local text_color = text_colors[i]
		if not text_color or text_color.start_byte >= text_fragment.end_byte then break end
		while code_point_index <= text_fragment.last_code_point_index and paragraph.start_byte + (paragraph.byte_offsets[code_point_index] or 0) < text_color.start_byte do code_point_index = code_point_index + 1 end
		local first_code_point_index = code_point_index
		while code_point_index <= text_fragment.last_code_point_index and paragraph.start_byte + (paragraph.byte_offsets[code_point_index] or 0) < text_color.end_byte do code_point_index = code_point_index + 1 end
		if code_point_index > first_code_point_index then colored_ranges[#colored_ranges + 1] = { first_code_point_offset = first_code_point_index - text_fragment.first_code_point_index, last_code_point_offset = code_point_index - 1 - text_fragment.first_code_point_index, color = text_color.color } end
	end
	return colored_ranges
end

local function draw_glyphs(display_list, text_fragment, x, y, color, color_override, colored_ranges, halo)
	--: is(display_list, DisplayList); is(text_fragment, inline_formatting.TextFragment); is(x, Number); is(y, Number); is(color, Number); is(color_override, Optional(display_lists.TextColorOverride))
	--: is(colored_ranges, Optional(List(text_layout.ColoredRange))); is(halo, Optional(display_lists.Halo))
	--: returns()
	local font_options = { size = text_fragment.font_size }
	--: is(font_options, display_lists.WithFontSize)
	if text_fragment.font.has_synthetic_italic then
		local slanted_display_list = display_lists.new()
		slanted_display_list:text_line(font_options, text_fragment.drawable_line, 0, 0, color, nil)
		if text_fragment.font.has_synthetic_bold then slanted_display_list:text_line(font_options, text_fragment.drawable_line, text_fragment.font_size / 24, 0, color, nil) end
		display_list:group(slanted_display_list, { transform = { a = 1, b = 0, c = -0.25, d = 1, e = x, f = y } })
		return
	end
	display_list:text_line(font_options, text_fragment.drawable_line, x, y, color, color_override, colored_ranges, halo)
	if text_fragment.font.has_synthetic_bold then display_list:text_line(font_options, text_fragment.drawable_line, x + text_fragment.font_size / 24, y, color, color_override, colored_ranges) end
end

local paint_fragment

local function paint_inline_content(display_list, content, x, y, options)
	--: is(display_list, DisplayList); is(content, box_fragments.InlineFragments); is(x, Number); is(y, Number); is(options, Options)
	--: returns()
	local inline_layout = content.inline_layout
	for _, line_box in ipairs(inline_layout.lines) do
		for _, box_fragment in ipairs(line_box.box_fragments) do
			if box_fragment.style.is_visible then draw_box_decorations(display_list, box_fragment.style, x + box_fragment.x, y + box_fragment.y, box_fragment.width, box_fragment.height, box_fragment.has_left_edge, box_fragment.has_right_edge, true, true, false) end
		end
	end
	local highlights = content.text_block_index > 0 and options.get_highlights(content.text_block_index) or {}
	local recolored_highlights = {}
	--: is(recolored_highlights, List(RecoloredHighlight))
	for _, highlight in ipairs(highlights) do
		local rectangles = inline_formatting.get_range_rectangles(inline_layout, highlight.start_byte, highlight.end_byte)
		for _, rectangle in ipairs(rectangles) do display_list:fill(x + rectangle.x, y + rectangle.y, rectangle.width, rectangle.height, highlight.background_color) end
		if highlight.text_color then recolored_highlights[#recolored_highlights + 1] = { rectangles = rectangles, text_color = highlight.text_color } end
	end
	local text_colors = options.get_text_colors and content.text_block_index > 0 and options.get_text_colors(content.text_block_index) or nil
	for _, line_box in ipairs(inline_layout.lines) do
		for _, text_fragment in ipairs(line_box.text_fragments) do
			local style = text_fragment.style
			if style.is_visible then
				for i = #style.text_shadows, 1, -1 do
					local shadow = style.text_shadows[i]
					if shadow then draw_glyphs(display_list, text_fragment, x + text_fragment.x + shadow.x, y + text_fragment.baseline + shadow.y, shadow.color or style.color, nil) end
				end
				for _, text_decoration in ipairs(style.text_decorations) do if text_decoration.line ~= "line-through" then draw_text_decoration(display_list, text_fragment, text_decoration, x, y) end end
				local color_override = nil
				--: is(color_override, Optional(display_lists.TextColorOverride))
				for _, recolored_highlight in ipairs(recolored_highlights) do
					local recolored_rectangles = {}
					--: is(recolored_rectangles, List(display_lists.LogicalRect))
					for _, rectangle in ipairs(recolored_highlight.rectangles) do
						if rectangle.y < text_fragment.baseline + text_fragment.font_size and rectangle.y + rectangle.height > text_fragment.baseline - text_fragment.font_size and rectangle.x < text_fragment.x + text_fragment.width and rectangle.x + rectangle.width > text_fragment.x then recolored_rectangles[#recolored_rectangles + 1] = { x = rectangle.x - text_fragment.x, y = rectangle.y - text_fragment.baseline, width = rectangle.width, height = rectangle.height } end
					end
					if #recolored_rectangles > 0 then color_override = { color = recolored_highlight.text_color, recolored_rects = recolored_rectangles } end
				end
				draw_glyphs(display_list, text_fragment, x + text_fragment.x, y + text_fragment.baseline, style.color, color_override, text_colors and list_colored_ranges(text_fragment, text_colors) or nil, options.text_halo)
				for _, text_decoration in ipairs(style.text_decorations) do if text_decoration.line == "line-through" then draw_text_decoration(display_list, text_fragment, text_decoration, x, y) end end
			end
		end
		for _, atomic_fragment in ipairs(line_box.atomic_fragments) do
			local box_fragment = content.fragments_by_atomic_inline[atomic_fragment]
			if box_fragment then paint_fragment(display_list, box_fragment, x + atomic_fragment.x, y + atomic_fragment.y, options) end
		end
	end
end

local function draw_marker_symbol(display_list, symbol_name, style, x, y, options)
	--: is(display_list, DisplayList); is(symbol_name, String); is(style, Style); is(x, Number); is(y, Number); is(options, Options); is(options.get_highlights, Function({ Number }, { List(Highlight) }))
	--: returns()
	local font_size = properties.get_used_font_size(style)
	-- The proportions of Chromium.
	local ascent = floor(font_size * 0.93 + 0.5)
	local two_thirds = floor(ascent * 2 / 3)
	local symbol_width = floor((two_thirds + 1) / 2)
	if symbol_name == "disclosure-open" or symbol_name == "disclosure-closed" then
		local arrow_size = font_size * 0.66
		local top = y - arrow_size * 0.95
		if symbol_name == "disclosure-open" then display_list:shape(create_polygon({ x, top + arrow_size * 0.2, x + arrow_size, top + arrow_size * 0.2, x + arrow_size / 2, top + arrow_size * 0.9 }), style.color)
		elseif style.is_rtl then display_list:shape(create_polygon({ x + arrow_size * 0.8, top, x + arrow_size * 0.8, top + arrow_size, x + arrow_size * 0.1, top + arrow_size / 2 }), style.color)
		else display_list:shape(create_polygon({ x + arrow_size * 0.2, top, x + arrow_size * 0.9, top + arrow_size / 2, x + arrow_size * 0.2, top + arrow_size }), style.color) end
		return
	end
	local left, top = x + 1, y - ascent + floor(3 * (ascent - two_thirds) / 2)
	if symbol_name == "square" then display_list:fill(left, top, symbol_width, symbol_width, style.color)
	else display_list:shape({ x = left, y = top, width = symbol_width, height = symbol_width, corner_radius = symbol_width / 2, border = symbol_name == "circle" and 1 or nil }, style.color) end
end

local function draw_checkbox(display_list, element, x, y, width, height)
	--: is(display_list, DisplayList); is(element, Element); is(x, Number); is(y, Number); is(width, Number); is(height, Number)
	--: returns()
	local is_checked, is_radio_button = element.attributes.checked ~= nil, (element.attributes.type or ""):lower() == "radio"
	local corner_radius = is_radio_button and width / 2 or 2
	if is_checked and not is_radio_button then
		display_list:shape({ x = x, y = y, width = width, height = height, corner_radius = corner_radius }, 0xFF0075FF)
		display_list:stroke({ x + width * 0.22, y + height * 0.52, x + width * 0.42, y + height * 0.72, x + width * 0.78, y + height * 0.3 }, width / 7, 0xFFFFFFFF)
		return
	end
	display_list:shape({ x = x, y = y, width = width, height = height, corner_radius = corner_radius }, 0xFFFFFFFF)
	display_list:shape({ x = x, y = y, width = width, height = height, corner_radius = corner_radius, border = 1 }, is_checked and 0xFF0075FF or 0xFF767676)
	if is_checked then display_list:shape({ x = x + width * 0.25, y = y + height * 0.25, width = width / 2, height = height / 2, corner_radius = width / 4 }, 0xFF0075FF) end
end

local function draw_collapsed_borders(display_list, content, x, y)
	--: is(display_list, DisplayList); is(content, box_fragments.CollapsedBorders); is(x, Number); is(y, Number)
	--: returns()
	for _, collapsed_border in ipairs(content.borders) do
		local line_style, left, top = collapsed_border.border_side.style, x + collapsed_border.x, y + collapsed_border.y
		local thickness = collapsed_border.is_horizontal and collapsed_border.height or collapsed_border.width
		local function draw_part(start_fraction, end_fraction, color)
			--: is(start_fraction, Number); is(end_fraction, Number); is(color, Number)
			--: returns()
			if collapsed_border.is_horizontal then display_list:fill(left, top + thickness * start_fraction, collapsed_border.width, thickness * (end_fraction - start_fraction), color) else display_list:fill(left + thickness * start_fraction, top, thickness * (end_fraction - start_fraction), collapsed_border.height, color) end
		end
		if line_style == "double" and thickness >= 3 then
			draw_part(0, 1 / 3, collapsed_border.color)
			draw_part(2 / 3, 1, collapsed_border.color)
		elseif line_style == "dashed" or line_style == "dotted" then
			if collapsed_border.is_horizontal then draw_patterned_line(display_list, line_style, left, left + collapsed_border.width, top, thickness, collapsed_border.color, true) else draw_patterned_line(display_list, line_style, top, top + collapsed_border.height, left, thickness, collapsed_border.color, false) end
		elseif line_style == "groove" or line_style == "outset" or line_style == "ridge" or line_style == "inset" then
			local first_color, second_color = get_3d_border_colors((line_style == "groove" or line_style == "outset") and "groove" or "ridge", collapsed_border.color, 1)
			draw_part(0, 0.5, first_color)
			draw_part(0.5, 1, second_color)
		else draw_part(0, 1, collapsed_border.color) end
	end
end

local function paint_content(display_list, box_fragment, x, y, options)
	--: is(display_list, DisplayList); is(box_fragment, BoxFragment); is(x, Number); is(y, Number); is(options, Options)
	--: returns()
	local content, style = box_fragment.content, box_fragment.style
	if not content then return end
	local content_x, content_y = x + box_fragment.content_x, y + box_fragment.content_y
	if content.discriminator == "inline" then paint_inline_content(display_list, content, content_x, content_y, options)
	elseif not box_fragment.is_visible then return
	elseif content.discriminator == "marker_symbol" then if style then draw_marker_symbol(display_list, content.symbol, style, content_x, content_y, options) end
	elseif content.discriminator == "collapsed_borders" then draw_collapsed_borders(display_list, content, content_x, content_y)
	else
		if content.replaced_kind == "checkbox" then draw_checkbox(display_list, content.element, content_x, content_y, box_fragment.content_width, box_fragment.content_height)
		elseif content.replaced_kind == "image" then
			local image = options.get_image(content.element)
			if image and box_fragment.content_width > 0 and box_fragment.content_height > 0 then
				local paint = { discriminator = "image", image = image, x = content_x, y = content_y, width = box_fragment.content_width, height = box_fragment.content_height }
				--: is(paint, paints.ImagePaint)
				local corners = style and get_corner_radii(style, box_fragment.width, box_fragment.height, true, true, true, true)
				local shape = { x = content_x, y = content_y, width = box_fragment.content_width, height = box_fragment.content_height }
				--: is(shape, shapes.Shape)
				if corners then shape = create_inset_shape(x, y, box_fragment.width, box_fragment.height, corners, { box_fragment.content_y, box_fragment.width - box_fragment.content_x - box_fragment.content_width, box_fragment.height - box_fragment.content_y - box_fragment.content_height, box_fragment.content_x }) end
				display_list:shape(shape, paint)
			end
		elseif content.replaced_kind == "formula" and style then
			local layout = options.get_formula_layout(content.element, style)
			layout.draw(display_list, content_x, content_y + layout.ascent, style.color)
		end
	end
end

local HR_BORDER_COLOR = 0xFF808080
local shaded_hr_styles = weak_map()
--: is(shaded_hr_styles, Map(Style, Style))
-- An <hr> with the default color has different shades in browsers than get_shaded_color returns for its gray.
local function get_shaded_hr_style(style)
	--: is(style, Style)
	--: returns(Style)
	local known_style = shaded_hr_styles[style]
	if known_style then return known_style end
	local shaded_style = properties.create_inherited_style(style)
	for _, name in ipairs(properties.list_property_names()) do properties.copy_value(name, shaded_style, style) end
	local function shade_side(border_side)
		--: is(border_side, BorderSide)
		--: returns(BorderSide)
		return { width = border_side.width, style = border_side.style, color = (border_side.color or style.color) == HR_BORDER_COLOR and 0xFFEEEEEE or border_side.color }
	end
	shaded_style.border_top, shaded_style.border_right, shaded_style.border_bottom, shaded_style.border_left = shade_side(style.border_top), shade_side(style.border_right), shade_side(style.border_bottom), shade_side(style.border_left)
	shaded_hr_styles[style] = shaded_style
	return shaded_style
end

function paint_fragment(display_list, box_fragment, x, y, options)
	--: is(display_list, DisplayList); is(box_fragment, BoxFragment); is(x, Number); is(y, Number); is(options, Options)
	--: returns()
	x, y = x + box_fragment.x, y + box_fragment.y
	local target = box_fragment.opacity < 1 and display_lists.new() or display_list
	local style = box_fragment.style
	for _, color in ipairs(box_fragment.table_background_colors) do if get_alpha(color) > 0 then target:fill(x, y, box_fragment.width, box_fragment.height, color) end end
	local content = box_fragment.content
	local is_symbol = content ~= nil and content.discriminator == "marker_symbol"
	local element = box_fragment.element
	if style and element and element.name == "hr" and style.border_top.style == "inset" and (style.border_top.color or style.color) == HR_BORDER_COLOR then style = get_shaded_hr_style(style) end
	if style and box_fragment.is_visible and not is_symbol then draw_box_decorations(target, style, x, y, box_fragment.width, box_fragment.height, true, true, box_fragment.has_top_edge, box_fragment.has_bottom_edge, box_fragment.element ~= nil and box_fragment.element == options.element_without_background) end
	paint_content(target, box_fragment, x, y, options)
	if #box_fragment.children > 0 then
		local child_display_list = box_fragment.clips_overflow and display_lists.new() or target
		for _, child in ipairs(box_fragment.children) do paint_fragment(child_display_list, child, x, y, options) end
		if box_fragment.clips_overflow and style then
			local border_widths = { box_fragments.get_used_border_width(style.border_top), box_fragments.get_used_border_width(style.border_right), box_fragments.get_used_border_width(style.border_bottom), box_fragments.get_used_border_width(style.border_left) }
			local corners = get_corner_radii(style, box_fragment.width, box_fragment.height, true, true, true, true)
			target:group(child_display_list, { clip_shape = create_inset_shape(x, y, box_fragment.width, box_fragment.height, corners, border_widths) })
		end
	end
	if target ~= display_list then display_list:group(target, { opacity = box_fragment.opacity }) end
end
M.paint = paint_fragment

-- Returns the background color of the canvas and the element that it's from: the root element or <body> (CSS Backgrounds 3, 2.11.1). 0 and
-- nil if neither has one.
function M.find_canvas_background(page, styling)
	--: is(page, dom_tree.Page); is(styling, styles.Styling)
	--: returns(Number, Optional(Element))
	local root = page.root
	local root_style = styling.get_computed_style(root).style
	if get_alpha(root_style.background_color) > 0 then return root_style.background_color, root end
	for _, node in ipairs(root.child_nodes) do
		if node.discriminator == "element" and node.name == "body" then
			local color = styling.get_computed_style(node).style.background_color
			if get_alpha(color) > 0 then return color, node end
			return 0, nil
		else end
	end
	return 0, nil
end

return M
