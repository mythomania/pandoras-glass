-- The same sound faster or slower, at the same pitch: pieces of it are laid over
-- each other at another distance, each at the place nearby where it goes on
-- most like the one before (WSOLA, Verhelst and Hendriks, "Waveform similarity
-- based synchronized overlap-add", ICASSP 1993).
--
--   stretch(memory, rate, channels, speed, take) -> read
--     take(from, count) -> Floats, samples of the sound, those of one moment beside each other,
--       or nil if they aren't there yet
--     read(from, count) -> Floats of the changed sound, or nil if take gave nil.
--       Its sample n is what the sound has near n * speed, at most 15 ms away
local memories = require("bind.memory")

local floor, max = math.floor, math.max

--: Take = Function({ Number, Number }, { Optional(memories.Floats) })

-- How long a piece is, and how far around its place one is looked for (seconds). A
-- period of the lowest voices, 70 Hz, fits into both together.
local PIECE, AROUND = 0.015, 0.015
-- Of how many samples a second one is enough to find the place roughly.
local ROUGH = 12000

return function(memory, rate, channels, speed, take)
	--: is(memory, memories.Memory)
	--: is(rate, Number)
	--: is(channels, Number)
	--: is(speed, Number)
	--: is(take, Take)
	local size, around, rough = max(1, floor(rate * PIECE)), floor(rate * AROUND), max(1, floor(rate / ROUGH))
	-- How much of the new piece is in each sample; the rest is what the old one goes on with.
	local share = memory.Floats(size)
	for i = 0, size - 1 do share:set(i, 0.5 - 0.5 * math.cos(math.pi * (i + 0.5) / size)) end
	-- The finished pieces, by number, from `first` up to before `next_one`. goes_on: where the last one goes on in the sound.
	local pieces, first, next_one, goes_on = {}, 0, 0, 0
	--: is(pieces, Map(Number, memories.Floats))

	-- How alike a and b from `at` on are, by every step-th sample of all channels. Mixed into one, they could cancel each other out.
	local function likeness(a, b, at, step)
		--: is(a, memories.Floats)
		--: is(b, memories.Floats)
		--: is(at, Number)
		--: is(step, Number)
		local sum, power = 0, 1e-9
		for i = 0, size - 1, step do
			for k = i * channels, i * channels + channels - 1 do
				local v = b:get(at * channels + k)
				sum, power = sum + a:get(k) * v, power + v * v
			end
		end
		return sum / math.sqrt(power)
	end
	--: is_function(likeness, { memories.Floats, memories.Floats, Number, Number }, { Number })

	local function make()
		local place = floor(next_one * size * speed)
		local from = max(0, place - around)
		local wide = place + around - from
		local old, new = take(goes_on, size), take(from, wide + size)
		if not old or not new then return false end
		local best, most = place - from, -math.huge
		for at = 0, wide, rough do
			local alike = likeness(old, new, at, rough)
			if alike > most then best, most = at, alike end
		end
		if rough > 1 then
			local middle = best
			most = -math.huge
			for at = max(0, middle - rough + 1), math.min(wide, middle + rough - 1) do
				local alike = likeness(old, new, at, 1)
				if alike > most then best, most = at, alike end
			end
		end
		local out = memory.Floats(size * channels)
		for i = 0, size - 1 do
			local part = share:get(i)
			for k = 0, channels - 1 do
				local n = i * channels + k
				out:set(n, old:get(n) * (1 - part) + new:get(best * channels + n) * part)
			end
		end
		pieces[next_one] = out
		next_one, goes_on = next_one + 1, from + best + size
		return true
	end
	--: is_function(make, {}, { Boolean })

	local function read(from, count)
		--: is(from, Number)
		--: is(count, Number)
		local wanted = floor(from / size)
		if wanted < first or wanted > next_one then
			pieces, first, next_one, goes_on = {}, wanted, wanted, floor(wanted * size * speed)
		end
		while next_one * size < from + count do
			if not make() then return nil end
		end
		while first < wanted do
			pieces[first] = nil
			first = first + 1
		end
		local out = memory.Floats(count * channels)
		for i = 0, count - 1 do
			local n = floor((from + i) / size)
			local piece = pieces[n]
			if not piece then error("piece " .. n .. " is missing") end
			local at = (from + i - n * size) * channels
			for k = 0, channels - 1 do out:set(i * channels + k, piece:get(at + k)) end
		end
		return out
	end
	--: is_function(read, { Number, Number }, { Optional(memories.Floats) })
	return read
end
