-- Encodes images as baseline JPEG files with one scan (ITU-T T.81), the example tables of its annex K, and the colors of JFIF 1.02.
-- For photos that have to be small. The included FFmpeg only has decoders (docs/media.md).
local bit = require("bit")
local memories = require("bind.memory")
local jpeg_block_transform = require("image.jpeg_block_transform")
local pixel_images = require("draw.pixel_image")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local floor, max, min = math.floor, math.max, math.min

local M = {}

-- 1 to 100, on the scale of libjpeg.
local QUALITY = 80
-- Annex K.3: how many codes have 1 to 16 bits, and their symbols.
local LUMA_DC = { code_counts = "\0\1\5\1\1\1\1\1\1\0\0\0\0\0\0\0", symbols = "\0\1\2\3\4\5\6\7\8\9\10\11" } --: is(LUMA_DC, HuffmanTable)
local CHROMA_DC = { code_counts = "\0\3\1\1\1\1\1\1\1\1\1\0\0\0\0\0", symbols = "\0\1\2\3\4\5\6\7\8\9\10\11" } --: is(CHROMA_DC, HuffmanTable)
local LUMA_AC = { code_counts = "\0\2\1\3\3\2\4\3\5\5\4\4\0\0\1\125",
	symbols = "\1\2\3\0\4\17\5\18\33\49\65\6\19\81\97\7\34\113\20\50\129\145\161\8\35\66\177\193\21\82\209\240\36\51\98\114\130\9\10\22\23\24\25\26\37\38\39\40\41\42\52\53\54\55\56\57\58\67\68\69\70\71\72\73\74\83\84\85\86\87\88\89\90\99\100\101\102\103\104\105\106\115\116\117\118\119\120\121\122\131\132\133\134\135\136\137\138\146\147\148\149\150\151\152\153\154\162\163\164\165\166\167\168\169\170\178\179\180\181\182\183\184\185\186\194\195\196\197\198\199\200\201\202\210\211\212\213\214\215\216\217\218\225\226\227\228\229\230\231\232\233\234\241\242\243\244\245\246\247\248\249\250" } --: is(LUMA_AC, HuffmanTable)
local CHROMA_AC = { code_counts = "\0\2\1\2\4\4\3\4\7\5\4\4\0\1\2\119",
	symbols = "\0\1\2\3\17\4\5\33\49\6\18\65\81\7\97\113\19\34\50\129\8\20\66\145\161\177\193\9\35\51\82\240\21\98\114\209\10\22\36\52\225\37\241\23\24\25\26\38\39\40\41\42\53\54\55\56\57\58\67\68\69\70\71\72\73\74\83\84\85\86\87\88\89\90\99\100\101\102\103\104\105\106\115\116\117\118\119\120\121\122\130\131\132\133\134\135\136\137\138\146\147\148\149\150\151\152\153\154\162\163\164\165\166\167\168\169\170\178\179\180\181\182\183\184\185\186\194\195\196\197\198\199\200\201\202\210\211\212\213\214\215\216\217\218\226\227\228\229\230\231\232\233\234\242\243\244\245\246\247\248\249\250" } --: is(CHROMA_AC, HuffmanTable)

--: HuffmanTable = { code_counts = String, symbols = String }
--: HuffmanCodes = { codes_by_symbol = memories.Int32s, lengths_by_symbol = memories.Int32s }

-- encode_jpeg(image, pause): Returns the bytes of the file. The image must be opaque.
-- pause(): Called every few ms if it isn't nil. For create_step_function of sandbox.lua.
--: EncodeJpeg = Function({ pixel_images.PixelImage, Optional(Function({}, {})) }, { String })

function M.create_jpeg_encoder(memory)
	--: is(memory, memories.Memory)
	--: returns(EncodeJpeg)

	-- Annex C.2.
	local function create_huffman_codes(huffman)
		--: is(huffman, HuffmanTable)
		--: returns(HuffmanCodes)
		local huffman_codes, code, position = { codes_by_symbol = memory.Int32s(256), lengths_by_symbol = memory.Int32s(256) }, 0, 1
		--: is(huffman_codes, HuffmanCodes)
		for length = 1, 16 do
			for _ = 1, huffman.code_counts:byte(length) or 0 do
				local symbol = huffman.symbols:byte(position) or 0
				huffman_codes.codes_by_symbol:set(symbol, code)
				huffman_codes.lengths_by_symbol:set(symbol, length)
				code, position = code + 1, position + 1
			end
			code = code * 2
		end
		return huffman_codes
	end
	local block_transform = jpeg_block_transform.create_block_transform(memory)
	local luma_table, chroma_table = block_transform.create_quantization_tables(QUALITY)
	local luma_divisors, chroma_divisors = block_transform.create_divisors(luma_table), block_transform.create_divisors(chroma_table)
	local luma_dc, chroma_dc, luma_ac, chroma_ac = create_huffman_codes(LUMA_DC), create_huffman_codes(CHROMA_DC), create_huffman_codes(LUMA_AC), create_huffman_codes(CHROMA_AC)
	local block = memory.Int16s(64)

	local function uint16_bytes_from_number(n)
		--: is(n, Number)
		--: returns(String)
		return string.char(floor(n / 256), n % 256)
	end
	local function create_segment(marker, data)
		--: is(marker, String)
		--: is(data, String)
		--: returns(String)
		return "\255" .. marker .. uint16_bytes_from_number(#data + 2) .. data
	end

	local function bytes_from_numbers(numbers)
		--: is(numbers, List(Number))
		--: returns(String)
		local parts = {} --: is(parts, List(String))
		for i, n in ipairs(numbers) do parts[i] = string.char(n) end
		return table.concat(parts)
	end

	return function(image, pause)
		--: is(image, pixel_images.PixelImage)
		--: is(pause, Optional(Function({}, {})))
		local px, w, h = image.pixels, image.width, image.height
		if w < 1 or h < 1 or w > 65535 or h > 65535 then error("JPEG files can't have this size", 0) end
		-- The chroma channels have half the resolution, so 16 x 16 pixels are 6 blocks.
		local mcu_columns, mcu_rows = floor((w + 15) / 16), floor((h + 15) / 16)
		local width, height = mcu_columns * 16, mcu_rows * 16
		local luma_samples, cb_samples, cr_samples = memory.Floats(width * height), memory.Floats(width * height / 4), memory.Floats(width * height / 4)
		for y = 0, height - 1 do
			for x = 0, width - 1 do
				local color = px:get(min(y, h - 1) * w + min(x, w - 1))
				local r, g, b = band(rshift(color, 16), 255), band(rshift(color, 8), 255), band(color, 255)
				luma_samples:set(y * width + x, 0.299 * r + 0.587 * g + 0.114 * b - 128)
				local offset = floor(y / 2) * width / 2 + floor(x / 2)
				cb_samples:set(offset, cb_samples:get(offset) + (-0.168736 * r - 0.331264 * g + 0.5 * b) / 4)
				cr_samples:set(offset, cr_samples:get(offset) + (0.5 * r - 0.418688 * g - 0.081312 * b) / 4)
			end
			if pause and y % 16 == 15 then pause() end
		end

		-- A block has at most 64 codes of 16 bits followed by 11 bits, and each byte can require a zero after it.
		local capacity = 65536
		local bytes, count, pending_value, pending_bit_count = memory.Bytes(capacity), 0, 0, 0
		local function write_bits(code, length)
			--: is(code, Number)
			--: is(length, Number)
			--: returns()
			pending_value, pending_bit_count = bor(lshift(pending_value, length), code), pending_bit_count + length
			while pending_bit_count >= 8 do
				local byte = band(rshift(pending_value, pending_bit_count - 8), 255)
				bytes:set(count, byte)
				count, pending_bit_count = count + 1, pending_bit_count - 8
				if byte == 255 then
					bytes:set(count, 0)
					count = count + 1
				end
			end
			pending_value = band(pending_value, lshift(1, pending_bit_count) - 1)
		end
		local function write_value(huffman_codes, zeros, value)
			--: is(huffman_codes, HuffmanCodes)
			--: is(zeros, Number)
			--: is(value, Number)
			--: returns()
			local bit_count, remaining = 0, value < 0 and -value or value
			while remaining > 0 do bit_count, remaining = bit_count + 1, rshift(remaining, 1) end
			local symbol = zeros * 16 + bit_count
			write_bits(huffman_codes.codes_by_symbol:get(symbol), huffman_codes.lengths_by_symbol:get(symbol))
			if bit_count > 0 then write_bits(value < 0 and value + lshift(1, bit_count) - 1 or value, bit_count) end
		end
		local function write_block(samples, row_length, x, y, divisors, dc_codes, ac_codes, last_dc_value)
			--: is(samples, memories.Floats)
			--: is(row_length, Number)
			--: is(x, Number)
			--: is(y, Number)
			--: is(divisors, memories.Doubles)
			--: is(dc_codes, HuffmanCodes)
			--: is(ac_codes, HuffmanCodes)
			--: is(last_dc_value, Number)
			--: returns(Number)
			if count + 1024 > capacity then
				local larger = memory.Bytes(capacity * 2)
				larger:copy(0, bytes, 0, count)
				bytes, capacity = larger, capacity * 2
			end
			block_transform.transform_block(samples, y * row_length + x, row_length, divisors, 0, block)
			local dc_value, zeros = block:get(0), 0
			write_value(dc_codes, 0, dc_value - last_dc_value)
			for i = 1, 63 do
				local value = block:get(i)
				if value == 0 then zeros = zeros + 1 else
					while zeros > 15 do
						write_bits(ac_codes.codes_by_symbol:get(240), ac_codes.lengths_by_symbol:get(240))
						zeros = zeros - 16
					end
					write_value(ac_codes, zeros, value)
					zeros = 0
				end
			end
			if zeros > 0 then write_bits(ac_codes.codes_by_symbol:get(0), ac_codes.lengths_by_symbol:get(0)) end
			return dc_value
		end

		local last_luma, last_cb, last_cr = 0, 0, 0
		for y = 0, mcu_rows - 1 do
			for x = 0, mcu_columns - 1 do
				for i = 0, 3 do last_luma = write_block(luma_samples, width, x * 16 + i % 2 * 8, y * 16 + floor(i / 2) * 8, luma_divisors, luma_dc, luma_ac, last_luma) end
				last_cb = write_block(cb_samples, width / 2, x * 8, y * 8, chroma_divisors, chroma_dc, chroma_ac, last_cb)
				last_cr = write_block(cr_samples, width / 2, x * 8, y * 8, chroma_divisors, chroma_dc, chroma_ac, last_cr)
			end
			if pause then pause() end
		end
		if pending_bit_count > 0 then write_bits(lshift(1, 8 - pending_bit_count) - 1, 8 - pending_bit_count) end
		return "\255\216" .. create_segment("\224", "JFIF\0\1\2\0\0\1\0\1\0\0") .. create_segment("\219", "\0" .. bytes_from_numbers(luma_table) .. "\1" .. bytes_from_numbers(chroma_table))
			.. create_segment("\192", "\8" .. uint16_bytes_from_number(h) .. uint16_bytes_from_number(w) .. "\3\1\34\0\2\17\1\3\17\1")
			.. create_segment("\196", "\0" .. LUMA_DC.code_counts .. LUMA_DC.symbols .. "\16" .. LUMA_AC.code_counts .. LUMA_AC.symbols .. "\1" .. CHROMA_DC.code_counts .. CHROMA_DC.symbols .. "\17" .. CHROMA_AC.code_counts .. CHROMA_AC.symbols)
			.. create_segment("\218", "\3\1\0\2\17\3\17\0\63\0") .. bytes:text(0, count) .. "\255\217"
	end
end

return M
