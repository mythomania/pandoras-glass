-- A picture at another width and height, for who writes a file of it (image.crop_file): made from the values that are stored, with up to 16 bits per color, some rows at a time.
--
--   resized.new(tools, picture, part, plan) -> a ResizedPart: this part of the picture, as the ResizePlan (image.resizing) says. It's upright, however the file is turned. tools: pixel_memory; run_in_slices(f, told): runs f(pause) a few ms at a time
--     read_resized(wanted, done): as Picture:read, but only of its own size, and only as it's stored
--     resize_plan: the plan
--   resized.over(tools, over, part, plan) -> the same for what is drawn over the picture (image.crop_file's Over)
--
-- Colors count as much as they're opaque: otherwise those of transparent pixels, which nobody has seen, would be at every edge.
local memories = require("bind.memory")
local pictures = require("image.image")
local resizing = require("image.resizing")
local resampling = require("draw.resampling")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- The pixels that are read at once, if a single row doesn't need more.
local MAX_BAND_PIXELS = 2 ^ 21
local WHITE = 0xffffffff
local BICUBIC_FILTER = resampling.bicubic.larger

--: ResizingDependencies = { pixel_memory = memories.Memory, run_in_slices = Function({ Function({ Function({}, {}) }, {}), Function({ Optional(String) }, {}) }, {}) }
--: ResizedPart = { resize_plan = resizing.ResizePlan, read_resized = Function({ pictures.ImageReadOptions, pictures.ImageReadCallback }, {}) }
-- Pixel i is the sum of `pixels_each` ones of the source, from first_pixels[i] on, times pixel_weights[i * pixels_each...].
--: ResampledAxis = { first_source_pixels = memories.Int32s, pixel_weights = memories.Doubles, weights_per_pixel = Number }
-- argb_pixels: 0xAARRGGBB, or deep_channels: red, green, blue, alpha.
--: SourcePixels = { packed_pixels = memories.UInt32s, rgba16_channels = Optional(memories.UInt16s) }
-- fetch_pixels(x, y, width, height, told): these pixels of the source.
-- begins_x, begins_y: where the scaled picture begins in the result, negative where it's cut. beside_argb: the value of what is beside it. is_unmultiplied: the colors aren't premultiplied
--: ResamplingJob = { axis_across = ResampledAxis, axis_down = ResampledAxis, offset_x = Number, offset_y = Number, scaled_width_px = Number, scaled_height_px = Number, border_argb = Number, may_be_transparent = Boolean, has_straight_alpha = Boolean, fetch_pixels = Function({ Number, Number, Number, Number, Function({ Optional(SourcePixels), Optional(String) }, {}) }, {}) }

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

-- The pixels of an area of the result, into argb_pixels or deep_channels.
local function resample_area(tools, job, area, has_16_bit_channels, callback)
	--: is(tools, ResizingDependencies); is(job, ResamplingJob); is(area, pictures.ImageRectangle); is(has_16_bit_channels, Boolean); is(callback, Function({ Optional(SourcePixels), Optional(String) }, {}))
	--: returns()
	local memory, width = tools.pixel_memory, area.width
	local px, rgba16_channels = memory.UInt32s(has_16_bit_channels and 0 or width * area.height), has_16_bit_channels and memory.UInt16s(width * area.height * 4) or nil
	local border = job.border_argb
	-- The columns that show something of the picture, counted in the scaled one, and where its first one goes.
	local left, right = max(0, area.x - job.offset_x), min(job.scaled_width_px, area.x + width - job.offset_x)
	local to_x, columns = left + job.offset_x - area.x, max(0, right - left)
	local across, down = job.axis_across, job.axis_down
	local source_from, source_to = 0, 0
	if columns > 0 then source_from, source_to = across.first_source_pixels:get(left), across.first_source_pixels:get(right - 1) + across.weights_per_pixel end
	local source_wide = source_to - source_from
	local top, bottom = max(0, area.y - job.offset_y), min(job.scaled_height_px, area.y + area.height - job.offset_y)
	local has_alpha, is_straight = job.may_be_transparent, job.has_straight_alpha

	local function resample_band(first_row)
		--: is(first_row, Number)
		--: returns()
		if columns == 0 or first_row >= bottom then return callback({ packed_pixels = px, rgba16_channels = rgba16_channels }, nil) end
		local first_source_row, end_row = down.first_source_pixels:get(first_row), first_row + 1
		while end_row < bottom and (down.first_source_pixels:get(end_row) + down.weights_per_pixel - first_source_row) * source_wide <= MAX_BAND_PIXELS do end_row = end_row + 1 end
		local rows = down.first_source_pixels:get(end_row - 1) + down.weights_per_pixel - first_source_row
		job.fetch_pixels(source_from, first_source_row, source_wide, rows, function(fetched_pixels, error_message)
			if not fetched_pixels then return callback(nil, error_message) end
			local pixels = fetched_pixels
			tools.run_in_slices(function(pause)
				local its_px, its_deep, most = pixels.packed_pixels, pixels.rgba16_channels, pixels.rgba16_channels and 65535 or 255
				local row, middle = memory.Doubles(source_wide * 4), memory.Doubles(rows * columns * 4)
				local froms, weights, count = across.first_source_pixels, across.pixel_weights, across.weights_per_pixel
				for y = 0, rows - 1 do
					for x = 0, source_wide - 1 do
						local r, g, b, a
						if its_deep then
							local offset = (y * source_wide + x) * 4
							r, g, b, a = its_deep:get(offset), its_deep:get(offset + 1), its_deep:get(offset + 2), its_deep:get(offset + 3)
						else
							local value = its_px:get(y * source_wide + x)
							r, g, b, a = floor(value / 65536) % 256, floor(value / 256) % 256, value % 256, floor(value / 2 ^ 24)
						end
						if has_alpha and is_straight then
							local share = a / most
							r, g, b = r * share, g * share, b * share
						end
						row:set(x * 4, r)
						row:set(x * 4 + 1, g)
						row:set(x * 4 + 2, b)
						row:set(x * 4 + 3, a)
					end
					for x = 0, columns - 1 do
						local r, g, b, a = 0, 0, 0, 0
						local offset, by = (froms:get(left + x) - source_from) * 4, (left + x) * count
						for k = 0, count - 1 do
							local weight = weights:get(by + k)
							r, g, b, a = r + weight * row:get(offset), g + weight * row:get(offset + 1), b + weight * row:get(offset + 2), a + weight * row:get(offset + 3)
							offset = offset + 4
						end
						local to_ = (y * columns + x) * 4
						middle:set(to_, r)
						middle:set(to_ + 1, g)
						middle:set(to_ + 2, b)
						middle:set(to_ + 3, a)
					end
					pause()
				end
				-- From here on in what the result has: with 16 bits everything is read with 16.
				local all = columns * 4
				local sums = memory.Doubles(all)
				for y = first_row, end_row - 1 do
					local offset, by = (down.first_source_pixels:get(y) - first_source_row) * all, y * down.weights_per_pixel
					for i = 0, all - 1 do sums:set(i, 0) end
					for k = 0, down.weights_per_pixel - 1 do
						local weight = down.pixel_weights:get(by + k)
						for i = 0, all - 1 do sums:set(i, sums:get(i) + weight * middle:get(offset + i)) end
						offset = offset + all
					end
					local out = (y + job.offset_y - area.y) * width + to_x
					for x = 0, columns - 1 do
						local a = has_alpha and max(0, min(most, floor(sums:get(x * 4 + 3) + 0.5))) or most
						-- The cubic weights go below 0 beside an edge.
						local r, g, b = sums:get(x * 4), sums:get(x * 4 + 1), sums:get(x * 4 + 2)
						local highest = a
						if has_alpha and is_straight then
							local by_alpha = a > 0 and most / sums:get(x * 4 + 3) or 0
							r, g, b, highest = r * by_alpha, g * by_alpha, b * by_alpha, most
						end
						r, g, b = max(0, min(highest, floor(r + 0.5))), max(0, min(highest, floor(g + 0.5))), max(0, min(highest, floor(b + 0.5)))
						if rgba16_channels then
							local to_ = (out + x) * 4
							rgba16_channels:set(to_, r)
							rgba16_channels:set(to_ + 1, g)
							rgba16_channels:set(to_ + 2, b)
							rgba16_channels:set(to_ + 3, a)
						else px:set(out + x, a * 2 ^ 24 + r * 65536 + g * 256 + b) end
					end
					pause()
				end
			end, function(trouble)
				if trouble then callback(nil, trouble) else resample_band(end_row) end
			end)
		end)
	end
	local is_covered = columns == width and area.y >= job.offset_y and area.y + area.height <= job.offset_y + job.scaled_height_px
	tools.run_in_slices(function(pause)
		if is_covered or border == 0 then return end
		for y = 0, area.height - 1 do
			if rgba16_channels then for i = y * width * 4, (y + 1) * width * 4 - 1 do rgba16_channels:set(i, 65535) end else for i = y * width, (y + 1) * width - 1 do px:set(i, border) end end
			pause()
		end
	end, function(error_message)
		if error_message then callback(nil, error_message) else resample_band(top) end
	end)
end

local function get_scaled_offset(plan)
	--: is(plan, resizing.ResizePlan)
	--: returns(Number, Number)
	-- Whole pixels, also if it's cut on the left and has a border at the top.
	local function get_centered_offset(full_length, scaled_length)
		--: is(full_length, Number); is(scaled_length, Number)
		return floor((full_length - scaled_length) / 2)
	end
	return get_centered_offset(plan.result_width, plan.scaled_width), get_centered_offset(plan.result_height, plan.scaled_height)
end


function M.create_resized_image(tools, picture, source_rectangle, plan)
	--: is(tools, ResizingDependencies); is(picture, pictures.OpenImage); is(source_rectangle, pictures.ImageRectangle); is(plan, resizing.ResizePlan)
	--: returns(ResizedPart)
	-- One without pixels, such as an SVG, is drawn larger, so that it's as sharp as it can be.
	local enlargement_factor = max(1, min(2 ^ -picture.finest_mipmap_level, ceil(max(plan.scaled_width / source_rectangle.width, plan.scaled_height / source_rectangle.height))))
	local horizontal_axis, vertical_axis = create_resampled_axis(tools.pixel_memory, source_rectangle.width * enlargement_factor, plan.scaled_width), create_resampled_axis(tools.pixel_memory, source_rectangle.height * enlargement_factor, plan.scaled_height)
	local x, y = get_scaled_offset(plan)
	local function read_resized(read_options, read_callback)
		--: is(read_options, pictures.ImageReadOptions); is(read_callback, pictures.ImageReadCallback)
		--: returns()
		local full_rectangle = { x = 0, y = 0, width = plan.result_width, height = plan.result_height } --: is(full_rectangle, pictures.ImageRectangle)
		local area, is_deep = read_options.crop_rectangle or full_rectangle, read_options.should_read_16_bit_channels == true
		local length, lengths = nil, nil --: is(length, Optional(Number)); is(lengths, Optional(List(Number)))
		resample_area(tools, { axis_across = horizontal_axis, axis_down = vertical_axis, offset_x = x, offset_y = y, scaled_width_px = plan.scaled_width, scaled_height_px = plan.scaled_height, border_argb = WHITE, may_be_transparent = picture.has_alpha, has_straight_alpha = true, fetch_pixels = function(from_x, from_y, width, height, callback)
			if picture.is_closed then return callback(nil, "the image is closed") end
			-- Whole pixels of the picture, of which each is `by` ones here.
			local left, top = floor(from_x / enlargement_factor), floor(from_y / enlargement_factor)
			local own_wide, own_high = ceil((from_x + width) / enlargement_factor) - left, ceil((from_y + height) / enlargement_factor) - top
			local request = { frame_number = read_options.frame_number, crop_rectangle = { x = source_rectangle.x + left, y = source_rectangle.y + top, width = own_wide, height = own_high }, output_size = { width = own_wide * enlargement_factor, height = own_high * enlargement_factor }, should_keep_stored_colors = true, should_read_16_bit_channels = is_deep and enlargement_factor == 1 } --: is(request, pictures.ImageReadOptions)
			picture:read(request, function(image, error_message)
				if not image then return callback(nil, error_message) end
				length, lengths = image.frame_duration_seconds, image.frame_durations_seconds
				if enlargement_factor == 1 then return callback({ packed_pixels = image.px, rgba16_channels = image.rgba16_pixels }, nil) end
				local px = tools.pixel_memory.UInt32s(width * height)
				for row = 0, height - 1 do px:copy(row * width, image.px, (row + from_y - top * enlargement_factor) * image.w + from_x - left * enlargement_factor, width) end
				callback({ packed_pixels = px, rgba16_channels = nil }, nil)
			end)
		end }, area, is_deep, function(pixels, error_message)
			if not pixels then return read_callback(nil, error_message) end
			read_callback({ px = pixels.packed_pixels, rgba16_pixels = pixels.rgba16_channels, w = area.width, h = area.height, frame_number = read_options.frame_number or 0, frame_duration_seconds = length, frame_durations_seconds = lengths, full_width = plan.result_width, full_height = plan.result_height, image_info = nil }, nil)
		end)
	end
	return { resize_plan = plan, read_resized = read_resized }
end

function M.resize_overlay(tools, over, part, plan)
	--: is(tools, ResizingDependencies); is(over, Function({ pictures.ImageRectangle }, { memories.UInt32s })); is(part, pictures.ImageRectangle); is(plan, resizing.ResizePlan)
	--: returns(Function({ pictures.ImageRectangle }, { memories.UInt32s }))
	local memory = tools.pixel_memory
	local across, down = create_resampled_axis(memory, part.width, plan.scaled_width), create_resampled_axis(memory, part.height, plan.scaled_height)
	local x, y = get_scaled_offset(plan)
	-- At once, as whoever asks wants it.
	local at_once = { pixel_memory = memory, run_in_slices = function(f, callback)
		f(function() end)
		callback(nil)
	end } --: is(at_once, ResizingDependencies)
	return function(area)
		local out = memory.UInt32s(area.width * area.height)
		resample_area(at_once, { axis_across = across, axis_down = down, offset_x = x, offset_y = y, scaled_width_px = plan.scaled_width, scaled_height_px = plan.scaled_height, border_argb = 0, may_be_transparent = true, has_straight_alpha = false, fetch_pixels = function(from_x, from_y, width, height, callback)
			callback({ packed_pixels = over({ x = part.x + from_x, y = part.y + from_y, width = width, height = height }), rgba16_channels = nil }, nil)
		end }, area, false, function(pixels) if pixels then out = pixels.packed_pixels end end)
		return out
	end
end

return M
