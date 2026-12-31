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
local scalings = require("draw.resampling")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- The pixels that are read at once, if a single row doesn't need more.
local BAND = 2 ^ 21
local WHITE = 0xffffffff
local CUBIC = scalings.bicubic.larger

--: ResizingTools = { pixel_memory = memories.Memory, run_in_slices = Function({ Function({ Function({}, {}) }, {}), Function({ Optional(String) }, {}) }, {}) }
--: ResizedPart = { resize_plan = resizing.ResizePlan, read_resized = Function({ pictures.ImageReadOptions, pictures.ImageReadCallback }, {}) }
-- Pixel i is the sum of `pixels_each` ones of the source, from first_pixels[i] on, times pixel_weights[i * pixels_each...].
--: ResampledAxis = { first_pixels = memories.Int32s, pixel_weights = memories.Doubles, pixels_each = Number }
-- argb_pixels: 0xAARRGGBB, or deep_channels: red, green, blue, alpha.
--: RawPixels = { argb_pixels = memories.UInt32s, deep_channels = Optional(memories.UInt16s) }
-- fetch_pixels(x, y, width, height, told): these pixels of the source.
-- begins_x, begins_y: where the scaled picture begins in the result, negative where it's cut. beside_argb: the value of what is beside it. is_unmultiplied: the colors aren't premultiplied
--: Resampling = { axis_across = ResampledAxis, axis_down = ResampledAxis, begins_x = Number, begins_y = Number, all_columns = Number, all_rows = Number, beside_argb = Number, may_be_transparent = Boolean, is_unmultiplied = Boolean, fetch_pixels = Function({ Number, Number, Number, Number, Function({ Optional(RawPixels), Optional(String) }, {}) }, {}) }

local function axis(memory, from, to)
	--: is(memory, memories.Memory); is(from, Number); is(to, Number)
	--: returns(ResampledAxis)
	local ratio = from / to
	local stretch = max(1, ratio)
	local reach = CUBIC.support_radius * stretch
	local count = min(from, from == to and 1 or 2 * ceil(reach))
	local froms, weights = memory.Int32s(to), memory.Doubles(to * count)
	for i = 0, to - 1 do
		local center = (i + 0.5) * ratio - 0.5
		local first = from == to and i or max(0, min(from - count, floor(center) - ceil(reach) + 1))
		local sum = 0
		froms:set(i, first)
		for k = 0, count - 1 do
			local weight = CUBIC.weight((first + k - center) / stretch, stretch)
			weights:set(i * count + k, weight)
			sum = sum + weight
		end
		for k = 0, count - 1 do weights:set(i * count + k, weights:get(i * count + k) / sum) end
	end
	return { first_pixels = froms, pixel_weights = weights, pixels_each = count }
end

-- The pixels of an area of the result, into argb_pixels or deep_channels.
local function scale(tools, it, area, is_deep, done)
	--: is(tools, ResizingTools); is(it, Resampling); is(area, pictures.ImageRectangle); is(is_deep, Boolean); is(done, Function({ Optional(RawPixels), Optional(String) }, {}))
	--: returns()
	local memory, width = tools.pixel_memory, area.width
	local px, deep = memory.UInt32s(is_deep and 0 or width * area.height), is_deep and memory.UInt16s(width * area.height * 4) or nil
	local border = it.beside_argb
	-- The columns that show something of the picture, counted in the scaled one, and where its first one goes.
	local left, right = max(0, area.x - it.begins_x), min(it.all_columns, area.x + width - it.begins_x)
	local to_x, columns = left + it.begins_x - area.x, max(0, right - left)
	local across, down = it.axis_across, it.axis_down
	local source_from, source_to = 0, 0
	if columns > 0 then source_from, source_to = across.first_pixels:get(left), across.first_pixels:get(right - 1) + across.pixels_each end
	local source_wide = source_to - source_from
	local top, bottom = max(0, area.y - it.begins_y), min(it.all_rows, area.y + area.height - it.begins_y)
	local has_alpha, is_straight = it.may_be_transparent, it.is_unmultiplied

	local function band(from)
		--: is(from, Number)
		--: returns()
		if columns == 0 or from >= bottom then return done({ argb_pixels = px, deep_channels = deep }, nil) end
		local first, to = down.first_pixels:get(from), from + 1
		while to < bottom and (down.first_pixels:get(to) + down.pixels_each - first) * source_wide <= BAND do to = to + 1 end
		local rows = down.first_pixels:get(to - 1) + down.pixels_each - first
		it.fetch_pixels(source_from, first, source_wide, rows, function(got, error_message)
			if not got then return done(nil, error_message) end
			local pixels = got
			tools.run_in_slices(function(pause)
				local its_px, its_deep, most = pixels.argb_pixels, pixels.deep_channels, pixels.deep_channels and 65535 or 255
				local row, middle = memory.Doubles(source_wide * 4), memory.Doubles(rows * columns * 4)
				local froms, weights, count = across.first_pixels, across.pixel_weights, across.pixels_each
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
				for y = from, to - 1 do
					local offset, by = (down.first_pixels:get(y) - first) * all, y * down.pixels_each
					for i = 0, all - 1 do sums:set(i, 0) end
					for k = 0, down.pixels_each - 1 do
						local weight = down.pixel_weights:get(by + k)
						for i = 0, all - 1 do sums:set(i, sums:get(i) + weight * middle:get(offset + i)) end
						offset = offset + all
					end
					local out = (y + it.begins_y - area.y) * width + to_x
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
						if deep then
							local to_ = (out + x) * 4
							deep:set(to_, r)
							deep:set(to_ + 1, g)
							deep:set(to_ + 2, b)
							deep:set(to_ + 3, a)
						else px:set(out + x, a * 2 ^ 24 + r * 65536 + g * 256 + b) end
					end
					pause()
				end
			end, function(trouble)
				if trouble then done(nil, trouble) else band(to) end
			end)
		end)
	end
	local is_covered = columns == width and area.y >= it.begins_y and area.y + area.height <= it.begins_y + it.all_rows
	tools.run_in_slices(function(pause)
		if is_covered or border == 0 then return end
		for y = 0, area.height - 1 do
			if deep then for i = y * width * 4, (y + 1) * width * 4 - 1 do deep:set(i, 65535) end else for i = y * width, (y + 1) * width - 1 do px:set(i, border) end end
			pause()
		end
	end, function(error_message)
		if error_message then done(nil, error_message) else band(top) end
	end)
end

local function placed(plan)
	--: is(plan, resizing.ResizePlan)
	--: returns(Number, Number)
	-- Whole pixels, also if it's cut on the left and has a border at the top.
	local function begins(all, own)
		--: is(all, Number); is(own, Number)
		return floor((all - own) / 2)
	end
	return begins(plan.result_width, plan.scaled_width), begins(plan.result_height, plan.scaled_height)
end


function M.new(tools, picture, part, plan)
	--: is(tools, ResizingTools); is(picture, pictures.Picture); is(part, pictures.ImageRectangle); is(plan, resizing.ResizePlan)
	--: returns(ResizedPart)
	-- One without pixels, such as an SVG, is drawn larger, so that it's as sharp as it can be.
	local by = max(1, min(2 ^ -picture.finest_mipmap_level, ceil(max(plan.scaled_width / part.width, plan.scaled_height / part.height))))
	local across, down = axis(tools.pixel_memory, part.width * by, plan.scaled_width), axis(tools.pixel_memory, part.height * by, plan.scaled_height)
	local x, y = placed(plan)
	local function read_resized(wanted, done)
		--: is(wanted, pictures.ImageReadOptions); is(done, pictures.ImageReadCallback)
		--: returns()
		local all = { x = 0, y = 0, width = plan.result_width, height = plan.result_height } --: is(all, pictures.ImageRectangle)
		local area, is_deep = wanted.crop_rectangle or all, wanted.should_read_16_bit_channels == true
		local length, lengths = nil, nil --: is(length, Optional(Number)); is(lengths, Optional(List(Number)))
		scale(tools, { axis_across = across, axis_down = down, begins_x = x, begins_y = y, all_columns = plan.scaled_width, all_rows = plan.scaled_height, beside_argb = WHITE, may_be_transparent = picture.has_alpha, is_unmultiplied = true, fetch_pixels = function(from_x, from_y, width, height, callback)
			if picture.is_closed then return callback(nil, "the image is closed") end
			-- Whole pixels of the picture, of which each is `by` ones here.
			local left, top = floor(from_x / by), floor(from_y / by)
			local own_wide, own_high = ceil((from_x + width) / by) - left, ceil((from_y + height) / by) - top
			local request = { frame_number = wanted.frame_number, crop_rectangle = { x = part.x + left, y = part.y + top, width = own_wide, height = own_high }, output_size = { width = own_wide * by, height = own_high * by }, should_keep_stored_colors = true, should_read_16_bit_channels = is_deep and by == 1 } --: is(request, pictures.ImageReadOptions)
			picture:read(request, function(image, error_message)
				if not image then return callback(nil, error_message) end
				length, lengths = image.frame_duration_seconds, image.frame_durations_seconds
				if by == 1 then return callback({ argb_pixels = image.px, deep_channels = image.rgba16_pixels }, nil) end
				local px = tools.pixel_memory.UInt32s(width * height)
				for row = 0, height - 1 do px:copy(row * width, image.px, (row + from_y - top * by) * image.w + from_x - left * by, width) end
				callback({ argb_pixels = px, deep_channels = nil }, nil)
			end)
		end }, area, is_deep, function(pixels, error_message)
			if not pixels then return done(nil, error_message) end
			done({ px = pixels.argb_pixels, rgba16_pixels = pixels.deep_channels, w = area.width, h = area.height, frame_number = wanted.frame_number or 0, frame_duration_seconds = length, frame_durations_seconds = lengths, full_width = plan.result_width, full_height = plan.result_height, image_info = nil }, nil)
		end)
	end
	return { resize_plan = plan, read_resized = read_resized }
end

function M.resize_overlay(tools, over, part, plan)
	--: is(tools, ResizingTools); is(over, Function({ pictures.ImageRectangle }, { memories.UInt32s })); is(part, pictures.ImageRectangle); is(plan, resizing.ResizePlan)
	--: returns(Function({ pictures.ImageRectangle }, { memories.UInt32s }))
	local memory = tools.pixel_memory
	local across, down = axis(memory, part.width, plan.scaled_width), axis(memory, part.height, plan.scaled_height)
	local x, y = placed(plan)
	-- At once, as whoever asks wants it.
	local at_once = { pixel_memory = memory, run_in_slices = function(f, callback)
		f(function() end)
		callback(nil)
	end } --: is(at_once, ResizingTools)
	return function(area)
		local out = memory.UInt32s(area.width * area.height)
		scale(at_once, { axis_across = across, axis_down = down, begins_x = x, begins_y = y, all_columns = plan.scaled_width, all_rows = plan.scaled_height, beside_argb = 0, may_be_transparent = true, is_unmultiplied = false, fetch_pixels = function(from_x, from_y, width, height, callback)
			callback({ argb_pixels = over({ x = part.x + from_x, y = part.y + from_y, width = width, height = height }), deep_channels = nil }, nil)
		end }, area, false, function(pixels) if pixels then out = pixels.argb_pixels end end)
		return out
	end
end

return M
