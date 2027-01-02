-- Resizes images for files that are written from them (image.image_cropper). Works on the stored color values with up to 16 bits per
-- channel, a few rows at a time.
--
-- Colors are weighted by their opacity. Otherwise the invisible colors of transparent pixels would appear at every edge.
local image_orientation = require("image.orientation")
local memories = require("bind.memory")
local image_reader = require("image.image_reader")
local resizing = require("image.resizing")
local resampling = require("draw.resampling")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- How many source pixels are read at once. A single row can need more.
local MAX_BAND_PIXELS = 2 ^ 21
local WHITE = 0xffffffff
local BICUBIC_FILTER = resampling.bicubic.enlarging_kernel

-- run_in_slices(f, callback): Runs f(pause) for a few ms at a time, then calls callback(error_message).
--: ResizingDependencies = { pixel_memory = memories.Memory, run_in_slices = Function({ Function({ Function({}, {}) }, {}), Function({ Optional(String) }, {}) }, {}) }
--: is_data_type(ResizingDependencies)
-- read_resized(read_options, callback): Like OpenImage:read, but only at the size of the resize_plan, and only the stored colors.
--: ResizedPart = { resize_plan = resizing.ResizePlan, read_resized = Function({ image_reader.ImageReadOptions, image_reader.ImageReadCallback }, {}) }
-- Output pixel i is the weighted sum of weights_per_pixel source pixels, starting at first_source_pixels[i]. Its weights start at
-- pixel_weights[i * weights_per_pixel].
--: ResampledAxis = { first_source_pixels = memories.Int32s, pixel_weights = memories.Doubles, weights_per_pixel = Number }
-- packed_pixels: 0xAARRGGBB. rgba16_channels: Four values per pixel, used instead of packed_pixels if there.
--: SourcePixels = { packed_pixels = memories.UInt32s, rgba16_channels = Optional(memories.UInt16s) }
-- offset_x, offset_y: Where the scaled image starts in the result. Negative where it's cut.
-- border_argb: The color around the image.
-- has_straight_source_alpha: The colors aren't premultiplied.
-- fetch_pixels(x, y, width, height, callback): Reads these source pixels.
--: ResamplingJob = { axis_across = ResampledAxis, axis_down = ResampledAxis, offset_x = Number, offset_y = Number, scaled_width_px = Number, scaled_height_px = Number, border_argb = Number, may_be_transparent = Boolean, has_straight_source_alpha = Boolean, fetch_pixels = Function({ Number, Number, Number, Number, Function({ Optional(SourcePixels), Optional(String) }, {}) }, {}) }

local function create_resampled_axis(memory, source_length, output_length)
	--: is(memory, memories.Memory); is(source_length, Number); is(output_length, Number)
	--: returns(ResampledAxis)
	local ratio = source_length / output_length
	local filter_scale = max(1, ratio)
	local filter_radius = BICUBIC_FILTER.support_radius * filter_scale
	local weight_count = min(source_length, source_length == output_length and 1 or 2 * ceil(filter_radius))
	local first_source_pixels, weights = memory.Int32s(output_length), memory.Doubles(output_length * weight_count)
	for i = 0, output_length - 1 do
		local center = (i + 0.5) * ratio - 0.5
		local first_source_pixel = source_length == output_length and i or max(0, min(source_length - weight_count, floor(center) - ceil(filter_radius) + 1))
		local sum = 0
		first_source_pixels:set(i, first_source_pixel)
		for k = 0, weight_count - 1 do
			local weight = BICUBIC_FILTER.weight((first_source_pixel + k - center) / filter_scale, filter_scale)
			weights:set(i * weight_count + k, weight)
			sum = sum + weight
		end
		for k = 0, weight_count - 1 do weights:set(i * weight_count + k, weights:get(i * weight_count + k) / sum) end
	end
	return { first_source_pixels = first_source_pixels, pixel_weights = weights, weights_per_pixel = weight_count }
end

-- Calculates the pixels of an area of the result.
local function resample_area(dependencies, job, area, has_16_bit_channels, callback)
	--: is(dependencies, ResizingDependencies); is(job, ResamplingJob); is(area, image_orientation.ImageRectangle); is(has_16_bit_channels, Boolean); is(callback, Function({ Optional(SourcePixels), Optional(String) }, {}))
	--: returns()
	local memory, width = dependencies.pixel_memory, area.width
	local px, rgba16_channels = memory.UInt32s(has_16_bit_channels and 0 or width * area.height), has_16_bit_channels and memory.UInt16s(width * area.height * 4) or nil
	local border = job.border_argb
	-- The range of columns of the scaled image that are visible in the area, and where the first one goes.
	local left, right = max(0, area.x - job.offset_x), min(job.scaled_width_px, area.x + width - job.offset_x)
	local first_output_column, column_count = left + job.offset_x - area.x, max(0, right - left)
	local horizontal_axis, vertical_axis = job.axis_across, job.axis_down
	local first_source_column, source_end_column = 0, 0
	if column_count > 0 then first_source_column, source_end_column = horizontal_axis.first_source_pixels:get(left), horizontal_axis.first_source_pixels:get(right - 1) + horizontal_axis.weights_per_pixel end
	local source_width = source_end_column - first_source_column
	local top, bottom = max(0, area.y - job.offset_y), min(job.scaled_height_px, area.y + area.height - job.offset_y)
	local has_alpha, has_straight_source_alpha = job.may_be_transparent, job.has_straight_source_alpha

	local function resample_band(first_row)
		--: is(first_row, Number)
		--: returns()
		if column_count == 0 or first_row >= bottom then return callback({ packed_pixels = px, rgba16_channels = rgba16_channels }, nil) end
		local first_source_row, end_row = vertical_axis.first_source_pixels:get(first_row), first_row + 1
		while end_row < bottom and (vertical_axis.first_source_pixels:get(end_row) + vertical_axis.weights_per_pixel - first_source_row) * source_width <= MAX_BAND_PIXELS do end_row = end_row + 1 end
		local source_row_count = vertical_axis.first_source_pixels:get(end_row - 1) + vertical_axis.weights_per_pixel - first_source_row
		job.fetch_pixels(first_source_column, first_source_row, source_width, source_row_count, function(fetched_pixels, error_message)
			if not fetched_pixels then return callback(nil, error_message) end
			local pixels = fetched_pixels
			dependencies.run_in_slices(function(pause)
				local source_px, source_rgba16_channels, max_channel_value = pixels.packed_pixels, pixels.rgba16_channels, pixels.rgba16_channels and 65535 or 255
				local row, resampled_rows = memory.Doubles(source_width * 4), memory.Doubles(source_row_count * column_count * 4)
				local first_source_pixels, weights, weights_per_pixel = horizontal_axis.first_source_pixels, horizontal_axis.pixel_weights, horizontal_axis.weights_per_pixel
				for y = 0, source_row_count - 1 do
					for x = 0, source_width - 1 do
						local r, g, b, a
						if source_rgba16_channels then
							local offset = (y * source_width + x) * 4
							r, g, b, a = source_rgba16_channels:get(offset), source_rgba16_channels:get(offset + 1), source_rgba16_channels:get(offset + 2), source_rgba16_channels:get(offset + 3)
						else
							local value = source_px:get(y * source_width + x)
							r, g, b, a = floor(value / 65536) % 256, floor(value / 256) % 256, value % 256, floor(value / 2 ^ 24)
						end
						if has_alpha and has_straight_source_alpha then
							local opacity = a / max_channel_value
							r, g, b = r * opacity, g * opacity, b * opacity
						end
						row:set(x * 4, r)
						row:set(x * 4 + 1, g)
						row:set(x * 4 + 2, b)
						row:set(x * 4 + 3, a)
					end
					for x = 0, column_count - 1 do
						local r, g, b, a = 0, 0, 0, 0
						local offset, first_weight_index = (first_source_pixels:get(left + x) - first_source_column) * 4, (left + x) * weights_per_pixel
						for k = 0, weights_per_pixel - 1 do
							local weight = weights:get(first_weight_index + k)
							r, g, b, a = r + weight * row:get(offset), g + weight * row:get(offset + 1), b + weight * row:get(offset + 2), a + weight * row:get(offset + 3)
							offset = offset + 4
						end
						local destination_offset = (y * column_count + x) * 4
						resampled_rows:set(destination_offset, r)
						resampled_rows:set(destination_offset + 1, g)
						resampled_rows:set(destination_offset + 2, b)
						resampled_rows:set(destination_offset + 3, a)
					end
					pause()
				end
				-- From here on, values have the range of the result, because everything is read with 16 bits if the result has 16.
				local values_per_row = column_count * 4
				local sums = memory.Doubles(values_per_row)
				for y = first_row, end_row - 1 do
					local offset, first_weight_index = (vertical_axis.first_source_pixels:get(y) - first_source_row) * values_per_row, y * vertical_axis.weights_per_pixel
					for i = 0, values_per_row - 1 do sums:set(i, 0) end
					for k = 0, vertical_axis.weights_per_pixel - 1 do
						local weight = vertical_axis.pixel_weights:get(first_weight_index + k)
						for i = 0, values_per_row - 1 do sums:set(i, sums:get(i) + weight * resampled_rows:get(offset + i)) end
						offset = offset + values_per_row
					end
					local row_offset = (y + job.offset_y - area.y) * width + first_output_column
					for x = 0, column_count - 1 do
						local a = has_alpha and max(0, min(max_channel_value, floor(sums:get(x * 4 + 3) + 0.5))) or max_channel_value
						-- Bicubic weights can be negative, so values beside an edge can leave the valid range.
						local r, g, b = sums:get(x * 4), sums:get(x * 4 + 1), sums:get(x * 4 + 2)
						local highest = a
						if has_alpha and has_straight_source_alpha then
							local color_scale = a > 0 and max_channel_value / sums:get(x * 4 + 3) or 0
							r, g, b, highest = r * color_scale, g * color_scale, b * color_scale, max_channel_value
						end
						r, g, b = max(0, min(highest, floor(r + 0.5))), max(0, min(highest, floor(g + 0.5))), max(0, min(highest, floor(b + 0.5)))
						if rgba16_channels then
							local destination_offset = (row_offset + x) * 4
							rgba16_channels:set(destination_offset, r)
							rgba16_channels:set(destination_offset + 1, g)
							rgba16_channels:set(destination_offset + 2, b)
							rgba16_channels:set(destination_offset + 3, a)
						else px:set(row_offset + x, a * 2 ^ 24 + r * 65536 + g * 256 + b) end
					end
					pause()
				end
			end, function(resampling_error)
				if resampling_error then callback(nil, resampling_error) else resample_band(end_row) end
			end)
		end)
	end
	local is_covered = column_count == width and area.y >= job.offset_y and area.y + area.height <= job.offset_y + job.scaled_height_px
	dependencies.run_in_slices(function(pause)
		if is_covered or border == 0 then return end
		for y = 0, area.height - 1 do
			if rgba16_channels then for i = y * width * 4, (y + 1) * width * 4 - 1 do rgba16_channels:set(i, 65535) end else for i = y * width, (y + 1) * width - 1 do px:set(i, border) end end
			pause()
		end
	end, function(error_message)
		if error_message then callback(nil, error_message) else resample_band(top) end
	end)
end

local function get_scaled_offset(resize_plan)
	--: is(resize_plan, resizing.ResizePlan)
	--: returns(Number, Number)
	-- Integers, even if the image is cut on the left and has a border at the top.
	local function get_centered_offset(full_length, scaled_length)
		--: is(full_length, Number); is(scaled_length, Number)
		return floor((full_length - scaled_length) / 2)
	end
	return get_centered_offset(resize_plan.result_width, resize_plan.scaled_width), get_centered_offset(resize_plan.result_height, resize_plan.scaled_height)
end

-- create_resized_image(dependencies, source_image, source_rectangle, resize_plan): Returns this part of the image as the ResizePlan
-- describes it. The result is upright, whatever the EXIF orientation of the file is.
function M.create_resized_image(dependencies, source_image, source_rectangle, resize_plan)
	--: is(dependencies, ResizingDependencies); is(source_image, image_reader.OpenImage); is(source_rectangle, image_orientation.ImageRectangle); is(resize_plan, resizing.ResizePlan)
	--: returns(ResizedPart)
	-- Render vector images such as SVG larger, so that they are as sharp as possible.
	local enlargement_factor = max(1, min(2 ^ -source_image.finest_mipmap_level, ceil(max(resize_plan.scaled_width / source_rectangle.width, resize_plan.scaled_height / source_rectangle.height))))
	local horizontal_axis, vertical_axis = create_resampled_axis(dependencies.pixel_memory, source_rectangle.width * enlargement_factor, resize_plan.scaled_width), create_resampled_axis(dependencies.pixel_memory, source_rectangle.height * enlargement_factor, resize_plan.scaled_height)
	local x, y = get_scaled_offset(resize_plan)
	local function read_resized(read_options, read_callback)
		--: is(read_options, image_reader.ImageReadOptions); is(read_callback, image_reader.ImageReadCallback)
		--: returns()
		local full_rectangle = { x = 0, y = 0, width = resize_plan.result_width, height = resize_plan.result_height } --: is(full_rectangle, image_orientation.ImageRectangle)
		local area, has_16_bit_channels = read_options.crop_rectangle or full_rectangle, read_options.should_read_16_bit_channels == true
		local frame_duration_seconds, frame_durations_seconds = nil, nil --: is(frame_duration_seconds, Optional(Number)); is(frame_durations_seconds, Optional(List(Number)))
		resample_area(dependencies, { axis_across = horizontal_axis, axis_down = vertical_axis, offset_x = x, offset_y = y, scaled_width_px = resize_plan.scaled_width, scaled_height_px = resize_plan.scaled_height, border_argb = WHITE, may_be_transparent = source_image.has_alpha, has_straight_source_alpha = true, fetch_pixels = function(from_x, from_y, width, height, callback)
			if source_image.is_closed then return callback(nil, "the image is closed") end
			-- Whole pixels of the original, each of which has enlargement_factor pixels in each direction here.
			local left, top = floor(from_x / enlargement_factor), floor(from_y / enlargement_factor)
			local fetched_width, fetched_height = ceil((from_x + width) / enlargement_factor) - left, ceil((from_y + height) / enlargement_factor) - top
			local request = { frame_number = read_options.frame_number, crop_rectangle = { x = source_rectangle.x + left, y = source_rectangle.y + top, width = fetched_width, height = fetched_height }, output_size = { width = fetched_width * enlargement_factor, height = fetched_height * enlargement_factor }, should_keep_stored_colors = true, should_read_16_bit_channels = has_16_bit_channels and enlargement_factor == 1 } --: is(request, image_reader.ImageReadOptions)
			source_image:read(request, function(image, error_message)
				if not image then return callback(nil, error_message) end
				frame_duration_seconds, frame_durations_seconds = image.frame_duration_seconds, image.frame_durations_seconds
				if enlargement_factor == 1 then return callback({ packed_pixels = image.pixels, rgba16_channels = image.rgba16_pixels }, nil) end
				local px = dependencies.pixel_memory.UInt32s(width * height)
				for row = 0, height - 1 do px:copy(row * width, image.pixels, (row + from_y - top * enlargement_factor) * image.width + from_x - left * enlargement_factor, width) end
				callback({ packed_pixels = px, rgba16_channels = nil }, nil)
			end)
		end }, area, has_16_bit_channels, function(pixels, error_message)
			if not pixels then return read_callback(nil, error_message) end
			read_callback({ pixels = pixels.packed_pixels, rgba16_pixels = pixels.rgba16_channels, width = area.width, height = area.height, frame_number = read_options.frame_number or 0, frame_duration_seconds = frame_duration_seconds, frame_durations_seconds = frame_durations_seconds, full_width = resize_plan.result_width, full_height = resize_plan.result_height, image_info = nil }, nil)
		end)
	end
	return { resize_plan = resize_plan, read_resized = read_resized }
end

-- resize_overlay(dependencies, render_overlay, source_rectangle, resize_plan): Returns a RenderOverlay (image.image_reader) that resizes
-- the result of another one in the same way as the image.
function M.resize_overlay(dependencies, render_overlay, source_rectangle, resize_plan)
	--: is(dependencies, ResizingDependencies); is(render_overlay, image_reader.RenderOverlay); is(source_rectangle, image_orientation.ImageRectangle); is(resize_plan, resizing.ResizePlan)
	--: returns(image_reader.RenderOverlay)
	local memory = dependencies.pixel_memory
	local horizontal_axis, vertical_axis = create_resampled_axis(memory, source_rectangle.width, resize_plan.scaled_width), create_resampled_axis(memory, source_rectangle.height, resize_plan.scaled_height)
	local x, y = get_scaled_offset(resize_plan)
	-- Not in slices, because a RenderOverlay returns its pixels immediately.
	local blocking_dependencies = { pixel_memory = memory, run_in_slices = function(f, callback)
		f(function() end)
		callback(nil)
	end } --: is(blocking_dependencies, ResizingDependencies)
	return function(area)
		local resized_pixels = memory.UInt32s(area.width * area.height)
		resample_area(blocking_dependencies, { axis_across = horizontal_axis, axis_down = vertical_axis, offset_x = x, offset_y = y, scaled_width_px = resize_plan.scaled_width, scaled_height_px = resize_plan.scaled_height, border_argb = 0, may_be_transparent = true, has_straight_source_alpha = false, fetch_pixels = function(from_x, from_y, width, height, callback)
			callback({ packed_pixels = render_overlay({ x = source_rectangle.x + from_x, y = source_rectangle.y + from_y, width = width, height = height }), rgba16_channels = nil }, nil)
		end }, area, false, function(pixels) if pixels then resized_pixels = pixels.packed_pixels end end)
		return resized_pixels
	end
end

return M
