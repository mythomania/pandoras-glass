-- Writes a PNG file (PNG, third edition) a few rows at a time, so that a large picture is never in memory as a whole. draw.png_file writes one that is.
--
--   png_rows(memory) -> new(options) -> rows
--   options: w, h. bits: 8 or 16 per color. is_gray: only red is written. has_alpha: whether it can be transparent. chunks: others to write before the pixels. has_color: these say what the
--     colors mean, so sRGB isn't written
--   rows.add(read, count, pause): the next rows. read(y, row): puts the values of the row y of these into row: red, green, blue and alpha of each pixel, from 0 to 255 or 65535. The others aren't
--     multiplied with alpha. pause(): called every few ms
--   rows.finish() -> the bytes of the file
local bit = require("bit")
local create_deflate = require("deflate")
local memories = require("bind.memory")
local png_chunk = require("draw.png_chunk")
local png_file = require("draw.png_file")

local band, rshift = bit.band, bit.rshift
local floor = math.floor

-- Bytes that are compressed at a time; and RFC 1950, section 8.2: the largest prime below 65536. The sums can't overflow within one part.
local PART, PRIME = 16384, 65521

--: Options = { w = Number, h = Number, bits = Number, is_gray = Boolean, has_alpha = Boolean, chunks = List(png_file.Chunk), has_color = Boolean }
--: PixelRowReader = Function({ Number, memories.Int32s }, {})
--: Rows = { write_rows = Function({ PixelRowReader, Number, Function({}, {}) }, {}), finish = Function({}, { String }) }

return function(memory)
	--: is(memory, memories.Memory)
	local pack, chunk = create_deflate(memory).deflate_chunk, png_chunk(memory)
	local function four(value)
		--: is(value, Number)
		--: returns(String)
		return string.char(floor(value / 2 ^ 24) % 256, floor(value / 65536) % 256, floor(value / 256) % 256, value % 256)
	end
	return function(o)
		--: is(o, Options)
		local bytes, size, a, b, w = memory.Bytes(PART), 0, 1, 0, o.w
		local parts = { "\137PNG\r\n\26\n", chunk("IHDR", four(w) .. four(o.h) .. string.char(o.bits, (o.is_gray and 0 or 2) + (o.has_alpha and 4 or 0)) .. "\0\0\0") } --: is(parts, List(String))
		if not o.has_color then parts[#parts + 1] = chunk("sRGB", "\0") end
		for _, one in ipairs(o.chunks) do parts[#parts + 1] = chunk(one.chunk_type, one.data) end
		local begins = "\120\1"
		local function flush(is_last)
			--: is(is_last, Boolean)
			--: returns()
			for i = 0, size - 1 do
				a = a + bytes:get(i)
				b = b + a
			end
			a, b = a % PRIME, b % PRIME
			parts[#parts + 1] = chunk("IDAT", begins .. pack(bytes:text(0, size), is_last) .. (is_last and four(b * 65536 + a) or ""))
			begins, size = "", 0
		end
		local function put(value)
			--: is(value, Number)
			--: returns()
			if size == PART then flush(false) end
			bytes:set(size, value)
			size = size + 1
		end
		local is_wide, row, sent = o.bits == 16, memory.Int32s(w * 4), memory.Bytes(w * 8)
		-- Each byte as the difference to the previous pixel (9.2), which makes both photographs and flat graphics compress better. Returns how many there are.
		local function differences()
			--: returns(Number)
			local last_color, count = o.is_gray and 0 or 2, 0
			local r, g, b_, alpha = 0, 0, 0, 0
			for x = 0, w - 1 do
				for color = 0, 3 do
					if color <= last_color or color == 3 and o.has_alpha then
						local v = row:get(x * 4 + color)
						local last = color == 0 and r or color == 1 and g or color == 2 and b_ or alpha
						if is_wide then
							sent:set(count, band(rshift(v, 8) - rshift(last, 8), 255))
							count = count + 1
						end
						sent:set(count, band(v - last, 255))
						count = count + 1
						if color == 0 then r = v elseif color == 1 then g = v elseif color == 2 then b_ = v else alpha = v end
					end
				end
			end
			return count
		end
		local rows = {
			write_rows = function(read, count, pause)
				for y = 0, count - 1 do
					read(y, row)
					put(1)
					for i = 0, differences() - 1 do put(sent:get(i)) end
					pause()
				end
			end,
			finish = function()
				flush(true)
				return table.concat(parts) .. chunk("IEND", "")
			end,
		} --: is(rows, Rows)
		return rows
	end
end
