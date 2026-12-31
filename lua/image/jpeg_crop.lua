-- Crops JPEG files (ITU-T T.81) without loss: the blocks of the image are copied as they are, and only their Huffman coding is new. So an area has to begin at whole blocks,
-- as the first block of a file is always at its left and top edge (A.2). It can end anywhere, and then a few pixels beyond it stay in the last blocks. Nothing else from outside of the area is in the new file.
--
--   jpeg_crop(memory) -> { look, describe, hidden, crop }; memory: bind.memory
--   look(bytes) -> a Jpeg, or nil if this file can't be cropped like this, such as one with arithmetic coding
--     width, height: as it's stored. step_x, step_y: how large the blocks are that belong together (pixels)
--   describe(bytes) -> the same for any JPEG, for what is in its header
--   hidden(jpeg, area) -> the most pixels beyond the right or bottom edge of the area that stay in the new file
--   crop(jpeg, area, head, pause, changed) -> the bytes of the new file. area: { x, y, width, height } as it's stored. head: segments with metadata. The density and the color profile are copied. pause(): called every few ms. changed: blocks that are taken instead of those in the file, or nil
--     Raises an error if the file is damaged
local bit = require("bit")
local turned = require("image.orientation")
local in_jpeg = require("image.metadata.in_jpeg")
local memories = require("bind.memory")
local writing = require("image.jpeg_writing")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local SOF0, SOF1, SOF2, SOF9, SOF10, DHT, SOS, DQT, DRI = 0xC0, 0xC1, 0xC2, 0xC9, 0xCA, 0xC4, 0xDA, 0xDB, 0xDD
-- Scans of a file, and values that are in memory at once. A file with more is a malicious one, or too large.
local MOST_SCANS, MOST_VALUES = 200, 2 ^ 27
-- The most blocks that a scan can have together (B.2.3).
local MOST_TOGETHER = 10
local DAMAGED = "the image is damaged"

--: local Component = writing.Component
-- groups: blocks that belong together, counted from the first one of the area, by rows. values: their numbers; size: how many each has, by component, and then as in the file
--: Changed = { groups = List(Number), values = memories.Int16s, size = Number }
--: extends(Jpeg, writing.From)
--: Jpeg = { bytes = String, width = Number, height = Number, step_x = Number, step_y = Number, bits = Number, is_progressive = Boolean, components = List(Component), segments = List(in_jpeg.JpegSegment) }
-- What is kept of a component: blocks from x, y on, as many as w by h. from: its first value.
--: Plane = { x = Number, y = Number, w = Number, h = Number, from = Number }

local function byte(s, position)
	--: is(s, String); is(position, Number)
	--: returns(Number)
	return s:byte(position) or error(DAMAGED, 0)
end
local function pair(s, at)
	--: is(s, String); is(at, Number)
	--: returns(Number)
	return byte(s, at) * 256 + byte(s, at + 1)
end

-- is_any: also one whose blocks can't be copied.
local function read_frame(s, is_any)
	--: is(s, String); is(is_any, Boolean)
	--: returns(Optional(Jpeg))
	local worked, jpeg = pcall(function()
		if s:sub(1, 2) ~= "\255\216" then return nil end
		local all, frame, scans, tables = in_jpeg.list_segments(s), nil, 0, {}
		--: is(frame, Optional(in_jpeg.JpegSegment)); is(tables, Map(Number, String))
		for _, segment in ipairs(all) do
			local marker = segment.marker
			if marker == SOF0 or marker == SOF1 or marker == SOF2 or is_any and (marker == SOF9 or marker == SOF10) then
				if frame then return nil end
				frame = segment
			elseif in_jpeg.is_frame_marker(marker) or not is_any and (marker == 0xCC or marker == 0xDC) then return nil
			elseif marker == SOS then scans = scans + 1
			elseif marker == DQT then
				local position = segment.data_position
				while position <= segment.end_position do
					local head = byte(s, position)
					local stop = position + (head >= 16 and 128 or 64)
					local values, before = s:sub(position, stop), tables[head % 16]
					-- One that changes between scans would have to be applied to the values.
					if before and before ~= values and scans > 0 and not is_any then return nil end
					tables[head % 16], position = values, stop + 1
				end
			end
		end
		if not frame or scans == 0 or scans > MOST_SCANS then return nil end
		local at, components, step_x, step_y, together = frame.data_position, {}, 1, 1, 0 --: is(components, List(Component))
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
	if not worked then jpeg = nil end
	return jpeg
end

return function(memory)
	--: is(memory, memories.Memory)
	local written = writing(memory)

	-- By the next 16 bits: the length of the code that they begin with times 256, and its symbol. 0: there is none.
	local function lookup_of(s, at)
		--: is(s, String); is(at, Number)
		--: returns(memories.UInt16s, Number)
		local out, code, symbol_at, total = memory.UInt16s(65536), 0, at + 16, 0
		for length = 1, 16 do
			local width = 2 ^ (16 - length)
			for _ = 1, byte(s, at + length - 1) do
				if code + width > 65536 then error(DAMAGED, 0) end
				out:fill(code, width, length * 256 + byte(s, symbol_at))
				code, symbol_at, total = code + width, symbol_at + 1, total + 1
			end
		end
		return out, at + 16 + total
	end

	-- How many samples of a component are seen, and blocks: A.1.1.
	local function samples(size, factor, step)
		--: is(size, Number); is(factor, Number); is(step, Number)
		--: returns(Number)
		return ceil(size * factor * 8 / step)
	end
	local function blocks(size, factor, step)
		--: is(size, Number); is(factor, Number); is(step, Number)
		--: returns(Number)
		return ceil(samples(size, factor, step) / 8)
	end
	local function hidden(jpeg, area)
		--: is(jpeg, Jpeg); is(area, turned.Area)
		--: returns(Number)
		local most = 0
		local function count(from, size, all, factor, step)
			--: is(from, Number); is(size, Number); is(all, Number); is(factor, Number); is(step, Number)
			--: returns()
			local its = blocks(size, factor, step) * step / factor
			most = max(most, min(floor(its), all - from) - size)
		end
		for _, component in ipairs(jpeg.components) do
			count(area.x, area.width, jpeg.width, component.across, jpeg.step_x)
			count(area.y, area.height, jpeg.height, component.down, jpeg.step_y)
		end
		return most
	end

	local function crop(jpeg, area, head, pause, changed)
		--: is(jpeg, Jpeg); is(area, turned.Area); is(head, String); is(pause, Function({}, {})); is(changed, Optional(Changed))
		--: returns(String)
		local s, components, step_x, step_y = jpeg.bytes, jpeg.components, jpeg.step_x, jpeg.step_y
		local right, bottom = area.x + area.width, area.y + area.height
		if area.x % step_x ~= 0 or area.y % step_y ~= 0 or area.x < 0 or area.y < 0 or right > jpeg.width or bottom > jpeg.height or area.width < 1 or area.height < 1 then
			error("the area doesn't begin at whole blocks", 0)
		end
		local all_across, all_down = ceil(jpeg.width / step_x), ceil(jpeg.height / step_y)
		local across, down = ceil(area.width / step_x), ceil(area.height / step_y)

		-- The values of each block, in the order in which they are written. With several passes over the image all of it is needed, because they build on each other. The last block is for what isn't.
		local planes, room = {}, 0 --: is(planes, List(Plane))
		for i, component in ipairs(components) do
			local plane = jpeg.is_progressive and { x = 0, y = 0, w = all_across * component.across, h = all_down * component.down, from = room }
				or { x = area.x / step_x * component.across, y = area.y / step_y * component.down, w = across * component.across, h = down * component.down, from = room }
			--: is(plane, Plane)
			planes[i], room = plane, room + plane.w * plane.h * 64
		end
		if room > MOST_VALUES then error("the image is too large", 0) end
		local values, unused = memory.Int16s(room + 64), room
		local function place(plane, x, y)
			--: is(plane, Plane); is(x, Number); is(y, Number)
			--: returns(Number)
			x, y = x - plane.x, y - plane.y
			if x < 0 or y < 0 or x >= plane.w or y >= plane.h then return unused end
			return plane.from + (y * plane.w + x) * 64
		end

		-- Bits ------------------------------------------------------------------
		local view = memory.view(s)
		-- at, stop: from 0. held: its lowest `bits` bits come next. made_up: how many bits are there that the file doesn't have.
		local offset, stop, held, bits, made_up = 0, 0, 0, 0, 0
		local function fill()
			while bits <= 16 do
				local one = offset < stop and view:get(offset) or -1
				if one == 255 then
					if offset + 1 < stop and view:get(offset + 1) == 0 then offset = offset + 2 else one = -1 end
				elseif one >= 0 then offset = offset + 1 end
				if one < 0 then one, made_up = 0, made_up + 8 end
				held, bits = bor(lshift(held, 8), one), bits + 8
			end
		end
		local function take(n)
			--: is(n, Number)
			--: returns(Number)
			if n == 0 then return 0 end
			if bits < n then fill() end
			bits = bits - n
			return band(rshift(held, bits), lshift(1, n) - 1)
		end
		local function symbol(lookup)
			--: is(lookup, memories.UInt16s)
			--: returns(Number)
			if bits < 16 then fill() end
			local found = lookup:get(band(rshift(held, bits - 16), 65535))
			if found == 0 then error(DAMAGED, 0) end
			bits = bits - rshift(found, 8)
			return band(found, 255)
		end
		-- F.2.2.1
		local function signed(size)
			--: is(size, Number)
			--: returns(Number)
			if size > 15 then error(DAMAGED, 0) end
			local v = take(size)
			return size > 0 and v < lshift(1, size - 1) and v - lshift(1, size) + 1 or v
		end
		local function check_end() if made_up > bits then error(DAMAGED, 0) end end
		local function restart()
			check_end()
			while offset < stop and view:get(offset) == 255 do offset = offset + 1 end
			local marker = offset < stop and view:get(offset) or 0
			if marker < 0xD0 or marker > 0xD7 then error(DAMAGED, 0) end
			offset, held, bits, made_up = offset + 1, 0, 0, 0
		end

		-- Scans -----------------------------------------------------------------
		local dc, ac, interval = {}, {}, 0 --: is(dc, Map(Number, memories.UInt16s)); is(ac, Map(Number, memories.UInt16s))
		-- run: how many blocks are still without values of this scan (G.1.2.2).
		local last, run = memory.Int32s(4), 0
		local function scan(segment)
			--: is(segment, in_jpeg.JpegSegment)
			--: returns()
			local count = byte(s, segment.data_position)
			local from = segment.data_position + 1 + count * 2
			local first, final, high, low = byte(s, from), byte(s, from + 1), floor(byte(s, from + 2) / 16), byte(s, from + 2) % 16
			if count < 1 or count > 4 or first > final or final > 63 or low > 13 then error(DAMAGED, 0) end
			if not jpeg.is_progressive then first, final, high, low = 0, 63, 0, 0 elseif first > 0 and count > 1 or first == 0 and final > 0 then error(DAMAGED, 0) end
			offset, stop, held, bits, made_up, run = from + 2, segment.end_position, 0, 0, 0, 0
			last:fill(0, 4, 0)
			local which, dcs, acs = {}, {}, {} --: is(which, List(Number)); is(dcs, List(memories.UInt16s)); is(acs, List(memories.UInt16s))
			local none = nil --: is(none, Optional(memories.UInt16s))
			for k = 1, count do
				local id, tables, found = byte(s, segment.data_position + k * 2 - 1), byte(s, segment.data_position + k * 2), 0
				for i, component in ipairs(components) do if component.id == id and found == 0 then found = i end end
				if found == 0 then error(DAMAGED, 0) end
				-- One that is missing only matters if it's needed. All of an empty one is an error.
				none = none or memory.UInt16s(65536)
				which[k], dcs[k], acs[k] = found, dc[floor(tables / 16)] or none, ac[tables % 16] or none
			end

			local function whole_block(k, to)
				--: is(k, Number); is(to, Number)
				--: returns()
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
				--: returns()
				last:set(k - 1, last:get(k - 1) + signed(symbol(dcs[k] or error(DAMAGED, 0))))
				values:set(to, lshift(last:get(k - 1), low))
			end
			local function more_dc(_, to)
				--: is(to, Number)
				--: returns()
				if take(1) == 1 then values:set(to, bor(values:get(to), lshift(1, low))) end
			end
			local function first_ac(k, to)
				--: is(k, Number); is(to, Number)
				--: returns()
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
				--: returns()
				local its_ac, i, unit = acs[k] or error(DAMAGED, 0), first, lshift(1, low)
				local function correct(v)
					--: is(v, Number)
					--: returns()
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
			local width = only and ceil(ceil(jpeg.width * only.across * 8 / step_x) / 8) or all_across
			local tall = only and ceil(ceil(jpeg.height * only.down * 8 / step_y) / 8) or all_down
			local left = interval
			for y = 0, tall - 1 do
				for x = 0, width - 1 do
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
		local quantizers = {} --: is(quantizers, List(String))
		for _, segment in ipairs(jpeg.segments) do
			local from = segment.data_position
			if segment.marker == DQT then quantizers[#quantizers + 1] = written.segment(DQT, s:sub(from, segment.end_position))
			elseif segment.marker == DRI then interval = pair(s, from)
			elseif segment.marker == DHT then
				while from <= segment.end_position do
					local kind, lookup, next_at = byte(s, from), nil, 0
					lookup, next_at = lookup_of(s, from + 1)
					if kind >= 16 then ac[kind % 16] = lookup else dc[kind] = lookup end
					from = next_at
				end
			elseif segment.marker == SOS then scan(segment) end
		end

		-- The new file ----------------------------------------------------------
		local from_x, from_y = area.x / step_x, area.y / step_y
		if changed then
			for n, group in ipairs(changed.groups) do
				local from = (n - 1) * changed.size
				local x = group % across
				local y = (group - x) / across
				for i, component in ipairs(components) do
					local plane = planes[i] or error(DAMAGED, 0)
					for v = 0, component.down - 1 do
						for h = 0, component.across - 1 do
							values:copy(place(plane, (from_x + x) * component.across + h, (from_y + y) * component.down + v), changed.values, from, 64)
							from = from + 64
						end
					end
				end
			end
		end
		local density, colors = written.kept(jpeg, true, true)
		return written.file({ width = area.width, height = area.height, bits = jpeg.bits, components = components, quantizers = quantizers, density = density, head = head, colors = colors }, function(to, rest)
			local add = written.blocks(to, jpeg.bits)
			for y = 0, down - 1 do
				for x = 0, across - 1 do
					for i, component in ipairs(components) do
						local plane = planes[i] or error(DAMAGED, 0)
						local width, tall = blocks(area.width, component.across, step_x), blocks(area.height, component.down, step_y)
						for v = 0, component.down - 1 do
							for h = 0, component.across - 1 do
								local column, row = x * component.across + h, y * component.down + v
								-- A block that is only there to complete a group is empty (A.2.4), so that what was in it isn't in the file.
								if column < width and row < tall then add(i, values, place(plane, from_x * component.across + column, from_y * component.down + row)) else add(i, nil, 0) end
							end
						end
					end
				end
				rest()
			end
		end, pause)
	end

	return { look = function(s) return read_frame(s, false) end, describe = function(s) return read_frame(s, true) end, hidden = hidden, crop = crop }
end
