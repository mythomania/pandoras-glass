-- Applies SVG filters (Filter Effects Module Level 1) and blend modes to pixel layers.
local blending = require("draw.blend")
local layering = require("svg.pixel_layers")
local memories = require("bind.memory")
local paths = require("svg.paths")
local svg_scene = require("svg.scene")
local css_cascade = require("svg.css_cascade")

local M = {}

--: local Layer = layering.PixelLayer
--: local Layers = layering.PixelLayerPool
--: local Primitive = svg_scene.FilterPrimitive
-- pixels_per_unit_x, pixels_per_unit_y: The scale of the numbers in the primitives, such as stdDeviation and dx.
-- reference_x, reference_y: The origin of the primitives' x and y, in pixels of the layer. reference_width, reference_height: The size of
-- the bounding box in pixels, by which lengths are multiplied if uses_bounding_box_units is true.
--: FilterCoordinates = { pixels_per_unit_x = Number, pixels_per_unit_y = Number, uses_bounding_box_units = Boolean, reference_x = Number, reference_y = Number, reference_width = Number, reference_height = Number }
-- is_linear: Whether the colors are in linearRGB instead of sRGB. x0 to y1: The primitive subregion, in pixels of the layer.
--: FilterResult = { layer = Layer, is_linear = Boolean, x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local abs, exp, floor, max, min, pi, sqrt = math.abs, math.exp, math.floor, math.max, math.min, math.pi, math.sqrt


local function parse_number_pair(text, default_value)
	--: is(text, Optional(String)); is(default_value, Number)
	--: returns(Number, Number)
	local numbers = paths.parse_numbers(text or "")
	local first_number = numbers[1] or default_value
	return first_number, numbers[2] or first_number
end

-- Returns how far apart two pixels can be if one of them still influences the other, or math.huge if the distance is unlimited.
function M.calculate_influence_radius_px(primitives, pixels_per_unit_x, pixels_per_unit_y)
	--: is(primitives, List(Primitive)); is(pixels_per_unit_x, Number); is(pixels_per_unit_y, Number)
	--: returns(Number)
	local radius_px, pixels_per_unit = 0, max(pixels_per_unit_x, pixels_per_unit_y)
	for _, primitive in ipairs(primitives) do
		local attributes = primitive.attributes
		if primitive.element_name == "feGaussianBlur" or primitive.element_name == "feDropShadow" then
			local deviation_x, deviation_y = parse_number_pair(attributes.stdDeviation, primitive.element_name == "feDropShadow" and 2 or 0)
			radius_px = radius_px + 3 * max(0, deviation_x, deviation_y) * pixels_per_unit + 2
		end
		if primitive.element_name == "feOffset" or primitive.element_name == "feDropShadow" then
			local default_offset = primitive.element_name == "feDropShadow" and 2 or 0
			radius_px = radius_px + max(abs(css_cascade.parse_number_or_percentage(attributes.dx, default_offset)), abs(css_cascade.parse_number_or_percentage(attributes.dy, default_offset))) * pixels_per_unit + 1
		elseif primitive.element_name == "feMorphology" then
			local radius_x, radius_y = parse_number_pair(attributes.radius, 0)
			radius_px = radius_px + max(0, radius_x, radius_y) * pixels_per_unit + 1
		elseif primitive.element_name == "feTile" then return math.huge end
	end
	return radius_px
end

local function linear_from_srgb(component)
	--: is(component, Number)
	--: returns(Number)
	return component <= 0.04045 and component / 12.92 or ((component + 0.055) / 1.055) ^ 2.4
end
local function srgb_from_linear(component)
	--: is(component, Number)
	--: returns(Number)
	return component <= 0.0031308 and component * 12.92 or 1.055 * component ^ (1 / 2.4) - 0.055
end
local CONVERSION_TABLE_SIZE = 4096
local LINEAR_BY_SRGB, SRGB_BY_LINEAR_ROOT = {}, {} --: is(LINEAR_BY_SRGB, List(Number)); is(SRGB_BY_LINEAR_ROOT, List(Number))
for i = 0, CONVERSION_TABLE_SIZE do LINEAR_BY_SRGB[i + 1], SRGB_BY_LINEAR_ROOT[i + 1] = linear_from_srgb(i / CONVERSION_TABLE_SIZE), srgb_from_linear((i / CONVERSION_TABLE_SIZE) ^ 2) end

local function convert_color_space(values, pixel_count, to_linear)
	--: is(values, memories.Floats); is(pixel_count, Number); is(to_linear, Boolean)
	--: returns()
	for i = 0, 4 * (pixel_count - 1), 4 do
		local alpha = values:get(i + 3)
		if alpha > 0 then
			for index = i, i + 2 do
				local component = min(1, values:get(index) / alpha)
				if component > 0 then
					-- Indexed by the square root, because small differences between dark linearRGB colors are large in sRGB.
					if to_linear then component = LINEAR_BY_SRGB[floor(component * CONVERSION_TABLE_SIZE + 0.5) + 1] or component else component = SRGB_BY_LINEAR_ROOT[floor(sqrt(component) * CONVERSION_TABLE_SIZE + 0.5) + 1] or component end
					values:set(index, component * alpha)
				end
			end
		end
	end
end

-- Averages box_size pixels, starting preceding_count pixels before each one, along rows or columns ("lines").
-- pixel_stride, line_stride: The distance between adjacent pixels of a line, and between adjacent lines, in values.
local function box_blur(source, destination, line_count, line_length, pixel_stride, line_stride, preceding_count, box_size)
	--: is(source, memories.Floats); is(destination, memories.Floats); is(line_count, Number); is(line_length, Number); is(pixel_stride, Number); is(line_stride, Number); is(preceding_count, Number); is(box_size, Number)
	--: returns()
	local following_count = box_size - 1 - preceding_count
	for line = 0, line_count - 1 do
		for channel = 0, 3 do
			local line_offset, sum = line * line_stride + channel, 0
			for i = 0, min(line_length, following_count) - 1 do sum = sum + source:get(line_offset + i * pixel_stride) end
			for i = 0, line_length - 1 do
				if i + following_count < line_length then sum = sum + source:get(line_offset + (i + following_count) * pixel_stride) end
				if i - preceding_count - 1 >= 0 then sum = sum - source:get(line_offset + (i - preceding_count - 1) * pixel_stride) end
				destination:set(line_offset + i * pixel_stride, max(0, sum / box_size))
			end
		end
	end
end

local function kernel_blur(source, destination, line_count, line_length, pixel_stride, line_stride, standard_deviation)
	--: is(source, memories.Floats); is(destination, memories.Floats); is(line_count, Number); is(line_length, Number); is(pixel_stride, Number); is(line_stride, Number); is(standard_deviation, Number)
	--: returns()
	local radius, weights, sum = math.ceil(3 * standard_deviation), {}, 0 --: is(weights, List(Number))
	for i = -radius, radius do
		local weight = exp(-i * i / (2 * standard_deviation * standard_deviation))
		weights[i + radius + 1], sum = weight, sum + weight
	end
	for i = 1, #weights do weights[i] = (weights[i] or 0) / sum end
	for line = 0, line_count - 1 do
		for i = 0, line_length - 1 do
			local r, g, b, a = 0, 0, 0, 0
			for j = max(-radius, -i), min(radius, line_length - 1 - i) do
				local source_offset, weight = line * line_stride + (i + j) * pixel_stride, weights[j + radius + 1] or 0
				r, g, b, a = r + source:get(source_offset) * weight, g + source:get(source_offset + 1) * weight, b + source:get(source_offset + 2) * weight, a + source:get(source_offset + 3) * weight
			end
			local offset = line * line_stride + i * pixel_stride
			destination:set(offset, r) destination:set(offset + 1, g) destination:set(offset + 2, b) destination:set(offset + 3, a)
		end
	end
end

-- Returns a new layer of the same size as input_layer, which isn't changed. The caller releases both. Primitives that aren't supported
-- return their input.
function M.apply_filter(layer_pool, input_layer, primitives, coordinates)
	--: is(layer_pool, Layers); is(input_layer, Layer); is(primitives, List(Primitive)); is(coordinates, FilterCoordinates)
	--: returns(Layer)
	local width, height = input_layer.width, input_layer.height
	local pixel_count = width * height
	local value_count = pixel_count * 4
	local allocated_layers = {} --: is(allocated_layers, List(Layer))
	local function allocate_layer()
		--: returns(Layer)
		local layer = layer_pool:allocate_rgba_layer(input_layer.x0, input_layer.y0, input_layer.x1, input_layer.y1)
		allocated_layers[#allocated_layers + 1] = layer
		return layer
	end
	local function copy_layer(layer)
		--: is(layer, Layer)
		--: returns(Layer)
		local copy = allocate_layer()
		copy.values:copy(0, layer.values, 0, value_count)
		return copy
	end
	local function create_result(layer, is_linear)
		--: is(layer, Layer); is(is_linear, Boolean)
		--: returns(FilterResult)
		return { layer = layer, is_linear = is_linear, x0 = 0, y0 = 0, x1 = width, y1 = height }
	end
	local source_graphic = create_result(input_layer, false)
	local results_by_name, last_result = {}, source_graphic --: is(results_by_name, Map(String, FilterResult))

	-- Returns the input in the requested color space. The layer can be shared, so it must not be modified.
	local function get_input(name, is_linear)
		--: is(name, Optional(String)); is(is_linear, Boolean)
		--: returns(FilterResult)
		local input_result = last_result
		if name == "SourceGraphic" then input_result = source_graphic
		elseif name == "SourceAlpha" then
			local source_alpha = results_by_name[" alpha"]
			if not source_alpha then
				local layer = copy_layer(input_layer)
				for i = 0, value_count - 1, 4 do
					layer.values:set(i, 0) layer.values:set(i + 1, 0) layer.values:set(i + 2, 0)
				end
				source_alpha = create_result(layer, is_linear)
				results_by_name[" alpha"] = source_alpha
			end
			source_alpha.is_linear = is_linear
			return source_alpha
		elseif name == "BackgroundImage" or name == "BackgroundAlpha" then return create_result(allocate_layer(), is_linear)
		elseif name and name ~= "" then input_result = results_by_name[name] or last_result end
		if input_result.is_linear == is_linear then return input_result end
		local layer = copy_layer(input_result.layer)
		convert_color_space(layer.values, pixel_count, is_linear)
		return { layer = layer, is_linear = is_linear, x0 = input_result.x0, y0 = input_result.y0, x1 = input_result.x1, y1 = input_result.y1 }
	end

	local function fill_with_flood_color(layer, style, is_linear)
		--: is(layer, Layer); is(style, css_cascade.SvgStyle); is(is_linear, Boolean)
		--: returns()
		local r, g, b, a = css_cascade.parse_color(style["flood-color"] or "black", style)
		local red, green, blue, alpha = r or 0, g or 0, b or 0, (a or 1) * max(0, min(1, css_cascade.parse_number_or_percentage(style["flood-opacity"], 1)))
		if is_linear then red, green, blue = linear_from_srgb(red), linear_from_srgb(green), linear_from_srgb(blue) end
		for i = 0, value_count - 1, 4 do
			layer.values:set(i, red * alpha) layer.values:set(i + 1, green * alpha) layer.values:set(i + 2, blue * alpha) layer.values:set(i + 3, alpha)
		end
	end
	local function blur_layer(source, deviation_x, deviation_y)
		--: is(source, Layer); is(deviation_x, Number); is(deviation_y, Number)
		--: returns(Layer)
		local blurred_layer = source
		local function blur_direction(standard_deviation, line_count, line_length, pixel_stride, line_stride)
			--: is(standard_deviation, Number); is(line_count, Number); is(line_length, Number); is(pixel_stride, Number); is(line_stride, Number)
			--: returns()
			if standard_deviation < 0.1 then return end
			if standard_deviation < 2 then
				local output = allocate_layer()
				kernel_blur(blurred_layer.values, output.values, line_count, line_length, pixel_stride, line_stride, standard_deviation)
				blurred_layer = output
				return
			end
			local box_size = floor(standard_deviation * 3 * sqrt(2 * pi) / 4 + 0.5)
			-- A larger box has the same effect.
			box_size = min(box_size, 2 * line_length + 1)
			local first_buffer, second_buffer = allocate_layer(), allocate_layer()
			local half_box_size = floor(box_size / 2)
			if box_size % 2 == 1 then
				box_blur(blurred_layer.values, first_buffer.values, line_count, line_length, pixel_stride, line_stride, half_box_size, box_size)
				box_blur(first_buffer.values, second_buffer.values, line_count, line_length, pixel_stride, line_stride, half_box_size, box_size)
				box_blur(second_buffer.values, first_buffer.values, line_count, line_length, pixel_stride, line_stride, half_box_size, box_size)
			else
				box_blur(blurred_layer.values, first_buffer.values, line_count, line_length, pixel_stride, line_stride, half_box_size, box_size)
				box_blur(first_buffer.values, second_buffer.values, line_count, line_length, pixel_stride, line_stride, half_box_size - 1, box_size)
				box_blur(second_buffer.values, first_buffer.values, line_count, line_length, pixel_stride, line_stride, half_box_size, box_size + 1)
			end
			blurred_layer = first_buffer
		end
		blur_direction(deviation_x, height, width, 4, 4 * width)
		blur_direction(deviation_y, width, height, 4 * width, 4)
		return blurred_layer
	end
	local function offset_layer(source, offset_x, offset_y)
		--: is(source, Layer); is(offset_x, Number); is(offset_y, Number)
		--: returns(Layer)
		local output = allocate_layer()
		local dx, dy = floor(offset_x + 0.5), floor(offset_y + 0.5)
		if abs(dx) >= width or abs(dy) >= height then return output end
		for row = max(0, dy), min(height, height + dy) - 1 do output.values:copy((row * width + max(0, dx)) * 4, source.values, ((row - dy) * width + max(0, -dx)) * 4, (width - abs(dx)) * 4) end
		return output
	end
	local function composite_over(source, backdrop)
		--: is(source, memories.Floats); is(backdrop, memories.Floats)
		--: returns()
		for i = 0, value_count - 1, 4 do
			local remaining_backdrop = 1 - source:get(i + 3)
			for index = i, i + 3 do backdrop:set(index, source:get(index) + backdrop:get(index) * remaining_backdrop) end
		end
	end

	for _, primitive in ipairs(primitives) do
		local primitive_name, attributes, style = primitive.element_name, primitive.attributes, primitive.primitive_style
		local is_linear = (style["color-interpolation-filters"] or "linearRGB"):lower() ~= "srgb"
		local output = nil --: is(output, Optional(Layer))
		if primitive_name == "feGaussianBlur" then
			local deviation_x, deviation_y = parse_number_pair(attributes.stdDeviation, 0)
			output = blur_layer(get_input(attributes["in"], is_linear).layer, max(0, deviation_x) * coordinates.pixels_per_unit_x, max(0, deviation_y) * coordinates.pixels_per_unit_y)
		elseif primitive_name == "feOffset" then output = offset_layer(get_input(attributes["in"], is_linear).layer, css_cascade.parse_number_or_percentage(attributes.dx, 0) * coordinates.pixels_per_unit_x, css_cascade.parse_number_or_percentage(attributes.dy, 0) * coordinates.pixels_per_unit_y)
		elseif primitive_name == "feFlood" then
			output = allocate_layer()
			fill_with_flood_color(output, style, is_linear)
		elseif primitive_name == "feDropShadow" then
			local source = get_input(attributes["in"], is_linear).layer
			local deviation_x, deviation_y = parse_number_pair(attributes.stdDeviation, 2)
			local shadow = blur_layer(offset_layer(source, css_cascade.parse_number_or_percentage(attributes.dx, 2) * coordinates.pixels_per_unit_x, css_cascade.parse_number_or_percentage(attributes.dy, 2) * coordinates.pixels_per_unit_y), max(0, deviation_x) * coordinates.pixels_per_unit_x, max(0, deviation_y) * coordinates.pixels_per_unit_y)
			local shadowed = allocate_layer()
			fill_with_flood_color(shadowed, style, is_linear)
			for i = 0, value_count - 1, 4 do
				local shadow_alpha = shadow.values:get(i + 3)
				for index = i, i + 3 do shadowed.values:set(index, shadowed.values:get(index) * shadow_alpha) end
			end
			composite_over(source.values, shadowed.values)
			output = shadowed
		elseif primitive_name == "feMerge" then
			local merged = allocate_layer()
			for _, child in ipairs(primitive.child_elements) do if child.child_element_name == "feMergeNode" then composite_over(get_input(child.attributes["in"], is_linear).layer.values, merged.values) end end
			output = merged
		elseif primitive_name == "feColorMatrix" then
			local source, transformed, matrix = get_input(attributes["in"], is_linear).layer, allocate_layer(), paths.parse_numbers(attributes.values or "")
			local matrix_type = attributes.type or "matrix"
			if matrix_type == "luminanceToAlpha" then matrix = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.2125, 0.7154, 0.0721, 0, 0 }
			elseif matrix_type == "saturate" then
				local saturation = matrix[1] or 1
				matrix = { 0.213 + 0.787 * saturation, 0.715 - 0.715 * saturation, 0.072 - 0.072 * saturation, 0, 0, 0.213 - 0.213 * saturation, 0.715 + 0.285 * saturation, 0.072 - 0.072 * saturation, 0, 0, 0.213 - 0.213 * saturation, 0.715 - 0.715 * saturation, 0.072 + 0.928 * saturation, 0, 0, 0, 0, 0, 1, 0 }
			elseif matrix_type == "hueRotate" then
				local cosine, sine = math.cos(math.rad(matrix[1] or 0)), math.sin(math.rad(matrix[1] or 0))
				matrix = { 0.213 + cosine * 0.787 - sine * 0.213, 0.715 - cosine * 0.715 - sine * 0.715, 0.072 - cosine * 0.072 + sine * 0.928, 0, 0, 0.213 - cosine * 0.213 + sine * 0.143, 0.715 + cosine * 0.285 + sine * 0.140, 0.072 - cosine * 0.072 - sine * 0.283, 0, 0,
					0.213 - cosine * 0.213 - sine * 0.787, 0.715 - cosine * 0.715 + sine * 0.715, 0.072 + cosine * 0.928 + sine * 0.072, 0, 0, 0, 0, 0, 1, 0 }
			end
			if #matrix ~= 20 then matrix = { 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0 } end
			for i = 0, value_count - 1, 4 do
				local source_alpha = source.values:get(i + 3)
				local red, green, blue = 0, 0, 0
				if source_alpha > 0 then red, green, blue = source.values:get(i) / source_alpha, source.values:get(i + 1) / source_alpha, source.values:get(i + 2) / source_alpha end
				local function calculate_component(row_start)
					--: is(row_start, Number)
					--: returns(Number)
					return max(0, min(1, (matrix[row_start] or 0) * red + (matrix[row_start + 1] or 0) * green + (matrix[row_start + 2] or 0) * blue + (matrix[row_start + 3] or 0) * source_alpha + (matrix[row_start + 4] or 0)))
				end
				local alpha = calculate_component(16)
				transformed.values:set(i, calculate_component(1) * alpha) transformed.values:set(i + 1, calculate_component(6) * alpha) transformed.values:set(i + 2, calculate_component(11) * alpha) transformed.values:set(i + 3, alpha)
			end
			output = transformed
		elseif primitive_name == "feComponentTransfer" then
			local source, transferred, transfer_tables = get_input(attributes["in"], is_linear).layer, allocate_layer(), {} --: is(transfer_tables, List(List(Number)))
			for channel, function_name in ipairs({ "feFuncR", "feFuncG", "feFuncB", "feFuncA" }) do
				local values = {} --: is(values, List(Number))
				for i = 0, 1024 do values[i + 1] = i / 1024 end
				for _, child in ipairs(primitive.child_elements) do
					if child.child_element_name == function_name then
						local function_attributes, table_values = child.attributes, paths.parse_numbers(child.attributes.tableValues or "")
						local table_size = #table_values
						for i = 0, 1024 do
							local component = i / 1024
							local result = component
							if function_attributes.type == "linear" then result = css_cascade.parse_number_or_percentage(function_attributes.slope, 1) * component + css_cascade.parse_number_or_percentage(function_attributes.intercept, 0)
							elseif function_attributes.type == "gamma" then result = css_cascade.parse_number_or_percentage(function_attributes.amplitude, 1) * component ^ css_cascade.parse_number_or_percentage(function_attributes.exponent, 1) + css_cascade.parse_number_or_percentage(function_attributes.offset, 0)
							elseif function_attributes.type == "discrete" and table_size > 0 then result = table_values[min(table_size, floor(component * table_size) + 1)] or component
							elseif function_attributes.type == "table" and table_size > 0 then
								local interval = min(max(0, table_size - 2), floor(component * (table_size - 1)))
								local interval_start, interval_end = table_values[interval + 1] or 0, table_values[interval + 2] or table_values[interval + 1] or 0
								result = interval_start + (component * (table_size - 1) - interval) * (interval_end - interval_start)
							end
							values[i + 1] = max(0, min(1, result))
						end
					end
				end
				transfer_tables[channel] = values
			end
			local red_table, green_table, blue_table, alpha_table = transfer_tables[1] or {}, transfer_tables[2] or {}, transfer_tables[3] or {}, transfer_tables[4] or {}
			for i = 0, value_count - 1, 4 do
				local source_alpha = source.values:get(i + 3)
				local red, green, blue = 0, 0, 0
				if source_alpha > 0 then red, green, blue = source.values:get(i) / source_alpha, source.values:get(i + 1) / source_alpha, source.values:get(i + 2) / source_alpha end
				local alpha = alpha_table[floor(min(1, source_alpha) * 1024 + 0.5) + 1] or source_alpha
				transferred.values:set(i, (red_table[floor(min(1, red) * 1024 + 0.5) + 1] or red) * alpha) transferred.values:set(i + 1, (green_table[floor(min(1, green) * 1024 + 0.5) + 1] or green) * alpha)
				transferred.values:set(i + 2, (blue_table[floor(min(1, blue) * 1024 + 0.5) + 1] or blue) * alpha) transferred.values:set(i + 3, alpha)
			end
			output = transferred
		elseif primitive_name == "feComposite" then
			local source, backdrop, composite = get_input(attributes["in"], is_linear).layer.values, get_input(attributes.in2, is_linear).layer.values, allocate_layer()
			local operator = attributes.operator or "over"
			local k1, k2, k3, k4 = css_cascade.parse_number_or_percentage(attributes.k1, 0), css_cascade.parse_number_or_percentage(attributes.k2, 0), css_cascade.parse_number_or_percentage(attributes.k3, 0), css_cascade.parse_number_or_percentage(attributes.k4, 0)
			for i = 0, value_count - 1, 4 do
				local source_alpha, backdrop_alpha = source:get(i + 3), backdrop:get(i + 3)
				local source_factor, backdrop_factor = 1, 1 - source_alpha
				if operator == "in" then source_factor, backdrop_factor = backdrop_alpha, 0 elseif operator == "out" then source_factor, backdrop_factor = 1 - backdrop_alpha, 0 elseif operator == "atop" then source_factor, backdrop_factor = backdrop_alpha, 1 - source_alpha elseif operator == "xor" then source_factor, backdrop_factor = 1 - backdrop_alpha, 1 - source_alpha elseif operator == "lighter" then backdrop_factor = 1 end
				if operator == "arithmetic" then
					local alpha = max(0, min(1, k1 * source_alpha * backdrop_alpha + k2 * source_alpha + k3 * backdrop_alpha + k4))
					for index = i, i + 2 do composite.values:set(index, max(0, min(alpha, k1 * source:get(index) * backdrop:get(index) + k2 * source:get(index) + k3 * backdrop:get(index) + k4))) end
					composite.values:set(i + 3, alpha)
				else for index = i, i + 3 do composite.values:set(index, min(1, source:get(index) * source_factor + backdrop:get(index) * backdrop_factor)) end end
			end
			output = composite
		elseif primitive_name == "feBlend" then
			output = copy_layer(get_input(attributes.in2, is_linear).layer)
			M.blend_pixels(get_input(attributes["in"], is_linear).layer.values, output.values, 0, pixel_count, attributes.mode or style.mode or "normal")
		elseif primitive_name == "feMorphology" then
			local current_layer, radius_x, radius_y = get_input(attributes["in"], is_linear).layer, parse_number_pair(attributes.radius, 0)
			local is_dilated = attributes.operator == "dilate"
			local function apply_direction(line_count, line_length, pixel_stride, line_stride, unrounded_radius)
				--: is(line_count, Number); is(line_length, Number); is(pixel_stride, Number); is(line_stride, Number); is(unrounded_radius, Number)
				--: returns()
				-- 256 limits the time that this takes.
				local radius, direction_output = min(floor(unrounded_radius + 0.5), line_length, 256), allocate_layer()
				for line = 0, line_count - 1 do
					for i = 0, line_length - 1 do
						for channel = 0, 3 do
							local extreme = is_dilated and 0 or 1
							if not is_dilated and (i - radius < 0 or i + radius >= line_length) then extreme = 0 end
							for j = max(0, i - radius), min(line_length - 1, i + radius) do
								local value = current_layer.values:get(line * line_stride + j * pixel_stride + channel)
								if is_dilated then extreme = max(extreme, value) else extreme = min(extreme, value) end
							end
							direction_output.values:set(line * line_stride + i * pixel_stride + channel, extreme)
						end
					end
				end
				current_layer = direction_output
			end
			if radius_x > 0 or radius_y > 0 then
				apply_direction(height, width, 4, 4 * width, radius_x * coordinates.pixels_per_unit_x)
				apply_direction(width, height, 4 * width, 4, radius_y * coordinates.pixels_per_unit_y)
			end
			output = current_layer
		elseif primitive_name == "feTile" then
			local tile_input, tiled = get_input(attributes["in"], is_linear), allocate_layer()
			local x0, y0, tile_w, tile_h = floor(tile_input.x0 + 0.5), floor(tile_input.y0 + 0.5), floor(tile_input.x1 - tile_input.x0 + 0.5), floor(tile_input.y1 - tile_input.y0 + 0.5)
			if tile_w > 0 and tile_h > 0 then
				for y = 0, height - 1 do
					local source_y = y0 + (y - y0) % tile_h
					if source_y >= 0 and source_y < height then
						for x = 0, width - 1 do
							local source_x = x0 + (x - x0) % tile_w
							if source_x >= 0 and source_x < width then for channel = 0, 3 do tiled.values:set((y * width + x) * 4 + channel, tile_input.layer.values:get((source_y * width + source_x) * 4 + channel)) end end
						end
					end
				end
			end
			output = tiled
		else output = get_input(attributes["in"], is_linear).layer end
		local primitive_result = create_result(output, is_linear)
		if attributes.x or attributes.y or attributes.width or attributes.height then
			local function resolve_length(text, origin, reference_length, pixels_per_unit, default_value)
				--: is(text, Optional(String)); is(origin, Number); is(reference_length, Number); is(pixels_per_unit, Number); is(default_value, Number)
				--: returns(Number)
				local length = css_cascade.parse_length(text, 1, 16)
				if not length then return default_value end
				return origin + (coordinates.uses_bounding_box_units and length * reference_length or length * pixels_per_unit)
			end
			local x0, y0 = resolve_length(attributes.x, coordinates.reference_x, coordinates.reference_width, coordinates.pixels_per_unit_x, 0), resolve_length(attributes.y, coordinates.reference_y, coordinates.reference_height, coordinates.pixels_per_unit_y, 0)
			local x1, y1 = attributes.width and x0 + resolve_length(attributes.width, 0, coordinates.reference_width, coordinates.pixels_per_unit_x, 0) or width, attributes.height and y0 + resolve_length(attributes.height, 0, coordinates.reference_height, coordinates.pixels_per_unit_y, 0) or height
			primitive_result.x0, primitive_result.y0, primitive_result.x1, primitive_result.y1 = x0, y0, x1, y1
			local left, top, right, bottom = floor(x0 + 0.5), floor(y0 + 0.5), floor(x1 + 0.5), floor(y1 + 0.5)
			if left > 0 or top > 0 or right < width or bottom < height then
				local clipped_layer = allocate_layer()
				local start_x, end_x = max(0, left), min(width, right)
				if end_x > start_x then for y = max(0, top), min(height, bottom) - 1 do clipped_layer.values:copy((y * width + start_x) * 4, output.values, (y * width + start_x) * 4, (end_x - start_x) * 4) end end
				primitive_result.layer = clipped_layer
			end
		end
		last_result = primitive_result
		if attributes.result then results_by_name[attributes.result] = primitive_result end
	end
	local final_layer = last_result.layer
	if final_layer == input_layer or last_result.is_linear then
		final_layer = copy_layer(final_layer)
		if last_result.is_linear then convert_color_space(final_layer.values, pixel_count, false) end
	end
	for _, layer in ipairs(allocated_layers) do if layer ~= final_layer then layer_pool:release_layer(layer) end end
	return final_layer
end

-- Blends source over backdrop and writes the result to backdrop. Both have premultiplied RGBA values. css_blend_mode: A value of
-- mix-blend-mode. Unknown modes have the effect of "normal".
function M.blend_pixels(source, backdrop, start_pixel, pixel_count, css_blend_mode)
	--: is(source, memories.Floats); is(backdrop, memories.Floats); is(start_pixel, Number); is(pixel_count, Number); is(css_blend_mode, String)
	--: returns()
	local blend_mode = css_blend_mode:gsub("-", "_")
	local blend_component, blend_color = blending.separable_functions_by_mode[blend_mode], blending.non_separable_functions_by_mode[blend_mode]
	for i = 4 * start_pixel, 4 * (start_pixel + pixel_count) - 4, 4 do
		local source_alpha = source:get(i + 3)
		if source_alpha > 0 then
			local backdrop_alpha = backdrop:get(i + 3)
			if backdrop_alpha > 0 and (blend_component or blend_color) then
				local source_red, source_green, source_blue, backdrop_red, backdrop_green, backdrop_blue = min(1, source:get(i) / source_alpha), min(1, source:get(i + 1) / source_alpha), min(1, source:get(i + 2) / source_alpha), min(1, backdrop:get(i) / backdrop_alpha), min(1, backdrop:get(i + 1) / backdrop_alpha), min(1, backdrop:get(i + 2) / backdrop_alpha)
				local red, green, blue = 0, 0, 0
				if blend_component then red, green, blue = blend_component(backdrop_red, source_red), blend_component(backdrop_green, source_green), blend_component(backdrop_blue, source_blue)
				elseif blend_color then red, green, blue = blend_color(backdrop_red, backdrop_green, backdrop_blue, source_red, source_green, source_blue) end
				backdrop:set(i, source:get(i) * (1 - backdrop_alpha) + backdrop:get(i) * (1 - source_alpha) + source_alpha * backdrop_alpha * red)
				backdrop:set(i + 1, source:get(i + 1) * (1 - backdrop_alpha) + backdrop:get(i + 1) * (1 - source_alpha) + source_alpha * backdrop_alpha * green)
				backdrop:set(i + 2, source:get(i + 2) * (1 - backdrop_alpha) + backdrop:get(i + 2) * (1 - source_alpha) + source_alpha * backdrop_alpha * blue)
			else for index = i, i + 2 do backdrop:set(index, source:get(index) + backdrop:get(index) * (1 - source_alpha)) end end
			backdrop:set(i + 3, source_alpha + backdrop_alpha * (1 - source_alpha))
		end
	end
end

return M
