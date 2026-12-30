-- A text as a QR code (ISO/IEC 18004), which the camera of a phone reads.
--
--   qr.encode(text) -> { size, cells }: size by size cells, line by line, 1 for dark and 0 for light. Around it there have to
--     be 4 light cells on each side. text: at most 321 bytes, enough for any link that lets a device in (web.server)
--
-- Bytes only, and the lowest of the four levels of error correction, which restores 7 %: a screen has no stains, and fewer
-- cells are larger ones.
local bit = require("bit")

local M = {}

local band, bxor, lshift, rshift = bit.band, bit.bxor, bit.lshift, bit.rshift

-- By version, of that level: all codewords, those for correction in each block, the blocks, and where the middles of the
-- small squares are (tables 1, 9 and E.1).
--: Version = { all = Number, check = Number, blocks = Number, middles = List(Number) }
local VERSIONS = {
	{ all = 26, check = 7, blocks = 1, middles = {} }, { all = 44, check = 10, blocks = 1, middles = { 6, 18 } },
	{ all = 70, check = 15, blocks = 1, middles = { 6, 22 } }, { all = 100, check = 20, blocks = 1, middles = { 6, 26 } },
	{ all = 134, check = 26, blocks = 1, middles = { 6, 30 } }, { all = 172, check = 18, blocks = 2, middles = { 6, 34 } },
	{ all = 196, check = 20, blocks = 2, middles = { 6, 22, 38 } }, { all = 242, check = 24, blocks = 2, middles = { 6, 24, 42 } },
	{ all = 292, check = 30, blocks = 2, middles = { 6, 26, 46 } }, { all = 346, check = 18, blocks = 4, middles = { 6, 28, 50 } },
	{ all = 404, check = 20, blocks = 4, middles = { 6, 30, 54 } },
}
--: is(VERSIONS, List(Version))

-- Powers of 2 in the field of 256 that x^8 + x^4 + x^3 + x^2 + 1 makes, and which power each is.
local POWER, LOG = {}, {}
--: is(POWER, Map(Number, Number))
--: is(LOG, Map(Number, Number))
do
	local x = 1
	for i = 0, 254 do
		POWER[i], LOG[x] = x, i
		x = lshift(x, 1)
		if x > 255 then x = bxor(x, 0x11d) end
	end
end

local function times(a, b)
	--: is(a, Number)
	--: is(b, Number)
	--: returns(Number)
	if a == 0 or b == 0 then return 0 end
	return POWER[((LOG[a] or 0) + (LOG[b] or 0)) % 255] or 0
end

-- The codewords that correct a block: what is left of it when divided by (x - 1)(x - 2)(x - 4)…
local function check_of(block, count)
	--: is(block, List(Number))
	--: is(count, Number)
	--: returns(List(Number))
	local divisor, rest = { 1 }, {}
	--: is(divisor, List(Number))
	--: is(rest, List(Number))
	for i = 0, count - 1 do
		divisor[i + 2] = 0
		for j = i + 2, 2, -1 do divisor[j] = bxor(divisor[j] or 0, times(divisor[j - 1] or 0, POWER[i] or 0)) end
	end
	for i = 1, count do rest[i] = 0 end
	for _, byte in ipairs(block) do
		local by = bxor(byte, rest[1] or 0)
		for i = 1, count do rest[i] = bxor(i < count and rest[i + 1] or 0, times(divisor[i + 1] or 0, by)) end
	end
	return rest
end

-- The text as codewords, with those that correct it, in the order they are drawn in.
local function codewords(text, version, room, wide)
	--: is(text, String)
	--: is(version, Version)
	--: is(room, Number)
	--: is(wide, Boolean)
	--: returns(List(Number))
	local data, left, bits = {}, 0, 0
	--: is(data, List(Number))
	local function put(value, count)
		--: is(value, Number)
		--: is(count, Number)
		--: returns()
		for i = count - 1, 0, -1 do
			left, bits = left * 2 + band(rshift(value, i), 1), bits + 1
			if bits == 8 then
				data[#data + 1] = left
				left, bits = 0, 0
			end
		end
	end
	put(4, 4)
	put(#text, wide and 16 or 8)
	for i = 1, #text do put(text:byte(i) or 0, 8) end
	put(0, 4)
	local is_first = true
	while #data < room do
		data[#data + 1] = is_first and 0xec or 0x11
		is_first = not is_first
	end
	-- The last blocks are one longer if it doesn't come out even.
	local blocks, checks, at = {}, {}, 0
	--: is(blocks, List(List(Number)))
	--: is(checks, List(List(Number)))
	local least = math.floor(room / version.blocks)
	local short = version.blocks - room % version.blocks
	for i = 1, version.blocks do
		local block = {}
		--: is(block, List(Number))
		for j = 1, least + (i > short and 1 or 0) do block[j] = data[at + j] or 0 end
		at = at + #block
		blocks[i], checks[i] = block, check_of(block, version.check)
	end
	local out = {}
	--: is(out, List(Number))
	for _, all in ipairs({ blocks, checks }) do
		for j = 1, least + version.check do
			for _, block in ipairs(all) do out[#out + 1] = block[j] end
		end
	end
	return out
end

-- value, and behind it what is left when it's divided.
local function with_rest(value, divisor, count)
	--: is(value, Number)
	--: is(divisor, Number)
	--: is(count, Number)
	--: returns(Number)
	local rest = value
	for _ = 1, count do rest = bxor(lshift(rest, 1), rshift(rest, count - 1) * divisor) end
	return lshift(value, count) + rest
end

-- Which cells change sides (section 7.8.2), so that no large area is of one color.
local MASKS = {
	function(x, y) return (x + y) % 2 end, function(_, y) return y % 2 end, function(x) return x % 3 end,
	function(x, y) return (x + y) % 3 end, function(x, y) return (math.floor(x / 3) + math.floor(y / 2)) % 2 end,
	function(x, y) return x * y % 2 + x * y % 3 end, function(x, y) return (x * y % 2 + x * y % 3) % 2 end,
	function(x, y) return ((x + y) % 2 + x * y % 3) % 2 end,
}
--: is(MASKS, List(Function({ Number, Number }, { Number })))

-- How hard it is to read (section 7.8.3); the least is taken.
local function penalty(cells, size)
	--: is(cells, List(Number))
	--: is(size, Number)
	--: returns(Number)
	local points, dark = 0, 0
	for turned = 0, 1 do
		local along, across = turned == 0 and 1 or size, turned == 0 and size or 1
		for line = 0, size - 1 do
			local run, before, last = 0, -1, 0
			-- last: the 11 cells before, as bits
			for i = 0, size - 1 do
				local cell = cells[line * across + i * along + 1] or 0
				if cell == before then
					run = run + 1
					points = points + (run == 5 and 3 or run > 5 and 1 or 0)
				else
					run, before = 1, cell
				end
				last = band(last * 2 + cell, 0x7ff)
				if i >= 10 and (last == 0x5d or last == 0x5d0) then points = points + 40 end
			end
		end
	end
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local at = y * size + x + 1
			local cell = cells[at] or 0
			dark = dark + cell
			if x > 0 and y > 0 and cell == cells[at - 1] and cell == cells[at - size] and cell == cells[at - size - 1] then points = points + 3 end
		end
	end
	return points + 10 * math.floor(math.abs(dark * 20 - size * size * 10) / (size * size))
end

--: Code = { size = Number, cells = List(Number) }

local function drawn(words, version, number)
	--: is(words, List(Number))
	--: is(version, Version)
	--: is(number, Number)
	--: returns(Code)
	local size = 17 + 4 * number
	local cells, fixed = {}, {}
	--: is(cells, List(Number))
	--: is(fixed, List(Boolean))
	for i = 1, size * size do cells[i], fixed[i] = 0, false end
	local function set(x, y, is_dark)
		--: is(x, Number)
		--: is(y, Number)
		--: is(is_dark, Boolean)
		--: returns()
		if x < 0 or y < 0 or x >= size or y >= size then return end
		cells[y * size + x + 1], fixed[y * size + x + 1] = is_dark and 1 or 0, true
	end
	for i = 0, size - 1 do
		set(i, 6, i % 2 == 0)
		set(6, i, i % 2 == 0)
	end
	-- The squares in three corners, and the small ones. far: how far from the middle
	local function square(mx, my, far)
		--: is(mx, Number)
		--: is(my, Number)
		--: is(far, Number)
		--: returns()
		for y = -far, far do
			for x = -far, far do
				local ring = math.max(math.abs(x), math.abs(y))
				set(mx + x, my + y, ring ~= far - 2 + (far == 2 and 1 or 0) and ring ~= 4)
			end
		end
	end
	square(3, 3, 4) square(size - 4, 3, 4) square(3, size - 4, 4)
	local middles = version.middles
	for i, x in ipairs(middles) do
		for j, y in ipairs(middles) do
			if not (i == 1 and j == 1 or i == 1 and j == #middles or i == #middles and j == 1) then square(x, y, 2) end
		end
	end
	if number >= 7 then
		local info = with_rest(number, 0x1f25, 12)
		for i = 0, 17 do
			local a, b, is_dark = size - 11 + i % 3, math.floor(i / 3), band(rshift(info, i), 1) == 1
			set(a, b, is_dark)
			set(b, a, is_dark)
		end
	end
	-- Twice which mask it is, and the level.
	local function set_format(mask)
		--: is(mask, Number)
		--: returns()
		local info = bxor(with_rest(8 + mask, 0x537, 10), 0x5412)
		for i = 0, 14 do
			local is_dark = band(rshift(info, i), 1) == 1
			set(8, i < 6 and i or i < 8 and i + 1 or size - 15 + i, is_dark)
			set(i < 8 and size - 1 - i or i < 9 and 7 or 14 - i, 8, is_dark)
		end
		set(8, size - 8, true)
	end
	set_format(0)
	-- In pairs of columns from the right, up and down by turns. What is left over stays light.
	local at, is_up = 0, true
	local right = size - 1
	while right > 0 do
		if right == 6 then right = 5 end
		for i = 0, size - 1 do
			local y = is_up and size - 1 - i or i
			for x = right, right - 1, -1 do
				if not fixed[y * size + x + 1] then
					cells[y * size + x + 1] = band(rshift(words[rshift(at, 3) + 1] or 0, 7 - at % 8), 1)
					at = at + 1
				end
			end
		end
		right, is_up = right - 2, not is_up
	end
	local function flip(mask)
		--: is(mask, Function({ Number, Number }, { Number }))
		--: returns()
		for y = 0, size - 1 do
			for x = 0, size - 1 do
				local i = y * size + x + 1
				if not fixed[i] and mask(x, y) == 0 then cells[i] = 1 - (cells[i] or 0) end
			end
		end
	end
	local best, least = 1, math.huge
	for i, mask in ipairs(MASKS) do
		flip(mask)
		set_format(i - 1)
		local points = penalty(cells, size)
		if points < least then best, least = i, points end
		flip(mask)
	end
	for i, mask in ipairs(MASKS) do
		if i == best then flip(mask) end
	end
	set_format(best - 1)
	return { size = size, cells = cells }
end

function M.encode(text)
	--: is(text, String)
	--: returns(Code)
	for number, version in ipairs(VERSIONS) do
		local room, wide = version.all - version.check * version.blocks, number >= 10
		if #text + (wide and 3 or 2) <= room then return drawn(codewords(text, version, room, wide), version, number) end
	end
	error("too long for a QR code: " .. #text .. " bytes", 0)
end

return M
