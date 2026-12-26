-- Writes a PNG file (PNG, third edition) a few rows at a time, so that a large picture is never in memory as a whole. draw.png_file writes one that is.
--
--   png_rows(memory) -> new(options) -> rows
--   options: w, h. bits: 8 or 16 per color. is_gray: only red is written. has_alpha: whether it can be transparent. chunks: others to write before the pixels. has_color: these say what the
--     colors mean, so sRGB isn't written
--   rows.add(read, count, pause): the next rows. read(i, color) -> one value, from 0 to 255 or 65535, of the pixel i of these rows. color: 0 to 3 for red, green, blue and alpha, which isn't multiplied with
--     the others. pause(): called every few ms
--   rows.finish() -> the bytes of the file
local bit = require("bit")
local deflates = require("deflate")
local memories = require("bind.memory")
local png_chunk = require("draw.png_chunk")
local png_file = require("draw.png_file")

local band, rshift = bit.band, bit.rshift
local floor = math.floor

-- Bytes that are compressed at a time; and RFC 1950, section 8.2: the largest prime below 65536. The sums can't overflow within one part.
local PART, PRIME = 16384, 65521

--: Options = { w = Number, h = Number, bits = Number, is_gray = Boolean, has_alpha = Boolean, chunks = List(png_file.Chunk), has_color = Boolean }
--: Read = Function({ Number, Number }, { Number })
--: Rows = { add = Function({ Read, Number, Function({}, {}) }, {}), finish = Function({}, { String }) }

return function(memory)
	--: is(memory, memories.Memory)
	local pack, chunk = deflates(memory).pack, png_chunk(memory)
	local function four(value)
		--: is(value, Number)
		return string.char(floor(value / 2 ^ 24) % 256, floor(value / 65536) % 256, floor(value / 256) % 256, value % 256)
	end
	--: is_function(four, { Number }, { String })
	return function(o)
		--: is(o, Options)
		local bytes, size, a, b, w = memory.Bytes(PART), 0, 1, 0, o.w
		local out = { "\137PNG\r\n\26\n", chunk("IHDR", four(w) .. four(o.h) .. string.char(o.bits, (o.is_gray and 0 or 2) + (o.has_alpha and 4 or 0)) .. "\0\0\0") } --: is(out, List(String))
		if not o.has_color then out[#out + 1] = chunk("sRGB", "\0") end
		for _, one in ipairs(o.chunks) do out[#out + 1] = chunk(one.kind, one.data) end
		local begins = "\120\1"
		local function flush(is_last)
			--: is(is_last, Boolean)
			for i = 0, size - 1 do
				a = a + bytes:get(i)
				b = b + a
			end
			a, b = a % PRIME, b % PRIME
			out[#out + 1] = chunk("IDAT", begins .. pack(bytes:text(0, size), is_last) .. (is_last and four(b * 65536 + a) or ""))
			begins, size = "", 0
		end
		local function put(value)
			--: is(value, Number)
			if size == PART then flush(false) end
			bytes:set(size, value)
			size = size + 1
		end
		local colors, is_wide = {}, o.bits == 16 --: is(colors, List(Number))
		for i = 0, o.is_gray and 0 or 2 do colors[#colors + 1] = i end
		if o.has_alpha then colors[#colors + 1] = 3 end
		local rows = {
			add = function(read, count, pause)
				-- Each byte as the difference to the previous pixel (9.2), which makes both photographs and flat graphics compress better.
				local before = memory.Int32s(4)
				for y = 0, count - 1 do
					put(1)
					before:fill(0, 4, 0)
					for x = 0, w - 1 do
						for k = 1, #colors do
							local color = colors[k] or 0
							local v, last = read(y * w + x, color), before:get(color)
							before:set(color, v)
							if is_wide then put(band(rshift(v, 8) - rshift(last, 8), 255)) end
							put(band(v - last, 255))
						end
					end
					pause()
				end
			end,
			finish = function()
				flush(true)
				return table.concat(out) .. chunk("IEND", "")
			end,
		} --: is(rows, Rows)
		return rows
	end
end
