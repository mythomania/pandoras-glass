-- Plays a video. The sound that is heard is the clock, and the frames follow it ("Audio and video synchronization" in docs/media.md).
--
-- After ten seconds of pause, only the shown frame is kept and the processes of the video are stopped (OpenVideo:stop_idle_processes() in
-- video.video_reader). The player schedules an update when there is another frame or line to show, so a program that waits for events wakes
-- up in time.
--
-- Two players of the same OpenVideo would slow each other down, because it reads one thing after the other.
local video_reader = require("video.video_reader")
local memories = require("bind.memory")
local sound_output = require("audio_io.sound_output")
local create_time_stretcher = require("video.time_stretcher")

local floor, min, max, huge = math.floor, math.min, math.max, math.huge

-- The number of frames that are decoded ahead: at most this many, and at most this many bytes, but at least MIN_WAITING_FRAMES.
local MAX_WAITING_FRAMES, MAX_WAITING_FRAME_BYTES, MIN_WAITING_FRAMES = 8, 10 ^ 8, 2
-- How much sound is requested at once, how much is decoded ahead, and how much is kept after it was passed on (seconds). It's kept because
-- the sound server has it 200 ms before it's heard, and pausing goes back to what was heard.
local CHUNK_SECONDS, SOUND_AHEAD_SECONDS, KEPT_SOUND_SECONDS = 0.25, 1, 1
-- For how long a part of the video subtitles are requested at once, and how much has to be left when the next part is requested (seconds).
local SUBTITLE_READ_SECONDS, MIN_SUBTITLES_AHEAD_SECONDS = 30, 10
-- If a frame would be later than this, playback doesn't wait for it, but requests a frame further on (seconds).
local MAX_FRAME_DELAY_SECONDS = 0.1
-- The number of recent frame reads that the duration of the next one is estimated from.
local MEASURED_READS = 4
-- The number of recent steps from one drawn frame to the next that the next step is estimated from. The shortest one counts, because a
-- single step can have been late.
local MEASURED_DRAW_STEPS = 4
-- After MAX_FAILURES failures in a row, frames or sound are given up until the next seek. SUCCESSES_UNTIL_RESET successes clear the count.
-- The delay before a retry starts at FIRST_RETRY_MS and doubles each time, and each retry skips a longer part of the video.
local MAX_FAILURES, SUCCESSES_UNTIL_RESET, FIRST_RETRY_MS = 5, 20, 100
-- How long the position has to stay the same until scrubbing shows the exact frame, and the maximum time between two updates (ms).
local SCRUB_REST_MS, MAX_UPDATE_INTERVAL_MS = 150, 100
-- How long after pausing or after the end the player releases whatever it doesn't show (ms).
local SLEEP_DELAY_MS = 10000
-- The times of frames and of the clock are calculated in different ways, so they are compared with this tolerance (seconds).
local TIME_TOLERANCE_SECONDS = 1e-6
-- The maximum sample rate that audio_io.pulse_sound_output accepts.
local MAX_SAMPLES_PER_SECOND = 384000

--: VideoPlayerOptions = { memory = memories.Memory, sound_output = sound_output.SoundOutput, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }
--: is_data_type(VideoPlayerOptions)
-- All fields are optional. Without `sound_track_number`, the first sound track is played. `can_accept_planes` says whether frames may have
-- `planes` from now on. Without it, they never do.
--: PlayerOptions = { can_accept_planes = Optional(Function({}, { Boolean })), sound_track_number = Optional(Number), subtitle_track_number = Optional(Number), volume = Optional(Number), speed = Optional(Number), frame_size = Optional(video_reader.FrameSize), start_seconds = Optional(Number) }
--: is_data_type(PlayerOptions)
-- `interleaved_samples` is nil for silence.
--: SampleChunk = { first_sample = Number, sample_count = Number, interleaved_samples = Optional(memories.Floats) }

local Player = {}
Player.__index = Player

-- The clock -----------------------------------------------------------------

-- Returns the current position in the video.
local function get_position_seconds(self)
	--: is(self, Player)
	--: returns(Number)
	local position_seconds, playback, clock_start_ms = self.clock_seconds, self.playback, self.clock_start_ms
	if playback then
		position_seconds = position_seconds + playback:get_position_samples() / self.playback_samples_per_second * self.speed
	elseif clock_start_ms then
		position_seconds = position_seconds + (self.options.now_ms() - clock_start_ms) / 1000 * self.speed
	end
	return position_seconds
end

-- Stops the clock at the current position.
local function stop_clock(self)
	--: is(self, Player)
	--: returns()
	local position_seconds, playback = get_position_seconds(self), self.playback
	self.clock_seconds, self.playback, self.clock_start_ms = position_seconds, nil, nil
	if playback then playback:stop() end
end

local function is_clock_running(self)
	--: is(self, Player)
	--: returns(Boolean)
	return self.playback ~= nil or self.clock_start_ms ~= nil
end

-- Schedules an update after this delay, unless one is planned before that.
local function schedule_update(self, delay_ms)
	--: is(self, Player)
	--: is(delay_ms, Number)
	--: returns()
	local update_ms = self.options.now_ms() + max(delay_ms, 0)
	local planned_update_ms = self.update_ms
	if planned_update_ms and planned_update_ms <= update_ms then return end
	self.update_ms = update_ms
	self.options.schedule(self.update, update_ms)
end

-- Returns the delay before the next try (ms), or nil if there were too many failures.
local function register_failure(self, failure_count, error_message)
	--: is(self, Player)
	--: is(failure_count, Number)
	--: is(error_message, String)
	--: returns(Optional(Number))
	self.error_message = error_message
	return failure_count < MAX_FAILURES and FIRST_RETRY_MS * 2 ^ (failure_count - 1) or nil
end

-- Sound ---------------------------------------------------------------------

local request_sound, start_clock

-- Returns the samples of the sound track from `first_sample` on, or nil if they aren't there yet.
local function take_samples(self, first_sample, sample_count)
	--: is(self, Player)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: returns(Optional(memories.Floats))
	local sound_track, sample_chunks = self.video.sound_tracks[self.sound_track_number or 0], self.sample_chunks
	if not sound_track then return nil end
	local channels = sound_track.channels
	local samples_taken = self.options.memory.Floats(sample_count * channels)
	local oldest_kept_sample = first_sample - KEPT_SOUND_SECONDS * sound_track.samples_per_second * max(1, self.speed)
	while sample_chunks[1] and sample_chunks[1].first_sample + sample_chunks[1].sample_count < oldest_kept_sample do table.remove(sample_chunks, 1) end
	self.used_sample_count = max(self.used_sample_count, first_sample + sample_count)
	local taken_count = 0
	for _, chunk in ipairs(sample_chunks) do
		local chunk_position = first_sample + taken_count - chunk.first_sample
		if taken_count < sample_count and chunk_position >= 0 and chunk_position < chunk.sample_count then
			local copied_count, interleaved_samples = min(sample_count - taken_count, chunk.sample_count - chunk_position), chunk.interleaved_samples
			if interleaved_samples then
				for i = 0, copied_count * channels - 1 do samples_taken:set(taken_count * channels + i, interleaved_samples:get(chunk_position * channels + i)) end
			end
			taken_count = taken_count + copied_count
		end
	end
	request_sound(self)
	return taken_count == sample_count and samples_taken or nil
end

local function forget_sound(self)
	--: is(self, Player)
	--: returns()
	local sound_request = self.sound_request
	if sound_request then sound_request:cancel() end
	self.sound_request, self.sample_chunks, self.sound_failure_count, self.sound_success_count = nil, {}, 0, 0
end

-- Returns the position after the last sample that was read.
local function find_end_of_read_samples(self)
	--: is(self, Player)
	--: returns(Number)
	local last_chunk = self.sample_chunks[#self.sample_chunks]
	return last_chunk and last_chunk.first_sample + last_chunk.sample_count or self.used_sample_count
end

function request_sound(self)
	--: is(self, Player)
	local track_number = self.sound_track_number
	local sound_track = track_number and self.video.sound_tracks[track_number]
	if not track_number or not sound_track or self.sound_request or self.is_closed or self.is_scrubbing or self.is_asleep then return end
	local first_sample = find_end_of_read_samples(self)
	if first_sample >= self.used_sample_count + SOUND_AHEAD_SECONDS * sound_track.samples_per_second * max(1, self.speed) then return end
	local sample_count = floor(CHUNK_SECONDS * sound_track.samples_per_second) + 1
	local function add_chunk(interleaved_samples)
		--: is(interleaved_samples, Optional(memories.Floats))
		--: returns()
		local chunk = { first_sample = first_sample, sample_count = sample_count, interleaved_samples = interleaved_samples }
		--: is(chunk, SampleChunk)
		self.sample_chunks[#self.sample_chunks + 1] = chunk
	end
	-- After too many failures, silence is played so that the clock goes on.
	if self.sound_failure_count >= MAX_FAILURES then
		add_chunk(nil)
		return request_sound(self)
	end
	self.sound_request = self.video:read_samples(track_number, first_sample, sample_count, function(interleaved_samples, error_message)
		self.sound_request = nil
		add_chunk(interleaved_samples)
		if interleaved_samples then
			self.sound_success_count = self.sound_success_count + 1
			if self.sound_success_count >= SUCCESSES_UNTIL_RESET then self.sound_failure_count = 0 end
		else
			self.sound_failure_count, self.sound_success_count = self.sound_failure_count + 1, 0
			register_failure(self, self.sound_failure_count, error_message or "there is no audio")
		end
		start_clock(self)
		request_sound(self)
	end)
end

-- Starts the sound at the position of the clock.
local function restart_sound(self)
	--: is(self, Player)
	--: returns()
	local sound_track = self.video.sound_tracks[self.sound_track_number or 0]
	if not sound_track then return end
	local first_sample = floor(self.clock_seconds * sound_track.samples_per_second + 0.5)
	local first_chunk = self.sample_chunks[1]
	if not first_chunk or first_sample < first_chunk.first_sample or first_sample > find_end_of_read_samples(self) then forget_sound(self) end
	self.used_sample_count = first_sample
	request_sound(self)
end

-- Frames --------------------------------------------------------------------

local request_frames, carry_out_steps

-- Shows the frame for this position.
local function advance_frames(self, position_seconds)
	--: is(self, Player)
	--: is(position_seconds, Number)
	--: returns()
	local waiting_frames = self.waiting_frames
	while waiting_frames[1] and waiting_frames[1].timestamp_seconds <= position_seconds + TIME_TOLERANCE_SECONDS do self.shown_frame = table.remove(waiting_frames, 1) end
end

local function forget_frames(self)
	--: is(self, Player)
	--: returns()
	local frame_request = self.frame_request
	if frame_request then frame_request:cancel() end
	self.frame_request, self.waiting_frames, self.last_read_frame, self.has_read_last_frame = nil, {}, nil, false
	self.frame_retry_ms, self.skipped_seconds, self.must_read_next_frame = nil, 0, false
	self.frame_failure_count, self.frame_success_count = 0, 0
end

local function handle_read_frame(self, frame, error_message)
	--: is(self, Player)
	--: is(frame, Optional(video_reader.VideoFrame))
	--: is(error_message, Optional(String))
	--: returns()
	self.frame_request = nil
	local now_ms, last_read_frame = self.options.now_ms(), self.last_read_frame
	table.insert(self.last_read_durations_ms, 1, now_ms - self.frame_request_ms)
	self.last_read_durations_ms[MEASURED_READS + 1] = nil
	if frame then
		self.skipped_seconds, self.must_read_next_frame = 0, false
		self.frame_success_count = self.frame_success_count + 1
		if self.frame_success_count >= SUCCESSES_UNTIL_RESET then self.frame_failure_count = 0 end
		if not last_read_frame then
			self.shown_frame, self.last_read_frame = frame, frame
		elseif frame.timestamp_ticks > last_read_frame.timestamp_ticks then
			self.waiting_frames[#self.waiting_frames + 1], self.last_read_frame = frame, frame
			self.read_frame_count = self.read_frame_count + 1
			self.number_by_frame[frame] = self.read_frame_count
		else
			-- The frame is shown for a long time, so the frame at the requested time is still the same one.
			self.must_read_next_frame = true
		end
	elseif error_message then
		self.frame_failure_count, self.frame_success_count = self.frame_failure_count + 1, 0
		local retry_delay_ms = register_failure(self, self.frame_failure_count, error_message)
		if retry_delay_ms then
			self.frame_retry_ms, self.skipped_seconds = now_ms + retry_delay_ms, 0.5 * 2 ^ (self.frame_failure_count - 1)
			schedule_update(self, retry_delay_ms)
		else
			self.has_read_last_frame = true
		end
	else
		self.has_read_last_frame = true
	end
	advance_frames(self, get_position_seconds(self))
	carry_out_steps(self)
	start_clock(self)
	request_frames(self)
	-- There is a new frame to show, or one that is due before the next update.
	schedule_update(self, 0)
end

local function get_frame_read_options(self)
	--: is(self, Player)
	--: returns(video_reader.FrameReadOptions)
	return { output_size = self.frame_size, can_return_planes = self.can_accept_planes() }
end

function request_frames(self)
	--: is(self, Player)
	--: returns()
	local video, last_read_frame, frame_retry_ms = self.video, self.last_read_frame, self.frame_retry_ms
	local video_track = video.video_track
	if not video_track or self.frame_request or self.has_read_last_frame or self.is_closed or self.is_scrubbing or self.is_asleep or self.is_hidden or self.remaining_steps < 0 then return end
	local now_ms, frame_size = self.options.now_ms(), self.frame_size or video_track
	if frame_retry_ms and frame_retry_ms > now_ms then return end
	local max_waiting_frames = max(MIN_WAITING_FRAMES, min(MAX_WAITING_FRAMES, floor(MAX_WAITING_FRAME_BYTES / (last_read_frame and last_read_frame.planes and 4 * last_read_frame.pixels:size() or frame_size.width * frame_size.height * 4))))
	if #self.waiting_frames >= max_waiting_frames then return end
	self.frame_retry_ms, self.frame_request_ms = nil, now_ms
	local function on_frame_read(frame, error_message)
		--: is(frame, Optional(video_reader.VideoFrame))
		--: is(error_message, Optional(String))
		handle_read_frame(self, frame, error_message)
	end
	--: is(on_frame_read, video_reader.VideoFrameCallback)
	local position_seconds = get_position_seconds(self)
	if not last_read_frame then
		self.frame_request = video:read_frame_at(position_seconds + self.skipped_seconds, get_frame_read_options(self), on_frame_read)
		return
	end
	local last_frame_end_seconds = last_read_frame.timestamp_seconds + (last_read_frame.duration_seconds or 0)
	if self.skipped_seconds > 0 then
		self.frame_request = video:read_frame_at(max(position_seconds, last_frame_end_seconds) + self.skipped_seconds, get_frame_read_options(self), on_frame_read)
	elseif is_clock_running(self) and not self.must_read_next_frame and last_frame_end_seconds < position_seconds - MAX_FRAME_DELAY_SECONDS * self.speed then
		-- The next frame is expected to take about as long as the last ones. The shortest time counts: if only some took longer, the
		-- process or the transfer was held up, and expecting that again would skip a part of the video.
		local shortest_read_ms = 1000
		for _, read_ms in ipairs(self.last_read_durations_ms) do shortest_read_ms = min(shortest_read_ms, read_ms) end
		self.frame_request = video:read_frame_at(position_seconds + shortest_read_ms / 1000 * self.speed, get_frame_read_options(self), on_frame_read)
	else
		self.frame_request = video:read_next_frame(last_read_frame, get_frame_read_options(self), on_frame_read)
	end
end

-- Carries out the requested frame steps, as far as the frames are there.
function carry_out_steps(self)
	--: is(self, Player)
	--: returns()
	if self.remaining_steps == 0 and not self.queued_steps[1] then return end
	while self.remaining_steps ~= 0 or self.queued_steps[1] do
		if self.remaining_steps == 0 then self.remaining_steps = table.remove(self.queued_steps, 1) or 0 end
		local shown_frame = self.shown_frame
		-- The frame to step from isn't there yet, or never comes.
		if not self.last_read_frame or not shown_frame then
			if self.has_read_last_frame then self.remaining_steps, self.queued_steps = 0, {} end
			return
		end
		if self.remaining_steps > 0 then
			local frame = table.remove(self.waiting_frames, 1)
			if frame then
				self.shown_frame, self.clock_seconds, self.remaining_steps = frame, frame.timestamp_seconds, self.remaining_steps - 1
			elseif self.has_read_last_frame then
				self.remaining_steps = 0
			else
				return request_frames(self)
			end
		else
			if self.frame_request then return end
			self.frame_request_ms = self.options.now_ms()
			self.frame_request = self.video:read_previous_frame(shown_frame, get_frame_read_options(self), function(frame, error_message)
				--: is(frame, Optional(video_reader.VideoFrame))
				--: is(error_message, Optional(String))
				self.frame_request = nil
				if frame then
					forget_frames(self)
					self.shown_frame, self.last_read_frame, self.clock_seconds, self.remaining_steps = frame, frame, frame.timestamp_seconds, min(0, self.remaining_steps + 1)
				else
					self.remaining_steps = 0
					self.error_message = error_message or self.error_message
				end
				restart_sound(self)
				carry_out_steps(self)
				request_frames(self)
				schedule_update(self, 0)
			end)
			return
		end
	end
	restart_sound(self)
end

-- Subtitles -----------------------------------------------------------------

local function forget_subtitles(self)
	--: is(self, Player)
	--: returns()
	local subtitle_request = self.subtitle_request
	if subtitle_request then subtitle_request:cancel() end
	self.subtitle_request, self.subtitle_retry_ms, self.subtitle_failure_count = nil, nil, 0
end

-- Returns whether the lines at this position were read.
local function are_subtitles_known(self, position_seconds)
	--: is(self, Player)
	--: is(position_seconds, Number)
	--: returns(Boolean)
	return position_seconds >= self.known_lines_start_seconds - TIME_TOLERANCE_SECONDS and position_seconds < self.known_lines_end_seconds
end

-- Requests the next lines if needed. The previous ones are kept until the new ones arrive.
local function request_subtitles(self)
	--: is(self, Player)
	--: returns()
	local track_number, subtitle_retry_ms = self.subtitle_track_number, self.subtitle_retry_ms
	if not track_number or self.subtitle_request or self.is_closed or self.is_asleep or self.is_scrubbing and self.scrub_rest_ms or self.subtitle_failure_count >= MAX_FAILURES then return end
	local now_ms = self.options.now_ms()
	if subtitle_retry_ms and subtitle_retry_ms > now_ms then return schedule_update(self, subtitle_retry_ms - now_ms) end
	local start_seconds = get_position_seconds(self)
	if are_subtitles_known(self, start_seconds) and self.known_lines_end_seconds - start_seconds > MIN_SUBTITLES_AHEAD_SECONDS then return end
	local end_seconds = start_seconds + SUBTITLE_READ_SECONDS
	self.subtitle_retry_ms = nil
	self.subtitle_request = self.subtitle_video:read_subtitle_lines(track_number, start_seconds, end_seconds, function(subtitle_lines, error_message)
		--: is(subtitle_lines, Optional(List(video_reader.DecodedSubtitleLine)))
		--: is(error_message, Optional(String))
		self.subtitle_request = nil
		if subtitle_lines then
			self.known_subtitle_lines, self.known_lines_start_seconds, self.known_lines_end_seconds, self.subtitle_failure_count = subtitle_lines, start_seconds, end_seconds, 0
		else
			self.subtitle_failure_count = self.subtitle_failure_count + 1
			local retry_delay_ms = register_failure(self, self.subtitle_failure_count, error_message or "there are no subtitles")
			if retry_delay_ms then self.subtitle_retry_ms = self.options.now_ms() + retry_delay_ms end
		end
		request_subtitles(self)
		schedule_update(self, 0)
	end)
end

-- Returns the next time at which a line starts or ends.
local function find_next_subtitle_change(self, position_seconds)
	--: is(self, Player)
	--: is(position_seconds, Number)
	--: returns(Number)
	local next_change_seconds = math.huge
	if not self.subtitle_track_number or not are_subtitles_known(self, position_seconds) then return next_change_seconds end
	for _, subtitle_line in ipairs(self.known_subtitle_lines) do
		local line_end_seconds = subtitle_line.duration_seconds and subtitle_line.start_seconds + subtitle_line.duration_seconds or math.huge
		if subtitle_line.start_seconds > position_seconds + TIME_TOLERANCE_SECONDS then next_change_seconds = min(next_change_seconds, subtitle_line.start_seconds) elseif line_end_seconds > position_seconds + TIME_TOLERANCE_SECONDS then next_change_seconds = min(next_change_seconds, line_end_seconds) end
	end
	return next_change_seconds
end

-- Reads a key frame for the scrubbed position. When it has arrived, the next one is read for the position at that time.
local function read_scrubbed_frame(self)
	--: is(self, Player)
	--: returns()
	if self.frame_request or not self.video.video_track or self.scrubbed_seconds == self.clock_seconds then return end
	self.scrubbed_seconds = self.clock_seconds
	self.frame_request = self.video:read_key_frame_at_or_before(self.clock_seconds, get_frame_read_options(self), function(frame)
		--: is(frame, Optional(video_reader.VideoFrame))
		self.frame_request = nil
		if frame then self.shown_frame = frame end
		if self.is_scrubbing then read_scrubbed_frame(self) end
		schedule_update(self, 0)
	end)
end

local function finish_scrubbing(self)
	--: is(self, Player)
	--: returns()
	self.scrub_rest_ms = nil
	request_subtitles(self)
	if not self.video.video_track then return end
	local frame_request = self.frame_request
	if frame_request then frame_request:cancel() end
	self.frame_request_ms = self.options.now_ms()
	self.frame_request = self.video:read_frame_at(self.clock_seconds, get_frame_read_options(self), function(frame)
		--: is(frame, Optional(video_reader.VideoFrame))
		self.frame_request = nil
		if frame then self.shown_frame = frame end
		if self.is_scrubbing then read_scrubbed_frame(self) end
		schedule_update(self, 0)
	end)
end

-- Playing -------------------------------------------------------------------

-- Starts the clock if the video should play and its frames and samples are there.
function start_clock(self)
	--: is(self, Player)
	--: returns()
	if not self.is_playing or is_clock_running(self) or self.is_scrubbing or self.remaining_steps ~= 0 or self.is_closed then return end
	local video, options = self.video, self.options
	if video.video_track and not self.is_hidden and not self.last_read_frame and not self.has_read_last_frame and self.frame_failure_count == 0 then return end
	local sound_track = video.sound_tracks[self.sound_track_number or 0]
	if not sound_track then
		self.clock_start_ms = options.now_ms()
	else
		if not self.sample_chunks[1] then return end
		local first_sample, speed = floor(self.clock_seconds * sound_track.samples_per_second + 0.5), self.speed
		local function read_samples(sample_position, sample_count)
			--: is(sample_position, Number)
			--: is(sample_count, Number)
			return take_samples(self, first_sample + sample_position, sample_count)
		end
		--: is(read_samples, create_time_stretcher.SampleReader)
		local played_sound = { samples_per_second = sound_track.samples_per_second, channels = sound_track.channels, sample_count = nil, read_samples = speed == 1 and read_samples or create_time_stretcher(options.memory, sound_track.samples_per_second, sound_track.channels, speed, read_samples) }
		--: is(played_sound, sound_output.Sound)
		local playback_options = { volume = self.volume, start_sample = nil }
		--: is(playback_options, sound_output.PlaybackOptions)
		self.playback, self.playback_samples_per_second = options.sound_output:play(played_sound, playback_options), sound_track.samples_per_second
	end
	schedule_update(self, 0)
end

-- Returns the time at which all frames and samples have been played, or nil if it isn't known yet.
local function find_end_seconds(self)
	--: is(self, Player)
	--: returns(Optional(Number))
	local video, last_read_frame = self.video, self.last_read_frame
	local sound_track = video.sound_tracks[self.sound_track_number or 0]
	local end_seconds = 0
	if video.video_track and self.is_hidden then
		end_seconds = video.duration_seconds or math.huge
	elseif video.video_track then
		if not self.has_read_last_frame or self.waiting_frames[1] then return nil end
		if last_read_frame then end_seconds = last_read_frame.timestamp_seconds + (last_read_frame.duration_seconds or 0) end
	end
	if sound_track then
		-- The duration that the file states can be wrong.
		if not sound_track.is_duration_measured and self.sound_failure_count < MAX_FAILURES then return nil end
		end_seconds = max(end_seconds, sound_track.duration_seconds or 0)
	end
	-- If reading was given up, the rest passes without being shown.
	if self.frame_failure_count >= MAX_FAILURES or self.sound_failure_count >= MAX_FAILURES then end_seconds = max(end_seconds, video.duration_seconds or 0) end
	return end_seconds
end

-- Releases everything but the shown frame.
local function sleep(self)
	--: is(self, Player)
	--: returns()
	local shown_frame = self.shown_frame
	self.is_asleep = true
	forget_frames(self)
	forget_sound(self)
	self.last_read_frame = shown_frame
	self.video:stop_idle_processes()
	if self.subtitle_video ~= self.video then self.subtitle_video:stop_idle_processes() end
end
-- The functions that change the playback call this first. The player then stays awake for SLEEP_DELAY_MS.
local function wake_up(self)
	--: is(self, Player)
	--: returns()
	self.sleep_at_ms = self.options.now_ms() + SLEEP_DELAY_MS
	if self.is_asleep then
		self.is_asleep = false
		restart_sound(self)
	end
	schedule_update(self, 0)
end

local function update(self)
	--: is(self, Player)
	--: returns()
	self.update_ms = nil
	if self.is_closed then return end
	local scrub_rest_ms, now_ms = self.scrub_rest_ms, self.options.now_ms()
	if scrub_rest_ms then
		if now_ms >= scrub_rest_ms then finish_scrubbing(self) else schedule_update(self, scrub_rest_ms - now_ms) end
	end
	if is_clock_running(self) then
		local position_seconds = get_position_seconds(self)
		-- Sound is decoded as the clock runs, even if no output takes samples (without a sound server, or if the server hangs, the clock
		-- runs by itself). Only the end of the samples says where the file ends. Without it, find_end_seconds() returns nil and the clock
		-- would run past the end.
		local sound_track = self.video.sound_tracks[self.sound_track_number or 0]
		if sound_track then
			self.used_sample_count = max(self.used_sample_count, floor(position_seconds * sound_track.samples_per_second))
			request_sound(self)
		end
		local end_seconds = find_end_seconds(self)
		advance_frames(self, position_seconds)
		if end_seconds and position_seconds >= end_seconds then
			stop_clock(self)
			self.clock_seconds, self.is_playing, self.has_playback_ended = end_seconds, false, true
			wake_up(self)
			return
		end
		local next_frame, delay_ms = self.waiting_frames[1], MAX_UPDATE_INTERVAL_MS
		if next_frame then delay_ms = min(delay_ms, (next_frame.timestamp_seconds - position_seconds) / self.speed * 1000) end
		if end_seconds then delay_ms = min(delay_ms, (end_seconds - position_seconds) / self.speed * 1000) end
		delay_ms = min(delay_ms, (find_next_subtitle_change(self, position_seconds) - position_seconds) / self.speed * 1000)
		-- The clock of the sound output is corrected all the time, so it can be slightly earlier than expected.
		schedule_update(self, max(delay_ms, 1))
	end
	local frame_retry_ms = self.frame_retry_ms
	if frame_retry_ms and frame_retry_ms > now_ms then schedule_update(self, frame_retry_ms - now_ms) end
	request_frames(self)
	request_sound(self)
	request_subtitles(self)
	if self.is_playing or self.is_asleep or self.is_scrubbing or self.remaining_steps ~= 0 then return end
	if now_ms < self.sleep_at_ms then return schedule_update(self, self.sleep_at_ms - now_ms) end
	if self.frame_request or self.sound_request or self.subtitle_request then return schedule_update(self, MAX_UPDATE_INTERVAL_MS) end
	sleep(self)
end

-- Interface -----------------------------------------------------------------

-- Returns the frame that is shown `ahead_ms` (default 0) from now, or nil if there is none yet, and the current position in seconds. This
-- doesn't wait: if a frame isn't ready, the previous one stays.
function Player:get_current_frame(ahead_ms)
	--: is(ahead_ms, Optional(Number))
	--: returns(Optional(video_reader.VideoFrame), Number)
	local position_seconds = get_position_seconds(self)
	if is_clock_running(self) then
		advance_frames(self, position_seconds + (ahead_ms or 0) / 1000 * self.speed)
		request_frames(self)
		local end_seconds = find_end_seconds(self)
		if end_seconds then position_seconds = min(position_seconds, end_seconds) end
	end
	return self.shown_frame, position_seconds
end

-- Returns the frame that is likely shown after the current one, if it's ready, so that the caller can prepare it. Has to be called once for
-- each drawn frame during playback, because it measures how many frames are skipped between two drawn ones.
function Player:find_likely_next_frame()
	--: returns(Optional(video_reader.VideoFrame))
	local shown_frame = self.shown_frame
	local shown_number = shown_frame and self.number_by_frame[shown_frame]
	if not shown_number or not is_clock_running(self) then return nil end
	local last_drawn_number, last_draw_steps = self.last_drawn_number, self.last_draw_steps
	if last_drawn_number and shown_number > last_drawn_number then
		table.insert(last_draw_steps, 1, shown_number - last_drawn_number)
		last_draw_steps[MEASURED_DRAW_STEPS + 1] = nil
	end
	self.last_drawn_number = shown_number
	local shortest_step = huge
	for _, draw_step in ipairs(last_draw_steps) do shortest_step = min(shortest_step, draw_step) end
	return self.waiting_frames[shortest_step < huge and shortest_step or 1]
end

-- Returns the lines that are shown `ahead_ms` (default 0) from now, as far as they were read. As long as the lines are the same, it's the
-- same table.
function Player:get_subtitle_lines(ahead_ms)
	--: is(ahead_ms, Optional(Number))
	--: returns(List(video_reader.DecodedSubtitleLine))
	local position_seconds, previous_lines = get_position_seconds(self), self.shown_subtitle_lines
	if is_clock_running(self) then position_seconds = position_seconds + (ahead_ms or 0) / 1000 * self.speed end
	local current_lines, are_lines_unchanged = {}, true
	--: is(current_lines, List(video_reader.DecodedSubtitleLine))
	if self.subtitle_track_number and are_subtitles_known(self, position_seconds) then
		for _, subtitle_line in ipairs(self.known_subtitle_lines) do
			if subtitle_line.start_seconds <= position_seconds + TIME_TOLERANCE_SECONDS and (not subtitle_line.duration_seconds or subtitle_line.start_seconds + subtitle_line.duration_seconds > position_seconds + TIME_TOLERANCE_SECONDS) then
				current_lines[#current_lines + 1] = subtitle_line
				local previous_line = previous_lines[#current_lines]
				-- A line that was read again is a different table.
				are_lines_unchanged = are_lines_unchanged and previous_line ~= nil and previous_line.start_seconds == subtitle_line.start_seconds and previous_line.ass_event == subtitle_line.ass_event
			end
		end
	end
	if not are_lines_unchanged or #current_lines ~= #previous_lines then self.shown_subtitle_lines = current_lines end
	return self.shown_subtitle_lines
end

-- Starts playback. At the end of the video, it starts from the beginning.
function Player:play()
	--: returns()
	wake_up(self)
	if self.has_playback_ended then self:seek(0) end
	self.is_playing = true
	start_clock(self)
end

function Player:pause()
	--: returns()
	wake_up(self)
	stop_clock(self)
	advance_frames(self, self.clock_seconds)
	self.is_playing = false
	restart_sound(self)
	local shown_frame = self.shown_frame
	if shown_frame and shown_frame.duration_seconds and shown_frame.timestamp_seconds + shown_frame.duration_seconds <= self.clock_seconds + TIME_TOLERANCE_SECONDS and not self.has_read_last_frame then
		-- The frame for this position was late or skipped.
		forget_frames(self)
	end
	request_frames(self)
end

local function move_clock(self, position_seconds)
	--: is(self, Player)
	--: is(position_seconds, Number)
	--: returns()
	if self.is_closed then error("the player is closed") end
	if position_seconds ~= position_seconds then error("the position isn't a number") end
	wake_up(self)
	stop_clock(self)
	self.clock_seconds, self.has_playback_ended, self.remaining_steps, self.queued_steps = max(0, min(position_seconds, self.video.duration_seconds or position_seconds)), false, 0, {}
end

-- Shows a key frame near this position, which is fast, and the exact frame as soon as the position stays the same. Nothing is played until
-- seek() is called, which the caller has to do when the scrubbing ends.
function Player:scrub_to(position_seconds)
	--: is(position_seconds, Number)
	--: returns()
	move_clock(self, position_seconds)
	if not self.is_scrubbing then
		forget_frames(self)
		forget_sound(self)
	end
	self.is_scrubbing, self.scrub_rest_ms = true, self.options.now_ms() + SCRUB_REST_MS
	forget_subtitles(self)
	schedule_update(self, SCRUB_REST_MS)
	read_scrubbed_frame(self)
end

-- Moves to exactly this position.
function Player:seek(position_seconds)
	--: is(position_seconds, Number)
	--: returns()
	move_clock(self, position_seconds)
	self.is_scrubbing, self.scrub_rest_ms, self.scrubbed_seconds, self.error_message = false, nil, nil, nil
	forget_frames(self)
	forget_sound(self)
	forget_subtitles(self)
	restart_sound(self)
	request_frames(self)
	request_subtitles(self)
end

-- Moves by this number of frames, backward if it's negative, and pauses there.
function Player:step_frames(frame_count)
	--: is(frame_count, Number)
	--: returns()
	if not self.video.video_track then error("this film has no pictures") end
	if frame_count % 1 ~= 0 then error("there are no " .. frame_count .. " pictures") end
	wake_up(self)
	if is_clock_running(self) then self:pause() end
	self.is_playing, self.has_playback_ended = false, false
	local remaining_steps, queued_steps = self.remaining_steps, self.queued_steps
	if remaining_steps == 0 then
		self.remaining_steps = frame_count
		if frame_count < 0 and self.last_read_frame then
			-- The next frame isn't needed anymore.
			local frame_request = self.frame_request
			if frame_request then frame_request:cancel() end
			self.frame_request = nil
		end
	elseif frame_count ~= 0 then
		local last_queued_step = queued_steps[#queued_steps]
		if not last_queued_step and remaining_steps * frame_count > 0 then
			self.remaining_steps = remaining_steps + frame_count
		elseif last_queued_step and last_queued_step * frame_count > 0 then
			queued_steps[#queued_steps] = last_queued_step + frame_count
		else
			queued_steps[#queued_steps + 1] = frame_count
		end
	end
	carry_out_steps(self)
	request_frames(self)
end

-- Sets the speed, from 0.25 to 4. 1 is normal. The pitch stays the same.
function Player:set_speed(speed)
	--: is(speed, Number)
	--: returns()
	if not (speed >= 0.25 and speed <= 4) then error("a film can be from 0.25 to 4 times as fast, not " .. speed) end
	wake_up(self)
	stop_clock(self)
	self.speed = speed
	restart_sound(self)
	start_clock(self)
end

-- Sets the volume, from 0 to 1.
function Player:set_volume(volume)
	--: is(volume, Number)
	--: returns()
	if not (volume >= 0 and volume <= 1) then error("a volume is from 0 to 1, not " .. volume) end
	self.volume = volume
	if self.playback then self.playback:set_volume(volume) end
end

-- Writes the last `sample_count` samples before the one that is heard now into `samples_out`, mixed to one channel. Returns `samples_out`
-- and the sample rate, or nil if the samples aren't there, for example after ten seconds of pause. Nothing is decoded for this.
function Player:read_recent_samples(sample_count, samples_out)
	--: is(sample_count, Number); is(samples_out, List(Number))
	--: returns(Optional(List(Number)), Number)
	local sound_track = self.video.sound_tracks[self.sound_track_number or 0]
	if not sound_track then return nil, 0 end
	local end_sample, channels = floor(get_position_seconds(self) * sound_track.samples_per_second + 0.5), sound_track.channels
	local first_sample, filled_count = end_sample - sample_count, 0
	for _, chunk in ipairs(self.sample_chunks) do
		local interleaved_samples, chunk_start = chunk.interleaved_samples, chunk.first_sample
		for sample_position = max(first_sample, chunk_start), min(end_sample, chunk_start + chunk.sample_count) - 1 do
			local channel_sum = 0
			if interleaved_samples then
				local first_value = (sample_position - chunk_start) * channels
				for channel = 0, channels - 1 do channel_sum = channel_sum + interleaved_samples:get(first_value + channel) end
			end
			samples_out[sample_position - first_sample + 1] = channel_sum / channels
			filled_count = filled_count + 1
		end
	end
	if filled_count < sample_count then return nil, 0 end
	return samples_out, sound_track.samples_per_second
end

-- Plays this sound track, or none if the number is nil.
function Player:select_sound_track(track_number)
	--: is(track_number, Optional(Number))
	--: returns()
	local sound_track = self.video.sound_tracks[track_number or 0]
	if track_number and not sound_track then error("this film has no sound " .. track_number) end
	wake_up(self)
	stop_clock(self)
	forget_sound(self)
	self.sound_track_number = track_number
	if sound_track and sound_track.samples_per_second > MAX_SAMPLES_PER_SECOND then self.sound_track_number, self.error_message = nil, "a sample rate of " .. sound_track.samples_per_second .. " Hz can't be played" end
	restart_sound(self)
	start_clock(self)
end

-- Shows this subtitle track, or none if the number is nil. The track belongs to `subtitle_video` if that is given, such as a subtitle file
-- for this video, which has to stay open as well.
function Player:select_subtitle_track(track_number, subtitle_video)
	--: is(track_number, Optional(Number))
	--: is(subtitle_video, Optional(video_reader.OpenVideo))
	--: returns()
	local source_video = subtitle_video or self.video
	local subtitle_track = source_video.subtitle_tracks[track_number or 0]
	if track_number and not subtitle_track then error("this film has no subtitles " .. track_number) end
	wake_up(self)
	forget_subtitles(self)
	self.subtitle_track_number, self.subtitle_video, self.known_subtitle_lines, self.known_lines_start_seconds, self.known_lines_end_seconds = track_number, source_video, {}, 0, 0
	request_subtitles(self)
	schedule_update(self, 0)
end

-- Sets the size of the next frames, or their own size if it's nil.
function Player:set_frame_size(frame_size)
	--: is(frame_size, Optional(video_reader.FrameSize))
	--: returns()
	self.frame_size = frame_size
	wake_up(self)
	if is_clock_running(self) or self.is_scrubbing or self.remaining_steps ~= 0 then return end
	-- Planes always have the size of the video track.
	if self.shown_frame and self.shown_frame.planes and self.can_accept_planes() then return end
	forget_frames(self)
	request_frames(self)
end

-- While the frames aren't visible, for example on another workspace, none are decoded, but the sound goes on.
function Player:set_visible(is_visible)
	--: is(is_visible, Boolean)
	--: returns()
	if self.is_hidden == not is_visible then return end
	self.is_hidden = not is_visible
	-- The frames that were decoded for a time that has passed aren't needed anymore.
	if is_clock_running(self) then forget_frames(self) end
	schedule_update(self, 0)
end

-- Stops the player. The video stays open and must not be closed before this.
function Player:close()
	--: returns()
	if self.is_closed then return end
	stop_clock(self)
	forget_frames(self)
	forget_sound(self)
	forget_subtitles(self)
	self.is_closed, self.is_playing = true, false
	self.options.schedule(self.update, nil)
end

-- Returns a function that creates players. A new player is paused. `is_playing` is true after play() until pause() or the end.
-- `has_playback_ended` says whether it reached the end. `error_message` says why frames, sound or subtitles are missing.
-- `on_display_changed` can be set and is called when there may be something else to show.
return function(factory_options)
	--: is(factory_options, VideoPlayerOptions)
	--: returns(Function({ video_reader.OpenVideo, Optional(PlayerOptions) }, { Player }))
	return function(video, player_options)
		--: is(video, video_reader.OpenVideo)
		--: is(player_options, Optional(PlayerOptions))
		--: returns(Player)
		local self = setmetatable({ video = video, options = factory_options, frame_size = player_options and player_options.frame_size, can_accept_planes = player_options and player_options.can_accept_planes or function() return false end, volume = 1, speed = 1,
			is_playing = false, has_playback_ended = false, is_closed = false, error_message = nil, on_display_changed = function() end,
			-- `is_asleep`: only the shown frame is kept. `sleep_at_ms`: when that happens, unless the video plays.
			is_hidden = false, is_asleep = false, sleep_at_ms = factory_options.now_ms() + SLEEP_DELAY_MS,
			-- The clock: the position was `clock_seconds` when `playback` started to be heard or, without sound, at `clock_start_ms`. If
			-- both are nil, the clock stands still.
			clock_seconds = 0, playback = nil, playback_samples_per_second = 1, clock_start_ms = nil,
			-- `last_read_frame` is the last one of the shown and the waiting frames, or nil if the first frame after a seek isn't there
			-- yet. `queued_steps` follow after `remaining_steps`, with alternating directions. They aren't added up, because steps in
			-- opposite directions don't cancel each other out at the ends of the video. `skipped_seconds` is how much is skipped because it
			-- can't be read.
			shown_frame = nil, waiting_frames = {}, last_read_frame = nil, has_read_last_frame = false, frame_request = nil, frame_request_ms = 0, last_read_durations_ms = {}, read_frame_count = 0, number_by_frame = weak_map(), last_drawn_number = nil, last_draw_steps = {}, frame_retry_ms = nil, skipped_seconds = 0,
			must_read_next_frame = false, frame_failure_count = 0, frame_success_count = 0, remaining_steps = 0, queued_steps = {},
			is_scrubbing = false, scrubbed_seconds = nil, scrub_rest_ms = nil,
			-- `sample_chunks` have no gaps between them. `used_sample_count` is the position up to which the output took samples.
			sound_track_number = nil, sample_chunks = {}, used_sample_count = 0, sound_request = nil, sound_failure_count = 0, sound_success_count = 0,
			-- `known_subtitle_lines` are the lines that are shown from `known_lines_start_seconds` to before `known_lines_end_seconds`.
			subtitle_track_number = nil, subtitle_video = video, known_subtitle_lines = {}, known_lines_start_seconds = 0, known_lines_end_seconds = 0, shown_subtitle_lines = {}, subtitle_request = nil, subtitle_failure_count = 0,
			subtitle_retry_ms = nil,
			update_ms = nil, update = function() end }, Player)
		--: is(self.can_accept_planes, Function({}, { Boolean })); is(self.on_display_changed, Function({}, {})); is(self.update, Function({}, {}))
		--: is(self.frame_size, Optional(video_reader.FrameSize)); is(self.error_message, Optional(String)); is(self.playback, Optional(sound_output.Playback)); is(self.clock_start_ms, Optional(Number))
		--: is(self.shown_frame, Optional(video_reader.VideoFrame)); is(self.waiting_frames, List(video_reader.VideoFrame)); is(self.queued_steps, List(Number)); is(self.last_read_frame, Optional(video_reader.VideoFrame)); is(self.frame_request, Optional(video_reader.Request))
		--: is(self.frame_retry_ms, Optional(Number)); is(self.scrubbed_seconds, Optional(Number)); is(self.scrub_rest_ms, Optional(Number)); is(self.sound_track_number, Optional(Number))
		--: is(self.subtitle_track_number, Optional(Number)); is(self.known_subtitle_lines, List(video_reader.DecodedSubtitleLine)); is(self.shown_subtitle_lines, List(video_reader.DecodedSubtitleLine))
		--: is(self.subtitle_request, Optional(video_reader.Request)); is(self.subtitle_retry_ms, Optional(Number))
		--: is(self.sample_chunks, List(SampleChunk)); is(self.sound_request, Optional(video_reader.Request)); is(self.update_ms, Optional(Number))
		function self.update()
			--: returns()
			update(self)
			self.on_display_changed()
		end
		if player_options then
			if player_options.volume then self:set_volume(player_options.volume) end
			if player_options.speed then self:set_speed(player_options.speed) end
		end
		local track_number = player_options and player_options.sound_track_number
		if not track_number and video.sound_tracks[1] then track_number = 1 end
		self:select_sound_track(track_number)
		if player_options and player_options.subtitle_track_number then self:select_subtitle_track(player_options.subtitle_track_number) end
		self:seek(player_options and player_options.start_seconds or 0)
		return self
	end
end
