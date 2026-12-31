-- PNG decoding to premultiplied 32-bit pixels.
--
-- decode(data [, max_pixels]) takes the file as a Lua string and returns
-- { w, h, px }: px the memory of w * h premultiplied 0xAARRGGBB, rows top
-- to bottom. Otherwise nil and a message. Images over max_pixels (default
-- MAX_PIXELS) are refused before anything is allocated for them.
--
-- Every color type, bit depth, filter type and interlace method of the
-- PNG specification is decoded; 16-bit samples are rounded to 8 bits.
-- Color-space chunks (gAMA, cHRM, sRGB, iCCP, ...) are ignored: samples
-- are taken as they are stored.
--
--   png(new, zlib) -> { decode }; new: bind.memory; zlib: what inflate(new)
--     returns
local bit = require("bit")
local inflate = require("inflate")
local memory = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, abs = math.floor, math.abs

local MAX_PIXELS = 2 ^ 24

local SIGNATURE = "\137PNG\r\n\26\n"

--: local Bytes = memory.Bytes
--: local Pixels = memory.UInt32s

-- Samples per pixel and allowed bit depths by color type.
--: ColorType = { channels = Number, bit_depths = Map(Number, Boolean) }
local COLOR_TYPES = {
	[0] = { channels = 1, bit_depths = { [1] = true, [2] = true, [4] = true, [8] = true, [16] = true } },
	[2] = { channels = 3, bit_depths = { [8] = true, [16] = true } },
	[3] = { channels = 1, bit_depths = { [1] = true, [2] = true, [4] = true, [8] = true } },
	[4] = { channels = 2, bit_depths = { [8] = true, [16] = true } },
	[6] = { channels = 4, bit_depths = { [8] = true, [16] = true } },
}
--: is(COLOR_TYPES, Map(Number, ColorType))

-- x0, y0, dx, dy: the first pixel of a pass, and the distances between its pixels.
--: InterlacePassLayout = { Number, Number, Number, Number }
local ADAM7 = {
	{ 0, 0, 8, 8 }, { 4, 0, 8, 8 }, { 0, 4, 4, 8 }, { 2, 0, 4, 4 },
	{ 0, 2, 2, 4 }, { 1, 0, 2, 2 }, { 0, 1, 1, 2 },
}
--: is(ADAM7, List(InterlacePassLayout))
local NOT_INTERLACED = { { 0, 0, 1, 1 } }
--: is(NOT_INTERLACED, List(InterlacePassLayout))

-- A pass of w x h pixels. row_bytes: the bytes per row, without the filter byte.
--: InterlacePass = { width = Number, height = Number, row_bytes = Number, layout = InterlacePassLayout }
-- size: the total bytes of all rows.
--: ImageHeader = { width = Number, height = Number, bit_depth = Number, color_type = Number, bits_per_pixel = Number, passes = List(InterlacePass), unpacked_size_bytes = Number }
-- What convert needs to know about an image. gray, or r, g and b: the sample values that
-- stand for transparent, -1 for none; palette: with `colors` pixels.
--: SampleFormat = { color_type = Number, bit_depth = Number, transparent_gray = Number, transparent_red = Number, transparent_green = Number, transparent_blue = Number, palette = Pixels, palette_size = Number }

-- The number at byte o, or nil when s ends before.
local function read_u16(s, o)
	--: is(s, String)
	--: returns(Optional(Number))
	local high, low = s:byte(o, o + 1)
	return high and low and high * 256 + low
end
local function read_u32(s, o)
	local high, low = read_u16(s, o), read_u16(s, o + 2)
	return high and low and high * 65536 + low
end

-- Nearest 8-bit value to a 16-bit sample v (v / 257 rounded).
local function round_to_8_bits(v)
	return rshift(v * 255 + 32895, 16)
end

-- Premultiplied 0xAARRGGBB from 8-bit straight r, g, b, a; each product
-- divided by 255 with rounding.
local function premultiplied_argb_from_rgba(r, g, b, a)
	if a == 255 then return bor(0xff000000, lshift(r, 16), lshift(g, 8), b) end
	if a == 0 then return 0 end
	r = r * a + 128
	g = g * a + 128
	b = b * a + 128
	r = rshift(r + rshift(r, 8), 8)
	g = rshift(g + rshift(g, 8), 8)
	b = rshift(b + rshift(b, 8), 8)
	return bor(lshift(a, 24), lshift(r, 16), lshift(g, 8), b)
end

-- Reverses the filter of n rows with rb bytes each in p, starting at byte
-- `at` (each row preceded by its filter byte). bpp: bytes per complete pixel
-- (at least 1). Returns an error for an unknown filter.
local function unfilter(p, offset, n, rb, bpp)
	--: is(p, Bytes)
	--: returns(Optional(String))
	for row = 1, n do
		local f = p:get(offset)
		-- The row's first byte, the first byte after its first complete pixel, and the last byte.
		local first, from, last = offset + 1, offset + 1 + bpp, offset + rb
		-- The distance to the byte above.
		local up = row > 1 and rb + 1 or 0
		if f == 1 then
			for i = from, last do p:set(i, band(p:get(i) + p:get(i - bpp), 255)) end
		elseif f == 2 then
			if up > 0 then
				for i = first, last do p:set(i, band(p:get(i) + p:get(i - up), 255)) end
			end
		elseif f == 3 then
			if up > 0 then
				for i = first, from - 1 do p:set(i, band(p:get(i) + rshift(p:get(i - up), 1), 255)) end
				for i = from, last do p:set(i, band(p:get(i) + rshift(p:get(i - bpp) + p:get(i - up), 1), 255)) end
			else
				for i = from, last do p:set(i, band(p:get(i) + rshift(p:get(i - bpp), 1), 255)) end
			end
		elseif f == 4 then
			if up > 0 then
				for i = first, from - 1 do p:set(i, band(p:get(i) + p:get(i - up), 255)) end
				for i = from, last do
					local a, b, c = p:get(i - bpp), p:get(i - up), p:get(i - up - bpp)
					local pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - c - c)
					local pred = c
					if pa <= pb and pa <= pc then pred = a elseif pb <= pc then pred = b end
					p:set(i, band(p:get(i) + pred, 255))
				end
			else
				-- With the row above all zero, Paeth predicts the left byte.
				for i = from, last do p:set(i, band(p:get(i) + p:get(i - bpp), 255)) end
			end
		elseif f ~= 0 then
			return "unknown filter type " .. f
		end
		offset = offset + rb + 1
	end
	return nil
end

local function read_sample16(r, offset)
	--: is(r, Bytes)
	--: returns(Number)
	return r:get(offset) * 256 + r:get(offset + 1)
end

-- Writes the n pixels of one unfiltered row, whose bytes start at `at` in r,
-- into out at o, o + step, ... Returns an error for a palette index outside
-- the palette.
local function convert_row(samples, r, offset, n, out, o, step)
	--: is(samples, SampleFormat)
	--: is(r, Bytes)
	--: is(out, Pixels)
	--: returns(Optional(String))
	local ct, d = samples.color_type, samples.bit_depth
	if ct == 6 then
		if d == 8 then
			for i = 0, n - 1 do
				local q = offset + i * 4
				out:set(o, premultiplied_argb_from_rgba(r:get(q), r:get(q + 1), r:get(q + 2), r:get(q + 3)))
				o = o + step
			end
		else
			for i = 0, n - 1 do
				local q = offset + i * 8
				out:set(o, premultiplied_argb_from_rgba(round_to_8_bits(read_sample16(r, q)), round_to_8_bits(read_sample16(r, q + 2)), round_to_8_bits(read_sample16(r, q + 4)),
					round_to_8_bits(read_sample16(r, q + 6))))
				o = o + step
			end
		end
	elseif ct == 2 then
		local tr, tg, tb = samples.transparent_red, samples.transparent_green, samples.transparent_blue
		if d == 8 then
			for i = 0, n - 1 do
				local q = offset + i * 3
				local R, G, B = r:get(q), r:get(q + 1), r:get(q + 2)
				out:set(o, (R == tr and G == tg and B == tb) and 0 or bor(0xff000000, lshift(R, 16), lshift(G, 8), B))
				o = o + step
			end
		else
			for i = 0, n - 1 do
				local q = offset + i * 6
				local R, G, B = read_sample16(r, q), read_sample16(r, q + 2), read_sample16(r, q + 4)
				out:set(o, (R == tr and G == tg and B == tb) and 0
					or bor(0xff000000, lshift(round_to_8_bits(R), 16), lshift(round_to_8_bits(G), 8), round_to_8_bits(B)))
				o = o + step
			end
		end
	elseif ct == 4 then
		if d == 8 then
			for i = 0, n - 1 do
				local v = r:get(offset + i * 2)
				out:set(o, premultiplied_argb_from_rgba(v, v, v, r:get(offset + i * 2 + 1)))
				o = o + step
			end
		else
			for i = 0, n - 1 do
				local v = round_to_8_bits(read_sample16(r, offset + i * 4))
				out:set(o, premultiplied_argb_from_rgba(v, v, v, round_to_8_bits(read_sample16(r, offset + i * 4 + 2))))
				o = o + step
			end
		end
	elseif ct == 0 then
		local key = samples.transparent_gray
		if d == 16 then
			for i = 0, n - 1 do
				local v = read_sample16(r, offset + i * 2)
				out:set(o, v == key and 0 or 0xff000000 + round_to_8_bits(v) * 0x10101)
				o = o + step
			end
		else
			-- Sub-byte samples are packed from the high bits of each byte.
			local mask, scale = lshift(1, d) - 1, 255 / (lshift(1, d) - 1)
			for i = 0, n - 1 do
				local b = i * d
				local v = band(rshift(r:get(offset + rshift(b, 3)), 8 - d - band(b, 7)), mask)
				out:set(o, v == key and 0 or 0xff000000 + v * scale * 0x10101)
				o = o + step
			end
		end
	else
		local pal, npal = samples.palette, samples.palette_size
		local mask = lshift(1, d) - 1
		for i = 0, n - 1 do
			local b = i * d
			local v = band(rshift(r:get(offset + rshift(b, 3)), 8 - d - band(b, 7)), mask)
			if v >= npal then return "palette index out of range" end
			out:set(o, pal:get(v))
			o = o + step
		end
	end
	return nil
end

local function fail(msg)
	return nil, "PNG: " .. msg
end

-- The chunk at byte at: its type, its data and the position of the next one; or nil
-- and an error.
local function read_chunk(data, at, crc32)
	--: is(data, String)
	--: is(crc32, Function({ Number, String }, { Number }))
	--: returns(Optional(String), String, Number)
	local n = read_u32(data, at)
	if not n or n > 0x7fffffff or at + 11 + n > #data then return nil, "truncated chunk", at end
	local content = data:sub(at + 4, at + 7 + n)
	local kind = content:sub(1, 4)
	if crc32(0, content) ~= read_u32(data, at + 8 + n) then return nil, "CRC mismatch in " .. kind .. " chunk", at end
	return kind, content:sub(5), at + 12 + n
end

local function read_header(body, max_pixels)
	--: is(body, String)
	--: is(max_pixels, Number)
	--: returns(Optional(ImageHeader), Optional(String))
	local w, h = read_u32(body, 1), read_u32(body, 5)
	local depth, color, compression, filter, interlace = body:byte(9, 13)
	if not (w and h and depth and color and compression and filter and interlace) or #body > 13 then
		return nil, "bad IHDR length"
	end
	if w == 0 or h == 0 or w > 0x7fffffff or h > 0x7fffffff then return nil, "bad dimensions" end
	if w * h > max_pixels then return nil, ("image too large (%dx%d)"):format(w, h) end
	local color_type = COLOR_TYPES[color]
	if not color_type then return nil, "bad color type " .. color end
	if not color_type.bit_depths[depth] then
		return nil, ("bad bit depth %d for color type %d"):format(depth, color)
	end
	if compression ~= 0 then return nil, "unknown compression method" end
	if filter ~= 0 then return nil, "unknown filter method" end
	if interlace > 1 then return nil, "unknown interlace method" end
	local bits = color_type.channels * depth
	local passes, size = {}, 0
	--: is(passes, List(InterlacePass))
	for _, step in ipairs(interlace == 1 and ADAM7 or NOT_INTERLACED) do
		local pw = floor((w - step[1] + step[3] - 1) / step[3])
		local ph = floor((h - step[2] + step[4] - 1) / step[4])
		if pw > 0 and ph > 0 then
			local row_bytes = floor((pw * bits + 7) / 8)
			passes[#passes + 1] = { width = pw, height = ph, row_bytes = row_bytes, layout = step }
			size = size + ph * (1 + row_bytes)
		end
	end
	return { width = w, height = h, bit_depth = depth, color_type = color, bits_per_pixel = bits, passes = passes, unpacked_size_bytes = size }
end

return function(new, zlib)
	--: is(new, memory.Memory)
	--: is(zlib, inflate.inflate)
	local M = {}

	-- The palette, with the alpha values that were given for its first colors.
	local function create_palette(colors, alpha)
		--: is(colors, String)
		--: is(alpha, String)
		--: returns(Pixels)
		local palette, i = new.UInt32s(256), 0
		local r, g, b = colors:byte(1, 3)
		while r and g and b do
			palette:set(i, premultiplied_argb_from_rgba(r, g, b, alpha:byte(i + 1) or 255))
			i = i + 1
			r, g, b = colors:byte(3 * i + 1, 3 * i + 3)
		end
		return palette
	end

	function M.decode(data, max_pixels)
		--: is(data, String)
		--: is(max_pixels, Optional(Number))
		--: returns(Optional(pixel_images.PixelImage), Optional(String))
		if data:sub(1, 8) ~= SIGNATURE then return fail("not a PNG file") end
		local header, colors, transparency = nil, nil, nil
		--: is(header, Optional(ImageHeader))
		-- The rows of all passes. filled: how many bytes have been inflated so far.
		local rows, filled = nil, 0
		--: is(rows, Optional(Bytes))
		local decoder = zlib.create_decoder()
		local kind, body, at, previous = nil, nil, 9, nil
		while kind ~= "IEND" do
			previous = kind
			kind, body, at = read_chunk(data, at, zlib.crc32)
			if not kind then return fail(body) end
			if kind == "IHDR" then
				if header then return fail("duplicate IHDR") end
				local read, err = read_header(body, max_pixels or MAX_PIXELS)
				if err then return fail(err) end
				header = read
			elseif not header then
				return fail("missing IHDR")
			elseif kind == "PLTE" then
				local n = #body
				if colors then return fail("duplicate PLTE") end
				if rows then return fail("PLTE after IDAT") end
				if header.color_type == 0 or header.color_type == 4 then return fail("PLTE in a grayscale image") end
				if n == 0 or n % 3 ~= 0 or n > 768 then return fail("bad PLTE length") end
				if header.color_type == 3 and n / 3 > lshift(1, header.bit_depth) then
					return fail("PLTE larger than the bit depth allows")
				end
				colors = body
			elseif kind == "tRNS" then
				if transparency then return fail("duplicate tRNS") end
				if rows then return fail("tRNS after IDAT") end
				if header.color_type == 3 then
					if not colors then return fail("tRNS before PLTE") end
					if #body > #colors / 3 then return fail("tRNS longer than PLTE") end
				elseif header.color_type == 0 or header.color_type == 2 then
					if #body ~= (header.color_type == 0 and 2 or 6) then return fail("bad tRNS length") end
				else
					return fail("tRNS in an image with an alpha channel")
				end
				transparency = body
			elseif kind == "IDAT" then
				if rows and previous ~= "IDAT" then return fail("IDAT chunks not consecutive") end
				if header.color_type == 3 and not colors then return fail("missing PLTE") end
				local target, size = rows or new.Bytes(header.unpacked_size_bytes), header.unpacked_size_bytes
				rows = target
				if filled < size then
					local _, err = decoder:push(body, function(s)
						local n = math.min(#s, size - filled)
						if n > 0 then
							target:write_string(filled, n < #s and s:sub(1, n) or s)
							filled = filled + n
						end
					end)
					if err then return fail(err) end
				end
			-- Bit 5 of the first byte is clear in a critical chunk.
			elseif kind ~= "IEND" and kind:find("^[%z\1-\31\64-\95\128-\159\192-\223]") then
				return fail("unknown critical chunk " .. kind)
			end
		end
		if not (header and rows) then return fail("no image data") end
		if filled < header.unpacked_size_bytes then return fail("image data is truncated") end

		local key = header.color_type ~= 3 and transparency or ""
		local samples = { color_type = header.color_type, bit_depth = header.bit_depth, transparent_gray = read_u16(key, 1) or -1, transparent_red = read_u16(key, 1) or -1,
			transparent_green = read_u16(key, 3) or -1, transparent_blue = read_u16(key, 5) or -1,
			palette = create_palette(colors or "", header.color_type == 3 and transparency or ""), palette_size = #(colors or "") / 3 }
		--: is(samples, SampleFormat)
		local bpp = math.max(1, rshift(header.bits_per_pixel, 3))
		local out = new.UInt32s(header.width * header.height)
		local at = 0
		for _, pass in ipairs(header.passes) do
			local err = unfilter(rows, at, pass.height, pass.row_bytes, bpp)
			if err then return fail(err) end
			local step = pass.layout
			for y = 0, pass.height - 1 do
				err = convert_row(samples, rows, at + 1, pass.width, out, (step[2] + y * step[4]) * header.width + step[1], step[3])
				if err then return fail(err) end
				at = at + pass.row_bytes + 1
			end
		end
		return { width = header.width, height = header.height, pixels = out }
	end

	return M
end
