-- A picture of a film as the decoder returns it: one plane with the luma of each pixel (Y), and the chroma (Cb, Cr) in two
-- more planes or in one, usually with fewer samples. The graphics card converts it (data/shaders/planes.frag, by
-- draw.on_card); without a card, `image` does.
--
--   Planes:
--     words: the samples, without padding between rows: all rows of Y, then those of Cb and those of Cr; or, with
--       `step` 2, rows in which Cb and Cr alternate. They begin at byte 0
--     w, h: of Y. depth: bits per sample. shift: unused bits below them. A sample takes 1 byte if both are at most 8 together,
--       otherwise 2, the lower one first
--     shift_x, shift_y: the chroma planes have 2^shift times fewer columns and rows, rounded up
--     siting_x, siting_y: 0 if a chroma sample lies at the first of the pixels it belongs to, 1 if in the middle of them
--     matrix: an index into planes.MATRICES. is_full: whether the samples use the full range, not the limited one
--     turned: by how many quarter turns it's shown clockwise
--   planes.pack(planes) -> two whole numbers with everything but words and turned; planes.unpack(format, size) -> a Layout, or nil if they're
--     invalid
--   planes.layout(planes) -> a Layout: where the planes are, in bytes
--   planes.coefficients(planes) -> 12 numbers: for red, green and blue the factors for a sample of Y, Cb and Cr, and what is
--     added. The results are from 0 to 1
--   planes.fit(planes, box, ratio) -> n, w, h, x, y, wide, high. The converted picture averages n x n pixels, and has w x h
--     pixels. box: where the whole film picture is shown; ratio: its pixels per screen pixel. x, y, wide, high: the box of the converted picture, which
--     can be up to n - 1 pixels larger than the film's
--   planes.image(memory, planes, n) -> the converted Image, calculated by the processor
local memories = require("bind.memory")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Format = { w = Number, h = Number, depth = Number, shift = Number, step = Number, shift_x = Number, shift_y = Number, siting_x = Number, siting_y = Number,
--:   matrix = Number, is_full = Boolean }
--: Planes = { words = memories.UInt32s, turned = Number, w = Number, h = Number, depth = Number, shift = Number, step = Number, shift_x = Number, shift_y = Number, siting_x = Number, siting_y = Number,
--:   matrix = Number, is_full = Boolean }
--: extends(Planes, Format)
-- bytes: per sample. pitch: from row to row. at_u, at_v: where the chroma planes begin. pitch_color, color_w, color_h: of the chroma planes. size: of all
--: Layout = { bytes = Number, pitch = Number, at_u = Number, at_v = Number, pitch_color = Number, color_w = Number, color_h = Number, size = Number }
--: Image = { px = memories.UInt32s, w = Number, h = Number }
--: Box = { x = Number, y = Number, w = Number, h = Number }

local M = {}

-- The shares of red and blue in Y: ITU-T H.273, table 4. BT.709, BT.601, FCC, SMPTE 240M, BT.2020.
M.MATRICES = { { 0.2126, 0.0722 }, { 0.299, 0.114 }, { 0.3, 0.11 }, { 0.212, 0.087 }, { 0.2627, 0.0593 } }
--: is(M.MATRICES, List({ Number, Number }))
-- The largest n. As gpu.interface has it.
local MOST = 32
-- The largest side.
M.MOST_SIDE = 2 ^ 16 - 1

function M.layout(p)
	--: is(p, Format)
	local bytes = p.depth + p.shift > 8 and 2 or 1
	local w, h = ceil(p.w / 2 ^ p.shift_x), ceil(p.h / 2 ^ p.shift_y)
	local pitch, color = p.w * bytes, w * bytes * p.step
	local at_u = pitch * p.h
	return { bytes = bytes, pitch = pitch, at_u = at_u, at_v = p.step == 2 and at_u + bytes or at_u + color * h, pitch_color = color, color_w = w, color_h = h,
		size = at_u + color * h * (p.step == 2 and 1 or 2) }
end
--: is_function(M.layout, { Format }, { Layout })

-- The fields in the order in which pack writes them, with the smallest and the largest value.
local FIELDS = { { 8, 16 }, { 0, 8 }, { 1, 2 }, { 0, 2 }, { 0, 2 }, { 0, 1 }, { 0, 1 }, { 1, #M.MATRICES }, { 0, 1 } }
--: is(FIELDS, List({ Number, Number }))

function M.pack(p)
	--: is(p, Format)
	local format = 0
	for index, value in ipairs({ p.depth, p.shift, p.step, p.shift_x, p.shift_y, p.siting_x, p.siting_y, p.matrix, p.is_full and 1 or 0 }) do
		format = format + value * 32 ^ (index - 1)
	end
	return format, p.w * 2 ^ 16 + p.h
end
--: is_function(M.pack, { Format }, { Number, Number })

function M.unpack(format, size)
	--: is(format, Number); is(size, Number)
	local values = {} --: is(values, List(Number))
	for index, field in ipairs(FIELDS) do
		local value = floor(format / 32 ^ (index - 1)) % 32
		if value < field[1] or value > field[2] then return nil end
		values[index] = value
	end
	local w, h = floor(size / 2 ^ 16), size % 2 ^ 16
	if format < 0 or format >= 32 ^ #FIELDS or w < 1 or w > M.MOST_SIDE or h < 1 then return nil end
	local depth, shift = values[1] or 8, values[2] or 0
	if depth + shift > 16 then return nil end
	return { w = w, h = h, depth = depth, shift = shift, step = values[3] or 1, shift_x = values[4] or 0, shift_y = values[5] or 0, siting_x = values[6] or 0,
		siting_y = values[7] or 0, matrix = values[8] or 1, is_full = values[9] == 1 }
end
--: is_function(M.unpack, { Number, Number }, { Optional(Format) })

function M.coefficients(p)
	--: is(p, Format)
	local own = M.MATRICES[p.matrix] or { 0.2126, 0.0722 }
	local kr, kb = own[1], own[2]
	local kg = 1 - kr - kb
	-- ITU-R BT.2100, table 9: limited levels are those of 8 bits times a power of 2, full ones reach the largest value.
	local unit, most = 2 ^ (p.depth - 8 + p.shift), (2 ^ p.depth - 1) * 2 ^ p.shift
	local black, y, color = p.is_full and 0 or 16 * unit, p.is_full and 1 / most or 1 / (219 * unit), p.is_full and 1 / most or 1 / (224 * unit)
	local rows = { { 0, 2 * (1 - kr) * color }, { -2 * kb * (1 - kb) / kg * color, -2 * kr * (1 - kr) / kg * color }, { 2 * (1 - kb) * color, 0 } }
	--: is(rows, List({ Number, Number }))
	local out = {}
	--: is(out, List(Number))
	for _, row in ipairs(rows) do
		local u, v, n = row[1], row[2], #out
		out[n + 1], out[n + 2], out[n + 3], out[n + 4] = y, u, v, -black * y - 128 * unit * (u + v)
	end
	return out
end
--: is_function(M.coefficients, { Format }, { List(Number) })

function M.fit(p, box, ratio)
	--: is(p, Planes); is(box, Box); is(ratio, Number)
	-- The tolerance is for boxes that were rounded to whole pixels.
	local n = max(1, min(MOST, floor(ratio * 1.005)))
	local w, h = ceil(p.w / n), ceil(p.h / n)
	local is_across = p.turned % 2 == 1
	-- How much of the box the pixels beyond the film's right and lower edges take.
	local right, below = (w * n - p.w) / p.w * (is_across and box.h or box.w), (h * n - p.h) / p.h * (is_across and box.w or box.h)
	if is_across then
		return n, h, w, p.turned == 1 and box.x - below or box.x, p.turned == 3 and box.y - right or box.y, box.w + below, box.h + right
	end
	return n, w, h, p.turned == 2 and box.x - right or box.x, p.turned == 2 and box.y - below or box.y, box.w + right, box.h + below
end
--: is_function(M.fit, { Planes, Box, Number }, { Number, Number, Number, Number, Number, Number, Number })

function M.image(memory, p, n)
	--: is(memory, memories.Memory); is(p, Planes); is(n, Number)
	local layout, all, bytes = M.layout(p), M.coefficients(p), p.words:bytes()
	local wide = layout.bytes == 2
	local function sample(at)
		--: is(at, Number)
		return wide and bytes:get(at) + 256 * bytes:get(at + 1) or bytes:get(at)
	end
	--: is_function(sample, { Number }, { Number })
	local ya, r0, g0, b0 = all[1] or 0, all[4] or 0, all[8] or 0, all[12] or 0
	local rv, gu, gv, bu = all[3] or 0, all[6] or 0, all[7] or 0, all[10] or 0
	local w, h, turned = ceil(p.w / n), ceil(p.h / n), p.turned
	local px = memory.UInt32s(w * h)
	-- Where the first pixel goes, and how far apart neighbors in a row and in a column are.
	local first, right, below = 0, 1, w
	if turned == 1 then first, right, below = h - 1, h, -1
	elseif turned == 2 then first, right, below = w * h - 1, -1, -w
	elseif turned == 3 then first, right, below = (w - 1) * h, -h, 1 end
	local function level(v) return v <= 0 and 0 or v >= 1 and 255 or floor(v * 255 + 0.5) end
	--: is_function(level, { Number }, { Number })
	local size, half, across, down = layout.bytes * p.step, floor(n / 2), 2 ^ p.shift_x, 2 ^ p.shift_y
	for y = 0, h - 1 do
		-- The nearest chroma sample, which is faster than interpolating.
		local row = layout.at_u + floor(min(p.h - 1, y * n + half) / down) * layout.pitch_color
		local top, bottom = y * n, min(p.h, y * n + n) - 1
		for x = 0, w - 1 do
			local left, last = x * n, min(p.w, x * n + n) - 1
			local at, sum = row + floor(min(p.w - 1, left + half) / across) * size, 0
			local u, v = sample(at), sample(at + layout.at_v - layout.at_u)
			for j = top, bottom do
				for i = left, last do sum = sum + sample(j * layout.pitch + i * layout.bytes) end
			end
			local bright = ya * sum / ((bottom - top + 1) * (last - left + 1))
			px:set(first + y * below + x * right, 0xff000000 + level(bright + rv * v + r0) * 65536 + level(bright + gu * u + gv * v + g0) * 256 + level(bright + bu * u + b0))
		end
	end
	if turned % 2 == 1 then return { px = px, w = h, h = w } end
	return { px = px, w = w, h = h }
end
--: is_function(M.image, { memories.Memory, Planes, Number }, { Image })

return M
