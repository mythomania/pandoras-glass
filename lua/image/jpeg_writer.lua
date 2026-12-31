-- Writes JPEG files (ITU-T T.81) from quantized coefficients: sequential, with one scan and optimal Huffman tables.
local bit = require("bit")
local in_jpeg = require("image.metadata.in_jpeg")
local memories = require("bind.memory")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local floor, min = math.floor, math.min

local M = {}

local SOF0, SOF1, DHT, SOS, DQT, APP0, APP2, APP14 = 0xC0, 0xC1, 0xC4, 0xDA, 0xDB, 0xE0, 0xE2, 0xEE
-- How many symbols a buffer of the recorder has.
local RECORDED_SYMBOLS_PER_PART = 2 ^ 18

-- As in the frame header (B.2.2).
--: JpegComponent = { component_id = Number, horizontal_factor = Number, vertical_factor = Number, quantization_table_id = Number }
-- components: In the order of the scan. quantization_segments: DQT segments.
-- density_segment, metadata_segments, color_segments: Segments for the start of the file, or "".
--: JpegFileContent = { width = Number, height = Number, bits_per_channel = Number, components = List(JpegComponent), quantization_segments = List(String), density_segment = String, metadata_segments = String, color_segments = String }
-- write_symbol(table_index, symbol, value, bit_count): Writes a Huffman symbol of this table, then the lowest bit_count bits of the value.
--: WriteJpegSymbol = Function({ Number, Number, Number, Number }, {})
-- replay(write_symbol, pause): Sends all symbols of the image. Called twice, and must send the same symbols each time.
--: ReplayJpegSymbols = Function({ WriteJpegSymbol, Function({}, {}) }, {})
-- write_block(component_index, values, offset): Writes the next block of this component: 64 coefficients starting at values[offset].
-- values: nil for an empty block.
--: WriteJpegBlock = Function({ Number, Optional(memories.Int16s), Number }, {})
--: CopyColorSegmentsOptions = { includes_adobe_segment = Boolean, includes_icc_profile = Boolean }
--: JpegSource = { bytes = String, segments = List(in_jpeg.JpegSegment) }
-- write_jpeg(content, replay, pause): Returns the bytes of the file. pause(): Called every few ms.
-- create_block_writer(write_symbol, bits_per_channel): Returns a WriteJpegBlock that sends its symbols to write_symbol.
-- create_symbol_recorder(): Returns a WriteJpegSymbol that records, and the function that replays the record.
-- copy_density_and_color_segments(jpeg, copy_options): Returns the segments of another file that define its pixel density, and those that
-- define what the colors mean.
-- create_segment(marker, data): Returns the bytes of a segment.
--: JpegWriter = { write_jpeg = Function({ JpegFileContent, ReplayJpegSymbols, Function({}, {}) }, { String }), create_block_writer = Function({ WriteJpegSymbol, Number }, { WriteJpegBlock }), create_symbol_recorder = Function({}, { WriteJpegSymbol, ReplayJpegSymbols }), copy_density_and_color_segments = Function({ JpegSource, CopyColorSegmentsOptions }, { String, String }), create_segment = Function({ Number, String }, { String }) }
-- lengths, codes: Indexed by symbol.
--: OptimalHuffmanCodes = { code_counts = String, symbols = String, lengths = memories.Int32s, codes = memories.Int32s }

local function uint16_bytes_from_number(n)
	--: is(n, Number)
	--: returns(String)
	return string.char(floor(n / 256), n % 256)
end
local function create_segment(marker, data)
	--: is(marker, Number); is(data, String)
	--: returns(String)
	return "\255" .. string.char(marker) .. uint16_bytes_from_number(#data + 2) .. data
end

function M.create_jpeg_writer(memory)
	--: is(memory, memories.Memory)
	--: returns(JpegWriter)

	-- Annex K.2, for the symbols that occur. The unused symbol 256 ensures that no code consists only of ones.
	local function create_optimal_codes(symbol_counts)
		--: is(symbol_counts, memories.Int32s)
		--: returns(OptimalHuffmanCodes)
		local weights, code_lengths, next_in_group, counts_by_length = memory.Doubles(257), memory.Int32s(257), memory.Int32s(257), memory.Int32s(258)
		for i = 0, 255 do weights:set(i, symbol_counts:get(i)) end
		weights:set(256, 1)
		for i = 0, 256 do next_in_group:set(i, -1) end
		while true do
			local lightest, second_lightest = -1, -1
			for i = 0, 256 do
				local weight = weights:get(i)
				if weight > 0 then
					if lightest < 0 or weight <= weights:get(lightest) then lightest, second_lightest = i, lightest elseif second_lightest < 0 or weight <= weights:get(second_lightest) then second_lightest = i end
				end
			end
			if second_lightest < 0 then break end
			weights:set(lightest, weights:get(lightest) + weights:get(second_lightest))
			weights:set(second_lightest, 0)
			code_lengths:set(lightest, code_lengths:get(lightest) + 1)
			while next_in_group:get(lightest) >= 0 do
				lightest = next_in_group:get(lightest)
				code_lengths:set(lightest, code_lengths:get(lightest) + 1)
			end
			next_in_group:set(lightest, second_lightest)
			code_lengths:set(second_lightest, code_lengths:get(second_lightest) + 1)
			while next_in_group:get(second_lightest) >= 0 do
				second_lightest = next_in_group:get(second_lightest)
				code_lengths:set(second_lightest, code_lengths:get(second_lightest) + 1)
			end
		end
		for i = 0, 256 do
			local code_length = code_lengths:get(i)
			if code_length > 0 then counts_by_length:set(code_length, counts_by_length:get(code_length) + 1) end
		end
		local function add_to_count(length, change)
			--: is(length, Number); is(change, Number)
			--: returns()
			counts_by_length:set(length, counts_by_length:get(length) + change)
		end
		for i = 257, 17, -1 do
			while counts_by_length:get(i) > 0 do
				local shorter_length = i - 2
				while counts_by_length:get(shorter_length) == 0 do shorter_length = shorter_length - 1 end
				add_to_count(i, -2) add_to_count(i - 1, 1) add_to_count(shorter_length + 1, 2) add_to_count(shorter_length, -1)
			end
		end
		local max_length = 16
		while max_length > 1 and counts_by_length:get(max_length) == 0 do max_length = max_length - 1 end
		add_to_count(max_length, -1)
		local lengths, codes, symbols, parts = memory.Int32s(256), memory.Int32s(256), {}, {} --: is(symbols, List(String)); is(parts, List(String))
		local ordered_symbols = {} --: is(ordered_symbols, List(Number))
		for size = 1, 257 do
			for symbol = 0, 255 do if code_lengths:get(symbol) == size then ordered_symbols[#ordered_symbols + 1] = symbol end end
		end
		local code, k = 0, 1
		for length = 1, 16 do
			parts[length] = string.char(counts_by_length:get(length))
			for _ = 1, counts_by_length:get(length) do
				local symbol = ordered_symbols[k] or 0
				symbols[k] = string.char(symbol)
				lengths:set(symbol, length)
				codes:set(symbol, code)
				code, k = code + 1, k + 1
			end
			code = code * 2
		end
		return { code_counts = table.concat(parts), symbols = table.concat(symbols), lengths = lengths, codes = codes }
	end

	local function create_block_writer(write_symbol, bits_per_channel)
		--: is(write_symbol, WriteJpegSymbol); is(bits_per_channel, Number)
		--: returns(WriteJpegBlock)
		local last_dc_values, max_bit_count = memory.Int32s(4), bits_per_channel + 3
		-- Tables 0 and 1 are for luma, 2 and 3 for chroma.
		local function write_value(table_index, zeros, value)
			--: is(table_index, Number); is(zeros, Number); is(value, Number)
			--: returns()
			local bit_count, remaining = 0, value < 0 and -value or value
			while remaining > 0 do bit_count, remaining = bit_count + 1, rshift(remaining, 1) end
			if bit_count > max_bit_count then error("the image is damaged", 0) end
			write_symbol(table_index, zeros * 16 + bit_count, value < 0 and value + lshift(1, bit_count) - 1 or value, bit_count)
		end
		return function(component_index, values, offset)
			local table_index = component_index == 1 and 0 or 2
			if not values then
				-- Repeat the DC value of the previous block, as A.2.4 recommends.
				write_symbol(table_index, 0, 0, 0)
				return write_symbol(table_index + 1, 0, 0, 0)
			end
			local dc_value, zeros = values:get(offset), 0
			write_value(table_index, 0, dc_value - last_dc_values:get(component_index - 1))
			last_dc_values:set(component_index - 1, dc_value)
			for k = 1, 63 do
				local value = values:get(offset + k)
				if value == 0 then zeros = zeros + 1 else
					while zeros > 15 do
						write_symbol(table_index + 1, 240, 0, 0)
						zeros = zeros - 16
					end
					write_value(table_index + 1, zeros, value)
					zeros = 0
				end
			end
			if zeros > 0 then write_symbol(table_index + 1, 0, 0, 0) end
		end
	end

	local function create_symbol_recorder()
		--: returns(WriteJpegSymbol, ReplayJpegSymbols)
		-- Each number has bit_count (4 bits), table_index (2 bits), the symbol (8 bits) and the value (16 bits).
		local parts, count, current_part = {}, RECORDED_SYMBOLS_PER_PART, memory.Int32s(1) --: is(parts, List(memories.Int32s))
		return function(table_index, symbol, value, bit_count)
			if count == RECORDED_SYMBOLS_PER_PART then
				current_part, count = memory.Int32s(RECORDED_SYMBOLS_PER_PART), 0
				parts[#parts + 1] = current_part
			end
			current_part:set(count, bor(lshift(bit_count, 26), lshift(table_index, 24), lshift(symbol, 16), value))
			count = count + 1
		end, function(write_symbol, pause)
			for i, part in ipairs(parts) do
				for k = 0, (i == #parts and count or RECORDED_SYMBOLS_PER_PART) - 1 do
					local packed_symbol = part:get(k)
					write_symbol(band(rshift(packed_symbol, 24), 3), band(rshift(packed_symbol, 16), 255), band(packed_symbol, 65535), rshift(packed_symbol, 26))
					if k % 8192 == 8191 then pause() end
				end
			end
		end
	end

	local function write_jpeg(content, replay, pause)
		--: is(content, JpegFileContent); is(replay, ReplayJpegSymbols); is(pause, Function({}, {}))
		--: returns(String)
		local components = content.components
		local counts, codes = {}, {} --: is(counts, List(memories.Int32s)); is(codes, List(OptimalHuffmanCodes))
		for i = 1, 4 do counts[i] = memory.Int32s(256) end
		replay(function(table_index, symbol)
			local table_counts = counts[table_index + 1]
			if table_counts then table_counts:set(symbol, table_counts:get(symbol) + 1) end
		end, pause)
		for i, count in ipairs(counts) do if i <= 2 or #components > 1 then codes[i] = create_optimal_codes(count) end end

		local PART_BYTES = 65536
		local parts, bytes, byte_count, pending_value, pending_bit_count = {}, memory.Bytes(PART_BYTES + 16), 0, 0, 0 --: is(parts, List(String))
		local function write_bits(value, length)
			--: is(value, Number); is(length, Number)
			--: returns()
			pending_value, pending_bit_count = bor(lshift(pending_value, length), value), pending_bit_count + length
			while pending_bit_count >= 8 do
				local byte = band(rshift(pending_value, pending_bit_count - 8), 255)
				bytes:set(byte_count, byte)
				byte_count, pending_bit_count = byte_count + 1, pending_bit_count - 8
				if byte == 255 then
					bytes:set(byte_count, 0)
					byte_count = byte_count + 1
				end
			end
			if byte_count >= PART_BYTES then parts[#parts + 1], byte_count = bytes:text(0, byte_count), 0 end
		end
		replay(function(table_index, symbol, value, length)
			local table_codes = codes[table_index + 1]
			if table_codes then write_bits(table_codes.codes:get(symbol), table_codes.lengths:get(symbol)) end
			if length > 0 then write_bits(value, length) end
		end, pause)
		if pending_bit_count > 0 then write_bits(lshift(1, 8 - pending_bit_count) - 1, 8 - pending_bit_count) end
		parts[#parts + 1] = bytes:text(0, byte_count)

		local frame_data, scan_data, huffman_data = string.char(content.bits_per_channel) .. uint16_bytes_from_number(content.height) .. uint16_bytes_from_number(content.width) .. string.char(#components), string.char(#components), ""
		for i, component in ipairs(components) do
			frame_data = frame_data .. string.char(component.component_id, component.horizontal_factor * 16 + component.vertical_factor, component.quantization_table_id)
			scan_data = scan_data .. string.char(component.component_id, i == 1 and 0 or 17)
		end
		for i, table_codes in ipairs(codes) do
			huffman_data = huffman_data .. string.char(floor((i - 1) / 2) + (i - 1) % 2 * 16) .. table_codes.code_counts .. table_codes.symbols
		end
		-- Baseline files only have 8 bits per channel and 8-bit quantization tables (B.2.2).
		local is_baseline = content.bits_per_channel == 8
		for _, quantization_segment in ipairs(content.quantization_segments) do if (quantization_segment:byte(5) or 0) >= 16 then is_baseline = false end end
		return "\255\216" .. content.density_segment .. content.metadata_segments .. content.color_segments .. table.concat(content.quantization_segments) .. create_segment(is_baseline and SOF0 or SOF1, frame_data) .. create_segment(DHT, huffman_data)
			.. create_segment(SOS, scan_data .. "\0\63\0") .. table.concat(parts) .. "\255\217"
	end

	local function copy_density_and_color_segments(jpeg, copy_options)
		--: is(jpeg, JpegSource); is(copy_options, CopyColorSegmentsOptions)
		--: returns(String, String)
		local s, density_segment, color_segments = jpeg.bytes, "", ""
		for _, jpeg_segment in ipairs(jpeg.segments) do
			local marker, data_position, size = jpeg_segment.marker, jpeg_segment.data_position, jpeg_segment.end_position - jpeg_segment.data_position + 1
			-- The last two bytes are the size of the thumbnail.
			if marker == APP0 and density_segment == "" and s:sub(data_position, data_position + 4) == "JFIF\0" and size >= 14 then density_segment = create_segment(APP0, s:sub(data_position, data_position + 11) .. "\0\0")
			elseif marker == APP14 and copy_options.includes_adobe_segment and s:sub(data_position, data_position + 4) == "Adobe" and size >= 12 then color_segments = color_segments .. create_segment(APP14, s:sub(data_position, data_position + 11))
			elseif marker == APP2 and copy_options.includes_icc_profile and s:sub(data_position, data_position + 11) == "ICC_PROFILE\0" then color_segments = color_segments .. create_segment(APP2, s:sub(data_position, jpeg_segment.end_position)) end
		end
		return density_segment, color_segments
	end

	return { write_jpeg = write_jpeg, create_block_writer = create_block_writer, create_symbol_recorder = create_symbol_recorder, copy_density_and_color_segments = copy_density_and_color_segments, create_segment = create_segment }
end

return M
