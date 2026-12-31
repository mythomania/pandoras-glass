-- Crops JPEG files (ITU-T T.81) without loss: copies the coefficients of the blocks and only renews their Huffman coding.
--
-- The cropped area must start at an MCU (minimum coded unit), because the first one of a file is always at its top left (A.2). It can end
-- anywhere, but then a few pixels beyond its right and bottom edges remain in the last blocks. The new file contains nothing else from
-- outside of the area.
local bit = require("bit")
local image_orientation = require("image.orientation")
local in_jpeg = require("image.metadata.in_jpeg")
local memories = require("bind.memory")
local jpeg_writer = require("image.jpeg_writer")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

local SOF0, SOF1, SOF2, SOF9, SOF10, DHT, SOS, DQT, DRI = 0xC0, 0xC1, 0xC2, 0xC9, 0xCA, 0xC4, 0xDA, 0xDB, 0xDD
-- MAX_SCANS: The scans of a file. MAX_VALUES: The coefficients in memory. A file with more is malicious or too large.
local MAX_SCANS, MAX_VALUES = 200, 2 ^ 27
-- The limit for an MCU (B.2.3).
local MAX_BLOCKS_PER_MCU = 10
local DAMAGED_ERROR = "the image is damaged"

--: local Component = jpeg_writer.JpegComponent
-- mcu_indices: The MCUs that are replaced, counted from the first one of the area, row by row.
-- mcu_values: Their quantized coefficients, in the order of the file. Each MCU has values_per_mcu, first by component.
--: ReplacedBlocks = { mcu_indices = List(Number), mcu_values = memories.Int16s, values_per_mcu = Number }
--: extends(ParsedJpeg, jpeg_writer.JpegSource)
-- width, height: As stored. mcu_width, mcu_height: Size of an MCU in pixels.
--: ParsedJpeg = { bytes = String, width = Number, height = Number, mcu_width = Number, mcu_height = Number, bits_per_channel = Number, is_progressive = Boolean, components = List(Component), segments = List(in_jpeg.JpegSegment) }
-- parse_croppable_jpeg(bytes): Returns nil if this isn't a JPEG file or can't be cropped without loss, for example because it has
-- arithmetic coding.
-- parse_jpeg_header(bytes): Returns the same for any JPEG file, but the result can't be passed to crop_jpeg.
-- count_hidden_pixels(jpeg, area): Returns how many pixels beyond the right or bottom edge of the area remain in the new file at most.
-- crop_jpeg(jpeg, area, metadata_segments, pause, replaced_blocks): Returns the bytes of the new file, which also has the pixel density and
-- the color profile of the old one. Raises an error if the file is damaged. area: In pixels as stored. pause(): Called every few ms.
-- replaced_blocks: Used instead of the blocks in the file, or nil.
--: JpegCropper = { parse_croppable_jpeg = Function({ String }, { Optional(ParsedJpeg) }), parse_jpeg_header = Function({ String }, { Optional(ParsedJpeg) }), count_hidden_pixels = Function({ ParsedJpeg, image_orientation.ImageRectangle }, { Number }), crop_jpeg = Function({ ParsedJpeg, image_orientation.ImageRectangle, String, Function({}, {}), Optional(ReplacedBlocks) }, { String }) }
-- The blocks of a component that are kept. first_value_offset: Where their coefficients start.
--: ComponentBlocks = { first_column = Number, first_row = Number, column_count = Number, row_count = Number, first_value_offset = Number }

local function read_byte(s, position)
	--: is(s, String); is(position, Number)
	--: returns(Number)
	return s:byte(position) or error(DAMAGED_ERROR, 0)
end
local function read_uint16(s, position)
	--: is(s, String); is(position, Number)
	--: returns(Number)
	return read_byte(s, position) * 256 + read_byte(s, position + 1)
end

-- includes_uncopyable: Also return files whose blocks can't be copied.
local function parse_jpeg(s, includes_uncopyable)
	--: is(s, String); is(includes_uncopyable, Boolean)
	--: returns(Optional(ParsedJpeg))
	local worked, jpeg = pcall(function()
		if s:sub(1, 2) ~= "\255\216" then return nil end
		local segments, frame_segment, scan_count, tables = in_jpeg.list_segments(s), nil, 0, {}
		--: is(frame_segment, Optional(in_jpeg.JpegSegment)); is(tables, Map(Number, String))
		for _, segment in ipairs(segments) do
			local marker = segment.marker
			if marker == SOF0 or marker == SOF1 or marker == SOF2 or includes_uncopyable and (marker == SOF9 or marker == SOF10) then
				if frame_segment then return nil end
				frame_segment = segment
			elseif in_jpeg.is_frame_marker(marker) or not includes_uncopyable and (marker == 0xCC or marker == 0xDC) then return nil
			elseif marker == SOS then scan_count = scan_count + 1
			elseif marker == DQT then
				local position = segment.data_position
				while position <= segment.end_position do
					local precision_and_id = read_byte(s, position)
					local end_position = position + (precision_and_id >= 16 and 128 or 64)
					local values, old_values = s:sub(position, end_position), tables[precision_and_id % 16]
					-- If a table changes between scans, the coefficients would have to be converted.
					if old_values and old_values ~= values and scan_count > 0 and not includes_uncopyable then return nil end
					tables[precision_and_id % 16], position = values, end_position + 1
				end
			end
		end
		if not frame_segment or scan_count == 0 or scan_count > MAX_SCANS then return nil end
		local position, components, step_x, step_y, blocks_per_mcu = frame_segment.data_position, {}, 1, 1, 0 --: is(components, List(Component))
		local bits, height, width, component_count = read_byte(s, position), read_uint16(s, position + 1), read_uint16(s, position + 3), read_byte(s, position + 5)
		if height < 1 or width < 1 or component_count < 1 or component_count > 4 or bits ~= 8 and bits ~= 12 then return nil end
		for i = 0, component_count - 1 do
			local factors = read_byte(s, position + 7 + i * 3)
			local across, down = floor(factors / 16), factors % 16
			if across < 1 or down < 1 or across > 4 or down > 4 then return nil end
			-- A single component isn't interleaved, whatever its sampling factors are (A.2.2).
			if component_count == 1 then across, down = 1, 1 end
			components[i + 1] = { component_id = read_byte(s, position + 6 + i * 3), horizontal_factor = across, vertical_factor = down, quantization_table_id = read_byte(s, position + 8 + i * 3) }
			step_x, step_y, blocks_per_mcu = max(step_x, across), max(step_y, down), blocks_per_mcu + across * down
		end
		if blocks_per_mcu > MAX_BLOCKS_PER_MCU then return nil end
		local parsed_jpeg = { bytes = s, width = width, height = height, mcu_width = step_x * 8, mcu_height = step_y * 8, bits_per_channel = bits, is_progressive = frame_segment.marker == SOF2, components = components, segments = segments }
		--: is(parsed_jpeg, ParsedJpeg)
		return parsed_jpeg
	end)
	if not worked then jpeg = nil end
	return jpeg
end

function M.create_jpeg_cropper(memory)
	--: is(memory, memories.Memory)
	--: returns(JpegCropper)
	local writer = jpeg_writer.create_jpeg_writer(memory)

	-- For the next 16 bits: the length of the code that they start with times 256, plus its symbol. 0 if there is no such code.
	local function read_huffman_lookup(s, position)
		--: is(s, String); is(position, Number)
		--: returns(memories.UInt16s, Number)
		local lookup, code, symbol_at, symbol_count = memory.UInt16s(65536), 0, position + 16, 0
		for length = 1, 16 do
			local width = 2 ^ (16 - length)
			for _ = 1, read_byte(s, position + length - 1) do
				if code + width > 65536 then error(DAMAGED_ERROR, 0) end
				lookup:fill(code, width, length * 256 + read_byte(s, symbol_at))
				code, symbol_at, symbol_count = code + width, symbol_at + 1, symbol_count + 1
			end
		end
		return lookup, position + 16 + symbol_count
	end

	-- How many samples and blocks of a component belong to the image (A.1.1).
	local function count_samples(size, factor, step)
		--: is(size, Number); is(factor, Number); is(step, Number)
		--: returns(Number)
		return ceil(size * factor * 8 / step)
	end
	local function count_blocks(size, factor, step)
		--: is(size, Number); is(factor, Number); is(step, Number)
		--: returns(Number)
		return ceil(count_samples(size, factor, step) / 8)
	end
	local function count_hidden_pixels(jpeg, area)
		--: is(jpeg, ParsedJpeg); is(area, image_orientation.ImageRectangle)
		--: returns(Number)
		local max_hidden_pixels = 0
		local function add_direction(start, length, full_length, factor, step)
			--: is(start, Number); is(length, Number); is(full_length, Number); is(factor, Number); is(step, Number)
			--: returns()
			local stored_length = count_blocks(length, factor, step) * step / factor
			max_hidden_pixels = max(max_hidden_pixels, min(floor(stored_length), full_length - start) - length)
		end
		for _, component in ipairs(jpeg.components) do
			add_direction(area.x, area.width, jpeg.width, component.horizontal_factor, jpeg.mcu_width)
			add_direction(area.y, area.height, jpeg.height, component.vertical_factor, jpeg.mcu_height)
		end
		return max_hidden_pixels
	end

	local function crop_jpeg(jpeg, area, metadata_segments, pause, replaced_blocks)
		--: is(jpeg, ParsedJpeg); is(area, image_orientation.ImageRectangle); is(metadata_segments, String); is(pause, Function({}, {})); is(replaced_blocks, Optional(ReplacedBlocks))
		--: returns(String)
		local s, components, step_x, step_y = jpeg.bytes, jpeg.components, jpeg.mcu_width, jpeg.mcu_height
		local right, bottom = area.x + area.width, area.y + area.height
		if area.x % step_x ~= 0 or area.y % step_y ~= 0 or area.x < 0 or area.y < 0 or right > jpeg.width or bottom > jpeg.height or area.width < 1 or area.height < 1 then
			error("the area doesn't begin at whole blocks", 0)
		end
		local image_mcu_columns, image_mcu_rows = ceil(jpeg.width / step_x), ceil(jpeg.height / step_y)
		local mcu_columns, mcu_rows = ceil(area.width / step_x), ceil(area.height / step_y)

		-- The coefficients of each block, in the order in which they are written. A progressive file needs all of them in memory, because
		-- later scans refine them. The last block is a dummy for blocks that aren't kept.
		local component_blocks, value_count = {}, 0 --: is(component_blocks, List(ComponentBlocks))
		for i, component in ipairs(components) do
			local blocks = jpeg.is_progressive and { first_column = 0, first_row = 0, column_count = image_mcu_columns * component.horizontal_factor, row_count = image_mcu_rows * component.vertical_factor, first_value_offset = value_count }
				or { first_column = area.x / step_x * component.horizontal_factor, first_row = area.y / step_y * component.vertical_factor, column_count = mcu_columns * component.horizontal_factor, row_count = mcu_rows * component.vertical_factor, first_value_offset = value_count }
			--: is(blocks, ComponentBlocks)
			component_blocks[i], value_count = blocks, value_count + blocks.column_count * blocks.row_count * 64
		end
		if value_count > MAX_VALUES then error("the image is too large", 0) end
		local values, unused_block_offset = memory.Int16s(value_count + 64), value_count
		local function get_block_offset(blocks, x, y)
			--: is(blocks, ComponentBlocks); is(x, Number); is(y, Number)
			--: returns(Number)
			x, y = x - blocks.first_column, y - blocks.first_row
			if x < 0 or y < 0 or x >= blocks.column_count or y >= blocks.row_count then return unused_block_offset end
			return blocks.first_value_offset + (y * blocks.column_count + x) * 64
		end

		-- Bits ------------------------------------------------------------------
		local view = memory.view(s)
		-- offset, end_offset: Positions in the file. held_bits: Its lowest held_bit_count bits are next. missing_bit_count: How many of
		-- them are padding after the end of the data.
		local offset, end_offset, held_bits, held_bit_count, missing_bit_count = 0, 0, 0, 0, 0
		local function read_more_bits()
			while held_bit_count <= 16 do
				local byte = offset < end_offset and view:get(offset) or -1
				if byte == 255 then
					if offset + 1 < end_offset and view:get(offset + 1) == 0 then offset = offset + 2 else byte = -1 end
				elseif byte >= 0 then offset = offset + 1 end
				if byte < 0 then byte, missing_bit_count = 0, missing_bit_count + 8 end
				held_bits, held_bit_count = bor(lshift(held_bits, 8), byte), held_bit_count + 8
			end
		end
		local function read_bits(bit_count)
			--: is(bit_count, Number)
			--: returns(Number)
			if bit_count == 0 then return 0 end
			if held_bit_count < bit_count then read_more_bits() end
			held_bit_count = held_bit_count - bit_count
			return band(rshift(held_bits, held_bit_count), lshift(1, bit_count) - 1)
		end
		local function read_symbol(lookup)
			--: is(lookup, memories.UInt16s)
			--: returns(Number)
			if held_bit_count < 16 then read_more_bits() end
			local length_and_symbol = lookup:get(band(rshift(held_bits, held_bit_count - 16), 65535))
			if length_and_symbol == 0 then error(DAMAGED_ERROR, 0) end
			held_bit_count = held_bit_count - rshift(length_and_symbol, 8)
			return band(length_and_symbol, 255)
		end
		-- F.2.2.1
		local function read_signed_value(bit_count)
			--: is(bit_count, Number)
			--: returns(Number)
			if bit_count > 15 then error(DAMAGED_ERROR, 0) end
			local v = read_bits(bit_count)
			return bit_count > 0 and v < lshift(1, bit_count - 1) and v - lshift(1, bit_count) + 1 or v
		end
		local function check_for_missing_bits() if missing_bit_count > held_bit_count then error(DAMAGED_ERROR, 0) end end
		local function read_restart_marker()
			check_for_missing_bits()
			while offset < end_offset and view:get(offset) == 255 do offset = offset + 1 end
			local marker = offset < end_offset and view:get(offset) or 0
			if marker < 0xD0 or marker > 0xD7 then error(DAMAGED_ERROR, 0) end
			offset, held_bits, held_bit_count, missing_bit_count = offset + 1, 0, 0, 0
		end

		-- Scans -----------------------------------------------------------------
		local dc_lookups, ac_lookups, restart_interval = {}, {}, 0 --: is(dc_lookups, Map(Number, memories.UInt16s)); is(ac_lookups, Map(Number, memories.UInt16s))
		-- end_of_band_run: How many of the next blocks have no coefficients in this scan (G.1.2.2).
		local last_dc_values, end_of_band_run = memory.Int32s(4), 0
		local function read_scan(segment)
			--: is(segment, in_jpeg.JpegSegment)
			--: returns()
			local component_count = read_byte(s, segment.data_position)
			local parameters_position = segment.data_position + 1 + component_count * 2
			local first_index, last_index, previous_bit_position, bit_position = read_byte(s, parameters_position), read_byte(s, parameters_position + 1), floor(read_byte(s, parameters_position + 2) / 16), read_byte(s, parameters_position + 2) % 16
			if component_count < 1 or component_count > 4 or first_index > last_index or last_index > 63 or bit_position > 13 then error(DAMAGED_ERROR, 0) end
			if not jpeg.is_progressive then first_index, last_index, previous_bit_position, bit_position = 0, 63, 0, 0 elseif first_index > 0 and component_count > 1 or first_index == 0 and last_index > 0 then error(DAMAGED_ERROR, 0) end
			offset, end_offset, held_bits, held_bit_count, missing_bit_count, end_of_band_run = parameters_position + 2, segment.end_position, 0, 0, 0, 0
			last_dc_values:fill(0, 4, 0)
			local component_indices, scan_dc_lookups, scan_ac_lookups = {}, {}, {} --: is(component_indices, List(Number)); is(scan_dc_lookups, List(memories.UInt16s)); is(scan_ac_lookups, List(memories.UInt16s))
			local empty_lookup = nil --: is(empty_lookup, Optional(memories.UInt16s))
			for k = 1, component_count do
				local id, table_ids, component_index = read_byte(s, segment.data_position + k * 2 - 1), read_byte(s, segment.data_position + k * 2), 0
				for i, component in ipairs(components) do if component.component_id == id and component_index == 0 then component_index = i end end
				if component_index == 0 then error(DAMAGED_ERROR, 0) end
				-- A missing table is only an error if it's needed. Every code in the empty table is an error.
				empty_lookup = empty_lookup or memory.UInt16s(65536)
				component_indices[k], scan_dc_lookups[k], scan_ac_lookups[k] = component_index, dc_lookups[floor(table_ids / 16)] or empty_lookup, ac_lookups[table_ids % 16] or empty_lookup
			end

			local function read_sequential_block(k, block_offset)
				--: is(k, Number); is(block_offset, Number)
				--: returns()
				values:fill(block_offset, 64, 0)
				local dc_lookup, ac_lookup = scan_dc_lookups[k] or error(DAMAGED_ERROR, 0), scan_ac_lookups[k] or error(DAMAGED_ERROR, 0)
				last_dc_values:set(k - 1, last_dc_values:get(k - 1) + read_signed_value(read_symbol(dc_lookup)))
				values:set(block_offset, last_dc_values:get(k - 1))
				local i = 1
				while i < 64 do
					local symbol = read_symbol(ac_lookup)
					local size, zeros = band(symbol, 15), rshift(symbol, 4)
					if size == 0 then
						if zeros < 15 then return end
						i = i + 16
					else
						i = i + zeros
						if i > 63 then error(DAMAGED_ERROR, 0) end
						values:set(block_offset + i, read_signed_value(size))
						i = i + 1
					end
				end
			end
			local function read_first_dc_scan(k, block_offset)
				--: is(k, Number); is(block_offset, Number)
				--: returns()
				last_dc_values:set(k - 1, last_dc_values:get(k - 1) + read_signed_value(read_symbol(scan_dc_lookups[k] or error(DAMAGED_ERROR, 0))))
				values:set(block_offset, lshift(last_dc_values:get(k - 1), bit_position))
			end
			local function refine_dc(_, block_offset)
				--: is(block_offset, Number)
				--: returns()
				if read_bits(1) == 1 then values:set(block_offset, bor(values:get(block_offset), lshift(1, bit_position))) end
			end
			local function read_first_ac_scan(k, block_offset)
				--: is(k, Number); is(block_offset, Number)
				--: returns()
				if end_of_band_run > 0 then
					end_of_band_run = end_of_band_run - 1
					return
				end
				local ac_lookup, i = scan_ac_lookups[k] or error(DAMAGED_ERROR, 0), first_index
				while i <= last_index do
					local symbol = read_symbol(ac_lookup)
					local size, zeros = band(symbol, 15), rshift(symbol, 4)
					if size == 0 then
						if zeros < 15 then
							end_of_band_run = lshift(1, zeros) + read_bits(zeros) - 1
							return
						end
						i = i + 16
					else
						i = i + zeros
						if i > last_index then error(DAMAGED_ERROR, 0) end
						values:set(block_offset + i, lshift(read_signed_value(size), bit_position))
						i = i + 1
					end
				end
			end
			-- G.1.2.3: One more bit for each coefficient that isn't zero yet, and new ones between them.
			local function refine_ac(k, block_offset)
				--: is(k, Number); is(block_offset, Number)
				--: returns()
				local ac_lookup, i, bit_value = scan_ac_lookups[k] or error(DAMAGED_ERROR, 0), first_index, lshift(1, bit_position)
				local function refine_value(value)
					--: is(value, Number)
					--: returns()
					if read_bits(1) == 1 and band(value < 0 and -value or value, bit_value) == 0 then values:set(block_offset + i, value < 0 and value - bit_value or value + bit_value) end
				end
				if end_of_band_run == 0 then
					while i <= last_index do
						local symbol = read_symbol(ac_lookup)
						local size, zeros, new_value = band(symbol, 15), rshift(symbol, 4), 0
						if size == 0 then
							if zeros < 15 then
								end_of_band_run = lshift(1, zeros) + read_bits(zeros)
								break
							end
						elseif size == 1 then new_value = read_bits(1) == 1 and bit_value or -bit_value
						else error(DAMAGED_ERROR, 0) end
						while i <= last_index do
							local old_value = values:get(block_offset + i)
							if old_value ~= 0 then refine_value(old_value)
							elseif zeros == 0 then break
							else zeros = zeros - 1 end
							i = i + 1
						end
						if new_value ~= 0 then
							if i > last_index then error(DAMAGED_ERROR, 0) end
							values:set(block_offset + i, new_value)
						end
						i = i + 1
					end
				end
				if end_of_band_run > 0 then
					while i <= last_index do
						local old_value = values:get(block_offset + i)
						if old_value ~= 0 then refine_value(old_value) end
						i = i + 1
					end
					end_of_band_run = end_of_band_run - 1
				end
			end
			local read_block = not jpeg.is_progressive and read_sequential_block or first_index == 0 and (previous_bit_position == 0 and read_first_dc_scan or refine_dc) or previous_bit_position == 0 and read_first_ac_scan or refine_ac
			--: is(read_block, Function({ Number, Number }, {}))

			local single_component = component_count == 1 and components[component_indices[1] or 1] or nil
			-- A scan of a single component only has the blocks that the image needs (A.2).
			local scan_columns = single_component and ceil(ceil(jpeg.width * single_component.horizontal_factor * 8 / step_x) / 8) or image_mcu_columns
			local scan_rows = single_component and ceil(ceil(jpeg.height * single_component.vertical_factor * 8 / step_y) / 8) or image_mcu_rows
			local mcus_until_restart = restart_interval
			for y = 0, scan_rows - 1 do
				for x = 0, scan_columns - 1 do
					if restart_interval > 0 then
						if mcus_until_restart == 0 then
							read_restart_marker()
							mcus_until_restart, end_of_band_run = restart_interval, 0
							last_dc_values:fill(0, 4, 0)
						end
						mcus_until_restart = mcus_until_restart - 1
					end
					if single_component then read_block(1, get_block_offset(component_blocks[component_indices[1] or 1] or error(DAMAGED_ERROR, 0), x, y))
					else
						for k, i in ipairs(component_indices) do
							local component, blocks = components[i] or error(DAMAGED_ERROR, 0), component_blocks[i] or error(DAMAGED_ERROR, 0)
							for v = 0, component.vertical_factor - 1 do
								for h = 0, component.horizontal_factor - 1 do read_block(k, get_block_offset(blocks, x * component.horizontal_factor + h, y * component.vertical_factor + v)) end
							end
						end
					end
				end
				-- Otherwise, a truncated file would continue with zeros until the end.
				check_for_missing_bits()
				pause()
			end
		end
		local quantizers = {} --: is(quantizers, List(String))
		for _, segment in ipairs(jpeg.segments) do
			local position = segment.data_position
			if segment.marker == DQT then quantizers[#quantizers + 1] = writer.create_segment(DQT, s:sub(position, segment.end_position))
			elseif segment.marker == DRI then restart_interval = read_uint16(s, position)
			elseif segment.marker == DHT then
				while position <= segment.end_position do
					local table_class_and_id, lookup, next_position = read_byte(s, position), nil, 0
					lookup, next_position = read_huffman_lookup(s, position + 1)
					if table_class_and_id >= 16 then ac_lookups[table_class_and_id % 16] = lookup else dc_lookups[table_class_and_id] = lookup end
					position = next_position
				end
			elseif segment.marker == SOS then read_scan(segment) end
		end

		-- The new file ----------------------------------------------------------
		local first_mcu_column, first_mcu_row = area.x / step_x, area.y / step_y
		if replaced_blocks then
			for n, mcu_index in ipairs(replaced_blocks.mcu_indices) do
				local value_offset = (n - 1) * replaced_blocks.values_per_mcu
				local x = mcu_index % mcu_columns
				local y = (mcu_index - x) / mcu_columns
				for i, component in ipairs(components) do
					local blocks = component_blocks[i] or error(DAMAGED_ERROR, 0)
					for v = 0, component.vertical_factor - 1 do
						for h = 0, component.horizontal_factor - 1 do
							values:copy(get_block_offset(blocks, (first_mcu_column + x) * component.horizontal_factor + h, (first_mcu_row + y) * component.vertical_factor + v), replaced_blocks.mcu_values, value_offset, 64)
							value_offset = value_offset + 64
						end
					end
				end
			end
		end
		local density_segment, color_segments = writer.copy_density_and_color_segments(jpeg, { includes_adobe_segment = true, includes_icc_profile = true })
		return writer.write_jpeg({ width = area.width, height = area.height, bits_per_channel = jpeg.bits_per_channel, components = components, quantization_segments = quantizers, density_segment = density_segment, metadata_segments = metadata_segments, color_segments = color_segments }, function(write_symbol, pause_writing)
			local write_block = writer.create_block_writer(write_symbol, jpeg.bits_per_channel)
			for y = 0, mcu_rows - 1 do
				for x = 0, mcu_columns - 1 do
					for i, component in ipairs(components) do
						local blocks = component_blocks[i] or error(DAMAGED_ERROR, 0)
						local block_columns, block_rows = count_blocks(area.width, component.horizontal_factor, step_x), count_blocks(area.height, component.vertical_factor, step_y)
						for v = 0, component.vertical_factor - 1 do
							for h = 0, component.horizontal_factor - 1 do
								local column, row = x * component.horizontal_factor + h, y * component.vertical_factor + v
								-- A block that only completes an MCU is empty (A.2.4), so that its old content isn't in the file.
								if column < block_columns and row < block_rows then write_block(i, values, get_block_offset(blocks, first_mcu_column * component.horizontal_factor + column, first_mcu_row * component.vertical_factor + row)) else write_block(i, nil, 0) end
							end
						end
					end
				end
				pause_writing()
			end
		end, pause)
	end

	return { parse_croppable_jpeg = function(s) return parse_jpeg(s, false) end, parse_jpeg_header = function(s) return parse_jpeg(s, true) end, count_hidden_pixels = count_hidden_pixels, crop_jpeg = crop_jpeg }
end

return M
