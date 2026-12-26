-- Plays any Film (media.films), also one that was only just cut together: it's painted and mixed shortly before it's seen and heard.
--
--   own_player({ tools, memory, painter, mixer, sound, scale }, film) -> a Player (media.playing), or nil and why. sound: sound.output's. scale: how many px are painted for one of the film
--   What takes longer to paint than it's seen is left out, so that sound and pictures stay together. If sound can't be mixed, there's silence in its place, and time goes on
local films = require("media.films")
local images = require("media.images")
local memories = require("bind.memory")
local mixing = require("media.mixing")
local outputs = require("sound.output")
local painting = require("media.painting")
local pictures = require("media.pictures")
local playing = require("media.playing")
local results = require("results")
local sounds = require("media.sounds")

local floor, max, min = math.floor, math.max, math.min

--: Options = { tools = results.Tools, memory = memories.Memory, painter = painting.Painter, mixer = mixing.Mixer, sound = outputs.Output, scale = Number }
--: Shown = { at = Number, image = images.Image }
--: Chunk = { from = Number, count = Number, samples = Optional(sounds.Samples) }

-- How much sound is mixed at once and how much is kept ready before it's asked for, and how much of what was asked for (seconds).
local CHUNK, READY, KEPT = 0.25, 1, 1
-- What has another speed is made in blocks of ten seconds (media.mixing), so it's asked for in few pieces.
local CHUNK_AT_SPEED = 5
-- How many pictures are painted before they're seen.
local AHEAD = 3
-- If a film doesn't say how many pictures a second it needs.
local USUAL = 25
-- After so many failures in a row, no more pictures are asked for until somebody goes elsewhere.
local FAILURES = 5
-- For how much of the film subtitles are asked for at once (seconds).
local LINES = 30
-- How often it's looked whether it's over (ms).
local STEP = 50
local MOST_RATE = 384000

return function(options, film)
	--: is(options, Options)
	--: is(film, films.Film)
	local problem_of_it = films.problem_of(film)
	if problem_of_it then return nil, problem_of_it end
	local tools, memory, source = options.tools, options.memory, nil
	--: is(source, Optional(pictures.PictureSource))
	if film.picture then
		source = painting.source({ tools = tools, memory = memory, painter = options.painter }, film.picture, options.scale, film.seconds)
		if not source then return nil, "its picture has no edges" end
	end
	local rate_of_pictures = film.pictures_per_second or USUAL
	local at, speed, volume, is_playing, is_over, is_closed, problem = 0, 1, 1, false, false, false, nil
	--: is(problem, Optional(String))
	local sound_number, text_number = film.sounds[1] and 1 or nil, nil
	--: is(sound_number, Optional(Number))
	--: is(text_number, Optional(Number))
	-- While it plays: what is heard, or since when it goes on without sound.
	local stream, since_ms, rate = nil, 0, 48000
	--: is(stream, Optional(outputs.Playing))
	-- Counted up when all that was asked for is worth nothing any more.
	local sound_turn, picture_turn, line_turn = 0, 0, 0

	local function position()
		local own = stream
		if not is_playing then return at end
		if own then return min(film.seconds, own:heard() / rate * speed) end
		return min(film.seconds, at + (tools.now_ms() - since_ms) / 1000 * speed)
	end
	--: is_function(position, {}, { Number })

	-- Pictures ------------------------------------------------------------------
	local shown, ahead, last_at, painting_now, failures = nil, {}, nil, nil, 0
	--: is(shown, Optional(Shown))
	--: is(ahead, List(Shown))
	--: is(last_at, Optional(Number))
	--: is(painting_now, Optional(results.Running))
	local took_ms = 0
	-- While somebody drags: whether it plays on afterwards, and which picture was painted last.
	local is_dragged, plays_on, dragged_at = false, false, nil
	--: is(dragged_at, Optional(Number))
	local function advance()
		local now = position()
		while true do
			local first = ahead[1]
			if not first or first.at > now + 1e-6 then break end
			shown = first
			table.remove(ahead, 1)
		end
	end
	--: is_function(advance, {}, {})
	local want_pictures
	function want_pictures()
		local own = source
		if not own or painting_now or is_closed or is_dragged or #ahead >= AHEAD or failures >= FAILURES then return end
		local now, before = position(), last_at
		local wanted = floor(now * rate_of_pictures + 1e-6) / rate_of_pictures
		if before then
			if not is_playing and #ahead > 0 then return end
			wanted = floor(before * rate_of_pictures + 1.5) / rate_of_pictures
			-- Too late already: where it will be once it's painted.
			if is_playing and wanted < now - 1 / rate_of_pictures * speed then wanted = floor((now + min(took_ms, 1000) / 1000 * speed) * rate_of_pictures + 1e-6) / rate_of_pictures end
		end
		if wanted >= film.seconds - 1e-9 and before then return end
		wanted = max(0, min(wanted, film.seconds - 1e-9))
		local turn, asked_ms = picture_turn, tools.now_ms()
		last_at = wanted
		-- What is seen in the middle of its time, as files round the beginnings.
		painting_now = own.read(min(wanted + 0.5 / rate_of_pictures, film.seconds), function(result)
			if turn ~= picture_turn or is_closed then return end
			painting_now, took_ms = nil, tools.now_ms() - asked_ms
			if result.is == "done" then
				local next_one = { at = wanted, image = result.value } --: is(next_one, Shown)
				ahead[#ahead + 1] = next_one
				failures = 0
				-- Whoever waits looks once it's seen.
				if is_playing then tools.wake(function() end, tools.now_ms() + max(0, wanted - position()) / speed * 1000) end
			else problem, failures = results.why(result), failures + 1 end
			advance()
			want_pictures()
		end)
	end
	--: is_function(want_pictures, {}, {})
	local function forget_pictures()
		picture_turn = picture_turn + 1
		if painting_now then painting_now.stop() end
		painting_now, ahead, last_at, failures = nil, {}, nil, 0
	end
	--: is_function(forget_pictures, {}, {})
	-- One after the other, always where the hand is by then: if each began anew, none would be ready before it rests.
	local function drag()
		local own, wanted, turn = source, max(0, min(floor(at * rate_of_pictures + 1e-6) / rate_of_pictures, film.seconds - 1e-9)), picture_turn
		if not own or painting_now or not is_dragged or dragged_at == wanted then return end
		dragged_at = wanted
		painting_now = own.read(min(wanted + 0.5 / rate_of_pictures, film.seconds), function(result)
			if turn ~= picture_turn or is_closed then return end
			painting_now = nil
			if result.is == "done" then shown = { at = wanted, image = result.value } else problem = results.why(result) end
			drag()
		end)
	end
	--: is_function(drag, {}, {})

	-- Sound ---------------------------------------------------------------------
	local function stop_sound()
		sound_turn = sound_turn + 1
		if stream then stream:stop() end
		stream = nil
	end
	--: is_function(stop_sound, {}, {})
	-- One sample of the stream is `speed` samples of the film, from its beginning on.
	local function start_sound(track)
		--: is(track, films.Track)
		local own, own_speed, turn, mixing_now = track.sound, speed, sound_turn, false
		if own.is == "given" and own.source.samples_per_second <= MOST_RATE and own.source.samples_per_second % 1 == 0 then rate = own.source.samples_per_second else rate = 48000 end
		local at_speed = { is = "stretched", sound = own, speed = own_speed } --: is(at_speed, sounds.Sound)
		local sound = own_speed == 1 and own or at_speed
		local channels, begin = min(2, sounds.channels_of(track.sound)), floor(at / own_speed * rate + 0.5)
		local total, chunks, asked = floor(film.seconds / own_speed * rate + 0.5), {}, begin
		--: is(chunks, List(Chunk))
		local want
		function want()
			local last = chunks[#chunks]
			local from = last and last.from + last.count or begin
			if mixing_now or turn ~= sound_turn or from >= total or from >= asked + READY * rate then return end
			mixing_now = true
			local count = min(total - from, floor((own_speed == 1 and CHUNK or CHUNK_AT_SPEED) * rate))
			mixing.mix({ tools = tools, memory = memory, mixer = options.mixer }, { sound = sound, samples_per_second = rate, channels = channels, first = from, count = count }, function(result)
				if turn ~= sound_turn then return end
				mixing_now = false
				local samples = nil --: is(samples, Optional(sounds.Samples))
				if result.is == "done" then samples = result.value else problem = results.why(result) end
				chunks[#chunks + 1] = { from = from, count = count, samples = samples }
				want()
			end)
		end
		--: is_function(want, {}, {})
		want()
		stream = options.sound:play({ rate = rate, channels = channels, count = total, read = function(from, count)
			asked = max(asked, from + count)
			while true do
				local first = chunks[1]
				if not first or first.from + first.count >= from - KEPT * rate then break end
				table.remove(chunks, 1)
			end
			want()
			local out, got = memory.Floats(max(1, count * channels)), 0
			for _, chunk in ipairs(chunks) do
				local place = from + got - chunk.from
				if got < count and place >= 0 and place < chunk.count then
					local many = min(count - got, chunk.count - place)
					if chunk.samples then out:copy(got * channels, chunk.samples.values, place * channels, many * channels) end
					got = got + many
				end
			end
			return got == count and out or nil
		end }, { volume = volume, from = begin })
	end
	--: is_function(start_sound, { films.Track }, {})

	-- Subtitles -----------------------------------------------------------------
	local lines, lines_from, lines_to, reading = {}, 0, 0, nil
	--: is(lines, List(films.Line))
	--: is(reading, Optional(results.Running))
	local function forget_lines()
		line_turn = line_turn + 1
		if reading then reading.stop() end
		lines, lines_from, lines_to, reading = {}, 0, 0, nil
	end
	--: is_function(forget_lines, {}, {})
	local function want_lines()
		local texts, now, turn = film.subtitles[text_number or 0], position(), line_turn
		if not texts or reading or is_closed or now >= lines_from and now + LINES / 3 < lines_to then return end
		reading = films.lines_between(tools, texts.texts, now, now + LINES, function(result)
			if turn ~= line_turn then return end
			reading = nil
			-- What can't be read isn't asked for again and again.
			lines_from, lines_to = now, now + LINES
			if result.is == "done" then lines = result.value else problem = results.why(result) end
		end)
	end
	--: is_function(want_lines, {}, {})

	-- The clock -----------------------------------------------------------------
	local function stand()
		at = position()
		is_playing = false
		stop_sound()
	end
	--: is_function(stand, {}, {})
	local is_due = false
	local turn
	local function run_soon()
		if is_due then return end
		is_due = true
		tools.wake(turn, tools.now_ms() + STEP)
	end
	--: is_function(run_soon, {}, {})
	function turn()
		is_due = false
		if is_closed or not is_playing then return end
		if position() >= film.seconds - 1e-6 then
			stand()
			at, is_over = film.seconds, true
			return advance()
		end
		advance()
		want_pictures()
		want_lines()
		run_soon()
	end
	--: is_function(turn, {}, {})
	local function go_on()
		is_playing, since_ms = true, tools.now_ms()
		local track = film.sounds[sound_number or 0]
		if track then start_sound(track) end
		want_pictures()
		run_soon()
	end
	--: is_function(go_on, {}, {})
	-- Does this while nothing moves.
	local function between(change)
		--: is(change, Function({}, {}))
		if is_closed then return end
		local was_playing = is_playing
		if was_playing then stand() end
		change()
		if was_playing then go_on() end
	end
	--: is_function(between, { Function({}, {}) }, {})
	local function go_to(seconds)
		--: is(seconds, Number)
		local goes_on = is_dragged and plays_on
		is_dragged, plays_on, dragged_at = false, false, nil
		between(function()
			at, is_over, shown, problem = max(0, min(film.seconds, seconds)), false, nil, nil
			forget_pictures()
		end)
		if goes_on then go_on() end
		want_pictures()
		want_lines()
	end
	--: is_function(go_to, { Number }, {})
	local function drag_to(seconds)
		--: is(seconds, Number)
		if is_closed then return end
		if not is_dragged then
			plays_on = is_playing
			if is_playing then stand() end
			forget_pictures()
			is_dragged = true
		end
		at, is_over = max(0, min(film.seconds, seconds)), false
		drag()
		want_lines()
	end
	--: is_function(drag_to, { Number }, {})
	local function step(count)
		--: is(count, Number)
		if is_closed then return end
		if is_dragged then go_to(at) end
		if is_playing then stand() end
		local last = max(0, math.ceil(film.seconds * rate_of_pictures - 1e-6) - 1)
		local number = min(last, floor(at * rate_of_pictures + 1e-6)) + floor(count + 0.5)
		at, is_over = max(0, min(last, number)) / rate_of_pictures, false
		forget_pictures()
		want_pictures()
		want_lines()
	end
	--: is_function(step, { Number }, {})

	want_pictures()
	local tracks, subtitles = playing.choices(film)
	local player = { seconds = film.seconds, sounds = tracks, subtitles = subtitles, chapters = film.chapters, look = function()
		advance()
		want_pictures()
		local now, seen, own = position(), {}, shown
		--: is(seen, List(films.Line))
		for i, line in ipairs(lines) do
			local following = lines[i + 1]
			local ends = line.at_seconds + (line.seconds or following and following.at_seconds - line.at_seconds or math.huge)
			if text_number and line.at_seconds <= now + 1e-6 and ends > now + 1e-6 then seen[#seen + 1] = line end
		end
		return { image = own and own.image, lines = seen, at_seconds = now, is_playing = is_playing or is_dragged and plays_on, is_over = is_over, problem = problem or stream and stream.problem or nil }
	end, play = function()
		if is_closed or is_playing then return end
		if is_dragged then
			plays_on = true
			return
		end
		if is_over then go_to(0) end
		go_on()
	end, pause = function()
		plays_on = false
		if not is_playing then return end
		stand()
		advance()
		-- What belongs here may have been left out, as it would have come too late.
		local own, due = shown, floor(at * rate_of_pictures + 1e-6) / rate_of_pictures
		if own and own.at < due - 1e-6 then forget_pictures() end
		want_pictures()
	end, go_to = go_to, drag_to = drag_to, step = source and step or nil, set_speed = function(times) between(function()
		speed = max(playing.SLOWEST, min(playing.FASTEST, times))
	end) end, set_volume = function(share)
		volume = max(0, min(1, share))
		if stream then stream:set_volume(volume) end
	end, choose_sound = function(number) between(function() sound_number = number end) end, choose_subtitles = function(number)
		forget_lines()
		text_number = number
		want_lines()
	end, close = function()
		if is_closed then return end
		stand()
		forget_pictures()
		forget_lines()
		is_closed = true
	end } --: is(player, playing.Player)
	return player, nil
end
