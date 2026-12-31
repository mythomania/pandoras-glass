-- Encodes pixels as a JPEG that is as close as possible to an existing one: with its quantization tables, chroma subsampling and color
-- space.
local jpeg_block_transform = require("image.jpeg_block_transform")
local jpeg_crop = require("image.jpeg_crop")
local memories = require("bind.memory")
local jpeg_writer = require("image.jpeg_writer")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

local DQT, APP0, APP14 = 0xDB, 0xE0, 0xEE
-- Used if the quantization tables of the file can't be read.
local DEFAULT_QUALITY = 90

-- is_gray: The pixels only have brightness.
-- has_added_colors: Some pixels can have colors that the old file can't represent, such as a colored drawing on a grayscale image.
-- quality: 1 to 100 to use the default tables at this quality, or nil to use those of the file.
--: JpegFormRequest = { is_gray = Boolean, has_added_colors = Boolean, quality = Optional(Number) }
-- get_pixel_channels(x, y): Returns red, green and blue from 0 to max_channel_value of the JpegForm.
--: GetPixelChannels = Function({ Number, Number }, { Number, Number, Number })
-- The encoding parameters of a new file.
-- mcu_width, mcu_height: Size of an MCU (minimum coded unit) in pixels. values_per_mcu: The number of coefficients in it.
-- can_keep_adobe_segment: The segment of the old file that declares its color space is also correct for the new file.
-- quantization_divisors: For each component, what the coefficients are divided by.
--: JpegForm = { mcu_width = Number, mcu_height = Number, values_per_mcu = Number, bits_per_channel = Number, max_channel_value = Number, is_stored_as_rgb = Boolean, can_keep_adobe_segment = Boolean, components = List(jpeg_writer.JpegComponent), quantization_segments = List(String), quantization_divisors = List(memories.Doubles) }

-- Returns the tables by ID. Each has 64 numbers in zigzag order.
local function read_quantization_tables(jpeg)
	--: is(jpeg, jpeg_crop.ParsedJpeg)
	--: returns(Map(Number, List(Number)))
	local tables, s = {}, jpeg.bytes --: is(tables, Map(Number, List(Number)))
	for _, segment in ipairs(jpeg.segments) do
		local position = segment.data_position
		while segment.marker == DQT and position <= segment.end_position do
			local precision_and_id = s:byte(position) or 0
			local value_size, table_values = precision_and_id >= 16 and 2 or 1, {} --: is(table_values, List(Number))
			for i = 0, 63 do
				local a, b = s:byte(position + 1 + i * value_size, position + (i + 1) * value_size)
				table_values[i + 1] = max(1, (a or 1) * (b and 256 or 1) + (b or 0))
			end
			tables[precision_and_id % 16], position = table_values, position + 1 + 64 * value_size
		end
	end
	return tables
end

-- Returns whether the three components are red, green and blue, by the same rules as libjpeg.
local function has_rgb_components(jpeg)
	--: is(jpeg, jpeg_crop.ParsedJpeg)
	--: returns(Boolean)
	local s, components, adobe_transform = jpeg.bytes, jpeg.components, nil --: is(adobe_transform, Optional(Number))
	for _, segment in ipairs(jpeg.segments) do
		if segment.marker == APP0 and s:sub(segment.data_position, segment.data_position + 4) == "JFIF\0" then return false end
		if segment.marker == APP14 and s:sub(segment.data_position, segment.data_position + 4) == "Adobe" then adobe_transform = s:byte(segment.data_position + 11) end
	end
	if adobe_transform then return adobe_transform == 0 end
	local r, g, b = components[1], components[2], components[3]
	return r ~= nil and g ~= nil and b ~= nil and r.component_id == 82 and g.component_id == 71 and b.component_id == 66
end

-- create_jpeg_form(jpeg, form_request): Returns the parameters for a new file that is like `jpeg`. jpeg: nil if nothing is known about the
-- old file.
-- write_mcu(form, get_pixel_channels, left, top, width, height, destination, destination_offset): Transforms the MCU whose first pixel is
-- left, top, and writes its coefficients to destination[destination_offset] and the following numbers, first by component. width, height:
-- The size of the image. An MCU that extends beyond it is filled with the pixels at the edge.
--: JpegReencoder = { create_jpeg_form = Function({ Optional(jpeg_crop.ParsedJpeg), JpegFormRequest }, { JpegForm }), write_mcu = Function({ JpegForm, GetPixelChannels, Number, Number, Number, Number, memories.Int16s, Number }, {}) }

function M.create_jpeg_reencoder(memory)
	--: is(memory, memories.Memory)
	--: returns(JpegReencoder)
	local block_transform, writer = jpeg_block_transform.create_block_transform(memory), jpeg_writer.create_jpeg_writer(memory)

	local function create_jpeg_form(jpeg, form_request)
		--: is(jpeg, Optional(jpeg_crop.ParsedJpeg)); is(form_request, JpegFormRequest)
		--: returns(JpegForm)
		local luma_table_id, chroma_table_id, components, tables, quality = 0, 1, {}, {}, form_request.quality --: is(components, List(jpeg_writer.JpegComponent)); is(tables, Map(Number, List(Number)))
		local keeps_components, bits, is_rgb = false, 8, false
		if jpeg then
			local count, first, second = #jpeg.components, jpeg.components[1], jpeg.components[2]
			tables, bits, keeps_components = read_quantization_tables(jpeg), jpeg.bits_per_channel, (count == 1 or count == 3) and not form_request.has_added_colors
			luma_table_id = first and first.quantization_table_id or 0
			chroma_table_id = second and second.quantization_table_id or luma_table_id
			if keeps_components then components, is_rgb = jpeg.components, count == 3 and has_rgb_components(jpeg)
			elseif count == 1 then components = { { component_id = 1, horizontal_factor = 1, vertical_factor = 1, quantization_table_id = luma_table_id }, { component_id = 2, horizontal_factor = 1, vertical_factor = 1, quantization_table_id = chroma_table_id }, { component_id = 3, horizontal_factor = 1, vertical_factor = 1, quantization_table_id = chroma_table_id } }
			elseif count > 2 then
				for i = 1, 3 do
					local component = jpeg.components[i]
					if component then components[i] = { component_id = i, horizontal_factor = component.horizontal_factor, vertical_factor = component.vertical_factor, quantization_table_id = component.quantization_table_id } end
				end
			end
		end
		if #components == 0 then
			local is_gray = form_request.is_gray and not form_request.has_added_colors
			components[1] = { component_id = 1, horizontal_factor = is_gray and 1 or 2, vertical_factor = is_gray and 1 or 2, quantization_table_id = luma_table_id }
			for i = 2, is_gray and 1 or 3 do components[i] = { component_id = i, horizontal_factor = 1, vertical_factor = 1, quantization_table_id = chroma_table_id } end
		end
		local is_known = true
		for _, component in ipairs(components) do is_known = is_known and tables[component.quantization_table_id] ~= nil end
		-- The default tables are only defined for 8 bits.
		if not is_known or quality and bits == 8 then
			local default_luma_table, default_chroma_table, components_with_default_tables = {}, {}, {} --: is(components_with_default_tables, List(jpeg_writer.JpegComponent))
			default_luma_table, default_chroma_table = block_transform.create_quantization_tables(quality or DEFAULT_QUALITY)
			tables = { [0] = default_luma_table, [1] = default_chroma_table }
			for i, component in ipairs(components) do components_with_default_tables[i] = { component_id = component.component_id, horizontal_factor = component.horizontal_factor, vertical_factor = component.vertical_factor, quantization_table_id = (i == 1 or is_rgb) and 0 or 1 } end
			components = components_with_default_tables
		end
		local step_x, step_y, values_per_mcu, quantizers, divisors, is_table_written = 1, 1, 0, {}, {}, {} --: is(quantizers, List(String)); is(divisors, List(memories.Doubles)); is(is_table_written, Set(Number))
		for i, component in ipairs(components) do
			step_x, step_y, values_per_mcu = max(step_x, component.horizontal_factor), max(step_y, component.vertical_factor), values_per_mcu + component.horizontal_factor * component.vertical_factor * 64
			local table_values, value_bytes = tables[component.quantization_table_id] or {}, {} --: is(value_bytes, List(String))
			divisors[i] = block_transform.create_divisors(table_values)
			if not is_table_written[component.quantization_table_id] then
				is_table_written[component.quantization_table_id] = true
				local has_16_bit_values = false
				for _, n in ipairs(table_values) do has_16_bit_values = has_16_bit_values or n > 255 end
				for k, n in ipairs(table_values) do value_bytes[k] = has_16_bit_values and string.char(floor(n / 256), n % 256) or string.char(n) end
				quantizers[#quantizers + 1] = writer.create_segment(DQT, string.char((has_16_bit_values and 16 or 0) + component.quantization_table_id) .. table.concat(value_bytes))
			end
		end
		return { mcu_width = step_x * 8, mcu_height = step_y * 8, values_per_mcu = values_per_mcu, bits_per_channel = bits, max_channel_value = 2 ^ bits - 1, is_stored_as_rgb = is_rgb, can_keep_adobe_segment = keeps_components, components = components, quantization_segments = quantizers, quantization_divisors = divisors }
	end

	-- An MCU has at most 4 blocks in each direction (B.2.2).
	local MAX_MCU_SIDE_PX = 32
	local channel_samples = { memory.Floats(MAX_MCU_SIDE_PX * MAX_MCU_SIDE_PX), memory.Floats(MAX_MCU_SIDE_PX * MAX_MCU_SIDE_PX), memory.Floats(MAX_MCU_SIDE_PX * MAX_MCU_SIDE_PX) } --: is(channel_samples, List(memories.Floats))
	local downsampled = memory.Floats(MAX_MCU_SIDE_PX * MAX_MCU_SIDE_PX)
	local function write_mcu(form, get_pixel_channels, left, top, width, height, destination, destination_offset)
		--: is(form, JpegForm); is(get_pixel_channels, GetPixelChannels); is(left, Number); is(top, Number); is(width, Number); is(height, Number); is(destination, memories.Int16s); is(destination_offset, Number)
		--: returns()
		local step_x, step_y, components, midpoint = form.mcu_width, form.mcu_height, form.components, (form.max_channel_value + 1) / 2
		local first_channel, second_channel, third_channel, is_rgb, has_colors = channel_samples[1], channel_samples[2], channel_samples[3], form.is_stored_as_rgb, #components > 1
		if not first_channel or not second_channel or not third_channel then return end
		local available_width, available_height = min(step_x, width - left), min(step_y, height - top)
		for y = 0, step_y - 1 do
			local row_offset, clamped_row_offset = y * step_x, min(y, available_height - 1) * step_x
			for x = 0, step_x - 1 do
				local offset = row_offset + x
				if y >= available_height or x >= available_width then
					local edge_offset = clamped_row_offset + min(x, available_width - 1)
					first_channel:set(offset, first_channel:get(edge_offset))
					second_channel:set(offset, second_channel:get(edge_offset))
					third_channel:set(offset, third_channel:get(edge_offset))
				else
					local r, g, b = get_pixel_channels(left + x, top + y)
					if is_rgb then
						first_channel:set(offset, r - midpoint)
						second_channel:set(offset, g - midpoint)
						third_channel:set(offset, b - midpoint)
					else
						-- JFIF 1.02.
						first_channel:set(offset, 0.299 * r + 0.587 * g + 0.114 * b - midpoint)
						if has_colors then
							second_channel:set(offset, -0.168736 * r - 0.331264 * g + 0.5 * b)
							third_channel:set(offset, 0.5 * r - 0.418688 * g - 0.081312 * b)
						end
					end
				end
			end
		end
		for i, component in ipairs(components) do
			local samples, row_length, divisors = channel_samples[i] or first_channel, component.horizontal_factor * 8, form.quantization_divisors[i]
			local horizontal_factor, vertical_factor = step_x / row_length, step_y / (component.vertical_factor * 8)
			if horizontal_factor > 1 or vertical_factor > 1 then
				for y = 0, component.vertical_factor * 8 - 1 do
					local first_y = floor(y * vertical_factor)
					local last_y = max(first_y, ceil((y + 1) * vertical_factor) - 1)
					for x = 0, row_length - 1 do
						local first_x, sum = floor(x * horizontal_factor), 0
						local last_x = max(first_x, ceil((x + 1) * horizontal_factor) - 1)
						for v = first_y, last_y do
							for u = first_x, last_x do sum = sum + samples:get(v * step_x + u) end
						end
						downsampled:set(y * row_length + x, sum / ((last_x - first_x + 1) * (last_y - first_y + 1)))
					end
				end
				samples = downsampled
			end
			for v = 0, component.vertical_factor - 1 do
				for h = 0, component.horizontal_factor - 1 do
					if divisors then block_transform.transform_block(samples, v * 8 * row_length + h * 8, row_length, divisors, destination_offset, destination) end
					destination_offset = destination_offset + 64
				end
			end
		end
	end

	return { create_jpeg_form = create_jpeg_form, write_mcu = write_mcu }
end

return M
