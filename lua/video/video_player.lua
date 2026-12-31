-- Plays a film: the sound that is heard is the clock, and the pictures follow it. docs/media.md, "Picture and sound in step".
--
--   players(opts) -> play; opts: { memory, sound, wake, now_ms }: as linux.system has them
--   play(film, options) -> Player, which stands at the beginning until it's told to play. options (optional):
--     { sound, text, volume, speed, size, at }: as listen, read, set_volume, set_speed, resize and go take them;
--     takes_planes: a function: whether pictures may come with planes (video.video_reader) from now on. nil: never
--
--   Player:
--     now(ahead_ms) -> the picture (video.video_reader) that is seen in ahead_ms (optional) from now, or nil if there is none so
--       far, and where the film is now, in seconds. It never waits: a picture that isn't ready yet is missing, and
--       the one before stays
--     coming() -> the picture that is likely seen next after the one that now() returned last, if it's there, for whoever prepares it. Call it once
--       for each one that is drawn, while the film plays: if pictures are left out, as with more of them than the screen shows, it leaves out as many
--     lines(ahead_ms) -> the lines of the subtitles (video.video_reader) that are seen in ahead_ms (optional) from now, as far as they're
--       there; none unless read() was called. The same table as long as they're the same lines
--     play(), pause(). At the end, play() begins anew
--     go(at, is_dragged): to that time. Exactly, or while somebody drags to a key frame before it, which is there sooner; if
--       the hand rests, exactly as well. Nothing is played until go(at) says where it ended
--     step(n): n pictures on, or back if n is negative, and stands there
--     set_speed(speed): 1 is as it was made; from 0.25 to 4. The pitch stays
--     set_volume(volume): from 0 to 1
--     recent(count, out) -> out, rate: the `count` samples before the one that is heard now, the channels mixed to one, as out[1] to out[count]; nil if they
--       aren't there, as after ten seconds of pause. Nothing is decoded for it: they are what was kept of the sound that went to the output
--     listen(n): to the n-th of film.sounds, or to none if n is nil
--     read(n, from): the n-th of film.texts, or none if n is nil. from (optional): another film that has them, such as a file of
--       subtitles for this one, which stays open too
--     resize(size): { width, height } of the pictures from now on, or nil for their own
--     see(is_seen): while nobody sees its pictures, such as on another workspace, none are decoded, but the sound goes on
--     close(): ends it. The film stays open, but is closed only after this
--     is_playing: whether it was told to and hasn't come to its end; has_playback_ended: whether it has
--     problem: why pictures, sound or subtitles are missing though the film has them, or nil
--     changed: a function that is called when there may be something else to see, for programs that don't draw all the time. It can be set
--
-- Ten seconds after it was paused, only the visible picture is kept, and the film's processes are ended (video.video_reader's rest).
--
-- A program that waits (Window.poll, sys.wait) wakes up when there is another picture or line to see.
-- Two players of one film would each make the other wait, as the film reads one thing after the other.
local films = require("video.video_reader")
local memories = require("bind.memory")
local sound_outputs = require("audio_io.sound_output")
local stretch = require("video.time_stretcher")

local floor, min, max, huge = math.floor, math.min, math.max, math.huge

-- How many pictures are ready before they're seen, but no more than so many bytes and at least FEW.
local PICTURES, BYTES, FEW = 8, 10 ^ 8, 2
-- How much sound is asked for at once, how much is ready before the server wants it, and how much is kept after that, as
-- the server has it 200 ms before it's heard, and pausing goes back to what was heard (seconds).
local CHUNK, READY, KEPT = 0.25, 1, 1
-- For how much of the film subtitles are asked for at once, and when for the next ones: as soon as fewer than so many are left (seconds).
local LINES, LINES_LEFT = 30, 10
-- A picture that comes later than this isn't waited for: the film goes on where it will be by then (seconds).
local LATE = 0.1
-- So many of the last pictures say how long one takes.
local TOOK = 4
-- So many of the last steps from one drawn picture to the next say how far the next one goes: the shortest of them, as a single one may have been late.
local STEPS = 4
-- After so many failures in a row, the pictures or the sound are given up until somebody goes elsewhere, and how many good
-- ones make up for them. Before each new try it waits, twice as long each time, from AGAIN on (ms), and leaves out more.
local FAILURES, GOOD, AGAIN = 5, 20, 100
-- After which time a hand that drags rests, and how often a player looks after everything (ms).
local REST, STEP = 150, 100
-- How long after it was paused, or was over, it lets go of what it doesn't show (ms).
local SLEEP = 10000
-- Times of pictures and of the clock are calculated in different ways (seconds).
local SAME = 1e-6
-- The most samples a second that audio_io.pulse_sound_output takes.
local MOST_RATE = 384000

--: Options = { memory = memories.Memory, sound = sound_outputs.SoundOutput, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }
--: PlayerOptions = { can_accept_planes = Optional(Function({}, { Boolean })), sound = Optional(Number), text = Optional(Number), volume = Optional(Number), speed = Optional(Number), size = Optional(films.Size), start_seconds = Optional(Number) }
--: Chunk = { from = Number, count = Number, samples = Optional(memories.Floats) }

local Player = {}
Player.__index = Player

-- The clock -----------------------------------------------------------------

-- Where the film is.
local function position(self)
	--: is(self, Player)
	--: returns(Number)
	local at, stream, since = self.at, self.stream, self.since
	if stream then
		at = at + stream:get_position_samples() / self.stream_rate * self.speed
	elseif since then
		at = at + (self.opts.now_ms() - since) / 1000 * self.speed
	end
	return at
end

-- Makes the clock stand where it is.
local function stand(self)
	--: is(self, Player)
	--: returns()
	local at, stream = position(self), self.stream
	self.at, self.stream, self.since = at, nil, nil
	if stream then stream:stop() end
end

local function runs(self)
	--: is(self, Player)
	--: returns(Boolean)
	return self.stream ~= nil or self.since ~= nil
end

-- Has `turn` run then or earlier.
local function run_in(self, ms)
	--: is(self, Player)
	--: is(ms, Number)
	--: returns()
	local time = self.opts.now_ms() + max(ms, 0)
	local due = self.due_at
	if due and due <= time then return end
	self.due_at = time
	self.opts.schedule(self.turn, time)
end

-- Counts a failure. Returns how long to wait (ms), or nil if there have been enough.
local function failed(self, count, why)
	--: is(self, Player)
	--: is(count, Number)
	--: is(why, String)
	--: returns(Optional(Number))
	self.problem = why
	return count < FAILURES and AGAIN * 2 ^ (count - 1) or nil
end

-- Sound ---------------------------------------------------------------------

local want_sound, start

-- Samples of the film from there on, or nil if they aren't there yet.
local function take(self, from, count)
	--: is(self, Player)
	--: is(from, Number)
	--: is(count, Number)
	--: returns(Optional(memories.Floats))
	local sound, chunks = self.film.sounds[self.track or 0], self.chunks
	if not sound then return nil end
	local channels = sound.channels
	local out = self.opts.memory.Floats(count * channels)
	local oldest = from - KEPT * sound.rate * max(1, self.speed)
	while chunks[1] and chunks[1].from + chunks[1].count < oldest do table.remove(chunks, 1) end
	self.used = max(self.used, from + count)
	local got = 0
	for _, chunk in ipairs(chunks) do
		local at = from + got - chunk.from
		if got < count and at >= 0 and at < chunk.count then
			local n, samples = min(count - got, chunk.count - at), chunk.samples
			if samples then
				for i = 0, n * channels - 1 do out:set(got * channels + i, samples:get(at * channels + i)) end
			end
			got = got + n
		end
	end
	want_sound(self)
	return got == count and out or nil
end

local function forget_sound(self)
	--: is(self, Player)
	--: returns()
	local asking = self.asking_sound
	if asking then asking:cancel() end
	self.asking_sound, self.chunks, self.sound_failures, self.sound_good = nil, {}, 0, 0
end

-- Until where in the film there are samples.
local function sound_until(self)
	--: is(self, Player)
	--: returns(Number)
	local last = self.chunks[#self.chunks]
	return last and last.from + last.count or self.used
end

function want_sound(self)
	--: is(self, Player)
	local n = self.track
	local sound = n and self.film.sounds[n]
	if not n or not sound or self.asking_sound or self.is_closed or self.is_dragged or self.is_asleep then return end
	local from = sound_until(self)
	if from >= self.used + READY * sound.rate * max(1, self.speed) then return end
	local count = floor(CHUNK * sound.rate) + 1
	local function add(samples)
		--: is(samples, Optional(memories.Floats))
		--: returns()
		local chunk = { from = from, count = count, samples = samples }
		--: is(chunk, Chunk)
		self.chunks[#self.chunks + 1] = chunk
	end
	-- Given up: silence, so that the clock goes on.
	if self.sound_failures >= FAILURES then
		add(nil)
		return want_sound(self)
	end
	self.asking_sound = self.film:sound(n, from, count, function(samples, why)
		self.asking_sound = nil
		add(samples)
		if samples then
			self.sound_good = self.sound_good + 1
			if self.sound_good >= GOOD then self.sound_failures = 0 end
		else
			self.sound_failures, self.sound_good = self.sound_failures + 1, 0
			failed(self, self.sound_failures, why or "there is no audio")
		end
		start(self)
		want_sound(self)
	end)
end

-- Has the sound begin where the clock stands.
local function sound_from(self)
	--: is(self, Player)
	--: returns()
	local sound = self.film.sounds[self.track or 0]
	if not sound then return end
	local from = floor(self.at * sound.rate + 0.5)
	local first = self.chunks[1]
	if not first or from < first.from or from > sound_until(self) then forget_sound(self) end
	self.used = from
	want_sound(self)
end

-- Pictures ------------------------------------------------------------------

local want_pictures, go_steps

-- Shows what is seen at that time.
local function advance(self, at)
	--: is(self, Player)
	--: is(at, Number)
	--: returns()
	local ahead = self.ahead
	while ahead[1] and ahead[1].at <= at + SAME do self.shown = table.remove(ahead, 1) end
end

local function forget_pictures(self)
	--: is(self, Player)
	--: returns()
	local asking = self.asking_picture
	if asking then asking:cancel() end
	self.asking_picture, self.ahead, self.last, self.no_more = nil, {}, nil, false
	self.again_at, self.leaves_out, self.is_next_only = nil, 0, false
	self.picture_failures, self.picture_good = 0, 0
end

local function got(self, picture, why)
	--: is(self, Player)
	--: is(picture, Optional(films.Picture))
	--: is(why, Optional(String))
	--: returns()
	self.asking_picture = nil
	local now, last = self.opts.now_ms(), self.last
	table.insert(self.took, 1, now - self.asked_at)
	self.took[TOOK + 1] = nil
	if picture then
		self.leaves_out, self.is_next_only = 0, false
		self.picture_good = self.picture_good + 1
		if self.picture_good >= GOOD then self.picture_failures = 0 end
		if not last then
			self.shown, self.last = picture, picture
		elseif picture.tick > last.tick then
			self.ahead[#self.ahead + 1], self.last = picture, picture
			self.count = self.count + 1
			self.numbers[picture] = self.count
		else
			-- One that is seen for long: what it was asked for instead of the next one is this one still.
			self.is_next_only = true
		end
	elseif why then
		self.picture_failures, self.picture_good = self.picture_failures + 1, 0
		local wait = failed(self, self.picture_failures, why)
		if wait then
			self.again_at, self.leaves_out = now + wait, 0.5 * 2 ^ (self.picture_failures - 1)
			run_in(self, wait)
		else
			self.no_more = true
		end
	else
		self.no_more = true
	end
	advance(self, position(self))
	go_steps(self)
	start(self)
	want_pictures(self)
	-- Another one to see, or one that's due before anything else is.
	run_in(self, 0)
end

function want_pictures(self)
	--: is(self, Player)
	--: returns()
	local film, last, again_at = self.film, self.last, self.again_at
	local pictures = film.pictures
	if not pictures or self.asking_picture or self.no_more or self.is_closed or self.is_dragged or self.is_asleep or self.is_unseen or self.steps < 0 then return end
	local now, size = self.opts.now_ms(), self.size or pictures
	if again_at and again_at > now then return end
	local most = max(FEW, min(PICTURES, floor(BYTES / (last and last.planes and 4 * last.pixels:size() or size.width * size.height * 4))))
	if #self.ahead >= most then return end
	self.again_at, self.asked_at = nil, now
	local function done(picture, why)
		--: is(picture, Optional(films.Picture))
		--: is(why, Optional(String))
		got(self, picture, why)
	end
	--: is(done, films.Shown)
	local at = position(self)
	if not last then
		self.asking_picture = film:picture(at + self.leaves_out, done, self.size, self.takes_planes())
		return
	end
	local ends_at = last.at + (last.length or 0)
	if self.leaves_out > 0 then
		self.asking_picture = film:picture(max(at, ends_at) + self.leaves_out, done, self.size, self.takes_planes())
	elseif runs(self) and not self.is_next_only and ends_at < at - LATE * self.speed then
		-- The next one takes about as long as the last ones. If only some of them took longer, the process was held up or the way was long, and expecting that again would
		-- leave out a part of the film.
		local usual = 1000
		for _, ms in ipairs(self.took) do usual = min(usual, ms) end
		self.asking_picture = film:picture(at + usual / 1000 * self.speed, done, self.size, self.takes_planes())
	else
		self.asking_picture = film:picture_after(last, done, self.size, self.takes_planes())
	end
end

-- The pictures that were asked for by step, as far as they're there.
function go_steps(self)
	--: is(self, Player)
	--: returns()
	if self.steps == 0 and not self.later[1] then return end
	while self.steps ~= 0 or self.later[1] do
		if self.steps == 0 then self.steps = table.remove(self.later, 1) or 0 end
		local shown = self.shown
		-- The one that it starts from isn't there yet, or never comes.
		if not self.last or not shown then
			if self.no_more then self.steps, self.later = 0, {} end
			return
		end
		if self.steps > 0 then
			local picture = table.remove(self.ahead, 1)
			if picture then
				self.shown, self.at, self.steps = picture, picture.at, self.steps - 1
			elseif self.no_more then
				self.steps = 0
			else
				return want_pictures(self)
			end
		else
			if self.asking_picture then return end
			self.asked_at = self.opts.now_ms()
			self.asking_picture = self.film:picture_before(shown, function(picture, why)
				--: is(picture, Optional(films.Picture))
				--: is(why, Optional(String))
				self.asking_picture = nil
				if picture then
					forget_pictures(self)
					self.shown, self.last, self.at, self.steps = picture, picture, picture.at, min(0, self.steps + 1)
				else
					self.steps = 0
					self.problem = why or self.problem
				end
				sound_from(self)
				go_steps(self)
				want_pictures(self)
				run_in(self, 0)
			end, self.size, self.takes_planes())
			return
		end
	end
	sound_from(self)
end

-- Subtitles -----------------------------------------------------------------

local function forget_lines(self)
	--: is(self, Player)
	--: returns()
	local asking = self.asking_lines
	if asking then asking:cancel() end
	self.asking_lines, self.lines_again_at, self.line_failures = nil, nil, 0
end

-- Whether it's known what is seen then.
local function knows_lines(self, at)
	--: is(self, Player)
	--: is(at, Number)
	--: returns(Boolean)
	return at >= self.lines_from - SAME and at < self.lines_to
end

-- What was read before stays until there's something new.
local function want_lines(self)
	--: is(self, Player)
	--: returns()
	local n, again_at = self.text, self.lines_again_at
	if not n or self.asking_lines or self.is_closed or self.is_asleep or self.is_dragged and self.rests_at or self.line_failures >= FAILURES then return end
	local now = self.opts.now_ms()
	if again_at and again_at > now then return run_in(self, again_at - now) end
	local from = position(self)
	if knows_lines(self, from) and self.lines_to - from > LINES_LEFT then return end
	local to = from + LINES
	self.lines_again_at = nil
	self.asking_lines = self.text_film:lines(n, from, to, function(lines, why)
		--: is(lines, Optional(List(films.Line)))
		--: is(why, Optional(String))
		self.asking_lines = nil
		if lines then
			self.known_lines, self.lines_from, self.lines_to, self.line_failures = lines, from, to, 0
		else
			self.line_failures = self.line_failures + 1
			local wait = failed(self, self.line_failures, why or "there are no subtitles")
			if wait then self.lines_again_at = self.opts.now_ms() + wait end
		end
		want_lines(self)
		run_in(self, 0)
	end)
end

-- When a line begins or ends next.
local function lines_change_at(self, at)
	--: is(self, Player)
	--: is(at, Number)
	--: returns(Number)
	local next_at = math.huge
	if not self.text or not knows_lines(self, at) then return next_at end
	for _, line in ipairs(self.known_lines) do
		local ends_at = line.length and line.start_seconds + line.length or math.huge
		if line.start_seconds > at + SAME then next_at = min(next_at, line.start_seconds) elseif ends_at > at + SAME then next_at = min(next_at, ends_at) end
	end
	return next_at
end

-- While somebody drags: one picture after the other, always of where the hand is by then.
local function drag(self)
	--: is(self, Player)
	--: returns()
	if self.asking_picture or not self.film.pictures or self.dragged_to == self.at then return end
	self.dragged_to = self.at
	self.asking_picture = self.film:key_picture(self.at, function(picture)
		--: is(picture, Optional(films.Picture))
		self.asking_picture = nil
		if picture then self.shown = picture end
		if self.is_dragged then drag(self) end
		run_in(self, 0)
	end, self.size, self.takes_planes())
end

local function rested(self)
	--: is(self, Player)
	--: returns()
	self.rests_at = nil
	want_lines(self)
	if not self.film.pictures then return end
	local asking = self.asking_picture
	if asking then asking:cancel() end
	self.asked_at = self.opts.now_ms()
	self.asking_picture = self.film:picture(self.at, function(picture)
		--: is(picture, Optional(films.Picture))
		self.asking_picture = nil
		if picture then self.shown = picture end
		if self.is_dragged then drag(self) end
		run_in(self, 0)
	end, self.size, self.takes_planes())
end

-- Playing -------------------------------------------------------------------

-- Has the clock run if it should and there's something to see and to hear.
function start(self)
	--: is(self, Player)
	--: returns()
	if not self.is_playing or runs(self) or self.is_dragged or self.steps ~= 0 or self.is_closed then return end
	local film, opts = self.film, self.opts
	if film.pictures and not self.is_unseen and not self.last and not self.no_more and self.picture_failures == 0 then return end
	local sound = film.sounds[self.track or 0]
	if not sound then
		self.since = opts.now_ms()
	else
		if not self.chunks[1] then return end
		local from, speed = floor(self.at * sound.rate + 0.5), self.speed
		local function read(at, count)
			--: is(at, Number)
			--: is(count, Number)
			return take(self, from + at, count)
		end
		--: is(read, stretch.Take)
		local heard = { samples_per_second = sound.rate, channels = sound.channels, sample_count = nil, read_samples = speed == 1 and read or stretch(opts.memory, sound.rate, sound.channels, speed, read) }
		--: is(heard, sound_outputs.Sound)
		local how = { volume = self.volume, start_sample = nil }
		--: is(how, sound_outputs.PlaybackOptions)
		self.stream, self.stream_rate = opts.sound:play(heard, how), sound.rate
	end
	run_in(self, 0)
end

-- When everything of the film was seen and heard, or nil if it isn't known yet.
local function ends(self)
	--: is(self, Player)
	--: returns(Optional(Number))
	local film, last = self.film, self.last
	local sound = film.sounds[self.track or 0]
	local at = 0
	if film.pictures and self.is_unseen then
		at = film.length or math.huge
	elseif film.pictures then
		if not self.no_more or self.ahead[1] then return nil end
		if last then at = last.at + (last.length or 0) end
	end
	if sound then
		-- What the file says of its length can be wrong.
		if not sound.is_measured and self.sound_failures < FAILURES then return nil end
		at = max(at, sound.length or 0)
	end
	-- Where it was given up, the rest goes by unseen.
	if self.picture_failures >= FAILURES or self.sound_failures >= FAILURES then at = max(at, film.length or 0) end
	return at
end

-- Keeps nothing but what is seen.
local function sleep(self)
	--: is(self, Player)
	--: returns()
	local shown = self.shown
	self.is_asleep = true
	forget_pictures(self)
	forget_sound(self)
	self.last = shown
	self.film:stop_idle_processes()
	if self.text_film ~= self.film then self.text_film:stop_idle_processes() end
end
-- Whatever is done with it calls this first. After that, it's awake for SLEEP longer.
local function awake(self)
	--: is(self, Player)
	--: returns()
	self.sleeps_at = self.opts.now_ms() + SLEEP
	if self.is_asleep then
		self.is_asleep = false
		sound_from(self)
	end
	run_in(self, 0)
end

local function turn(self)
	--: is(self, Player)
	--: returns()
	self.due_at = nil
	if self.is_closed then return end
	local rests_at, now = self.rests_at, self.opts.now_ms()
	if rests_at then
		if now >= rests_at then rested(self) else run_in(self, rests_at - now) end
	end
	if runs(self) then
		local at = position(self)
		-- The sound is decoded on as the clock goes, also when nothing takes samples (without a sound server, or with one that is stuck, the clock runs by
		-- itself): only the samples' end says where the file ends, and until then ends() doesn't know and the clock would run past it.
		local sound = self.film.sounds[self.track or 0]
		if sound then
			self.used = max(self.used, floor(at * sound.rate))
			want_sound(self)
		end
		local over_at = ends(self)
		advance(self, at)
		if over_at and at >= over_at then
			stand(self)
			self.at, self.is_playing, self.has_playback_ended = over_at, false, true
			awake(self)
			return
		end
		local first, wait = self.ahead[1], STEP
		if first then wait = min(wait, (first.at - at) / self.speed * 1000) end
		if over_at then wait = min(wait, (over_at - at) / self.speed * 1000) end
		wait = min(wait, (lines_change_at(self, at) - at) / self.speed * 1000)
		-- The clock of the sound is corrected all the time, so it can be a little earlier than expected.
		run_in(self, max(wait, 1))
	end
	local again_at = self.again_at
	if again_at and again_at > now then run_in(self, again_at - now) end
	want_pictures(self)
	want_sound(self)
	want_lines(self)
	if self.is_playing or self.is_asleep or self.is_dragged or self.steps ~= 0 then return end
	if now < self.sleeps_at then return run_in(self, self.sleeps_at - now) end
	if self.asking_picture or self.asking_sound or self.asking_lines then return run_in(self, STEP) end
	sleep(self)
end

-- For the program -----------------------------------------------------------

function Player:get_current_frame(ahead_ms)
	--: is(ahead_ms, Optional(Number))
	--: returns(Optional(films.Picture), Number)
	local at = position(self)
	if runs(self) then
		advance(self, at + (ahead_ms or 0) / 1000 * self.speed)
		want_pictures(self)
		local over_at = ends(self)
		if over_at then at = min(at, over_at) end
	end
	return self.shown, at
end

function Player:find_likely_next_frame()
	--: returns(Optional(films.Picture))
	local shown = self.shown
	local number = shown and self.numbers[shown]
	if not number or not runs(self) then return nil end
	local before, gone = self.drawn, self.gone
	if before and number > before then
		table.insert(gone, 1, number - before)
		gone[STEPS + 1] = nil
	end
	self.drawn = number
	local step = huge
	for _, count in ipairs(gone) do step = min(step, count) end
	return self.ahead[step < huge and step or 1]
end

function Player:lines(ahead_ms)
	--: is(ahead_ms, Optional(Number))
	--: returns(List(films.Line))
	local at, before = position(self), self.seen_lines
	if runs(self) then at = at + (ahead_ms or 0) / 1000 * self.speed end
	local seen, is_same = {}, true
	--: is(seen, List(films.Line))
	if self.text and knows_lines(self, at) then
		for _, line in ipairs(self.known_lines) do
			if line.start_seconds <= at + SAME and (not line.length or line.start_seconds + line.length > at + SAME) then
				seen[#seen + 1] = line
				local old = before[#seen]
				-- Read again, it's another table.
				is_same = is_same and old ~= nil and old.start_seconds == line.start_seconds and old.event == line.event
			end
		end
	end
	if not is_same or #seen ~= #before then self.seen_lines = seen end
	return self.seen_lines
end

function Player:play()
	awake(self)
	if self.has_playback_ended then self:seek(0) end
	self.is_playing = true
	start(self)
end

function Player:pause()
	awake(self)
	stand(self)
	advance(self, self.at)
	self.is_playing = false
	sound_from(self)
	local shown = self.shown
	if shown and shown.length and shown.at + shown.length <= self.at + SAME and not self.no_more then
		-- The one that's seen here was late or left out.
		forget_pictures(self)
	end
	want_pictures(self)
end

function Player:seek(at, is_dragged)
	--: is(at, Number)
	--: is(is_dragged, Optional(Boolean))
	--: returns()
	if self.is_closed then error("the player is closed") end
	if at ~= at then error("a film has no time that isn't a number") end
	awake(self)
	stand(self)
	self.at, self.has_playback_ended, self.steps, self.later = max(0, min(at, self.film.length or at)), false, 0, {}
	if is_dragged then
		if not self.is_dragged then
			forget_pictures(self)
			forget_sound(self)
		end
		self.is_dragged, self.rests_at = true, self.opts.now_ms() + REST
		forget_lines(self)
		run_in(self, REST)
		return drag(self)
	end
	self.is_dragged, self.rests_at, self.dragged_to, self.problem = false, nil, nil, nil
	forget_pictures(self)
	forget_sound(self)
	forget_lines(self)
	sound_from(self)
	want_pictures(self)
	want_lines(self)
end

function Player:step_frames(n)
	--: is(n, Number)
	--: returns()
	if not self.film.pictures then error("this film has no pictures") end
	if n % 1 ~= 0 then error("there are no " .. n .. " pictures") end
	awake(self)
	if runs(self) then self:pause() end
	self.is_playing, self.has_playback_ended = false, false
	local steps, later = self.steps, self.later
	if steps == 0 then
		self.steps = n
		if n < 0 and self.last then
			-- What comes next isn't of interest any more.
			local asking = self.asking_picture
			if asking then asking:cancel() end
			self.asking_picture = nil
		end
	elseif n ~= 0 then
		local last = later[#later]
		if not last and steps * n > 0 then
			self.steps = steps + n
		elseif last and last * n > 0 then
			later[#later] = last + n
		else
			later[#later + 1] = n
		end
	end
	go_steps(self)
	want_pictures(self)
end

function Player:set_speed(speed)
	--: is(speed, Number)
	--: returns()
	if not (speed >= 0.25 and speed <= 4) then error("a film can be from 0.25 to 4 times as fast, not " .. speed) end
	awake(self)
	stand(self)
	self.speed = speed
	sound_from(self)
	start(self)
end

function Player:set_volume(volume)
	--: is(volume, Number)
	--: returns()
	if not (volume >= 0 and volume <= 1) then error("a volume is from 0 to 1, not " .. volume) end
	self.volume = volume
	if self.stream then self.stream:set_volume(volume) end
end

function Player:read_recent_samples(count, out)
	--: is(count, Number); is(out, List(Number))
	--: returns(Optional(List(Number)), Number)
	local sound = self.film.sounds[self.track or 0]
	if not sound then return nil, 0 end
	local to, channels = floor(position(self) * sound.rate + 0.5), sound.channels
	local from, filled = to - count, 0
	for _, chunk in ipairs(self.chunks) do
		local samples, first = chunk.samples, chunk.from
		for at = max(from, first), min(to, first + chunk.count) - 1 do
			local sum = 0
			if samples then
				local base = (at - first) * channels
				for c = 0, channels - 1 do sum = sum + samples:get(base + c) end
			end
			out[at - from + 1] = sum / channels
			filled = filled + 1
		end
	end
	if filled < count then return nil, 0 end
	return out, sound.rate
end

function Player:listen(n)
	--: is(n, Optional(Number))
	--: returns()
	local sound = self.film.sounds[n or 0]
	if n and not sound then error("this film has no sound " .. n) end
	awake(self)
	stand(self)
	forget_sound(self)
	self.track = n
	if sound and sound.rate > MOST_RATE then self.track, self.problem = nil, "a sample rate of " .. sound.rate .. " Hz can't be played" end
	sound_from(self)
	start(self)
end

function Player:read(n, from)
	--: is(n, Optional(Number))
	--: is(from, Optional(films.Film))
	--: returns()
	local film = from or self.film
	local text = film.texts[n or 0]
	if n and not text then error("this film has no subtitles " .. n) end
	awake(self)
	forget_lines(self)
	self.text, self.text_film, self.known_lines, self.lines_from, self.lines_to = n, film, {}, 0, 0
	want_lines(self)
	run_in(self, 0)
end

function Player:resize(size)
	--: is(size, Optional(films.Size))
	--: returns()
	self.size = size
	awake(self)
	if runs(self) or self.is_dragged or self.steps ~= 0 then return end
	-- Planes have the film's own size.
	if self.shown and self.shown.planes and self.takes_planes() then return end
	forget_pictures(self)
	want_pictures(self)
end

function Player:see(is_seen)
	--: is(is_seen, Boolean)
	--: returns()
	if self.is_unseen == not is_seen then return end
	self.is_unseen = not is_seen
	-- Those that were decoded for a time that has passed aren't seen any more.
	if runs(self) then forget_pictures(self) end
	run_in(self, 0)
end

function Player:close()
	if self.is_closed then return end
	stand(self)
	forget_pictures(self)
	forget_sound(self)
	forget_lines(self)
	self.is_closed, self.is_playing = true, false
	self.opts.schedule(self.turn, nil)
end

return function(opts)
	--: is(opts, Options)
	return function(film, options)
		--: is(film, films.Film)
		--: is(options, Optional(PlayerOptions))
		local self = setmetatable({ film = film, opts = opts, size = options and options.size, takes_planes = options and options.can_accept_planes or function() return false end, volume = 1, speed = 1,
			is_playing = false, has_playback_ended = false, is_closed = false, problem = nil, on_display_changed = function() end,
			-- is_unseen: as see() said. is_asleep: only what is seen is kept. sleeps_at: when it is to be so, unless it plays (ms).
			is_unseen = false, is_asleep = false, sleeps_at = opts.now_ms() + SLEEP,
			-- The clock: the film was at `at` when `stream` began to be heard, or at `since` (ms) without a sound; without both it stands there.
			at = 0, stream = nil, stream_rate = 1, since = nil,
			-- shown: what is seen; ahead: what comes after it; last: the last of these, or nil if the first one after a jump isn't there yet.
			-- steps: how many of step are left; later: those in the other direction after them, one after the other, since they don't cancel each other
			-- out where the film ends. leaves_out: how much of the film is left out, as something in it can't be read (seconds).
			shown = nil, ahead = {}, last = nil, no_more = false, asking_picture = nil, asked_at = 0, took = {}, count = 0, numbers = weak_map(), drawn = nil, gone = {}, again_at = nil, leaves_out = 0,
			is_next_only = false, picture_failures = 0, picture_good = 0, steps = 0, later = {},
			is_dragged = false, dragged_to = nil, rests_at = nil,
			-- track: which sound; chunks: its samples, without a gap; used: up to where they were taken.
			track = nil, chunks = {}, used = 0, asking_sound = nil, sound_failures = 0, sound_good = 0,
			-- text: which of the subtitles of text_film; known_lines: those that are seen from lines_from to before lines_to.
			text = nil, text_film = film, known_lines = {}, lines_from = 0, lines_to = 0, seen_lines = {}, asking_lines = nil, line_failures = 0,
			lines_again_at = nil,
			due_at = nil, turn = function() end }, Player)
		--: is(self.size, Optional(films.Size)); is(self.problem, Optional(String)); is(self.stream, Optional(sound_outputs.Playback)); is(self.since, Optional(Number))
		--: is(self.shown, Optional(films.Picture)); is(self.ahead, List(films.Picture)); is(self.later, List(Number)); is(self.last, Optional(films.Picture)); is(self.asking_picture, Optional(films.Request))
		--: is(self.again_at, Optional(Number)); is(self.dragged_to, Optional(Number)); is(self.rests_at, Optional(Number)); is(self.track, Optional(Number))
		--: is(self.text, Optional(Number)); is(self.known_lines, List(films.Line)); is(self.seen_lines, List(films.Line))
		--: is(self.asking_lines, Optional(films.Request)); is(self.lines_again_at, Optional(Number))
		--: is(self.chunks, List(Chunk)); is(self.asking_sound, Optional(films.Request)); is(self.due_at, Optional(Number))
		function self.turn()
			turn(self)
			self.on_display_changed()
		end
		if options then
			if options.volume then self:set_volume(options.volume) end
			if options.speed then self:set_speed(options.speed) end
		end
		local n = options and options.sound
		if not n and film.sounds[1] then n = 1 end
		self:listen(n)
		if options and options.text then self:read(options.text) end
		self:seek(options and options.start_seconds or 0)
		return self
	end
end
