-- The same sound faster or slower, at the same pitch: pieces of it are laid over
-- each other at another distance, each at the place nearby where it goes on
-- most like the one before (WSOLA, Verhelst and Hendriks, "Waveform similarity
-- based synchronized overlap-add", ICASSP 1993).
--
-- That alone repeats a beat when it's slower, as pieces that follow each other are
-- then of nearly the same place, and leaves beats out when it's faster. So where
-- the sound sets in suddenly (an onset), it goes on as it is until that is over, a
-- piece never begins before an onset that was heard, and none goes beyond one that
-- wasn't. The sound is then further from its place for a moment.
--
--   stretch(memory, rate, channels, speed, take) -> read
--     take(from, count) -> Floats, samples of the sound, those of one moment beside each other,
--       or nil if they aren't there yet
--     read(from, count) -> Floats of the changed sound, or nil if take gave nil.
--       Its sample n is what the sound has near n * speed, at most 15 ms away, and
--       at most 200 ms around an onset
local memories = require("bind.memory")

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

--: Take = Function({ Number, Number }, { Optional(memories.Floats) })

-- How long a piece is, and how far around its place one is looked for (seconds). A
-- period of the lowest voices, 70 Hz, fits into both together.
local PIECE, AROUND = 0.015, 0.015
-- Of how many samples a second one is enough to find the place roughly.
local ROUGH = 12000
-- Onsets (seconds). FRAME: the loudness of so much is compared with that of the BEFORE frames before it, and
-- LOUDER times as much is an onset, if it's above QUIET (of 1, squared). AFTER: so long after it began it's
-- over. OFF: how far from its place the sound may be for it.
local FRAME, BEFORE, LOUDER, QUIET, AFTER, OFF = 0.0025, 8, 8, 0.0004, 0.005, 0.2

return function(memory, rate, channels, speed, take)
	--: is(memory, memories.Memory)
	--: is(rate, Number)
	--: is(channels, Number)
	--: is(speed, Number)
	--: is(take, Take)
	local size, around, rough = max(1, floor(rate * PIECE)), floor(rate * AROUND), max(1, floor(rate / ROUGH))
	local frame, after, off = max(1, floor(rate * FRAME)), floor(rate * AFTER), floor(rate * OFF)
	-- How much of the new piece is in each sample; the rest is what the old one goes on with.
	local share = memory.Floats(size)
	for i = 0, size - 1 do share:set(i, 0.5 - 0.5 * math.cos(math.pi * (i + 0.5) / size)) end
	-- The finished pieces, by number, from `first` up to before `next_one`. goes_on: where the last one goes on in the sound.
	local pieces, first, next_one, goes_on = {}, 0, 0, 0
	--: is(pieces, Map(Number, memories.Floats))

	-- How alike `s` from a and from b on are, by every step-th sample of all channels. Mixed into one, they could cancel each other out.
	local function likeness(s, a, b, step)
		--: is(s, memories.Floats)
		--: is(a, Number)
		--: is(b, Number)
		--: is(step, Number)
		local sum, power = 0, 1e-9
		for i = 0, size - 1, step do
			for k = i * channels, i * channels + channels - 1 do
				local v = s:get(b * channels + k)
				sum, power = sum + s:get(a * channels + k) * v, power + v * v
			end
		end
		return sum / math.sqrt(power)
	end
	--: is_function(likeness, { memories.Floats, Number, Number, Number }, { Number })

	-- The last onset in `s` that is over before `heard`, and the first one that isn't; in samples of the sound, of which `s` has `count` from
	-- `from` on. Frames begin at the same samples whatever `from` is, so that an onset is the same one each time.
	local function onsets(s, from, count, heard)
		--: is(s, memories.Floats)
		--: is(from, Number)
		--: is(count, Number)
		--: is(heard, Number)
		local last, next_ = nil, nil --: is(last, Optional(Number)); is(next_, Optional(Number))
		local loud, n = {}, 0 --: is(loud, List(Number))
		local at = floor((from + frame - 1) / frame) * frame - from
		local begins = at
		while at + frame <= count do
			local sum = 0
			for i = at * channels, (at + frame) * channels - 1 do
				local v = s:get(i)
				sum = sum + v * v
			end
			n = n + 1
			loud[n] = sum / (frame * channels)
			at = at + frame
		end
		local since = -BEFORE
		-- At the beginning of the sound, silence is before it.
		for k = from == 0 and 1 or BEFORE + 1, n do
			local before = 0
			for j = max(1, k - BEFORE), k - 1 do before = before + (loud[j] or 0) end
			local now = loud[k] or 0
			if now > QUIET and now > LOUDER * before / BEFORE and k - since > BEFORE then
				since = k
				-- Where in the frame it sets in.
				local start, most = begins + (k - 1) * frame, 0
				for i = start * channels, (start + frame) * channels - 1 do most = max(most, abs(s:get(i))) end
				local found = start
				for i = start, start + frame - 1 do
					local here = 0
					for c = 0, channels - 1 do here = max(here, abs(s:get(i * channels + c))) end
					if here > most / 2 then
						found = i
						break
					end
				end
				local onset = from + found
				if onset + after <= heard then last = onset elseif not next_ then next_ = onset end
			end
		end
		return last, next_
	end
	--: is_function(onsets, { memories.Floats, Number, Number, Number }, { Optional(Number), Optional(Number) })

	local function make()
		local place = floor(next_one * size * speed)
		local low, high = place - around, place + around
		local from = max(0, min(goes_on, low) - (BEFORE + 1) * frame)
		local to = max(goes_on, high) + 2 * size
		local s = take(from, to - from)
		if not s then return false end
		local heard, due = onsets(s, from, to - from, goes_on)
		-- It may begin from `least` on, behind what was heard, and until `most`, so that it's over before what is due.
		local least, most = heard and heard + after or -math.huge, due and due - frame - size or math.huge
		local is_as_it_is = false
		if due and goes_on > most then is_as_it_is = true
		-- The next piece then reaches it.
		elseif due and place >= most then low, high = most - size + 1, most
		else high = min(high, most) end
		if not is_as_it_is then
			low = max(low, least)
			if low > high then low, high = least, min(least + 2 * around, most) end
			if low > high then is_as_it_is = true end
		end
		if abs((is_as_it_is and goes_on or (low + high) / 2) - place) > off then is_as_it_is, low, high = false, place - around, place + around end
		low, high = max(low, from), min(high, to - size)
		local best = goes_on
		if not is_as_it_is and low <= high then
			local greatest = -math.huge
			for at = low, high, rough do
				local alike = likeness(s, goes_on - from, at - from, rough)
				if alike > greatest then best, greatest = at, alike end
			end
			if rough > 1 then
				local middle = best
				greatest = -math.huge
				for at = max(low, middle - rough + 1), min(high, middle + rough - 1) do
					local alike = likeness(s, goes_on - from, at - from, 1)
					if alike > greatest then best, greatest = at, alike end
				end
			end
		end
		local out = memory.Floats(size * channels)
		local old, new = (goes_on - from) * channels, (best - from) * channels
		for i = 0, size - 1 do
			local part = share:get(i)
			for k = 0, channels - 1 do
				local n = i * channels + k
				out:set(n, s:get(old + n) * (1 - part) + s:get(new + n) * part)
			end
		end
		pieces[next_one] = out
		next_one, goes_on = next_one + 1, best + size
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
