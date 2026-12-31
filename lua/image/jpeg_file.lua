-- Pictures as JPEG files, for photographs that have to be small: ITU-T T.81 (baseline, one scan), with the tables of its annex K, in the colors of JFIF 1.02.
-- FFmpeg could write them, too, but ours has only what reads (docs/media.md).
--
--   jpeg_file(memory) -> write; memory: bind.memory
--   write(image, pause) -> the bytes of the file. image: { px, w, h } as draw.png_file takes it; it can't be transparent. pause (optional): called every few ms, as
--     sandbox.lua's create_step_function has it
local bit = require("bit")
local memories = require("bind.memory")
local blocks_of = require("image.jpeg_blocks")
local raster = require("draw.raster")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local floor, max, min = math.floor, math.max, math.min

-- As libjpeg counts it.
local QUALITY = 80
-- Annex K.3: how many codes there are of 1 to 16 bits, and what they are for.
local LIGHT_DC = { counts = "\0\1\5\1\1\1\1\1\1\0\0\0\0\0\0\0", symbols = "\0\1\2\3\4\5\6\7\8\9\10\11" } --: is(LIGHT_DC, Huffman)
local COLOR_DC = { counts = "\0\3\1\1\1\1\1\1\1\1\1\0\0\0\0\0", symbols = "\0\1\2\3\4\5\6\7\8\9\10\11" } --: is(COLOR_DC, Huffman)
local LIGHT_AC = { counts = "\0\2\1\3\3\2\4\3\5\5\4\4\0\0\1\125",
	symbols = "\1\2\3\0\4\17\5\18\33\49\65\6\19\81\97\7\34\113\20\50\129\145\161\8\35\66\177\193\21\82\209\240\36\51\98\114\130\9\10\22\23\24\25\26\37\38\39\40\41\42\52\53\54\55\56\57\58\67\68\69\70\71\72\73\74\83\84\85\86\87\88\89\90\99\100\101\102\103\104\105\106\115\116\117\118\119\120\121\122\131\132\133\134\135\136\137\138\146\147\148\149\150\151\152\153\154\162\163\164\165\166\167\168\169\170\178\179\180\181\182\183\184\185\186\194\195\196\197\198\199\200\201\202\210\211\212\213\214\215\216\217\218\225\226\227\228\229\230\231\232\233\234\241\242\243\244\245\246\247\248\249\250" } --: is(LIGHT_AC, Huffman)
local COLOR_AC = { counts = "\0\2\1\2\4\4\3\4\7\5\4\4\0\1\2\119",
	symbols = "\0\1\2\3\17\4\5\33\49\6\18\65\81\7\97\113\19\34\50\129\8\20\66\145\161\177\193\9\35\51\82\240\21\98\114\209\10\22\36\52\225\37\241\23\24\25\26\38\39\40\41\42\53\54\55\56\57\58\67\68\69\70\71\72\73\74\83\84\85\86\87\88\89\90\99\100\101\102\103\104\105\106\115\116\117\118\119\120\121\122\130\131\132\133\134\135\136\137\138\146\147\148\149\150\151\152\153\154\162\163\164\165\166\167\168\169\170\178\179\180\181\182\183\184\185\186\194\195\196\197\198\199\200\201\202\210\211\212\213\214\215\216\217\218\226\227\228\229\230\231\232\233\234\242\243\244\245\246\247\248\249\250" } --: is(COLOR_AC, Huffman)

--: Huffman = { counts = String, symbols = String }
--: Codes = { code = memories.Int32s, length = memories.Int32s }

return function(memory)
	--: is(memory, memories.Memory)

	-- Annex C.2
	local function codes(huffman)
		--: is(huffman, Huffman)
		--: returns(Codes)
		local all, code, position = { code = memory.Int32s(256), length = memory.Int32s(256) }, 0, 1
		--: is(all, Codes)
		for length = 1, 16 do
			for _ = 1, huffman.counts:byte(length) or 0 do
				local symbol = huffman.symbols:byte(position) or 0
				all.code:set(symbol, code)
				all.length:set(symbol, length)
				code, position = code + 1, position + 1
			end
			code = code * 2
		end
		return all
	end
	local shared = blocks_of(memory)
	local light_table, color_table = shared.tables(QUALITY)
	local light_divisors, color_divisors = shared.divisors(light_table), shared.divisors(color_table)
	local light_dc, color_dc, light_ac, color_ac = codes(LIGHT_DC), codes(COLOR_DC), codes(LIGHT_AC), codes(COLOR_AC)
	local block = memory.Int16s(64)

	local function two(n)
		--: is(n, Number)
		--: returns(String)
		return string.char(floor(n / 256), n % 256)
	end
	local function segment(mark, data)
		--: is(mark, String)
		--: is(data, String)
		--: returns(String)
		return "\255" .. mark .. two(#data + 2) .. data
	end

	local function digits(list)
		--: is(list, List(Number))
		--: returns(String)
		local parts = {} --: is(parts, List(String))
		for i, n in ipairs(list) do parts[i] = string.char(n) end
		return table.concat(parts)
	end

	return function(image, pause)
		--: is(image, raster.Image)
		--: is(pause, Optional(Function({}, {})))
		local px, w, h = image.px, image.w, image.h
		if w < 1 or h < 1 or w > 65535 or h > 65535 then error("JPEG files can't have this size", 0) end
		-- The colors have half the size, so 16 by 16 pixels are 6 blocks.
		local across, down = floor((w + 15) / 16), floor((h + 15) / 16)
		local width, height = across * 16, down * 16
		local light, blue, red = memory.Floats(width * height), memory.Floats(width * height / 4), memory.Floats(width * height / 4)
		for y = 0, height - 1 do
			for x = 0, width - 1 do
				local v = px:get(min(y, h - 1) * w + min(x, w - 1))
				local r, g, b = band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255)
				light:set(y * width + x, 0.299 * r + 0.587 * g + 0.114 * b - 128)
				local offset = floor(y / 2) * width / 2 + floor(x / 2)
				blue:set(offset, blue:get(offset) + (-0.168736 * r - 0.331264 * g + 0.5 * b) / 4)
				red:set(offset, red:get(offset) + (0.5 * r - 0.418688 * g - 0.081312 * b) / 4)
			end
			if pause and y % 16 == 15 then pause() end
		end

		-- A block has at most 64 codes of 16 bits with 11 more each, and each byte may need a zero after it.
		local room = 65536
		local bytes, count, kept, kept_bits = memory.Bytes(room), 0, 0, 0
		local function put(code, length)
			--: is(code, Number)
			--: is(length, Number)
			--: returns()
			kept, kept_bits = bor(lshift(kept, length), code), kept_bits + length
			while kept_bits >= 8 do
				local byte = band(rshift(kept, kept_bits - 8), 255)
				bytes:set(count, byte)
				count, kept_bits = count + 1, kept_bits - 8
				if byte == 255 then
					bytes:set(count, 0)
					count = count + 1
				end
			end
			kept = band(kept, lshift(1, kept_bits) - 1)
		end
		local function put_value(all, zeros, value)
			--: is(all, Codes)
			--: is(zeros, Number)
			--: is(value, Number)
			--: returns()
			local size, rest = 0, value < 0 and -value or value
			while rest > 0 do size, rest = size + 1, rshift(rest, 1) end
			local symbol = zeros * 16 + size
			put(all.code:get(symbol), all.length:get(symbol))
			if size > 0 then put(value < 0 and value + lshift(1, size) - 1 or value, size) end
		end
		local function put_block(plane, row, x, y, by, dc, ac, last)
			--: is(plane, memories.Floats)
			--: is(row, Number)
			--: is(x, Number)
			--: is(y, Number)
			--: is(by, memories.Doubles)
			--: is(dc, Codes)
			--: is(ac, Codes)
			--: is(last, Number)
			--: returns(Number)
			if count + 1024 > room then
				local larger = memory.Bytes(room * 2)
				larger:copy(0, bytes, 0, count)
				bytes, room = larger, room * 2
			end
			shared.turn(plane, y * row + x, row, by, 0, block)
			local first, zeros = block:get(0), 0
			put_value(dc, 0, first - last)
			for i = 1, 63 do
				local value = block:get(i)
				if value == 0 then zeros = zeros + 1 else
					while zeros > 15 do
						put(ac.code:get(240), ac.length:get(240))
						zeros = zeros - 16
					end
					put_value(ac, zeros, value)
					zeros = 0
				end
			end
			if zeros > 0 then put(ac.code:get(0), ac.length:get(0)) end
			return first
		end

		local last_light, last_blue, last_red = 0, 0, 0
		for y = 0, down - 1 do
			for x = 0, across - 1 do
				for i = 0, 3 do last_light = put_block(light, width, x * 16 + i % 2 * 8, y * 16 + floor(i / 2) * 8, light_divisors, light_dc, light_ac, last_light) end
				last_blue = put_block(blue, width / 2, x * 8, y * 8, color_divisors, color_dc, color_ac, last_blue)
				last_red = put_block(red, width / 2, x * 8, y * 8, color_divisors, color_dc, color_ac, last_red)
			end
			if pause then pause() end
		end
		if kept_bits > 0 then put(lshift(1, 8 - kept_bits) - 1, 8 - kept_bits) end
		return "\255\216" .. segment("\224", "JFIF\0\1\2\0\0\1\0\1\0\0") .. segment("\219", "\0" .. digits(light_table) .. "\1" .. digits(color_table))
			.. segment("\192", "\8" .. two(h) .. two(w) .. "\3\1\34\0\2\17\1\3\17\1")
			.. segment("\196", "\0" .. LIGHT_DC.counts .. LIGHT_DC.symbols .. "\16" .. LIGHT_AC.counts .. LIGHT_AC.symbols .. "\1" .. COLOR_DC.counts .. COLOR_DC.symbols .. "\17" .. COLOR_AC.counts .. COLOR_AC.symbols)
			.. segment("\218", "\3\1\0\2\17\3\17\0\63\0") .. bytes:text(0, count) .. "\255\217"
	end
end
