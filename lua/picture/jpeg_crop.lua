-- Crops JPEG files (ITU-T T.81) without loss: the blocks of the image are copied as they are, and only their Huffman coding is new. So an area has to begin at whole blocks,
-- as the first block of a file is always at its left and top edge (A.2). It can end anywhere, and then a few pixels beyond it stay in the last blocks. Nothing else from outside of the area is in the new file.
--
--   jpeg_crop(memory) -> { look, hidden, crop }; memory: bind.memory
--   look(bytes) -> a Jpeg, or nil if this file can't be cropped like this, such as one with arithmetic coding
--     width, height: as it's stored. step_x, step_y: how large the blocks are that belong together (pixels)
--   hidden(jpeg, area) -> the most pixels beyond the right or bottom edge of the area that stay in the new file
--   crop(jpeg, area, head, pause) -> the bytes of the new file. area: { x, y, width, height } as it's stored. head: segments with metadata. The density and the color profile are copied. pause(): called every few ms
--     Raises an error if the file is damaged
local bit = require("bit")
local finishing = require("picture.finish")
local in_jpeg = require("picture.metadata.in_jpeg")
local memories = require("bind.memory")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local SOF0, SOF1, SOF2, DHT, SOS, DQT, DRI, APP0, APP2, APP14 = 0xC0, 0xC1, 0xC2, 0xC4, 0xDA, 0xDB, 0xDD, 0xE0, 0xE2, 0xEE
-- Scans of a file, and values that are in memory at once. A file with more is a malicious one, or too large.
local MOST_SCANS, MOST_VALUES = 200, 2 ^ 27
-- The most blocks that a scan can have together (B.2.3).
local MOST_TOGETHER = 10
local DAMAGED = "the picture is damaged"

--: Component = { id = Number, across = Number, down = Number, quantizer = Number }
--: Jpeg = { bytes = String, width = Number, height = Number, step_x = Number, step_y = Number, bits = Number, is_progressive = Boolean, components = List(Component), segments = List(in_jpeg.Segment) }
-- What is kept of a component: blocks from x, y on, as many as w by h. from: its first value.
--: Plane = { x = Number, y = Number, w = Number, h = Number, from = Number }
-- lengths, codes: by symbol.
--: Codes = { counts = String, symbols = String, lengths = memories.Int32s, codes = memories.Int32s }

local function two(n) return string.char(floor(n / 256), n % 256) end
--: is_function(two, { Number }, { String })
local function segment(marker, data)
	--: is(marker, Number); is(data, String)
	return "\255" .. string.char(marker) .. two(#data + 2) .. data
end
--: is_function(segment, { Number, String }, { String })
local function byte(s, at) return s:byte(at) or error(DAMAGED, 0) end
--: is_function(byte, { String, Number }, { Number })
local function pair(s, at) return byte(s, at) * 256 + byte(s, at + 1) end
--: is_function(pair, { String, Number }, { Number })

local function look(s)
	--: is(s, String)
	local jpeg = attempt(function()
		if s:sub(1, 2) ~= "\255\216" then return nil end
		local all, frame, scans, tables = in_jpeg.segments(s), nil, 0, {}
		--: is(frame, Optional(in_jpeg.Segment)); is(tables, Map(Number, String))
		for _, one in ipairs(all) do
			local marker = one.marker
			if marker == SOF0 or marker == SOF1 or marker == SOF2 then
				if frame then return nil end
				frame = one
			elseif in_jpeg.is_frame(marker) or marker == 0xCC or marker == 0xDC then return nil
			elseif marker == SOS then scans = scans + 1
			elseif marker == DQT then
				local at = one.from
				while at <= one.to do
					local head = byte(s, at)
					local stop = at + (head >= 16 and 128 or 64)
					local values, before = s:sub(at, stop), tables[head % 16]
					-- One that changes between scans would have to be applied to the values.
					if before and before ~= values and scans > 0 then return nil end
					tables[head % 16], at = values, stop + 1
				end
			end
		end
		if not frame or scans == 0 or scans > MOST_SCANS then return nil end
		local at, components, step_x, step_y, together = frame.from, {}, 1, 1, 0 --: is(components, List(Component))
		local bits, height, width, count = byte(s, at), pair(s, at + 1), pair(s, at + 3), byte(s, at + 5)
		if height < 1 or width < 1 or count < 1 or count > 4 or bits ~= 8 and bits ~= 12 then return nil end
		for i = 0, count - 1 do
			local factors = byte(s, at + 7 + i * 3)
			local across, down = floor(factors / 16), factors % 16
			if across < 1 or down < 1 or across > 4 or down > 4 then return nil end
			-- A single component isn't put together with others, whatever is said here (A.2.2).
			if count == 1 then across, down = 1, 1 end
			components[i + 1] = { id = byte(s, at + 6 + i * 3), across = across, down = down, quantizer = byte(s, at + 8 + i * 3) }
			step_x, step_y, together = max(step_x, across), max(step_y, down), together + across * down
		end
		if together > MOST_TOGETHER then return nil end
		local out = { bytes = s, width = width, height = height, step_x = step_x * 8, step_y = step_y * 8, bits = bits, is_progressive = frame.marker == SOF2, components = components, segments = all }
		--: is(out, Jpeg)
		return out
	end)
	return jpeg
end
--: is_function(look, { String }, { Optional(Jpeg) })

return function(memory)
	--: is(memory, memories.Memory)

	-- By the next 16 bits: the length of the code that they begin with times 256, and its symbol. 0: there is none.
	local function lookup_of(s, at)
		--: is(s, String); is(at, Number)
		local out, code, symbol_at, total = memory.UInt16s(65536), 0, at + 16, 0
		for length = 1, 16 do
			local wide = 2 ^ (16 - length)
			for _ = 1, byte(s, at + length - 1) do
				if code + wide > 65536 then error(DAMAGED, 0) end
				out:fill(code, wide, length * 256 + byte(s, symbol_at))
				code, symbol_at, total = code + wide, symbol_at + 1, total + 1
			end
		end
		return out, at + 16 + total
	end
	--: is_function(lookup_of, { String, Number }, { memories.UInt16s, Number })

	-- Annex K.2, for the symbols that occur. No code has only ones, as 256 is a symbol that is never written.
	local function codes_of(counts)
		--: is(counts, memories.Int32s)
		local left, sizes, others, by_length = memory.Doubles(257), memory.Int32s(257), memory.Int32s(257), memory.Int32s(258)
		for i = 0, 255 do left:set(i, counts:get(i)) end
		left:set(256, 1)
		for i = 0, 256 do others:set(i, -1) end
		while true do
			local one, other = -1, -1
			for i = 0, 256 do
				local n = left:get(i)
				if n > 0 then
					if one < 0 or n <= left:get(one) then one, other = i, one elseif other < 0 or n <= left:get(other) then other = i end
				end
			end
			if other < 0 then break end
			left:set(one, left:get(one) + left:get(other))
			left:set(other, 0)
			sizes:set(one, sizes:get(one) + 1)
			while others:get(one) >= 0 do
				one = others:get(one)
				sizes:set(one, sizes:get(one) + 1)
			end
			others:set(one, other)
			sizes:set(other, sizes:get(other) + 1)
			while others:get(other) >= 0 do
				other = others:get(other)
				sizes:set(other, sizes:get(other) + 1)
			end
		end
		for i = 0, 256 do
			local size = sizes:get(i)
			if size > 0 then by_length:set(size, by_length:get(size) + 1) end
		end
		local function add(length, n) by_length:set(length, by_length:get(length) + n) end
		--: is_function(add, { Number, Number }, {})
		for i = 257, 17, -1 do
			while by_length:get(i) > 0 do
				local j = i - 2
				while by_length:get(j) == 0 do j = j - 1 end
				add(i, -2) add(i - 1, 1) add(j + 1, 2) add(j, -1)
			end
		end
		local longest = 16
		while longest > 1 and by_length:get(longest) == 0 do longest = longest - 1 end
		add(longest, -1)
		local lengths, codes, symbols, said = memory.Int32s(256), memory.Int32s(256), {}, {} --: is(symbols, List(String)); is(said, List(String))
		local ordered = {} --: is(ordered, List(Number))
		for size = 1, 257 do
			for symbol = 0, 255 do if sizes:get(symbol) == size then ordered[#ordered + 1] = symbol end end
		end
		local code, k = 0, 1
		for length = 1, 16 do
			said[length] = string.char(by_length:get(length))
			for _ = 1, by_length:get(length) do
				local symbol = ordered[k] or 0
				symbols[k] = string.char(symbol)
				lengths:set(symbol, length)
				codes:set(symbol, code)
				code, k = code + 1, k + 1
			end
			code = code * 2
		end
		return { counts = table.concat(said), symbols = table.concat(symbols), lengths = lengths, codes = codes }
	end
	--: is_function(codes_of, { memories.Int32s }, { Codes })

	-- How many samples of a component are seen, and blocks: A.1.1.
	local function samples(size, factor, step) return ceil(size * factor * 8 / step) end
	--: is_function(samples, { Number, Number, Number }, { Number })
	local function blocks(size, factor, step) return ceil(samples(size, factor, step) / 8) end
	--: is_function(blocks, { Number, Number, Number }, { Number })
	local function hidden(jpeg, area)
		--: is(jpeg, Jpeg); is(area, finishing.Area)
		local most = 0
		local function count(from, size, all, factor, step)
			--: is(from, Number); is(size, Number); is(all, Number); is(factor, Number); is(step, Number)
			local its = blocks(size, factor, step) * step / factor
			most = max(most, min(floor(its), all - from) - size)
		end
		--: is_function(count, { Number, Number, Number, Number, Number }, {})
		for _, one in ipairs(jpeg.components) do
			count(area.x, area.width, jpeg.width, one.across, jpeg.step_x)
			count(area.y, area.height, jpeg.height, one.down, jpeg.step_y)
		end
		return most
	end
	--: is_function(hidden, { Jpeg, finishing.Area }, { Number })

	local function crop(jpeg, area, head, pause)
		--: is(jpeg, Jpeg); is(area, finishing.Area); is(head, String); is(pause, Function({}, {}))
		local s, components, step_x, step_y = jpeg.bytes, jpeg.components, jpeg.step_x, jpeg.step_y
		local right, bottom = area.x + area.width, area.y + area.height
		if area.x % step_x ~= 0 or area.y % step_y ~= 0 or area.x < 0 or area.y < 0 or right > jpeg.width or bottom > jpeg.height or area.width < 1 or area.height < 1 then
			error("the area doesn't begin at whole blocks", 0)
		end
		local all_across, all_down = ceil(jpeg.width / step_x), ceil(jpeg.height / step_y)
		local across, down = ceil(area.width / step_x), ceil(area.height / step_y)

		-- The values of each block, in the order in which they are written. With several passes over the image all of it is needed, because they build on each other. The last block is for what isn't.
		local planes, room = {}, 0 --: is(planes, List(Plane))
		for i, one in ipairs(components) do
			local plane = jpeg.is_progressive and { x = 0, y = 0, w = all_across * one.across, h = all_down * one.down, from = room }
				or { x = area.x / step_x * one.across, y = area.y / step_y * one.down, w = across * one.across, h = down * one.down, from = room }
			--: is(plane, Plane)
			planes[i], room = plane, room + plane.w * plane.h * 64
		end
		if room > MOST_VALUES then error("the picture is too large", 0) end
		-- Another one is for those that are only there to complete a group.
		local values, unused, empty = memory.Int16s(room + 128), room, room + 64
		local function place(plane, x, y)
			--: is(plane, Plane); is(x, Number); is(y, Number)
			x, y = x - plane.x, y - plane.y
			if x < 0 or y < 0 or x >= plane.w or y >= plane.h then return unused end
			return plane.from + (y * plane.w + x) * 64
		end
		--: is_function(place, { Plane, Number, Number }, { Number })

		-- Bits ------------------------------------------------------------------
		local view = memory.view(s)
		-- at, stop: from 0. held: its lowest `bits` bits come next. made_up: how many bits are there that the file doesn't have.
		local at, stop, held, bits, made_up = 0, 0, 0, 0, 0
		local function fill()
			while bits <= 16 do
				local one = at < stop and view:get(at) or -1
				if one == 255 then
					if at + 1 < stop and view:get(at + 1) == 0 then at = at + 2 else one = -1 end
				elseif one >= 0 then at = at + 1 end
				if one < 0 then one, made_up = 0, made_up + 8 end
				held, bits = bor(lshift(held, 8), one), bits + 8
			end
		end
		local function take(n)
			--: is(n, Number)
			if n == 0 then return 0 end
			if bits < n then fill() end
			bits = bits - n
			return band(rshift(held, bits), lshift(1, n) - 1)
		end
		--: is_function(take, { Number }, { Number })
		local function symbol(lookup)
			--: is(lookup, memories.UInt16s)
			if bits < 16 then fill() end
			local found = lookup:get(band(rshift(held, bits - 16), 65535))
			if found == 0 then error(DAMAGED, 0) end
			bits = bits - rshift(found, 8)
			return band(found, 255)
		end
		--: is_function(symbol, { memories.UInt16s }, { Number })
		-- F.2.2.1
		local function signed(size)
			--: is(size, Number)
			if size > 15 then error(DAMAGED, 0) end
			local v = take(size)
			return size > 0 and v < lshift(1, size - 1) and v - lshift(1, size) + 1 or v
		end
		--: is_function(signed, { Number }, { Number })
		local function check_end() if made_up > bits then error(DAMAGED, 0) end end
		local function restart()
			check_end()
			while at < stop and view:get(at) == 255 do at = at + 1 end
			local marker = at < stop and view:get(at) or 0
			if marker < 0xD0 or marker > 0xD7 then error(DAMAGED, 0) end
			at, held, bits, made_up = at + 1, 0, 0, 0
		end

		-- Scans -----------------------------------------------------------------
		local dc, ac, interval = {}, {}, 0 --: is(dc, Map(Number, memories.UInt16s)); is(ac, Map(Number, memories.UInt16s))
		-- run: how many blocks are still without values of this scan (G.1.2.2).
		local last, run = memory.Int32s(4), 0
		local function scan(one)
			--: is(one, in_jpeg.Segment)
			local count = byte(s, one.from)
			local from = one.from + 1 + count * 2
			local first, final, high, low = byte(s, from), byte(s, from + 1), floor(byte(s, from + 2) / 16), byte(s, from + 2) % 16
			if count < 1 or count > 4 or first > final or final > 63 or low > 13 then error(DAMAGED, 0) end
			if not jpeg.is_progressive then first, final, high, low = 0, 63, 0, 0 elseif first > 0 and count > 1 or first == 0 and final > 0 then error(DAMAGED, 0) end
			at, stop, held, bits, made_up, run = from + 2, one.to, 0, 0, 0, 0
			last:fill(0, 4, 0)
			local which, dcs, acs = {}, {}, {} --: is(which, List(Number)); is(dcs, List(memories.UInt16s)); is(acs, List(memories.UInt16s))
			local none = nil --: is(none, Optional(memories.UInt16s))
			for k = 1, count do
				local id, tables, found = byte(s, one.from + k * 2 - 1), byte(s, one.from + k * 2), 0
				for i, component in ipairs(components) do if component.id == id and found == 0 then found = i end end
				if found == 0 then error(DAMAGED, 0) end
				-- One that is missing only matters if it's needed. All of an empty one is an error.
				none = none or memory.UInt16s(65536)
				which[k], dcs[k], acs[k] = found, dc[floor(tables / 16)] or none, ac[tables % 16] or none
			end

			local function whole_block(k, to)
				--: is(k, Number); is(to, Number)
				values:fill(to, 64, 0)
				local its_dc, its_ac = dcs[k] or error(DAMAGED, 0), acs[k] or error(DAMAGED, 0)
				last:set(k - 1, last:get(k - 1) + signed(symbol(its_dc)))
				values:set(to, last:get(k - 1))
				local i = 1
				while i < 64 do
					local v = symbol(its_ac)
					local size, zeros = band(v, 15), rshift(v, 4)
					if size == 0 then
						if zeros < 15 then return end
						i = i + 16
					else
						i = i + zeros
						if i > 63 then error(DAMAGED, 0) end
						values:set(to + i, signed(size))
						i = i + 1
					end
				end
			end
			local function first_dc(k, to)
				--: is(k, Number); is(to, Number)
				last:set(k - 1, last:get(k - 1) + signed(symbol(dcs[k] or error(DAMAGED, 0))))
				values:set(to, lshift(last:get(k - 1), low))
			end
			local function more_dc(_, to)
				--: is(to, Number)
				if take(1) == 1 then values:set(to, bor(values:get(to), lshift(1, low))) end
			end
			local function first_ac(k, to)
				--: is(k, Number); is(to, Number)
				if run > 0 then
					run = run - 1
					return
				end
				local its_ac, i = acs[k] or error(DAMAGED, 0), first
				while i <= final do
					local v = symbol(its_ac)
					local size, zeros = band(v, 15), rshift(v, 4)
					if size == 0 then
						if zeros < 15 then
							run = lshift(1, zeros) + take(zeros) - 1
							return
						end
						i = i + 16
					else
						i = i + zeros
						if i > final then error(DAMAGED, 0) end
						values:set(to + i, lshift(signed(size), low))
						i = i + 1
					end
				end
			end
			-- G.1.2.3: one more bit for each value that isn't zero yet, and new values between them.
			local function more_ac(k, to)
				--: is(k, Number); is(to, Number)
				local its_ac, i, unit = acs[k] or error(DAMAGED, 0), first, lshift(1, low)
				local function correct(v)
					--: is(v, Number)
					if take(1) == 1 and band(v < 0 and -v or v, unit) == 0 then values:set(to + i, v < 0 and v - unit or v + unit) end
				end
				if run == 0 then
					while i <= final do
						local v = symbol(its_ac)
						local size, zeros, new = band(v, 15), rshift(v, 4), 0
						if size == 0 then
							if zeros < 15 then
								run = lshift(1, zeros) + take(zeros)
								break
							end
						elseif size == 1 then new = take(1) == 1 and unit or -unit
						else error(DAMAGED, 0) end
						while i <= final do
							local old = values:get(to + i)
							if old ~= 0 then correct(old)
							elseif zeros == 0 then break
							else zeros = zeros - 1 end
							i = i + 1
						end
						if new ~= 0 then
							if i > final then error(DAMAGED, 0) end
							values:set(to + i, new)
						end
						i = i + 1
					end
				end
				if run > 0 then
					while i <= final do
						local old = values:get(to + i)
						if old ~= 0 then correct(old) end
						i = i + 1
					end
					run = run - 1
				end
			end
			local block = not jpeg.is_progressive and whole_block or first == 0 and (high == 0 and first_dc or more_dc) or high == 0 and first_ac or more_ac
			--: is(block, Function({ Number, Number }, {}))

			local only = count == 1 and components[which[1] or 1] or nil
			-- A.2: one component alone has only the blocks that the image needs.
			local wide = only and ceil(ceil(jpeg.width * only.across * 8 / step_x) / 8) or all_across
			local tall = only and ceil(ceil(jpeg.height * only.down * 8 / step_y) / 8) or all_down
			local left = interval
			for y = 0, tall - 1 do
				for x = 0, wide - 1 do
					if interval > 0 then
						if left == 0 then
							restart()
							left, run = interval, 0
							last:fill(0, 4, 0)
						end
						left = left - 1
					end
					if only then block(1, place(planes[which[1] or 1] or error(DAMAGED, 0), x, y))
					else
						for k, i in ipairs(which) do
							local component, plane = components[i] or error(DAMAGED, 0), planes[i] or error(DAMAGED, 0)
							for v = 0, component.down - 1 do
								for h = 0, component.across - 1 do block(k, place(plane, x * component.across + h, y * component.down + v)) end
							end
						end
					end
				end
				-- Without this, a file that is cut off would go on with zeros until the end.
				check_end()
				pause()
			end
		end
		--: is_function(scan, { in_jpeg.Segment }, {})
		local quantizers = {} --: is(quantizers, List(String))
		for _, one in ipairs(jpeg.segments) do
			local from = one.from
			if one.marker == DQT then quantizers[#quantizers + 1] = segment(DQT, s:sub(from, one.to))
			elseif one.marker == DRI then interval = pair(s, from)
			elseif one.marker == DHT then
				while from <= one.to do
					local kind, lookup, next_at = byte(s, from), nil, 0
					lookup, next_at = lookup_of(s, from + 1)
					if kind >= 16 then ac[kind % 16] = lookup else dc[kind] = lookup end
					from = next_at
				end
			elseif one.marker == SOS then scan(one) end
		end

		-- The new file ----------------------------------------------------------
		local function each(symbol_, bits_)
			--: is(symbol_, Function({ Number, Number }, {})); is(bits_, Function({ Number, Number }, {}))
			last:fill(0, 4, 0)
			-- Tables 0 and 1 are for brightness, 2 and 3 for colors.
			local function value(which, zeros, v)
				--: is(which, Number); is(zeros, Number); is(v, Number)
				local size, rest = 0, v < 0 and -v or v
				while rest > 0 do size, rest = size + 1, rshift(rest, 1) end
				if size > 15 then error(DAMAGED, 0) end
				symbol_(which, zeros * 16 + size)
				if size > 0 then bits_(v < 0 and v + lshift(1, size) - 1 or v, size) end
			end
			for y = 0, down - 1 do
				for x = 0, across - 1 do
					for i, component in ipairs(components) do
						local plane, which = planes[i] or error(DAMAGED, 0), i == 1 and 0 or 2
						local wide, tall = blocks(area.width, component.across, step_x), blocks(area.height, component.down, step_y)
						for v = 0, component.down - 1 do
							for h = 0, component.across - 1 do
								local column, row = x * component.across + h, y * component.down + v
								-- A block that is only there to complete a group has the last brightness and nothing else (A.2.4), so that what was in it isn't in the file.
								local is_seen = column < wide and row < tall
								local from = is_seen and place(plane, area.x / step_x * component.across + column, area.y / step_y * component.down + row) or empty
								if not is_seen then values:set(empty, last:get(i - 1)) end
								local first, zeros = values:get(from), 0
								value(which, 0, first - last:get(i - 1))
								last:set(i - 1, first)
								for k = 1, 63 do
									local one = values:get(from + k)
									if one == 0 then zeros = zeros + 1 else
										while zeros > 15 do
											symbol_(which + 1, 240)
											zeros = zeros - 16
										end
										value(which + 1, zeros, one)
										zeros = 0
									end
								end
								if zeros > 0 then symbol_(which + 1, 0) end
							end
						end
					end
				end
				pause()
			end
		end
		--: is_function(each, { Function({ Number, Number }, {}), Function({ Number, Number }, {}) }, {})
		local counts, codes = {}, {} --: is(counts, List(memories.Int32s)); is(codes, List(Codes))
		for i = 1, 4 do counts[i] = memory.Int32s(256) end
		each(function(which, one)
			local its = counts[which + 1]
			if its then its:set(one, its:get(one) + 1) end
		end, function() end)
		for i, one in ipairs(counts) do if i <= 2 or #components > 1 then codes[i] = codes_of(one) end end

		local PART = 65536
		local out, bytes, size, kept, kept_bits = {}, memory.Bytes(PART + 16), 0, 0, 0 --: is(out, List(String))
		local function put(value, length)
			--: is(value, Number); is(length, Number)
			kept, kept_bits = bor(lshift(kept, length), value), kept_bits + length
			while kept_bits >= 8 do
				local one = band(rshift(kept, kept_bits - 8), 255)
				bytes:set(size, one)
				size, kept_bits = size + 1, kept_bits - 8
				if one == 255 then
					bytes:set(size, 0)
					size = size + 1
				end
			end
			if size >= PART then out[#out + 1], size = bytes:text(0, size), 0 end
		end
		each(function(which, one)
			local its = codes[which + 1]
			if its then put(its.codes:get(one), its.lengths:get(one)) end
		end, put)
		if kept_bits > 0 then put(lshift(1, 8 - kept_bits) - 1, 8 - kept_bits) end
		out[#out + 1] = bytes:text(0, size)

		local frame, scan_head = string.char(jpeg.bits) .. two(area.height) .. two(area.width) .. string.char(#components), string.char(#components)
		for i, one in ipairs(components) do
			frame = frame .. string.char(one.id, one.across * 16 + one.down, one.quantizer)
			scan_head = scan_head .. string.char(one.id, i == 1 and 0 or 17)
		end
		local tables = ""
		for i, one in ipairs(codes) do
			tables = tables .. string.char(floor((i - 1) / 2) + (i - 1) % 2 * 16) .. one.counts .. one.symbols
		end
		local density, colors = "", ""
		for _, one in ipairs(jpeg.segments) do
			local marker, from, size_ = one.marker, one.from, one.to - one.from + 1
			-- The last two bytes are the size of a thumbnail.
			if marker == APP0 and density == "" and s:sub(from, from + 4) == "JFIF\0" and size_ >= 14 then density = segment(APP0, s:sub(from, from + 11) .. "\0\0")
			elseif marker == APP14 and s:sub(from, from + 4) == "Adobe" and size_ >= 12 then colors = colors .. segment(APP14, s:sub(from, from + 11))
			elseif marker == APP2 and s:sub(from, from + 11) == "ICC_PROFILE\0" then colors = colors .. segment(APP2, s:sub(from, one.to)) end
		end
		-- Baseline only has 8 bits, and tables of 8 bits (B.2.2).
		local is_baseline = jpeg.bits == 8
		for _, one in ipairs(jpeg.segments) do if one.marker == DQT and byte(s, one.from) >= 16 then is_baseline = false end end
		return "\255\216" .. density .. head .. colors .. table.concat(quantizers) .. segment(is_baseline and SOF0 or SOF1, frame) .. segment(DHT, tables)
			.. segment(SOS, scan_head .. "\0\63\0") .. table.concat(out) .. "\255\217"
	end
	--: is_function(crop, { Jpeg, finishing.Area, String, Function({}, {}) }, { String })

	return { look = look, hidden = hidden, crop = crop }
end
