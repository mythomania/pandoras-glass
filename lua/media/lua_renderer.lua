-- Renders in Lua, in this process, in slices of a few milliseconds. It calculates with floats and is the reference that the other renderers
-- are compared with. It doesn't support SVG.
local shape_coverage = require("draw.shape_coverage")
local font_file = require("text.font_file")
local font_loading = require("text.fonts")
local formulas = require("media.formulas")
local harfbuzz = require("text.harfbuzz")
local pixel_buffer = require("media.pixel_buffer")
local kernels = require("media.kernels")
local text_layout = require("text.layout")
local memories = require("bind.memory")
local rendering = require("media.rendering")
local images = require("media.images")
local results = require("results")
local sliced_computation = require("media.sliced_computation")

local floor, max, min = math.floor, math.max, math.min

--: local RgbaImage = pixel_buffer.RgbaImage
--: local Floats = memories.Floats

--: extends(font_loading.FontList, text_layout.LayoutFonts)
-- A font file whose content is in memory.
local ContentFile = {}
ContentFile.__index = ContentFile
function ContentFile:read_at(first_byte, byte_count)
	local available_bytes = min(byte_count, self.view:size() - first_byte)
	if available_bytes < 0 then return nil, "beyond its end" end
	return self.view:view(first_byte, available_bytes), nil
end
function ContentFile:size() return self.view:size(), nil end
function ContentFile:close() end
local function create_content_file(view)
	--: is(view, memories.View)
	--: returns(ContentFile)
	return setmetatable({ view = view }, ContentFile)
end
--: extends(ContentFile, font_file.FontFile)

-- harfbuzz_library: without it, text isn't supported.
return function(event_loop, memory, harfbuzz_library)
	--: is(event_loop, results.EventLoop)
	--: is(memory, memories.Memory)
	--: is(harfbuzz_library, Optional(harfbuzz.HarfBuzz))
	--: returns(rendering.StepRenderer)
	local linear_values = nil
	--: is(linear_values, Optional(memories.Doubles))
	-- A table of the linear light of all 65536 values.
	local function get_linear_values()
		--: returns(memories.Doubles)
		local known_values = linear_values
		if known_values then return known_values end
		local values = memory.Doubles(65536)
		for offset = 0, 65535 do values:set(offset, pixel_buffer.linear_from_srgb(offset / 65535)) end
		linear_values = values
		return values
	end

	-- Converts to premultiplied colors in the mixing space.
	local function premultiply(image, mixing_space, yield)
		--: is(image, RgbaImage)
		--: is(mixing_space, images.MixingSpace)
		--: is(yield, Function({}, {}))
		--: returns(Floats)
		local width, height, values, linear_by_srgb = image.bounds.width_px, image.bounds.height_px, image.rgba_values, get_linear_values()
		local premultiplied = memory.Floats(max(1, width * height * 4))
		for y = 0, height - 1 do
			for offset = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local opacity = values:get(offset + 3) / 65535
				for channel = 0, 2 do
					local value = values:get(offset + channel)
					premultiplied:set(offset + channel, (mixing_space == "linear" and linear_by_srgb:get(value) or value / 65535) * opacity)
				end
				premultiplied:set(offset + 3, opacity)
			end
			yield()
		end
		return premultiplied
	end

	local function write_pixel(values, offset, red, green, blue, opacity, mixing_space)
		--: is(values, memories.UInt16s)
		--: is(mixing_space, images.MixingSpace)
		--: is(offset, Number); is(red, Number); is(green, Number); is(blue, Number); is(opacity, Number)
		--: returns()
		red, green, blue, opacity = max(0, min(1, red)), max(0, min(1, green)), max(0, min(1, blue)), max(0, min(1, opacity))
		if mixing_space == "linear" then red, green, blue = pixel_buffer.srgb_from_linear(red), pixel_buffer.srgb_from_linear(green), pixel_buffer.srgb_from_linear(blue) end
		values:set(offset, floor(red * 65535 + 0.5))
		values:set(offset + 1, floor(green * 65535 + 0.5))
		values:set(offset + 2, floor(blue * 65535 + 0.5))
		values:set(offset + 3, floor(opacity * 65535 + 0.5))
	end

	local function unmultiply(premultiplied, bounds, mixing_space, yield)
		--: is(premultiplied, Floats)
		--: is(bounds, pixel_buffer.ImageBounds)
		--: is(mixing_space, images.MixingSpace)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local rgba_image, width = pixel_buffer.create_image(memory, bounds), bounds.width_px
		for y = 0, bounds.height_px - 1 do
			for offset = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local opacity = premultiplied:get(offset + 3)
				if opacity > 1e-7 then write_pixel(rgba_image.rgba_values, offset, premultiplied:get(offset) / opacity, premultiplied:get(offset + 1) / opacity, premultiplied:get(offset + 2) / opacity, opacity, mixing_space) end
			end
			yield()
		end
		return rgba_image
	end

	-- Convolves row_count rows. get_weighted_range: the weights of the input pixels for an output pixel. …_step: the distance between
	-- neighboring pixels of a row. …_row_step: the distance between two rows.
	local function convolve(input, input_count, input_step, input_row_step, output, output_count, output_step, output_row_step, row_count, get_weighted_range, yield)
		--: is(input, Floats)
		--: is(output, Floats)
		--: is(get_weighted_range, Function({ Number }, { kernels.WeightedRange }))
		--: is(yield, Function({}, {}))
		--: is(input_count, Number); is(input_step, Number); is(input_row_step, Number); is(output_count, Number); is(output_step, Number)
		--: is(output_row_step, Number); is(row_count, Number)
		--: returns()
		for output_pixel = 0, output_count - 1 do
			local weighted_range = get_weighted_range(output_pixel)
			for row = 0, row_count - 1 do
				local red, green, blue, opacity = 0, 0, 0, 0
				for weight_number, weight in ipairs(weighted_range.weights) do
					local offset = input_row_step * row + input_step * max(0, min(input_count - 1, weighted_range.first_pixel + weight_number - 1))
					red, green, blue, opacity = red + weight * input:get(offset), green + weight * input:get(offset + 1), blue + weight * input:get(offset + 2), opacity + weight * input:get(offset + 3)
				end
				local output_offset = output_row_step * row + output_step * output_pixel
				output:set(output_offset, red)
				output:set(output_offset + 1, green)
				output:set(output_offset + 2, blue)
				output:set(output_offset + 3, opacity)
			end
			yield()
		end
	end

	local function convolve_both_ways(image, bounds, mixing_space, get_horizontal_range, get_vertical_range, yield)
		--: is(image, RgbaImage)
		--: is(bounds, pixel_buffer.ImageBounds)
		--: is(get_horizontal_range, Function({ Number }, { kernels.WeightedRange }))
		--: is(get_vertical_range, Function({ Number }, { kernels.WeightedRange }))
		--: is(yield, Function({}, {}))
		--: is(mixing_space, images.MixingSpace)
		--: returns(RgbaImage)
		local input_width, input_height, width, height = image.bounds.width_px, image.bounds.height_px, bounds.width_px, bounds.height_px
		local half_convolved, convolved = memory.Floats(width * input_height * 4), memory.Floats(width * height * 4)
		convolve(premultiply(image, mixing_space, yield), input_width, 4, input_width * 4, half_convolved, width, 4, width * 4, input_height, get_horizontal_range, yield)
		convolve(half_convolved, input_height, width * 4, 4, convolved, height, width * 4, 4, width, get_vertical_range, yield)
		return unmultiply(convolved, bounds, mixing_space, yield)
	end

	local function blur(step, yield)
		--: is(step, rendering.BlurStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local weights, radius = kernels.create_integrated_gaussian(step.standard_deviation_px)
		local weight_list = {} --: is(weight_list, List(Number))
		for offset = -radius, radius do weight_list[#weight_list + 1] = weights[offset] or 0 end
		local function get_range(output_pixel)
			--: is(output_pixel, Number)
			--: returns(kernels.WeightedRange)
			return { first_pixel = output_pixel - radius, weights = weight_list }
		end
		return convolve_both_ways(step.image, step.bounds, step.mixing_space, get_range, get_range, yield)
	end

	local function resize(step, yield)
		--: is(step, rendering.ResizeStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local horizontal_ranges, vertical_ranges = kernels.create_resizing_weights(step.kernel, step.image.bounds.width_px, step.bounds.width_px), kernels.create_resizing_weights(step.kernel, step.image.bounds.height_px, step.bounds.height_px)
		local no_range = { first_pixel = 0, weights = {} } --: is(no_range, kernels.WeightedRange)
		return convolve_both_ways(step.image, step.bounds, step.mixing_space, function(output_pixel) return horizontal_ranges[output_pixel] or no_range end, function(output_pixel) return vertical_ranges[output_pixel] or no_range end, yield)
	end

	local function transform(step, yield)
		--: is(step, rendering.TransformStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local image_bounds, bounds, premultiplied = step.image.bounds, step.bounds, premultiply(step.image, step.mixing_space, yield)
		local transformed, width, height = memory.Floats(bounds.width_px * bounds.height_px * 4), image_bounds.width_px, image_bounds.height_px
		local cos, sin = math.cos(math.rad(step.degrees_clockwise)), math.sin(math.rad(step.degrees_clockwise))
		for y = 0, bounds.height_px - 1 do
			for x = 0, bounds.width_px - 1 do
				local x_from_center, y_from_center = bounds.left_px + x + 0.5 - step.x_offset_px - step.center_x_px, bounds.top_px + y + 0.5 - step.y_offset_px - step.center_y_px
				-- Relative to the center of the first pixel.
				local source_x, source_y = x_from_center * cos + y_from_center * sin + step.center_x_px - image_bounds.left_px - 0.5, y_from_center * cos - x_from_center * sin + step.center_y_px - image_bounds.top_px - 0.5
				local left_pixel, top_pixel = floor(source_x), floor(source_y)
				local output_offset = (y * bounds.width_px + x) * 4
				for corner = 0, 3 do
					local corner_x, corner_y = left_pixel + corner % 2, top_pixel + floor(corner / 2)
					local weight = (corner % 2 == 1 and source_x - left_pixel or 1 - source_x + left_pixel) * (corner > 1 and source_y - top_pixel or 1 - source_y + top_pixel)
					if weight > 0 and corner_x >= 0 and corner_x < width and corner_y >= 0 and corner_y < height then
						local offset = (corner_y * width + corner_x) * 4
						for channel = 0, 3 do transformed:set(output_offset + channel, transformed:get(output_offset + channel) + weight * premultiplied:get(offset + channel)) end
					end
				end
			end
			yield()
		end
		return unmultiply(transformed, bounds, step.mixing_space, yield)
	end

	local function calculate_pixels(step, yield)
		--: is(step, rendering.CalculationStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local bounds, rgba_image = step.bounds, pixel_buffer.create_image(memory, step.bounds)
		local red, green, blue, opacity = formulas.compile(step.red), formulas.compile(step.green), formulas.compile(step.blue), formulas.compile(step.opacity)
		local linear_by_srgb, channel_values = get_linear_values(), {}
		--: is(channel_values, List(Number))
		for y = 0, bounds.height_px - 1 do
			local y_px = (bounds.top_px + y + 0.5) / step.scale
			for x = 0, bounds.width_px - 1 do
				local offset = (y * bounds.width_px + x) * 4
				for image_number, image in ipairs(step.images) do
					for channel = 0, 3 do
						local value = image.rgba_values:get(offset + channel)
						channel_values[(image_number - 1) * 4 + channel + 1] = channel < 3 and step.mixing_space == "linear" and linear_by_srgb:get(value) or value / 65535
					end
				end
				local x_px = (bounds.left_px + x + 0.5) / step.scale
				write_pixel(rgba_image.rgba_values, offset, red(x_px, y_px, channel_values), green(x_px, y_px, channel_values), blue(x_px, y_px, channel_values), opacity(x_px, y_px, channel_values), step.mixing_space)
			end
			yield()
		end
		return rgba_image
	end

	local function mix(step, yield)
		--: is(step, rendering.ImageMixStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local from_values, to_values, mask, width = premultiply(step.from, step.mixing_space, yield), premultiply(step.to, step.mixing_space, yield), step.mask, step.bounds.width_px
		for y = 0, step.bounds.height_px - 1 do
			for offset = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local share = step.share
				if mask then
					local values = mask.rgba_values
					share = share * values:get(offset + 3) / 65535 * (0.2126 * values:get(offset) + 0.7152 * values:get(offset + 1) + 0.0722 * values:get(offset + 2)) / 65535
				end
				for output_offset = offset, offset + 3 do from_values:set(output_offset, from_values:get(output_offset) * (1 - share) + to_values:get(output_offset) * share) end
			end
			yield()
		end
		return unmultiply(from_values, step.bounds, step.mixing_space, yield)
	end

	local function overlay(step, yield)
		--: is(step, rendering.OverlayStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local below, above, blend_mode, width = premultiply(step.below, step.mixing_space, yield), premultiply(step.above, step.mixing_space, yield), step.blend_mode, step.bounds.width_px
		for y = 0, step.bounds.height_px - 1 do
			for offset = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local opacity_above, opacity_below = above:get(offset + 3), below:get(offset + 3)
				for output_offset = offset, offset + 3 do
					local value_above, value_below = above:get(output_offset), below:get(output_offset)
					local value
					if blend_mode == "normal" then value = value_above + value_below * (1 - opacity_above)
					elseif blend_mode == "screen" then value = value_above + value_below - value_above * value_below
					elseif blend_mode == "add" then value = value_above + value_below
					elseif output_offset == offset + 3 then value = value_above + value_below - value_above * value_below
					else value = value_above * value_below + value_above * (1 - opacity_below) + value_below * (1 - opacity_above) end
					below:set(output_offset, min(1, value))
				end
			end
			yield()
		end
		return unmultiply(below, step.bounds, step.mixing_space, yield)
	end

	local function create_noise(step, yield)
		--: is(step, rendering.NoiseStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local rgba_image, width = pixel_buffer.create_image(memory, step.bounds), step.bounds.width_px
		-- Park and Miller, "Random number generators: good ones are hard to find", 1988. All products are below 2^53, so they're exact.
		local state = step.seed % 2147483646 + 1
		local function get_next_random()
			state = state * 48271 % 2147483647
			return state / 2147483647
		end
		for _ = 1, 10 do get_next_random() end
		for y = 0, step.bounds.height_px - 1 do
			for x = 0, width - 1, 2 do
				-- The Box-Muller transform, which creates two numbers at a time.
				local radius, angle = math.sqrt(-2 * math.log(get_next_random())) * step.standard_deviation, 2 * math.pi * get_next_random()
				for n = 0, min(1, width - 1 - x) do
					local value = step.mean + radius * (n == 0 and math.cos(angle) or math.sin(angle))
					write_pixel(rgba_image.rgba_values, (y * width + x + n) * 4, value, value, value, 1, "sRGB")
				end
			end
			yield()
		end
		return rgba_image
	end

	local function draw_text(step, font_shaping_library, yield)
		--: is(step, rendering.TextStep)
		--: is(font_shaping_library, harfbuzz.HarfBuzz)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		local font_content_file = create_content_file(memory.view(step.font.content))
		local font_loader = font_loading({ harfbuzz = font_shaping_library, locale = "C", system_fonts = nil, files = { open_file_for_reading = function() return font_content_file, nil end } })
		local face, error_message = font_loader.load_face("the font")
		if not face then error(error_message or "this isn't a font", 0) end
		local text_line = text_layout.create_layout(step.text, { fonts = font_loader.create_font_list({ face }), size = step.size_px }).lines[1]
		local bounds, rgba_image, shape_coverage_calculator = step.bounds, pixel_buffer.create_image(memory, step.bounds), shape_coverage.new(memory, step.bounds.width_px)
		local coverage_row = memory.Doubles(max(1, bounds.width_px))
		if not text_line then return rgba_image end
		local red, green, blue = floor(step.color.red * 65535 + 0.5), floor(step.color.green * 65535 + 0.5), floor(step.color.blue * 65535 + 0.5)
		for _, run in ipairs(text_line.glyph_runs) do
			local scale, glyph_x = step.size_px / run.face.units_per_em, step.left_px + run.x - bounds.left_px
			for _, glyph in ipairs(run.glyphs) do
				local glyph_offset, contours = glyph.drawing_offset, run.face.harfbuzz_font:get_outline(glyph.glyph_id)
				if contours then
					local min_x, min_y, max_x, max_y = math.huge, math.huge, -math.huge, -math.huge
					local origin_x, origin_y = glyph_x + (glyph_offset and glyph_offset.x or 0), step.baseline_px - bounds.top_px + (glyph_offset and glyph_offset.y or 0)
					for _, contour in ipairs(contours) do
						for _, point in ipairs(contour) do
							min_x, max_x = min(min_x, origin_x + point[1] * scale), max(max_x, origin_x + point[1] * scale)
							min_y, max_y = min(min_y, origin_y - point[2] * scale), max(max_y, origin_y - point[2] * scale)
						end
					end
					min_x, min_y, max_x, max_y = max(0, floor(min_x)), max(0, floor(min_y)), min(bounds.width_px, math.ceil(max_x)), min(bounds.height_px, math.ceil(max_y))
					if min_x < max_x and min_y < max_y then
						local outline_coverage = shape_coverage_calculator:create_outline(contours, { a = scale, b = 0, c = 0, d = -scale, e = origin_x, f = origin_y }, min_x, min_y, max_x, max_y)
						for y = min_y, max_y - 1 do
							local covered_start, covered_end, full_start, full_end, full_coverage = outline_coverage:write_row(y, coverage_row, min_x, max_x)
							for pixel_x = covered_start, covered_end - 1 do
								local coverage = pixel_x >= full_start and pixel_x < full_end and full_coverage or coverage_row:get(pixel_x)
								local value_index = (y * bounds.width_px + pixel_x) * 4
								-- Where glyphs overlap, the opacities are combined, so nothing is covered twice.
								local opacity = 1 - (1 - rgba_image.rgba_values:get(value_index + 3) / 65535) * (1 - max(0, min(1, coverage)) * step.color.opacity)
								rgba_image.rgba_values:set(value_index, red)
								rgba_image.rgba_values:set(value_index + 1, green)
								rgba_image.rgba_values:set(value_index + 2, blue)
								rgba_image.rgba_values:set(value_index + 3, floor(opacity * 65535 + 0.5))
							end
						end
					end
				end
				glyph_x = glyph_x + glyph.advance
				yield()
			end
		end
		return rgba_image
	end

	local function find_unsupported_reason(step)
		--: is(step, rendering.RenderingStep)
		--: returns(Optional(String))
		if step.discriminator == "SVG" then return "it can't draw SVG" end
		if step.discriminator == "text" and not harfbuzz_library then return "it has nothing that knows fonts" end
		return nil
	end

	local function carry_out_step(step, yield)
		--: is(step, rendering.RenderingStep)
		--: is(yield, Function({}, {}))
		--: returns(RgbaImage)
		if step.discriminator == "blurred" then return blur(step, yield)
		elseif step.discriminator == "resized" then return resize(step, yield)
		elseif step.discriminator == "transformed" then return transform(step, yield)
		elseif step.discriminator == "calculated" then return calculate_pixels(step, yield)
		elseif step.discriminator == "mixed" then return mix(step, yield)
		elseif step.discriminator == "overlaid" then return overlay(step, yield)
		elseif step.discriminator == "noise" then return create_noise(step, yield)
		elseif step.discriminator == "text" then
			local font_shaping_library = harfbuzz_library
			if font_shaping_library then return draw_text(step, font_shaping_library, yield) end
			error("it has nothing that knows fonts", 0)
		else error("it can't draw SVG", 0) end
	end

	return { name = "our own", max_error = 1 / 65535, find_unsupported_reason = find_unsupported_reason, render_step = function(step, callback) return sliced_computation.run_in_slices(event_loop, function(yield) return carry_out_step(step, yield) end, callback) end }
end
