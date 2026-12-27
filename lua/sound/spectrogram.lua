-- The spectrogram of a sound: the levels of its frequencies over time, as bytes, and their picture. everything.sound_spectrograms makes tiles of a file with it.
--
-- A Strip is what was measured of some columns of time: for each the level of each of BINS frequencies (the i-th is i * rate / SIZE Hz, from 0), as a byte from
-- 0 (FLOOR decibels or less, also silence) to 255 (0 dB, a sine as loud as possible), and whether a sample in it reached full scale. is_whole: all samples of
-- its time were taken, so no such sample is missing; whoever takes them says so. Rows and colors are only chosen
-- when its picture is made, so another scale or other colors need nothing measured again.
--
--   spectrogram.strip(memory, columns) -> Strip, all silent
--   spectrogram.reader() -> Reader, for one piece of sound at a time:
--     Reader.take(samples, channels, count, first, per, strip): `count` moments of sound with the channels beside each other (bind.memory's Floats), mixed to one.
--       first: which sample of the strip's time the first one is, per: how many samples a column has: a column with a sample of any channel at CLIPPED or more is marked
--     Reader.measure(at, strip, column): the spectrum of the SIZE samples from the `at`-th that were taken (0 is the first; what is outside is silence), a Hann window
--       (sound.spectrum): each level of the column becomes the larger one of this and what it was
--   spectrogram.rows(scale, rate, all, from, count) -> Rows (the scales are sound.scales'): which frequencies `count` rows from the `from`-th (0 is the top one) of a picture with `all` rows show, up to
--     rate / 2 at the top. scale: "linear" from 0 Hz, "log" from LOWEST Hz, "mel" from 0 Hz (O'Shaughnessy's formula, 2595 * log10(1 + f / 700))
--   spectrogram.colors(name) -> 256 colors (0xAARRGGBB) from the quietest to the loudest: "magma", "viridis" (matplotlib's maps, even to the eye) or "gray"
--   spectrogram.paint(strip, rows, colors, px, from, to, ticks): writes the rows `from` to `to` (0-based, of `rows`) of a picture as wide as the strip has columns.
--     A row with several frequencies shows the loudest, one between two what lies between. ticks: so many rows from the first are TICK where a column is marked,
--     or where `also` (a byte for each column, or nil) isn't 0, and in the column on each side of such a one: a picture is shown at down to half its size, where
--     one column alone would be half a pixel
local memories = require("bind.memory")
local scales = require("sound.scales")
local spectrum = require("sound.spectrum")

local M = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

-- How many samples a spectrum is made of, and how many frequencies it has: 46 ms at 44.1 kHz, 21.5 Hz apart.
M.SIZE, M.BINS = 2048, 1024
-- Decibels of the byte 0. A tone at -120 dB is below what 16 bits can hold (-98 dB), so a file's own noise is seen and digital silence isn't.
M.FLOOR = -120
-- A sample this large counts as clipped: full scale of 16 bits is 32767 / 32768.
M.CLIPPED = 0.999
M.LOWEST = scales.LOWEST
M.TICK = 0xFFFF2A2A
M.SCALES, M.MAPS = { "log", "mel", "linear" }, { "magma", "viridis", "gray" }

local SIZE, BINS, FLOOR, CLIPPED = M.SIZE, M.BINS, M.FLOOR, M.CLIPPED

--: Strip = {
--:   columns = Number,
--:   levels = memories.Bytes,
--:   clipped = memories.Bytes,
--:   is_whole = Boolean,
--: }
--: Reader = {
--:   take = Function({ memories.Floats, Number, Number, Number, Number, Strip }, {}),
--:   measure = Function({ Number, Strip, Number }, {}),
--: }
-- first, last: frequencies of the spectrum, from 0. share: below 0: the row is the loudest of them; otherwise this much of `last` and the rest of `first`.
--: Row = {
--:   first = Number,
--:   last = Number,
--:   share = Number,
--: }

function M.strip(memory, columns)
	--: is(memory, memories.Memory); is(columns, Number)
	local strip = { columns = columns, levels = memory.Bytes(columns * BINS), clipped = memory.Bytes(columns), is_whole = false } --: is(strip, Strip)
	return strip
end
--: is_function(M.strip, { memories.Memory, Number }, { Strip })

function M.reader()
	local measure = spectrum.new(SIZE)
	-- mono: what was taken, from 1. wave: the samples of one spectrum.
	local mono, taken, wave = {}, 0, {} --: is(mono, List(Number)); is(wave, List(Number))
	for i = 1, SIZE do wave[i] = 0 end
	local to_byte = 255 / -FLOOR
	local function take(samples, channels, count, first, per, strip)
		--: is(samples, memories.Floats); is(channels, Number); is(count, Number); is(first, Number); is(per, Number); is(strip, Strip)
		local clipped, columns, share = strip.clipped, strip.columns, 1 / channels
		for i = 0, count - 1 do
			local sum, loudest = 0, 0
			for c = 0, channels - 1 do
				local v = samples:get(i * channels + c)
				sum, loudest = sum + v, max(loudest, abs(v))
			end
			mono[i + 1] = sum * share
			if loudest >= CLIPPED then
				local column = floor((first + i) / per)
				if column >= 0 and column < columns then clipped:set(column, 1) end
			end
		end
		taken = count
	end
	local function measure_at(at, strip, column)
		--: is(at, Number); is(strip, Strip); is(column, Number)
		local loudest = 0
		for i = 1, SIZE do
			local n = at + i
			local v = n >= 1 and n <= taken and mono[n] or 0
			wave[i], loudest = v, max(loudest, abs(v))
		end
		-- Silence stays what the strip began with.
		if loudest == 0 then return end
		local decibels, levels, base = measure(wave), strip.levels, column * BINS - 1
		for i = 1, BINS do
			local level = floor(((decibels[i] or FLOOR) - FLOOR) * to_byte + 0.5)
			if level > 255 then level = 255 end
			if level > levels:get(base + i) then levels:set(base + i, level) end
		end
	end
	local reader = { take = take, measure = measure_at } --: is(reader, Reader)
	return reader
end
--: is_function(M.reader, {}, { Reader })

function M.rows(scale, rate, all, from, count)
	--: is(scale, String); is(rate, Number); is(all, Number); is(from, Number); is(count, Number)
	local rows, per_bin = {}, rate / SIZE --: is(rows, List(Row))
	for i = 0, count - 1 do
		local low, high = scales.frequency(scale, rate, 1 - (from + i + 1) / all) / per_bin, scales.frequency(scale, rate, 1 - (from + i) / all) / per_bin
		local row = nil --: is(row, Optional(Row))
		if high - low >= 1 then
			local first = max(0, min(BINS - 1, floor(low + 0.5)))
			row = { first = first, last = max(first, min(BINS - 1, floor(high + 0.5) - 1)), share = -1 }
		else
			local middle = max(0, min(BINS - 1, (low + high) / 2))
			local first = min(BINS - 2, floor(middle))
			row = { first = first, last = first + 1, share = middle - first }
		end
		rows[i + 1] = row
	end
	return rows
end
--: is_function(M.rows, { String, Number, Number, Number, Number }, { List(Row) })

-- Ten colors each, evenly spaced from the lowest to the highest value: matplotlib's "magma" and "viridis" (van der Walt and Smith, 2015; CC0) as R's
-- viridisLite gives them for magma(10) and viridis(10). What is between two of them is a straight line in sRGB, which is off by less than the eye tells.
local ANCHORS = {
	magma = { 0x000004, 0x180F3E, 0x451077, 0x721F81, 0x9F2F7F, 0xCD4071, 0xF1605D, 0xFD9567, 0xFEC98D, 0xFCFDBF },
	viridis = { 0x440154, 0x482878, 0x3E4A89, 0x31688E, 0x26828E, 0x1F9E89, 0x35B779, 0x6DCD59, 0xB4DE2C, 0xFDE725 },
	gray = { 0x000000, 0xFFFFFF },
}
--: is(ANCHORS, Map(String, List(Number)))
local made = {} --: is(made, Map(String, List(Number)))

function M.colors(name)
	--: is(name, String)
	local known = made[name]
	if known then return known end
	local anchors = ANCHORS[name] or ANCHORS.magma or {}
	local out = {} --: is(out, List(Number))
	for i = 0, 255 do
		local at = i / 255 * (#anchors - 1)
		local before = min(#anchors - 2, floor(at))
		local share, one, other = at - before, anchors[before + 1] or 0, anchors[before + 2] or 0
		local color = 0xFF
		for _, by in ipairs({ 65536, 256, 1 }) do
			local a, b = floor(one / by) % 256, floor(other / by) % 256
			color = color * 256 + floor(a + (b - a) * share + 0.5)
		end
		out[i + 1] = color
	end
	made[name] = out
	return out
end
--: is_function(M.colors, { String }, { List(Number) })

function M.paint(strip, rows, colors, px, from, to, ticks, also)
	--: is(strip, Strip); is(rows, List(Row)); is(colors, List(Number)); is(px, memories.UInt32s); is(from, Number); is(to, Number); is(ticks, Number)
	--: is(also, Optional(memories.Bytes))
	local levels, clipped, columns, tick = strip.levels, strip.clipped, strip.columns, M.TICK
	local function is_marked(c)
		--: is(c, Number)
		return c >= 0 and c < columns and (clipped:get(c) ~= 0 or also ~= nil and also:get(c) ~= 0)
	end
	--: is_function(is_marked, { Number }, { Boolean })
	for r = from, to do
		local row = rows[r + 1]
		if not row then return end
		local first, last, share, base = row.first, row.last, row.share, r * columns
		for c = 0, columns - 1 do
			local at, level = c * BINS, 0
			if share < 0 then
				for bin = first, last do
					local one = levels:get(at + bin)
					if one > level then level = one end
				end
			else level = floor(levels:get(at + first) * (1 - share) + levels:get(at + last) * share + 0.5) end
			-- A dark row below a tick, so that it stands out on loud high frequencies.
			px:set(base + c, r < ticks and (is_marked(c) or is_marked(c - 1) or is_marked(c + 1)) and (r < ticks - 1 and tick or 0xFF000000) or colors[level + 1] or 0)
		end
	end
end
--: is_function(M.paint, { Strip, List(Row), List(Number), memories.UInt32s, Number, Number, Number, Optional(memories.Bytes) }, {})

return M
