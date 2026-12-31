-- The audio_io.sound_output of a sound server that speaks PulseAudio's protocol, as PipeWire does, too. A program is handed it
-- (linux.system's `sound`) and calls nothing regularly: while the program
-- waits for something else, the server is told what it asks for.
--
--   output(opts) -> output; opts:
--     connect() -> a socket to the server (linux.sockets), or nil and why
--     key() -> what the server lets this user's programs in with, or nil (audio_io.pulse_protocol)
--     watch, wake: linux.sockets'
--     now_ms(), memory (bind.memory), log(message)
--     name, id: the program's, by which the user finds it in the server's list
--   output:play(sound, options) -> playing; options (optional): { volume, from }
--     sound: { rate, channels, count, read }: count samples for each channel,
--       rate of them a second, or without an end if count is nil. Channels:
--       1, 2, 6 (left, right, center, low, back left, back right) or 8 (and
--       left, right). read(from, count) -> bind.memory's Floats with these
--       samples, those of one moment beside each other, from -1 to 1; nil if
--       they aren't ready, and then it is asked again. Asked at any place,
--       since playing can begin anew somewhere. What it gives is copied.
--     volume: from 0 to 1, which multiplies the samples. from: where to begin
--   output:set_master(volume): from 0 to 1, which multiplies everything that it plays, also what plays already
--   output:keep_ready(is_wanted): whether it is connected all the time, and not only from the first sound on
--   output:find_wait_ms(): what the last short sound took until it was heard, by the server's answers; nil before. PipeWire's
--     counts what it took as heard, so it can be some 20 ms more there
--   ready(samples, rate, channels) -> a sound of all these Floats
--   output.problem: why nothing is heard at the moment, or nil
--   output:close(): ends all
--   playing:heard() -> the place in the sound that is heard now, in samples
--     (with fractions). It only goes back when the server got stuck or began
--     anew
--   playing:set_volume(volume): of what the server doesn't have yet, which is
--     at most 200 ms later; a sound of up to a second is with the server at once,
--     and stays as it was started
--   playing:stop()
--   playing.has_playback_ended; playing.problem: why it isn't heard though there's a
--     server, or nil
--
-- Without a server or a speaker, time goes on at once just the same, and nothing is heard. When
-- there's one again, it is heard from the place where it is by then.
--
-- Each sound is one of the server's streams. So the server mixes, converts the
-- rate, and ends one at once. Its volume stays the user's: PulseAudio
-- remembers what it is set to, for the next stream of the same program
-- (module-stream-restore.c), so ours is in the samples.
local libc = require("c.libc")
local memories = require("bind.memory")
local pulse = require("audio_io.pulse_protocol")
local sockets = require("linux.sockets")
local sound_outputs = require("audio_io.sound_output")

local floor, min, max = math.floor, math.min, math.max

--: local Floats = memories.Floats
--: local Sound = sound_outputs.Sound
--: local Wanted = sound_outputs.PlaybackOptions
--: Options = { connect = Function({}, { Optional(sockets.Socket), Optional(String) }), key = Function({}, { Optional(String) }), watch = Function({ libc.Descriptor, Optional(Function({}, {})), Optional(String) }, {}), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), memory = memories.Memory, log = Function({ String }, {}), name = String, id = String }

-- What the server has of a long sound, and of a short one, which it has as a
-- whole so that no pause of this program can make a gap in it (ms).
local AHEAD, SOON = 200, 50
-- The longest and largest short sound (seconds, bytes).
local SHORT, SMALL = 1, 1048576
-- How long a sound waits for a server before it goes on without being heard,
-- how often a missing server is looked for, and after which time a server
-- that doesn't answer counts as gone (ms).
local PATIENCE, AGAIN, GONE = 1000, 1000, 5000
-- How often there's something to do while a sound plays, and while one isn't
-- ready (ms).
local STEP, STARVED = 100, 10
-- How long the silence is by which a server shows how long a sound would take (seconds).
local TRY = 0.2
-- For how long a short sound is watched, to find out when it began (ms). The server is asked each STARVED ms, as some of its answers are wrong.
local TIMED = 150
-- What the server says it has taken was partly not heard yet: PipeWire takes up
-- to 43 ms at once and counts them at once (pulse-server.c, do_process_done). So
-- the smallest of its answers are right, and this side's clock follows those
-- quickly and the others slowly (shares of the difference), unless they are
-- further apart than FAR; answers that took longer than SLOW say little (ms).
local FAR, SLOW, BACK, FORTH = 100, 20, 0.5, 0.02

-- src/pulse/channelmap.h, pa_channel_position
local PLACES = { { 0 }, { 1, 2 }, [6] = { 1, 2, 3, 7, 5, 6 }, [8] = { 1, 2, 3, 7, 5, 6, 10, 11 } }
--: is(PLACES, Map(Number, List(Number)))

local COMMANDS = pulse.COMMANDS

local M = {}

local function ready(samples, rate, channels)
	--: is(samples, Floats)
	--: is(rate, Number); is(channels, Number)
	--: returns(Sound)
	return { rate = rate, channels = channels, count = floor(samples:size() / channels), read = function(from, count)
		return samples:subarray(from * channels, count * channels)
	end }
end

M.ready = ready

local Playing = {}
Playing.__index = Playing

local Output = {}
Output.__index = Output

-- What both servers call the speaker that they invent when there's none (module-always-sink.c, DEFAULT_SINK_NAME;
-- module-fallback-sink.c). PulseAudio's has two seconds of silence before each new sound, so its clock says little.
local DUMMY = "auto_null"

-- Time ----------------------------------------------------------------------

-- Where the sound is by this side's clock, which stands while `since` is nil.
local function position(self)
	--: is(self, Playing)
	--: returns(Number)
	local at, since = self.at, self.since
	if since then at = at + (self.output.opts.now_ms() - since) * self.sound.rate / 1000 end
	return min(at, self.sound.count or at)
end

local function ask_place(self)
	--: is(self, Playing)
	--: returns()
	local output, stream = self.output, self.stream
	local conn = output.conn
	if not conn or not stream or self.asked_at or self.is_on_dummy then return end
	local rate, now_ms = self.sound.rate, output.opts.now_ms
	local asked = now_ms()
	self.asked_at = asked
	conn:ask(COMMANDS.latency, pulse.number(stream) .. pulse.NO_TIME, function(answer)
		--: is(answer, Optional(pulse.Reader))
		if self.stream ~= stream or output.conn ~= conn then return end
		self.asked_at = nil
		if not answer or self.is_on_dummy then return end
		local now = now_ms()
		if self.since and now - asked > SLOW then return end
		self.placed_at = now
		local delay = answer:long("U")
		answer:long("U")
		local plays = answer:flag()
		answer:time()
		answer:time()
		answer:long("r")
		local taken = answer:long("r")
		local at = self.base + taken / self.frame - delay * rate / 1e6
		at = min(at + (plays and (now - asked) / 2 * rate / 1000 or 0), self.sent)
		local timed_at = self.timed_at
		if timed_at and plays and at > self.base and at < self.sent then
			-- The smallest of the answers are right.
			self.wait_ms = max(self.wait_ms, now - (at - self.base) * 1000 / rate - timed_at)
			output.wait_ms = self.wait_ms
		end
		local own = position(self)
		if not plays then
			self.at, self.since = at, nil
		elseif not self.since or math.abs(at - own) > FAR * rate / 1000 then
			self.at, self.since, self.highest = at, now, at
		else
			self.at, self.since = own + (at - own) * (at < own and BACK or FORTH), now
		end
	end)
end

function Playing:get_position_samples()
	local placed = self.placed_at
	if self.stream and (not placed or self.output.opts.now_ms() - placed > STEP) then ask_place(self) end
	self.highest = max(self.highest, position(self))
	return max(self.highest, self.base)
end

-- Has output's step run at that time or earlier.
local function run_at(output, time)
	--: is(output, Output)
	--: returns()
	local due = output.due_at
	if due and due <= time then return end
	output.due_at = time
	output.opts.schedule(output.step, time)
end

-- Samples -------------------------------------------------------------------

local function finish(self)
	--: is(self, Playing)
	--: returns()
	if self.has_playback_ended then return end
	local output, stream = self.output, self.stream
	self.has_playback_ended = true
	self.at, self.since = max(position(self), self.base), nil
	output.playing[self] = nil
	local conn = output.conn
	if conn and stream then
		output.streams[stream] = nil
		conn:ask(COMMANDS.delete, pulse.number(stream), function() end)
	end
	self.stream = nil
end

-- What goes to the server: louder than possible is as loud as possible, and
-- what isn't a number is silence.
local function prepared(self, from, count)
	--: is(self, Playing)
	--: is(from, Number); is(count, Number)
	--: returns(Optional(memories.View))
	local samples = self.sound.read(from, count)
	if not samples then return nil end
	local size, volume = count * self.sound.channels, self.volume * self.output.master
	local out = self.output.opts.memory.Floats(size)
	for i = 0, size - 1 do
		local v = samples:get(i)
		if v > 1 then v = 1 elseif v < -1 then v = -1 elseif v ~= v then v = 0 end
		out:set(i, v * volume)
	end
	return out:bytes():view(0, size * 4)
end

-- Sends what the server has asked for.
local function feed(self)
	--: is(self, Playing)
	--: returns()
	local output, stream = self.output, self.stream
	local conn, count = output.conn, self.sound.count
	self.is_starved = false
	if not conn or not stream or self.is_ending or self.is_on_dummy then return end
	while not (count and self.sent >= count) do
		local n = min(self.wanted, floor(pulse.BLOCK / self.frame), count and count - self.sent or self.wanted)
		if n <= 0 then return end
		local worked, samples = pcall(function() return prepared(self, self.sent, n) end)
		if not worked then
			self.problem = samples
			output.opts.log("a sound can't be read: " .. samples)
			return finish(self)
		end
		if not samples then
			self.is_starved = true
			run_at(output, output.opts.now_ms() + STARVED)
			return
		end
		conn:send(stream, samples)
		if self.stream ~= stream then return end
		self.sent, self.wanted = self.sent + n, self.wanted - n
	end
	self.is_ending = true
	-- Answered when all of it was heard.
	conn:ask(COMMANDS.drain, pulse.number(stream), function()
		if self.stream ~= stream or output.conn ~= conn then return end
		self.at, self.since = self.sent, nil
		finish(self)
	end)
end

-- Streams -------------------------------------------------------------------

-- On the dummy, time goes on as without a server.
local function on_speaker(self, name)
	--: is(self, Playing)
	--: is(name, Optional(String))
	--: returns()
	self.is_on_dummy = name == DUMMY
	if not self.is_on_dummy then return end
	self.since = self.since or self.output.opts.now_ms()
	self.problem = "there's no audio output device"
end

-- Has the server show how long a sound would take, by one that nobody hears.
local function try(output)
	--: is(output, Output)
	--: returns()
	local silence = output.opts.memory.Floats(floor(48000 * TRY))
	output:play(ready(silence, 48000, 1))
end

local function start(self)
	--: is(self, Playing)
	--: returns()
	local output, sound, frame = self.output, self.sound, self.frame
	local conn = output.conn
	if not conn or not conn.is_in or self.refused or self.started_on == conn then return end
	self.started_on = conn
	output.last_group = output.last_group + 1
	local none = pulse.flag(false)
	conn:ask(COMMANDS.create, table.concat({
		pulse.format(sound.rate, sound.channels), pulse.encode_channel_map(PLACES[sound.channels] or {}),
		pulse.number(pulse.ANY), pulse.text(nil), -- which speaker: the user's choice
		pulse.number(pulse.ANY), none, -- the most that the server keeps; not paused
		pulse.number(floor((self.is_short and SOON or AHEAD) * sound.rate / 1000) * frame),
		-- What it has to have to begin: of a long sound all of that but one request.
		pulse.number(self.is_short and frame or pulse.ANY), pulse.number(pulse.ANY),
		pulse.number(output.last_group), pulse.volume(sound.channels), -- those with the same number would begin together
		none:rep(7), none, pulse.flag(true), -- the delay is all of it, up to the speaker
		pulse.properties({ { key = "media.name", text = output.opts.name } }),
		none:rep(7), "B\0",
	}), function(answer, why)
		--: is(answer, Optional(pulse.Reader))
		if output.conn ~= conn then return end
		if not answer then
			self.refused, self.since = true, self.since or output.opts.now_ms()
			self.problem = "the sound server refuses it: " .. (why or "")
			return
		end
		self.problem, output.is_stuck = nil, false
		local stream = answer:number()
		answer:number()
		if self.has_playback_ended then return conn:ask(COMMANDS.delete, pulse.number(stream), function() end) end
		local at = max(self.base, floor(position(self)))
		self.stream, self.base, self.sent, self.asked_at, self.placed_at = stream, at, at, nil, nil
		local wanted = answer:number()
		self.wanted = self.is_short and pulse.ANY or min(floor(wanted / frame), sound.rate)
		self.is_ending = false
		output.streams[stream] = self
		for _ = 1, 4 do answer:number() end -- what of all that was asked for it does
		answer:format()
		answer:places()
		answer:number()
		on_speaker(self, answer:text())
		feed(self)
	end)
end

local function moved(self, speaker)
	--: is(self, Playing)
	--: is(speaker, Optional(String))
	--: returns()
	local output, stream, was_on_dummy = self.output, self.stream, self.is_on_dummy
	on_speaker(self, speaker)
	local conn = output.conn
	if not was_on_dummy or self.is_on_dummy or not conn or not stream then return end
	-- The dummy got nothing, so the speaker gets a new stream, from where the sound is by now.
	output.streams[stream] = nil
	conn:ask(COMMANDS.delete, pulse.number(stream), function() end)
	self.stream, self.started_on, self.waits_until = nil, nil, output.opts.now_ms() + PATIENCE
	start(self)
end

local function told(output, command, reader)
	--: is(output, Output)
	--: is(reader, pulse.Reader)
	--: returns()
	if command ~= COMMANDS.request and command ~= COMMANDS.started and command ~= COMMANDS.moved and command ~= COMMANDS.killed then return end
	local stream = reader:number()
	local playing = output.streams[stream]
	if not playing then return end
	if command == COMMANDS.request then
		-- Never more than a second, whatever it says.
		playing.wanted = min(playing.wanted + floor(reader:number() / playing.frame), max(playing.wanted, playing.sound.rate))
		feed(playing)
	elseif command == COMMANDS.started then
		ask_place(playing)
	elseif command == COMMANDS.moved then
		reader:number()
		moved(playing, reader:text())
	else
		output.streams[stream] = nil
		playing.stream, playing.refused, playing.problem = nil, true, "the sound server ended it"
	end
end

local function trouble(output, why)
	--: is(output, Output)
	--: is(why, String)
	--: returns()
	if output.problem ~= why then output.opts.log("no sound: " .. why) end
	output.problem = why
end

local function lost(output, why)
	--: is(output, Output)
	--: is(why, String)
	--: returns()
	output.conn, output.streams, output.asked_at, output.is_stuck = nil, {}, nil, false
	trouble(output, why)
	local now = output.opts.now_ms()
	output.wait_ms = nil
	if output.is_kept_ready then run_at(output, now + AGAIN) end
	for playing in pairs(output.playing) do
		playing.stream, playing.is_starved, playing.waits_until = nil, false, now + PATIENCE
	end
end

local function connect(output)
	--: is(output, Output)
	--: returns()
	local opts = output.opts
	output.tried_at = opts.now_ms()
	local socket, why = opts.connect()
	if not socket then return trouble(output, why or "there's no sound server") end
	local conn = pulse.connection({
		socket = socket, watch = opts.watch, memory = opts.memory, key = opts.key(), name = opts.name, id = opts.id,
		on_server_message = function(command, reader) told(output, command, reader) end,
		on_authenticated = function()
			output.problem = nil
			if output.is_kept_ready and not next(output.playing) then return try(output) end
			for playing in pairs(output.playing) do start(playing) end
		end,
		on_disconnected = function(reason) lost(output, reason) end,
	})
	if not conn.dead then output.conn = conn end
end

-- What has to be done by time and not because the server says something.
local function step(output)
	--: is(output, Output)
	--: returns()
	local now, conn = output.opts.now_ms(), output.conn
	output.due_at = nil
	if not next(output.playing) and (conn and conn.is_in or not conn and not output.is_kept_ready) then return end
	if not conn then
		if now - output.tried_at >= AGAIN then connect(output) end
	elseif now - (output.asked_at or conn.is_in and now or output.tried_at) > GONE then
		conn:close()
		lost(output, "the sound server doesn't answer")
	elseif conn.is_in and not output.asked_at and now - output.answered_at >= AGAIN then
		-- Whatever it is, as long as it answers.
		output.asked_at = now
		conn:ask(COMMANDS.info, "", function() output.asked_at, output.answered_at = nil, output.opts.now_ms() end)
	end
	local all, starved, timing = {}, false, false
	--: is(all, List(Playing))
	for playing in pairs(output.playing) do all[#all + 1] = playing end
	for _, playing in ipairs(all) do
		if playing.stream and not playing.is_on_dummy then
			local placed, timed_at = playing.placed_at, playing.timed_at
			local is_timed = timed_at ~= nil and now - timed_at < TIMED
			timing = timing or is_timed
			if is_timed or not (playing.since and placed and now - placed < AGAIN) then ask_place(playing) end
			if playing.is_starved then feed(playing) end
			starved = starved or playing.is_starved
		else
			if not playing.since and (playing.refused or now >= playing.waits_until) then playing.since = now end
			-- PipeWire doesn't as long as nothing decides which speaker it goes to, which is WirePlumber's part.
			if conn and not playing.stream and playing.started_on == conn and not playing.refused and now >= playing.waits_until then
				playing.problem, output.is_stuck = "the sound server hasn't started playback", true
			end
			local count = playing.sound.count
			if count and position(playing) >= count then finish(playing) end
		end
	end
	run_at(output, now + ((starved or timing) and STARVED or STEP))
end

-- For the program -----------------------------------------------------------

local function checked_volume(volume)
	--: is(volume, Number)
	--: returns(Number)
	if not (volume >= 0 and volume <= 1) then error("a volume is from 0 to 1, not " .. volume) end
	return volume
end

function Playing:set_volume(volume) self.volume = checked_volume(volume) end

function Playing:stop() finish(self) end

function Output:play(sound, options)
	--: is(sound, Sound)
	--: is(options, Optional(Wanted))
	--: returns(Playing)
	local rate, channels, count = sound.rate, sound.channels, sound.count
	if not PLACES[channels] then error("a sound has 1, 2, 6 or 8 channels, not " .. channels) end
	if not (rate >= 1 and rate <= 384000 and rate % 1 == 0) then error("a sound can't have " .. rate .. " samples a second") end
	local from = options and options.start_sample or 0
	if from < 0 or from % 1 ~= 0 then error("a sound can't begin at sample " .. from) end
	local now, frame = self.opts.now_ms(), 4 * channels
	local playing = setmetatable({
		output = self, sound = sound, frame = frame, volume = checked_volume(options and options.volume or 1),
		is_short = count ~= nil and count <= SHORT * rate and count * frame <= SMALL,
		-- Where it is: at `at` when the clock was `since`, and what heard() said last.
		at = from, since = nil, highest = from, waits_until = now + PATIENCE,
		-- The server's: its stream began with sample base, has all up to sent and
		-- wants so many more. asked_at: when it was asked for the place, as long as
		-- there's no answer; placed_at: when it said it last.
		stream = nil, started_on = nil, base = from, sent = from, wanted = 0, asked_at = nil, placed_at = nil,
		-- is_on_dummy: the server has no speaker, and nothing is sent.
		-- timed_at: when it was asked for, if it is to show how long a short one takes; wait_ms: how long it took by the answers until now
		timed_at = nil, wait_ms = 0,
		is_on_dummy = false, is_starved = false, is_ending = false, refused = false, has_playback_ended = false, problem = nil,
	}, Playing)
	self.playing[playing] = true
	if not self.conn and now - self.tried_at >= AGAIN then connect(self) end
	local conn = self.conn
	if playing.is_short and conn and conn.is_in then playing.timed_at = now end
	-- Nobody to wait for: there's no server, or one that hasn't answered, or begun with the last sound, for as long as any would wait.
	if not conn or self.is_stuck or not conn.is_in and now - self.tried_at >= PATIENCE then playing.since = now end
	start(playing)
	run_at(self, now + (playing.timed_at and STARVED or STEP))
	return playing
end

function Output:set_master(volume) self.master = checked_volume(volume) end

function Output:keep_ready(is_wanted)
	--: is(is_wanted, Boolean)
	--: returns()
	self.is_kept_ready = is_wanted
	run_at(self, self.opts.now_ms())
end

function Output:find_wait_ms() return self.wait_ms end

function Output:close()
	for playing in pairs(self.playing) do playing.has_playback_ended = true end
	self.playing, self.streams = {}, {}
	self.opts.schedule(self.step, nil)
	self.due_at = nil
	if self.conn then self.conn:close() end
	self.conn = nil
end

--: extends(Playing, sound_outputs.Playing)
--: extends(Output, sound_outputs.SoundOutput)

function M.output(opts)
	--: is(opts, Options)
	--: returns(Output)
	local playing, streams = {}, {}
	--: is(playing, Map(Playing, Boolean))
	--: is(streams, Map(Number, Playing))
	-- tried_at: when it was connected last. asked_at: when the server was asked for a sign of life, as long as there's none;
	-- answered_at: when it gave one last. is_stuck: it answers, but hasn't begun with a sound for longer than any waits. due_at: when step runs next, if it does. step: this very function names it for wake.
	local self = setmetatable({ opts = opts, playing = playing, streams = streams, conn = nil, problem = nil, master = 1, tried_at = -AGAIN, answered_at = 0,
		asked_at = nil, is_stuck = false, is_kept_ready = false, wait_ms = nil, due_at = nil, last_group = 0,
		step = function() end }, Output)
	function self.step() step(self) end
	return self
end

return M
