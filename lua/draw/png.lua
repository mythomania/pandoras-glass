-- PNG decoding to premultiplied 32-bit pixels.
--
-- decode(data [, max_pixels]) takes the file as a Lua string and returns
-- { w, h, px }: px a uint32_t[w * h] of premultiplied 0xAARRGGBB, rows top
-- to bottom. Otherwise nil and a message. Images over max_pixels (default
-- MAX_PIXELS) are refused before anything is allocated for them.
--
-- Every color type, bit depth, filter type and interlace method of the
-- PNG specification is decoded; 16-bit samples are rounded to 8 bits.
-- Color-space chunks (gAMA, cHRM, sRGB, iCCP, ...) are ignored: samples
-- are taken as they are stored.
--
--   png(memory, zlib) -> { decode }; memory: system.memory; zlib:
--     system.zlib's functions
local bit = require("bit")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, abs = math.floor, math.abs

local MAX_PIXELS = 2 ^ 24

local SIGNATURE = "\137PNG\r\n\26\n"

-- Allowed bit depths per color type, and samples per pixel.
local DEPTHS = {
	[0] = { [1] = true, [2] = true, [4] = true, [8] = true, [16] = true },
	[2] = { [8] = true, [16] = true },
	[3] = { [1] = true, [2] = true, [4] = true, [8] = true },
	[4] = { [8] = true, [16] = true },
	[6] = { [8] = true, [16] = true },
}
local CHANNELS = { [0] = 1, [2] = 3, [3] = 1, [4] = 2, [6] = 4 }

-- Adam7: x0, y0, dx, dy per pass.
local ADAM7 = {
	{ 0, 0, 8, 8 }, { 4, 0, 8, 8 }, { 0, 4, 4, 8 }, { 2, 0, 4, 4 },
	{ 0, 2, 2, 4 }, { 1, 0, 2, 2 }, { 0, 1, 1, 2 },
}
local NONE = { { 0, 0, 1, 1 } }

local function u32(p, i)
	return ((p[i] * 256 + p[i + 1]) * 256 + p[i + 2]) * 256 + p[i + 3]
end

-- Nearest 8-bit value to a 16-bit sample v (v / 257 rounded).
local function to8(v)
	return rshift(v * 255 + 32895, 16)
end

-- Premultiplied 0xAARRGGBB from 8-bit straight r, g, b, a; each product
-- divided by 255 with rounding.
local function pack(r, g, b, a)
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

-- Reverses the filter on n rows of rb bytes each starting at p (each row
-- preceded by its filter byte), bpp bytes per complete pixel (at least 1).
local function unfilter(p, n, rb, bpp)
	local prev
	for _ = 1, n do
		local f = p[0]
		local r = p + 1
		if f == 1 then
			for i = bpp, rb - 1 do r[i] = band(r[i] + r[i - bpp], 255) end
		elseif f == 2 then
			if prev then
				for i = 0, rb - 1 do r[i] = band(r[i] + prev[i], 255) end
			end
		elseif f == 3 then
			if prev then
				for i = 0, bpp - 1 do r[i] = band(r[i] + rshift(prev[i], 1), 255) end
				for i = bpp, rb - 1 do r[i] = band(r[i] + rshift(r[i - bpp] + prev[i], 1), 255) end
			else
				for i = bpp, rb - 1 do r[i] = band(r[i] + rshift(r[i - bpp], 1), 255) end
			end
		elseif f == 4 then
			if prev then
				for i = 0, bpp - 1 do r[i] = band(r[i] + prev[i], 255) end
				for i = bpp, rb - 1 do
					local a, b, c = r[i - bpp], prev[i], prev[i - bpp]
					local pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - c - c)
					local pred
					if pa <= pb and pa <= pc then pred = a elseif pb <= pc then pred = b else pred = c end
					r[i] = band(r[i] + pred, 255)
				end
			else
				-- With the row above all zero, Paeth predicts the left byte.
				for i = bpp, rb - 1 do r[i] = band(r[i] + r[i - bpp], 255) end
			end
		elseif f ~= 0 then
			return nil, "unknown filter type " .. f
		end
		prev = r
		p = p + rb + 1
	end
	return true
end

-- Writes the n pixels of one unfiltered row r into out at o, o + step, ...
-- Returns nil and a message for a palette index outside the palette.
local function convert(img, r, n, out, o, step)
	local ct, d = img.color, img.depth
	if ct == 6 then
		if d == 8 then
			for i = 0, n - 1 do
				local q = i * 4
				out[o] = pack(r[q], r[q + 1], r[q + 2], r[q + 3])
				o = o + step
			end
		else
			for i = 0, n - 1 do
				local q = i * 8
				out[o] = pack(to8(r[q] * 256 + r[q + 1]), to8(r[q + 2] * 256 + r[q + 3]),
					to8(r[q + 4] * 256 + r[q + 5]), to8(r[q + 6] * 256 + r[q + 7]))
				o = o + step
			end
		end
	elseif ct == 2 then
		local tr, tg, tb = img.tr, img.tg, img.tb
		if d == 8 then
			for i = 0, n - 1 do
				local q = i * 3
				local R, G, B = r[q], r[q + 1], r[q + 2]
				out[o] = (R == tr and G == tg and B == tb) and 0 or bor(0xff000000, lshift(R, 16), lshift(G, 8), B)
				o = o + step
			end
		else
			for i = 0, n - 1 do
				local q = i * 6
				local R, G, B = r[q] * 256 + r[q + 1], r[q + 2] * 256 + r[q + 3], r[q + 4] * 256 + r[q + 5]
				out[o] = (R == tr and G == tg and B == tb) and 0
					or bor(0xff000000, lshift(to8(R), 16), lshift(to8(G), 8), to8(B))
				o = o + step
			end
		end
	elseif ct == 4 then
		if d == 8 then
			for i = 0, n - 1 do
				local v = r[i * 2]
				out[o] = pack(v, v, v, r[i * 2 + 1])
				o = o + step
			end
		else
			for i = 0, n - 1 do
				local q = i * 4
				local v = to8(r[q] * 256 + r[q + 1])
				out[o] = pack(v, v, v, to8(r[q + 2] * 256 + r[q + 3]))
				o = o + step
			end
		end
	elseif ct == 0 then
		local key = img.tgray
		if d == 16 then
			for i = 0, n - 1 do
				local v = r[i * 2] * 256 + r[i * 2 + 1]
				out[o] = v == key and 0 or 0xff000000 + to8(v) * 0x10101
				o = o + step
			end
		else
			-- Sub-byte samples are packed from the high bits of each byte.
			local mask, scale = lshift(1, d) - 1, 255 / (lshift(1, d) - 1)
			for i = 0, n - 1 do
				local b = i * d
				local v = band(rshift(r[rshift(b, 3)], 8 - d - band(b, 7)), mask)
				out[o] = v == key and 0 or 0xff000000 + v * scale * 0x10101
				o = o + step
			end
		end
	else
		local pal, npal = img.pal, img.npal
		local mask = lshift(1, d) - 1
		for i = 0, n - 1 do
			local b = i * d
			local v = band(rshift(r[rshift(b, 3)], 8 - d - band(b, 7)), mask)
			if v >= npal then return nil, "palette index out of range" end
			out[o] = pal[v]
			o = o + step
		end
	end
	return true
end

local function fail(msg)
	return nil, "PNG: " .. msg
end

return function(memory, zlib)
	local M = {}

	function M.decode(data, max_pixels)
		max_pixels = max_pixels or MAX_PIXELS
		local len = #data
		if len < 8 or data:sub(1, 8) ~= SIGNATURE then return fail("not a PNG file") end
		local p = memory.view(data)

		local img = {}
		local raw, rawlen, filled = nil, 0, 0
		local passes
		local inflate
		local idat_state = 0 -- 0 before IDAT, 1 in the IDAT run, 2 after it
		local trns
		local pos = 8
		local ended = false
		local function emit(s)
			local n = #s
			if filled + n > rawlen then n = rawlen - filled end
			if n > 0 then
				memory.copy(raw + filled, s, n)
				filled = filled + n
			end
		end

		while not ended do
			if pos + 12 > len then return fail("truncated chunk") end
			local n = u32(p, pos)
			if n > 0x7fffffff or pos + 12 + n > len then return fail("truncated chunk") end
			local ctype = data:sub(pos + 5, pos + 8)
			local crc = u32(p, pos + 8 + n)
			if zlib.crc32(0, data:sub(pos + 5, pos + 8 + n)) ~= crc then
				return fail("CRC mismatch in " .. ctype .. " chunk")
			end
			local body = pos + 8
			local c = p + body
			pos = body + n + 4

			if not img.w and ctype ~= "IHDR" then return fail("missing IHDR") end
			if idat_state == 1 and ctype ~= "IDAT" then idat_state = 2 end

			if ctype == "IHDR" then
				if img.w then return fail("duplicate IHDR") end
				if n ~= 13 then return fail("bad IHDR length") end
				local w, h = u32(c, 0), u32(c, 4)
				local d, ct = c[8], c[9]
				if w == 0 or h == 0 or w > 0x7fffffff or h > 0x7fffffff then return fail("bad dimensions") end
				if w * h > max_pixels then return fail(("image too large (%dx%d)"):format(w, h)) end
				if not DEPTHS[ct] then return fail("bad color type " .. ct) end
				if not DEPTHS[ct][d] then return fail(("bad bit depth %d for color type %d"):format(d, ct)) end
				if c[10] ~= 0 then return fail("unknown compression method") end
				if c[11] ~= 0 then return fail("unknown filter method") end
				if c[12] > 1 then return fail("unknown interlace method") end
				img.w, img.h, img.depth, img.color = w, h, d, ct
				passes = c[12] == 1 and ADAM7 or NONE
				local bits = CHANNELS[ct] * d
				img.bpp = math.max(1, rshift(bits, 3))
				img.bits = bits
			elseif ctype == "PLTE" then
				if img.pal then return fail("duplicate PLTE") end
				if idat_state ~= 0 then return fail("PLTE after IDAT") end
				local ct = img.color
				if ct == 0 or ct == 4 then return fail("PLTE in a grayscale image") end
				if n == 0 or n % 3 ~= 0 or n > 768 then return fail("bad PLTE length") end
				local npal = n / 3
				if ct == 3 and npal > lshift(1, img.depth) then return fail("PLTE larger than the bit depth allows") end
				img.npal = npal
				img.pal = memory.pixels(256)
				img.plte = c
			elseif ctype == "tRNS" then
				if trns then return fail("duplicate tRNS") end
				if idat_state ~= 0 then return fail("tRNS after IDAT") end
				local ct = img.color
				if ct == 3 then
					if not img.pal then return fail("tRNS before PLTE") end
					if n > img.npal then return fail("tRNS longer than PLTE") end
				elseif ct == 0 then
					if n ~= 2 then return fail("bad tRNS length") end
					img.tgray = c[0] * 256 + c[1]
				elseif ct == 2 then
					if n ~= 6 then return fail("bad tRNS length") end
					img.tr, img.tg, img.tb = c[0] * 256 + c[1], c[2] * 256 + c[3], c[4] * 256 + c[5]
				else
					return fail("tRNS in an image with an alpha channel")
				end
				trns = { c = c, n = n }
			elseif ctype == "IDAT" then
				if idat_state == 2 then return fail("IDAT chunks not consecutive") end
				if img.color == 3 and not img.pal then return fail("missing PLTE") end
				if idat_state == 0 then
					idat_state = 1
					local w, h = img.w, img.h
					for _, ps in ipairs(passes) do
						local pw = floor((w - ps[1] + ps[3] - 1) / ps[3])
						local ph = floor((h - ps[2] + ps[4] - 1) / ps[4])
						if pw > 0 and ph > 0 then
							rawlen = rawlen + ph * (1 + floor((pw * img.bits + 7) / 8))
						end
					end
					raw = memory.bytes(rawlen)
					inflate = zlib.decoder()
				end
				if filled < rawlen then
					local ok, err = inflate:push(data:sub(body + 1, body + n), emit)
					if not ok then return fail(err) end
				end
			elseif ctype == "IEND" then
				ended = true
			elseif band(c[-4], 0x20) == 0 then
				return fail("unknown critical chunk " .. ctype)
			end
		end
		if idat_state == 0 then return fail("no image data") end
		if filled < rawlen then return fail("image data is truncated") end

		if img.pal then
			local pal, plte = img.pal, img.plte
			for i = 0, img.npal - 1 do
				local a = 255
				if trns and i < trns.n then a = trns.c[i] end
				pal[i] = pack(plte[i * 3], plte[i * 3 + 1], plte[i * 3 + 2], a)
			end
		end
		-- Transparency keys are compared with raw samples; -1 matches none.
		img.tgray = img.tgray or -1
		img.tr = img.tr or -1

		local w, h = img.w, img.h
		local out = memory.pixels(w * h)
		local q = raw
		for _, ps in ipairs(passes) do
			local x0, y0, dx, dy = ps[1], ps[2], ps[3], ps[4]
			local pw = floor((w - x0 + dx - 1) / dx)
			local ph = floor((h - y0 + dy - 1) / dy)
			if pw > 0 and ph > 0 then
				local rb = floor((pw * img.bits + 7) / 8)
				local ok, err = unfilter(q, ph, rb, img.bpp)
				if not ok then return fail(err) end
				for y = 0, ph - 1 do
					ok, err = convert(img, q + 1, pw, out, (y0 + y * dy) * w + x0, dx)
					if not ok then return fail(err) end
					q = q + rb + 1
				end
			end
		end
		return { w = w, h = h, px = out }
	end

	return M
end
