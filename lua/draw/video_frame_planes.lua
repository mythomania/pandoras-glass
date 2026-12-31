-- Video frames as decoders return them: one plane with the luma of each pixel (Y), and the chroma (Cb, Cr) in two more planes or in one,
-- usually with fewer samples. The graphics card converts them (data/shaders/planes.frag, for draw.gpu_painter); without one,
-- convert_to_image does.
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- A sample takes 1 byte if bits_per_sample and unused_low_bits are at most 8 together, otherwise 2, the lower one first.
-- chroma_sample_stride: 1: Cb and Cr have a plane each. 2: they alternate in one plane.
-- chroma_shift_x, chroma_shift_y: the chroma planes have 2^shift times fewer columns and rows, rounded up.
-- chroma_siting_x, chroma_siting_y: 0: a chroma sample lies at the first of the pixels that it belongs to. 1: in the middle of them.
-- matrix_index: into MATRICES. has_full_range: whether the samples use the full range, not the limited one.
--: VideoFrameFormat = {
--:   width = Number, height = Number, bits_per_sample = Number, unused_low_bits = Number, chroma_sample_stride = Number,
--:   chroma_shift_x = Number, chroma_shift_y = Number, chroma_siting_x = Number, chroma_siting_y = Number,
--:   matrix_index = Number, has_full_range = Boolean,
--: }
-- sample_data: the rows of Y, then those of the chroma planes, Cb first, without padding.
-- clockwise_quarter_turns: how the frame has to be rotated to be shown.
--: VideoFramePlanes = {
--:   sample_data = memories.UInt32s, clockwise_quarter_turns = Number,
--:   width = Number, height = Number, bits_per_sample = Number, unused_low_bits = Number, chroma_sample_stride = Number,
--:   chroma_shift_x = Number, chroma_shift_y = Number, chroma_siting_x = Number, chroma_siting_y = Number,
--:   matrix_index = Number, has_full_range = Boolean,
--: }
--: extends(VideoFramePlanes, VideoFrameFormat)
-- cb_offset, cr_offset: in bytes. chroma_width: in samples of one color. size_bytes: of all planes.
--: PlaneLayout = {
--:   bytes_per_sample = Number, luma_bytes_per_row = Number, cb_offset = Number, cr_offset = Number,
--:   chroma_bytes_per_row = Number, chroma_width = Number, chroma_height = Number, size_bytes = Number,
--: }

local M = {}

-- The factors of red and blue in Y: ITU-T H.273, table 4. BT.709, BT.601, FCC, SMPTE 240M, BT.2020.
M.MATRICES = { { 0.2126, 0.0722 }, { 0.299, 0.114 }, { 0.3, 0.11 }, { 0.212, 0.087 }, { 0.2627, 0.0593 } }
--: is(M.MATRICES, List({ Number, Number }))
-- In each direction, for a pixel of the result. gpu.interface has the same limit.
local MAX_AVERAGED_PIXELS = 32
M.MAX_AVERAGED_PIXELS = MAX_AVERAGED_PIXELS
-- pack_format has 16 bits for each side.
M.MAX_SIDE_LENGTH = 2 ^ 16 - 1

function M.calculate_layout(frame)
	--: is(frame, VideoFrameFormat)
	--: returns(PlaneLayout)
	local bytes_per_sample = frame.bits_per_sample + frame.unused_low_bits > 8 and 2 or 1
	local chroma_width, chroma_height = ceil(frame.width / 2 ^ frame.chroma_shift_x), ceil(frame.height / 2 ^ frame.chroma_shift_y)
	local luma_bytes_per_row, chroma_bytes_per_row = frame.width * bytes_per_sample, chroma_width * bytes_per_sample * frame.chroma_sample_stride
	local cb_offset = luma_bytes_per_row * frame.height
	return { bytes_per_sample = bytes_per_sample, luma_bytes_per_row = luma_bytes_per_row, cb_offset = cb_offset, cr_offset = frame.chroma_sample_stride == 2 and cb_offset + bytes_per_sample or cb_offset + chroma_bytes_per_row * chroma_height, chroma_bytes_per_row = chroma_bytes_per_row, chroma_width = chroma_width, chroma_height = chroma_height,
		size_bytes = cb_offset + chroma_bytes_per_row * chroma_height * (frame.chroma_sample_stride == 2 and 1 or 2) }
end

-- The smallest and the largest value of each field, in the order in which pack_format writes them.
local PACKED_FIELD_RANGES = { { 8, 16 }, { 0, 8 }, { 1, 2 }, { 0, 2 }, { 0, 2 }, { 0, 1 }, { 0, 1 }, { 1, #M.MATRICES }, { 0, 1 } }
--: is(PACKED_FIELD_RANGES, List({ Number, Number }))

-- Two whole numbers that say everything about a frame except its samples and its rotation.
function M.pack_format(frame)
	--: is(frame, VideoFrameFormat)
	--: returns(Number, Number)
	local format = 0
	for index, value in ipairs({ frame.bits_per_sample, frame.unused_low_bits, frame.chroma_sample_stride, frame.chroma_shift_x, frame.chroma_shift_y, frame.chroma_siting_x, frame.chroma_siting_y, frame.matrix_index, frame.has_full_range and 1 or 0 }) do
		format = format + value * 32 ^ (index - 1)
	end
	return format, frame.width * 2 ^ 16 + frame.height
end

-- Returns nil if the numbers are invalid.
function M.unpack_format(format, size)
	--: is(format, Number); is(size, Number)
	--: returns(Optional(VideoFrameFormat))
	local values = {} --: is(values, List(Number))
	for index, range in ipairs(PACKED_FIELD_RANGES) do
		local value = floor(format / 32 ^ (index - 1)) % 32
		if value < range[1] or value > range[2] then return nil end
		values[index] = value
	end
	local width, height = floor(size / 2 ^ 16), size % 2 ^ 16
	if format < 0 or format >= 32 ^ #PACKED_FIELD_RANGES or width < 1 or width > M.MAX_SIDE_LENGTH or height < 1 then return nil end
	local bits_per_sample, unused_low_bits = values[1] or 8, values[2] or 0
	if bits_per_sample + unused_low_bits > 16 then return nil end
	return { width = width, height = height, bits_per_sample = bits_per_sample, unused_low_bits = unused_low_bits, chroma_sample_stride = values[3] or 1, chroma_shift_x = values[4] or 0, chroma_shift_y = values[5] or 0, chroma_siting_x = values[6] or 0,
		chroma_siting_y = values[7] or 0, matrix_index = values[8] or 1, has_full_range = values[9] == 1 }
end

-- Returns 12 numbers: for red, green and blue the factors of Y, Cb and Cr, and what is added. The colors are from 0 to 1.
function M.calculate_rgb_coefficients(frame)
	--: is(frame, VideoFrameFormat)
	--: returns(List(Number))
	local luma_shares = M.MATRICES[frame.matrix_index] or { 0.2126, 0.0722 }
	local red_share, blue_share = luma_shares[1], luma_shares[2]
	local green_share = 1 - red_share - blue_share
	-- ITU-R BT.2100, table 9: limited levels are those of 8 bits times a power of 2, full ones reach the largest value.
	local eight_bit_step, largest_value = 2 ^ (frame.bits_per_sample - 8 + frame.unused_low_bits), (2 ^ frame.bits_per_sample - 1) * 2 ^ frame.unused_low_bits
	local black_level, luma_factor, chroma_factor = frame.has_full_range and 0 or 16 * eight_bit_step, frame.has_full_range and 1 / largest_value or 1 / (219 * eight_bit_step), frame.has_full_range and 1 / largest_value or 1 / (224 * eight_bit_step)
	local chroma_factors = { { 0, 2 * (1 - red_share) * chroma_factor }, { -2 * blue_share * (1 - blue_share) / green_share * chroma_factor, -2 * red_share * (1 - red_share) / green_share * chroma_factor }, { 2 * (1 - blue_share) * chroma_factor, 0 } }
	--: is(chroma_factors, List({ Number, Number }))
	local coefficients = {}
	--: is(coefficients, List(Number))
	for _, row in ipairs(chroma_factors) do
		local cb_factor, cr_factor, count = row[1], row[2], #coefficients
		coefficients[count + 1], coefficients[count + 2], coefficients[count + 3], coefficients[count + 4] = luma_factor, cb_factor, cr_factor, -black_level * luma_factor - 128 * eight_bit_step * (cb_factor + cr_factor)
	end
	return coefficients
end

-- The size of the smallest converted image that averages the same whole number of the frame's pixels for each of its own, at most
-- frame_pixels_per_pixel in each direction. An image that is drawn in this size isn't resampled twice.
function M.calculate_converted_size(frame, frame_pixels_per_pixel)
	--: is(frame, VideoFramePlanes); is(frame_pixels_per_pixel, Number)
	--: returns(Number, Number)
	-- The tolerance is for boxes that were rounded to whole pixels.
	local averaged_pixels = max(1, min(MAX_AVERAGED_PIXELS, floor(frame_pixels_per_pixel * 1.005)))
	local width, height = ceil(frame.width / averaged_pixels), ceil(frame.height / averaged_pixels)
	if frame.clockwise_quarter_turns % 2 == 1 then return height, width end
	return width, height
end

function M.convert_to_image(memory, frame, width, height)
	--: is(memory, memories.Memory); is(frame, VideoFramePlanes); is(width, Number); is(height, Number)
	--: returns(pixel_images.PixelImage)
	local layout, coefficients, bytes = M.calculate_layout(frame), M.calculate_rgb_coefficients(frame), frame.sample_data:bytes()
	local has_two_bytes = layout.bytes_per_sample == 2
	local function get_sample(offset)
		--: is(offset, Number)
		--: returns(Number)
		return has_two_bytes and bytes:get(offset) + 256 * bytes:get(offset + 1) or bytes:get(offset)
	end
	local luma_factor, red_offset, green_offset, blue_offset = coefficients[1] or 0, coefficients[4] or 0, coefficients[8] or 0, coefficients[12] or 0
	local red_cr_factor, green_cb_factor, green_cr_factor, blue_cb_factor = coefficients[3] or 0, coefficients[6] or 0, coefficients[7] or 0, coefficients[10] or 0
	local unrotated_width, unrotated_height, quarter_turns = width, height, frame.clockwise_quarter_turns
	if quarter_turns % 2 == 1 then unrotated_width, unrotated_height = height, width end
	local pixels = memory.UInt32s(unrotated_width * unrotated_height)
	-- Where the first pixel goes, and the distances between neighbors in a row and in a column.
	local first_index, column_step, row_step = 0, 1, unrotated_width
	if quarter_turns == 1 then first_index, column_step, row_step = unrotated_height - 1, unrotated_height, -1
	elseif quarter_turns == 2 then first_index, column_step, row_step = unrotated_width * unrotated_height - 1, -1, -unrotated_width
	elseif quarter_turns == 3 then first_index, column_step, row_step = (unrotated_width - 1) * unrotated_height, -unrotated_height, 1 end
	local function convert_to_byte(value)
		--: is(value, Number)
		--: returns(Number)
		return value <= 0 and 0 or value >= 1 and 255 or floor(value * 255 + 0.5)
	end
	local chroma_sample_bytes, frame_pixels_per_column, frame_pixels_per_row = layout.bytes_per_sample * frame.chroma_sample_stride, frame.width / unrotated_width, frame.height / unrotated_height
	for y = 0, unrotated_height - 1 do
		-- Averages whole pixels, and takes the nearest chroma sample, which is faster than interpolating.
		local chroma_row_offset = layout.cb_offset + floor((y + 0.5) * frame_pixels_per_row / 2 ^ frame.chroma_shift_y) * layout.chroma_bytes_per_row
		local top = floor(y * frame_pixels_per_row)
		local bottom = max(top, ceil((y + 1) * frame_pixels_per_row) - 1)
		for x = 0, unrotated_width - 1 do
			local left = floor(x * frame_pixels_per_column)
			local last = max(left, ceil((x + 1) * frame_pixels_per_column) - 1)
			local chroma_offset, luma_sum = chroma_row_offset + floor((x + 0.5) * frame_pixels_per_column / 2 ^ frame.chroma_shift_x) * chroma_sample_bytes, 0
			local cb, cr = get_sample(chroma_offset), get_sample(chroma_offset + layout.cr_offset - layout.cb_offset)
			for frame_y = top, bottom do
				for frame_x = left, last do luma_sum = luma_sum + get_sample(frame_y * layout.luma_bytes_per_row + frame_x * layout.bytes_per_sample) end
			end
			local luma = luma_factor * luma_sum / ((bottom - top + 1) * (last - left + 1))
			pixels:set(first_index + y * row_step + x * column_step, 0xff000000 + convert_to_byte(luma + red_cr_factor * cr + red_offset) * 65536 + convert_to_byte(luma + green_cb_factor * cb + green_cr_factor * cr + green_offset) * 256 + convert_to_byte(luma + blue_cb_factor * cb + blue_offset))
		end
	end
	return { pixels = pixels, width = width, height = height }
end

return M
