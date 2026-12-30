-- Decodes the sounds of a pack before anybody types, and keeps them in memory, so that a key only has to hand over samples. The files are a stranger's: a process that can reach nothing else
-- decodes them (film.film), and what is too large, too long or takes too long is left out and said.
--
--   decoded_sounds.decode(tools, pack, changed) -> a DecodedSounds
--     tools: DecodingTools: sound_decoder: open_sound_file: linux.system's open_film. new_floats(count): new memory. read_pack_file(names, told): the content of the file that these names lead to from the pack's folder; it fails for one of more than
--       MOST_FILE_BYTES without reading it. call_after(ms, run) -> a function that calls it off
--     pack: a mechvibes_pack.KeySoundPack. changed(): something was decoded, or a fault was found
--   DecodedSounds:
--     sound_of(sound_path, span) -> the DecodedSound, or nil: it isn't there yet, or can't be
--     has_decoded_all(): nothing more is coming. decoding_faults(): a sentence each. samples_bytes(): what all samples take
--     stop_decoding()
--   DecodedSound: sample_rate, channel_count, sample_count (for each channel), all_samples: those of one moment beside each other, from -1 to 1, or beyond that where the pack
--     wants to be louder than its files (recommended_volume above 1)
local films = require("film.film")
local mechvibes_pack = require("key_sounds.mechvibes_pack")
local memories = require("bind.memory")
local results = require("results")

local M = {}

--: local SoundSpan = mechvibes_pack.SoundSpan
--: DecodedSound = {
--:   sample_rate = Number,
--:   channel_count = Number,
--:   sample_count = Number,
--:   all_samples = memories.Floats,
--: }
--: SoundDecoder = {
--:   open_sound_file = Function({ films.From, films.Opened }, {}),
--:   new_floats = Function({ Number }, { memories.Floats }),
--: }
--: DecodingTools = {
--:   sound_decoder = SoundDecoder,
--:   read_pack_file = Function({ List(String), results.Told(String) }, {}),
--:   call_after = Function({ Number, Function({}, {}) }, { Function({}, {}) }),
--: }
--: DecodedSounds = {
--:   sound_of = Function({ String, SoundSpan }, { Optional(DecodedSound) }),
--:   has_decoded_all = Function({}, { Boolean }),
--:   decoding_faults = Function({}, { List(String) }),
--:   samples_bytes = Function({}, { Number }),
--:   stop_decoding = Function({}, {}),
--: }
--: WantedFile = {
--:   wanted_path = String,
--:   wanted_spans = List(SoundSpan),
--: }

M.MOST_FILE_BYTES = 64 * 2 ^ 20
-- All samples of a pack: about three minutes of stereo at 48 kHz. One sound (seconds). How long one file may take, and all (ms).
M.MOST_KEPT_BYTES = 64 * 2 ^ 20
local LONGEST_SECONDS, FILE_MS, ALL_MS = 10, 20000, 60000
-- As sounds.sound_output has them.
local CHANNELS = { true, true, [6] = true, [8] = true } --: is(CHANNELS, Map(Number, Boolean))
local MOST_RATE = 192000

local function key_of(span)
	--: is(span, SoundSpan)
	--: returns(String)
	return ("%.17g %.17g"):format(span.begins_ms, span.ends_at_ms or -1)
end

local function wanted_of(pack)
	--: is(pack, mechvibes_pack.KeySoundPack)
	--: returns(List(WantedFile))
	local paths, spans_of, seen = {}, {}, {} --: is(paths, List(String)); is(spans_of, Map(String, List(SoundSpan))); is(seen, Set(String))
	for _, own in pairs(pack.sounds_of_keys) do
		local path = own.sound_path
		local spans = spans_of[path] or {} --: is(spans, List(SoundSpan))
		if not spans_of[path] then
			spans_of[path], paths[#paths + 1] = spans, path
		end
		local function want(span)
			--: is(span, Optional(SoundSpan))
			--: returns()
			local key = span and path .. "\0" .. key_of(span)
			if not span or not key or seen[key] then return end
			seen[key], spans[#spans + 1] = true, span
		end
		for _, take in ipairs(own.key_takes) do
			want(take.press_span)
			want(take.release_span)
		end
	end
	table.sort(paths)
	local out = {} --: is(out, List(WantedFile))
	for i, path in ipairs(paths) do
		local spans = spans_of[path] or {}
		-- In the order of the file, so that it's read through once.
		table.sort(spans, function(one, other) return one.begins_ms < other.begins_ms end)
		out[i] = { wanted_path = path, wanted_spans = spans }
	end
	return out
end

function M.decode(tools, pack, changed)
	--: is(tools, DecodingTools); is(pack, mechvibes_pack.KeySoundPack); is(changed, Function({}, {}))
	--: returns(DecodedSounds)
	local files, faults, sounds = wanted_of(pack), {}, {} --: is(faults, List(String)); is(sounds, Map(String, DecodedSound))
	local kept, is_done, is_stopped, is_late = 0, false, false, false
	local louder = pack.recommended_volume
	local open_film, call_off_file, call_off_all = nil, nil, nil --: is(open_film, Optional(films.Film)); is(call_off_file, Optional(Function({}, {}))); is(call_off_all, Optional(Function({}, {})))
	local function blame(path, why)
		--: is(path, String); is(why, String)
		--: returns()
		faults[#faults + 1] = "“" .. path:gsub("%c", " "):sub(1, 200) .. "”: " .. (why:gsub("%s+", " "):gsub("%.$", "")) .. "."
	end
	local function close_file()
		--: returns()
		local film, call_off = open_film, call_off_file
		open_film, call_off_file = nil, nil
		if film then film:close() end
		if call_off then call_off() end
	end
	local function finish()
		--: returns()
		if is_done or is_stopped then return end
		is_done = true
		close_file()
		local call_off = call_off_all
		if call_off then call_off() end
		changed()
	end

	local function decode_file(i)
		--: is(i, Number)
		--: returns()
		local file = files[i]
		if is_stopped or is_done then return end
		if not file then return finish() end
		if is_late or kept >= M.MOST_KEPT_BYTES then
			local left = #files - i + 1
			faults[#faults + 1] = (is_late and "Decoding took too long" or "Its sounds take more than " .. M.MOST_KEPT_BYTES / 2 ^ 20 .. " MB of memory") .. ", so " .. left .. (left == 1 and " file is" or " files are") .. " left out."
			return finish()
		end
		local path, is_over = file.wanted_path, false
		local function go_on(why)
			--: is(why, Optional(String))
			--: returns()
			if is_over or is_stopped then return end
			is_over = true
			if why then blame(path, why) end
			close_file()
			changed()
			decode_file(i + 1)
		end
		local names = mechvibes_pack.path_names(path)
		if not names then return go_on("its path leads out of the pack") end
		call_off_file = tools.call_after(FILE_MS, function() go_on("decoding it took too long") end)
		tools.read_pack_file(names, function(read)
			if is_over or is_stopped then return end
			if read.is ~= "done" then return go_on(results.why(read)) end
			tools.sound_decoder.open_sound_file({ path = nil, bytes = read.value }, function(film, why)
				if is_over or is_stopped then
					if film then film:close() end
					return
				end
				if not film then return go_on(why or "it can't be read") end
				open_film = film
				local track = film.sounds[1]
				if not track then return go_on("there is no sound in it") end
				local rate, channels = track.rate, track.channels
				if not CHANNELS[channels] or not (rate >= 1 and rate <= MOST_RATE and rate % 1 == 0) then return go_on("it has " .. channels .. " channels at " .. rate .. " Hz, which can't be played") end
				local late, cut, spans = 0, 0, file.wanted_spans
				local function decode_span(j)
					--: is(j, Number)
					--: returns()
					local span = spans[j]
					if not span then
						if cut > 0 then blame(path, cut .. (cut == 1 and " sound is" or " sounds are") .. " longer than " .. LONGEST_SECONDS .. " seconds and cut there") end
						return go_on(late > 0 and late .. (late == 1 and " sound begins" or " sounds begin") .. " after its end" or nil)
					end
					-- Down to whole samples, as key_playback.rs does it (clipped_frames).
					local from = math.floor(span.begins_ms * rate / 1000)
					local ends_ms, length = span.ends_at_ms, track.length
					local most = LONGEST_SECONDS * rate
					local whole = ends_ms and math.floor(ends_ms * rate / 1000) - from or length and math.ceil(length * rate) - from or most
					local count = math.min(whole, most)
					if count < 1 or from >= 2 ^ 50 or length and from >= length * rate then
						late = late + 1
						return decode_span(j + 1)
					end
					if length then count = math.min(count, math.max(1, math.ceil(length * rate) - from)) end
					if kept + count * channels * 4 > M.MOST_KEPT_BYTES then
						return go_on("its sounds don't fit into the " .. M.MOST_KEPT_BYTES / 2 ^ 20 .. " MB of memory that a pack gets here, so " .. #spans - j + 1 .. " are left out")
					end
					film:sound(1, from, count, function(samples, trouble)
						if is_over or is_stopped then return end
						if not samples then return go_on(trouble or "it can't be decoded") end
						-- Only now it's known where the samples end; behind that there is silence.
						local measured = track.is_measured and track.length
						local there = measured and math.min(count, math.floor(measured * rate + 0.5) - from) or count
						if there < 1 then late = late + 1 else
							-- What is cut off of it isn't kept.
							local own = tools.sound_decoder.new_floats(there * channels)
							own:copy(0, samples, 0, there * channels)
							if louder > 1 then
								for at = 0, there * channels - 1 do own:set(at, own:get(at) * louder) end
							end
							if whole > most and there == most then cut = cut + 1 end
							sounds[path .. "\0" .. key_of(span)] = { sample_rate = rate, channel_count = channels, sample_count = there, all_samples = own }
							kept = kept + there * channels * 4
						end
						decode_span(j + 1)
					end)
				end
				decode_span(1)
			end)
		end)
	end
	call_off_all = tools.call_after(ALL_MS, function() is_late = true end)
	decode_file(1)

	local own = { sound_of = function(sound_path, span) return sounds[sound_path .. "\0" .. key_of(span)] end, has_decoded_all = function() return is_done end, decoding_faults = function() return faults end, samples_bytes = function() return kept end,
		stop_decoding = function()
			is_stopped = true
			close_file()
			local call_off = call_off_all
			if call_off then call_off() end
		end } --: is(own, DecodedSounds)
	return own
end

return M
