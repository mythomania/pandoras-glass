-- mixed_output(options) -> a audio_io.sound_output.SoundOutput over something that only takes one stream of samples: adds up what plays, and converts each sound to the line's rate and channels.
--   options: lines: a audio_io.sound_line.SoundLines for playing; tools; memory: bind.memory; log(message); channels: 1 or 2; delay_ms: how much is on its way. More of it bears longer pauses of
--   this program, and makes a sound begin later: 100 is without gaps in pauses of 36 ms (docs/media.md, "Sound output"). A sound that begins while others play
--   is heard after so much, so more than 50 is too late for one that answers a key while there is music
--
-- While nothing plays, nothing is on its way, so that the next sound is heard at once. The line is opened for the first sound and closed a while after the last, unless it is to be kept ready, as others
-- can't use the device in between if it is this program's alone. If it can't be opened or is lost, it's
-- tried again once a second.
local memories = require("bind.memory")
local results = require("results")
local sound_lines = require("audio_io.sound_line")
local sound_outputs = require("audio_io.sound_output")

local floor, min, max = math.floor, math.min, math.max

--: local Floats = memories.Floats
-- From `frame` of the line on, the sound is heard from its sample `at` on, up to `ends`, where it wasn't ready.
--: Piece = { frame = Number, at = Number, ends = Optional(Number) }
--: Timing = { frame = Number, at_ms = Number, before_ms = Number }
--: Left = { samples = Floats, count = Number }
--: Options = { lines = sound_lines.SoundLines, event_loop = results.EventLoop, memory = memories.Memory, log = Function({ String }, {}), channels = Number, delay_ms = Number }

local AGAIN_MS, STEP_MS, STARVED_MS, IDLE_MS = 1000, 50, 10, 2000
-- How long a sound waits for the first line before time goes on without it.
local PATIENCE_MS = 1000
-- Samples on each side of a place that count for what is there, and places between two samples that the weights are known for.
local REACH, BETWEEN = 16, 256
-- How loud each channel is on the left and on the right (ITU-R BS.775-3, table 2, without the low one).
local HALF = math.sqrt(0.5)
local MIXES = { { { HALF, HALF } }, { { 1, 0 }, { 0, 1 } }, [6] = { { 1, 0 }, { 0, 1 }, { HALF, HALF }, { 0, 0 }, { HALF, 0 }, { 0, HALF } },
	[8] = { { 1, 0 }, { 0, 1 }, { HALF, HALF }, { 0, 0 }, { HALF, 0 }, { 0, HALF }, { HALF, 0 }, { 0, HALF } } }
--: is(MIXES, Map(Number, List(List(Number))))

-- The weights of the samples around a place: a low pass (a sinc in a Blackman window) that leaves out what the slower of both rates can't have.
local function weights_for(memory, ratio)
	--: is(memory, memories.Memory)
	--: is(ratio, Number)
	--: returns(Floats)
	local cutoff, all = min(1, 1 / ratio), memory.Floats((BETWEEN + 1) * REACH * 2)
	for step = 0, BETWEEN do
		local sum = 0
		for i = 0, 2 * REACH - 1 do
			local x = i - REACH + 1 - step / BETWEEN
			local angle = math.pi * x * cutoff
			local weight = (angle == 0 and 1 or math.sin(angle) / angle) * (0.42 + 0.5 * math.cos(math.pi * x / REACH) + 0.08 * math.cos(2 * math.pi * x / REACH))
			if math.abs(x) >= REACH then weight = 0 end
			all:set(step * REACH * 2 + i, weight)
			sum = sum + weight
		end
		for i = 0, 2 * REACH - 1 do all:set(step * REACH * 2 + i, all:get(step * REACH * 2 + i) / sum) end
	end
	return all
end

local Playing = {}
Playing.__index = Playing

local Output = {}
Output.__index = Output

-- The frame of the line that comes out now.
local function frame_heard(output, line)
	--: is(output, Output)
	--: is(line, sound_lines.Line)
	--: returns(Number)
	return output.written - (output.left and output.left.count or 0) - line.find_delay_samples()
end

-- Where the sound is that comes out now: by the line, or by the clock while there is none.
local function position(self)
	--: is(self, Playing)
	--: returns(Number)
	if self.has_playback_ended then return self.highest end
	local output = self.output
	local line, at = output.line, self.at
	if line and self.is_on_line then
		local now = frame_heard(output, line)
		-- The last one that began.
		for _, piece in ipairs(self.pieces) do
			if piece.frame <= now then
				at = piece.at + (now - piece.frame) * self.sound.rate / line.samples_per_second
				at = min(at, piece.ends or at)
			end
		end
	else
		local since = self.since
		if since then at = at + (output.options.event_loop.now_ms() - since) * self.sound.rate / 1000 end
	end
	at = max(at, self.highest)
	local count = self.sound.count
	self.highest = count and min(at, max(count, self.from)) or at
	return self.highest
end

-- How loud a channel of a sound is on one of the line's.
local function share_of(channels, channel, to_channels, to)
	--: is(channels, Number); is(channel, Number); is(to_channels, Number); is(to, Number)
	--: returns(Number)
	if channels == 1 then return 1 end
	local both = (MIXES[channels] or {})[channel] or { 0, 0 }
	return to_channels == 1 and ((both[1] or 0) + (both[2] or 0)) / 2 or both[to] or 0
end

local function finish(self)
	--: is(self, Playing)
	--: returns()
	if self.has_playback_ended then return end
	position(self)
	self.has_playback_ended = true
	self.output.playing[self] = nil
	if not next(self.output.playing) then self.output.idle_since = self.output.options.event_loop.now_ms() end
end

-- The samples of the sound from `from` on, as many as wanted, in the memory `kept`, whose first is sample kept_from; false if they aren't ready. A sound is asked for each of them once, and in order.
local function keep(self, from, wanted)
	--: is(self, Playing)
	--: is(from, Number)
	--: is(wanted, Number)
	--: returns(Boolean)
	local channels, count = self.sound.channels, self.sound.count
	local last = from + wanted
	local has = self.kept_from + self.kept_count
	if last <= has then return true end
	local memory = self.output.options.memory
	local first = max(from, self.kept_from)
	local left = max(0, has - first)
	local all = memory.Floats((last - first) * channels)
	if left > 0 then all:copy(0, self.kept, (first - self.kept_from) * channels, left * channels) end
	local at = max(has, first)
	local ends = count and min(last, count) or last
	if ends > at then
		local samples = self.sound.read(at, ends - at)
		if not samples then return false end
		all:copy((at - first) * channels, samples, 0, (ends - at) * channels)
	end
	self.kept, self.kept_from, self.kept_count = all, first, last - first
	return true
end

-- Adds `frames` frames of the sound to what goes out; false if it has none ready.
local function add(self, out, frames, rate)
	--: is(self, Playing)
	--: is(out, Floats)
	--: is(frames, Number)
	--: is(rate, Number)
	--: returns(Boolean)
	local sound, to_channels = self.sound, self.output.options.channels
	local ratio, channels, volume = sound.rate / rate, sound.channels, self.volume * self.output.master
	local first = floor(self.next)
	if ratio == 1 and self.next == first then
		if not keep(self, first, frames) then return false end
		local kept, offset = self.kept, (first - self.kept_from) * channels
		for channel = 1, channels do
			for to = 1, to_channels do
				local share = share_of(channels, channel, to_channels, to) * volume
				if share ~= 0 then
					for i = 0, frames - 1 do
						local place = i * to_channels + to - 1
						local value = kept:get(offset + i * channels + channel - 1)
						if value == value then out:set(place, out:get(place) + value * share) end
					end
				end
			end
		end
	else
		local weights = self.weights
		if not weights then
			weights = weights_for(self.output.options.memory, ratio)
			self.weights = weights
		end
		local from = max(0, first - REACH + 1)
		if not keep(self, from, floor(self.next + frames * ratio) + REACH + 1 - from) then return false end
		local kept, kept_from = self.kept, self.kept_from
		for channel = 1, channels do
			for to = 1, to_channels do
				local share = share_of(channels, channel, to_channels, to) * volume
				if share ~= 0 then
					for i = 0, frames - 1 do
						local at = self.next + i * ratio
						local whole = floor(at)
						local row, sum = floor((at - whole) * BETWEEN + 0.5) * REACH * 2, 0
						local start = whole - REACH + 1 - kept_from
						for k = max(0, -start), REACH * 2 - 1 do sum = sum + kept:get((start + k) * channels + channel - 1) * weights:get(row + k) end
						local place = i * to_channels + to - 1
						if sum == sum then out:set(place, out:get(place) + sum * share) end
					end
				end
			end
		end
	end
	self.next = self.next + frames * ratio
	return true
end

local step

local function run_at(output, time)
	--: is(output, Output)
	--: is(time, Number)
	--: returns()
	local due = output.due_at
	if due and due <= time then return end
	output.due_at = time
	output.options.event_loop.schedule(output.step, time)
end

local function on_its_way_ms(output, line)
	--: is(output, Output)
	--: is(line, sound_lines.Line)
	--: returns(Number)
	return ((output.left and output.left.count or 0) + line.find_delay_samples()) * 1000 / line.samples_per_second
end

-- What is written next is heard after what is on its way, and what the line needs besides: this finds out how much that is.
local function time_next(output, line)
	--: is(output, Output)
	--: is(line, sound_lines.Line)
	--: returns()
	local timing = { frame = output.written, at_ms = output.options.event_loop.now_ms(), before_ms = on_its_way_ms(output, line) } --: is(timing, Timing)
	output.timing = timing
end

-- Has a sound begin on the line, from where it is by now.
local function join(self)
	--: is(self, Playing)
	--: returns()
	local at = floor(position(self))
	self.at, self.next, self.since, self.is_on_line, self.is_waiting, self.ends_at = at, at, nil, true, false, nil
	local piece = { frame = self.output.written, at = at, ends = nil } --: is(piece, Piece)
	self.pieces = { piece }
	self.kept_from, self.kept_count = max(0, floor(at) - REACH), 0
end

local function send(output)
	--: is(output, Output)
	--: returns()
	local line = output.line
	local write = line and line.write
	if not line or not write then return end
	local channels = output.options.channels
	-- What the line didn't take the last time comes first.
	local left = output.left
	if left then
		local taken = write(left.samples, left.count)
		output.room = output.room - taken
		if taken < left.count then
			local rest = { samples = left.samples:subarray(taken * channels, (left.count - taken) * channels), count = left.count - taken } --: is(rest, Left)
			output.left = rest
			return
		end
		output.left = nil
	end
	while output.line == line and output.room > 0 do
		local has_more = output.is_trying
		for playing in pairs(output.playing) do has_more = has_more or playing.is_on_line and not playing.ends_at end
		if not has_more then
			local rest = line.mark_samples_complete
			if rest and not output.is_resting then rest() end
			output.is_resting = true
			return
		end
		output.is_resting, output.is_trying = false, false
		-- In pieces, so that a sound that isn't ready is silent for a short time only.
		local frames = min(output.room, floor(line.samples_per_second / 100))
		local out, all = output.options.memory.Floats(frames * channels), {}
		--: is(all, List(Playing))
		for playing in pairs(output.playing) do all[#all + 1] = playing end
		for _, playing in ipairs(all) do
			if playing.is_on_line and not playing.ends_at and not playing.has_playback_ended then
				local worked, is_ready = pcall(function() return add(playing, out, frames, line.samples_per_second) end)
				if not worked then
					playing.problem = is_ready
					output.options.log("a sound can't be read: " .. is_ready)
					finish(playing)
				elseif not is_ready then
					-- Where it goes on later than it would have.
					local piece = playing.pieces[#playing.pieces]
					if piece and not piece.ends then piece.ends = playing.next end
					playing.is_waiting = true
				else
					if playing.is_waiting then
						playing.is_waiting = false
						local piece = { frame = output.written, at = playing.next - frames * playing.sound.rate / line.samples_per_second, ends = nil } --: is(piece, Piece)
						playing.pieces[#playing.pieces + 1] = piece
						-- Those before the last two were heard long ago.
						if #playing.pieces > 64 then table.remove(playing.pieces, 1) end
					end
					local count = playing.sound.count
					if count and playing.next >= count then playing.ends_at = output.written + frames end
				end
			end
		end
		for i = 0, frames * channels - 1 do
			local value = out:get(i)
			if value > 1 then out:set(i, 1) elseif value < -1 then out:set(i, -1) end
		end
		local taken = write(out, frames)
		output.written, output.room = output.written + frames, output.room - taken
		if taken < frames then
			local rest = { samples = out:subarray(taken * channels, (frames - taken) * channels), count = frames - taken } --: is(rest, Left)
			output.left = rest
			return
		end
	end
end

local function lost(output, why)
	--: is(output, Output)
	--: is(why, String)
	--: returns()
	local now = output.options.event_loop.now_ms()
	for playing in pairs(output.playing) do
		playing.at = position(playing)
		playing.is_on_line, playing.since = false, now
	end
	output.line, output.left, output.room, output.timing = nil, nil, 0, nil
	if output.is_kept_ready then run_at(output, now + AGAIN_MS) end
	if output.problem ~= why then output.options.log("no sound: " .. why) end
	output.problem = why
end

local function open(output)
	--: is(output, Output)
	--: returns()
	local tools = output.options.event_loop
	if output.opening or output.is_closed then return end
	output.tried_at = tools.now_ms()
	local wanted = { channels = output.options.channels, delay_ms = output.options.delay_ms } --: is(wanted, sound_lines.SoundLineOptions)
	output.opening = output.options.lines.open(wanted, function(result)
		--: is(result, results.Result(sound_lines.Line))
		output.opening = nil
		if result.discriminator ~= "done" then
			if not output.is_closed then lost(output, results.error_message_from_result(result)) end
			return
		end
		local line = result.value
		if output.is_closed then return line.close() end
		output.line, output.problem, output.written, output.room, output.left, output.is_resting = line, nil, 0, 0, nil, false
		-- Without a sound a little silence shows how long one would take.
		output.is_trying = not next(output.playing)
		time_next(output, line)
		for playing in pairs(output.playing) do join(playing) end
		output.following = line.follow({ on_started = function() end, on_interrupted = function(why)
			if output.line ~= line then return end
			lost(output, why)
			line.close()
		end, on_event = function(happening)
			if output.line ~= line then return end
			if happening.discriminator == "room" then
				local timing = output.timing
				if timing and output.written > timing.frame then
					output.start_ms = max(tools.now_ms() - timing.at_ms + (timing.frame - frame_heard(output, line)) * 1000 / line.samples_per_second - timing.before_ms, 0)
					output.timing = nil
				end
				output.room = happening.samples
				send(output)
			elseif happening.discriminator == "missed" then output.options.log("sound had a gap: this program was too slow")
			else output.options.log("a line for playing told what was recorded") end
		end })
	end)
end

step = function(output)
	--: is(output, Output)
	--: returns()
	output.due_at = nil
	local tools, all, is_waiting = output.options.event_loop, {}, false
	--: is(all, List(Playing))
	local now, line = tools.now_ms(), output.line
	for playing in pairs(output.playing) do all[#all + 1] = playing end
	if not all[1] then
		if output.is_kept_ready then
			if line or output.opening then return end
			if now - output.tried_at < AGAIN_MS then return run_at(output, output.tried_at + AGAIN_MS) end
			return open(output)
		end
		if not line then return end
		if now - output.idle_since < IDLE_MS then return run_at(output, output.idle_since + IDLE_MS) end
		output.line, output.left, output.room = nil, nil, 0
		local following = output.following
		if following then following.cancel() end
		return line.close()
	end
	if not line and now - output.tried_at >= AGAIN_MS then open(output) end
	for _, playing in ipairs(all) do
		if playing.is_on_line and output.line then
			local heard = frame_heard(output, output.line)
			if playing.ends_at and heard >= playing.ends_at then
				playing.highest = max(playing.highest, playing.sound.count or 0)
				finish(playing)
			end
			is_waiting = is_waiting or playing.is_waiting
		else
			if not playing.since and now - playing.began_at >= PATIENCE_MS then playing.since = now end
			local count = playing.sound.count
			if count and position(playing) >= count then finish(playing) end
		end
	end
	run_at(output, now + (is_waiting and STARVED_MS or STEP_MS))
end

function Playing:get_position_samples() return position(self) end

local function checked_volume(volume)
	--: is(volume, Number)
	--: returns(Number)
	if not (volume >= 0 and volume <= 1) then error("a volume is from 0 to 1, not " .. volume) end
	return volume
end

function Playing:set_volume(volume) self.volume = checked_volume(volume) end
function Playing:stop() finish(self) end

function Output:play(sound, options)
	--: is(sound, sound_outputs.Sound)
	--: is(options, Optional(sound_outputs.PlaybackOptions))
	--: returns(Playing)
	local rate, from, now = sound.rate, options and options.start_sample or 0, self.options.event_loop.now_ms()
	if not MIXES[sound.channels] then error("a sound has 1, 2, 6 or 8 channels, not " .. sound.channels) end
	if not (rate >= 1 and rate <= 384000 and rate % 1 == 0) then error("a sound can't have " .. rate .. " samples a second") end
	if from < 0 or from % 1 ~= 0 then error("a sound can't begin at sample " .. from) end
	local pieces = {} --: is(pieces, List(Piece))
	local playing = setmetatable({ output = self, sound = sound, volume = checked_volume(options and options.volume or 1), has_playback_ended = false, problem = nil, from = from,
		-- Where it was when `since` was, on the clock; the last that was told; what comes next for the line
		at = from, since = nil, highest = from, next = from, began_at = now, is_on_line = false, is_waiting = false, pieces = pieces, ends_at = nil,
		kept = self.options.memory.Floats(1), kept_from = from, kept_count = 0, weights = nil }, Playing)
	--: is(playing.since, Optional(Number)); is(playing.problem, Optional(String)); is(playing.ends_at, Optional(Number)); is(playing.weights, Optional(Floats))
	self.playing[playing] = true
	local line = self.line
	if line then
		if self.is_resting then time_next(self, line) end
		join(playing)
		-- While it rests nobody says again that there's room.
		send(self)
	elseif self.problem and now - self.tried_at < AGAIN_MS then playing.since = now else open(self) end
	run_at(self, now + STEP_MS)
	return playing
end

function Output:set_master(volume) self.master = checked_volume(volume) end

function Output:keep_ready(is_wanted)
	--: is(is_wanted, Boolean)
	--: returns()
	self.is_kept_ready = is_wanted
	run_at(self, self.options.event_loop.now_ms())
end

function Output:find_wait_ms()
	local line, start_ms = self.line, self.start_ms
	if not line or not start_ms or not line.knows_delay() then return nil end
	return on_its_way_ms(self, line) + start_ms
end

function Output:close()
	self.is_closed = true
	for playing in pairs(self.playing) do playing.has_playback_ended = true end
	self.playing = {}
	self.options.event_loop.schedule(self.step, nil)
	local opening, line, following = self.opening, self.line, self.following
	if opening then opening.cancel() end
	if following then following.cancel() end
	self.line = nil
	if line then line.close() end
end

--: extends(Playing, sound_outputs.Playing)
--: extends(Output, sound_outputs.SoundOutput)

return function(options)
	--: is(options, Options)
	local playing = {} --: is(playing, Map(Playing, Boolean))
	local self = setmetatable({ options = options, playing = playing, master = 1, line = nil, following = nil, opening = nil, problem = nil, tried_at = -AGAIN_MS, idle_since = 0, due_at = nil, is_closed = false,
		-- Frames given to the line since it was opened, and how many it can take now
		written = 0, room = 0, left = nil,
		-- is_resting: the line was told that this is all for now. is_trying: it gets a little silence. timing: when the frame was written of which it is to be found out when it's heard; before_ms: how
		-- much was before it. start_ms: what a line needs besides, as found out the last time
		is_kept_ready = false, is_resting = false, is_trying = false, timing = nil, start_ms = nil, step = function() end }, Output)
	--: is(self.line, Optional(sound_lines.Line)); is(self.following, Optional(results.Operation)); is(self.opening, Optional(results.Operation)); is(self.problem, Optional(String)); is(self.due_at, Optional(Number)); is(self.left, Optional(Left)); is(self.timing, Optional(Timing)); is(self.start_ms, Optional(Number))
	function self.step() step(self) end
	return self
end
