-- The spectrogram of an audio file as a picture that is read in pieces at a resolution (image.large_image's Source), so that it's zoomed, scrolled and kept like any image.
-- docs/media.md, "The spectrogram", has the reasons.
--
--   sound_spectrograms.new({ memory, now_ms, wake }) -> Service: for all files of the app; now_ms, wake: linux.system's
--   Service.of(film, track, samples, timers) -> Spectrogram: of the `track`-th sound of a video.video_reader Film that nothing else uses, which it closes. samples: how many the
--     sound has. timers: those of the UI that shows it (ui.timer), which give it its turns
--   Spectrogram:
--     width, height: of its picture as it's seen first: at most WIDEST by ROWS. per: how many samples a column of that has, rate: samples a second
--     picture(scale, colors, peaks) -> a Source: audio_analysis.spectrogram's rows and colors. The same one for the same three, so that its tiles are shared. peaks: video.video_reader's
--       of the whole sound, or nil: where a tile's columns were measured from a part of their samples only, those in which the peaks met a sample at full scale are
--       marked as clipped, too. Its finest step has a column
--       for every HOP samples, so the picture can be read 2^-finest times as large, and has as many times the rows then
--     close()
--
-- The film's process only decodes: it runs without LuaJIT's compiler, where a spectrum takes 3 ms against 32 µs here. This side asks for the samples in pieces and
-- measures them for at most SLICE ms in a turn of the app's loop, all files and windows together. A turn is one run of the UIs' timers, which all get the same time:
-- what waits for the system (linux.socket_event_loop' schedule) can come several times in a turn, whenever something in it waits for the compositor.
-- A column that covers more than HOP samples is the loudest of at most WINDOWS spectra, evenly spread over it, so a tile costs no more in a long file: where they
-- lie apart, only their samples are asked for; where they are near, all that is between them, so that no clipped sample is missed there (Strip.is_whole).
local films = require("video.video_reader")
local larges = require("image.large_image")
local memories = require("bind.memory")
local pictures = require("image.image_reader")
local sound_peaks = require("pdog.sound_peaks")
local spectrogram = require("audio_analysis.spectrogram")
local timers = require("ui.timer")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- A column of the finest step is this many samples after the one before: a quarter of a spectrum's.
local HOP = 512
-- How large the picture is as it's seen first: as wide as fits a window, and a row for every other frequency of a spectrum.
local WIDEST, ROWS = 2048, 512
local WINDOWS = 4
-- What the film's process decodes for a question (video.sound_decoder): all that lies between it and the one before if that is less than NEAR seconds, otherwise SETTLES
-- seconds before it. A column gets as many spectra as cost at most MOST_DECODED seconds of that, or else as few as cost the least.
local NEAR, SETTLES, MOST_DECODED = 2, 0.5, 1
-- Samples that are asked for at once: 0.5 MB with two channels.
local PIECE = 65536
-- For how long this side computes in a turn of the app's loop (ms).
local SLICE = 4
-- The strips that are kept, in bytes: 60 tiles' columns. Those that weren't used for the longest go first.
local KEPT = 2 ^ 25
-- So many rows of a tile are painted before the time is looked at, and so many rows at the top mark clipping.
local LOOK, TICKS = 16, 6
-- After this long without a tile (ms), the film's process is ended. The next tile starts it again.
local RESTS = 3000

local SIZE, BINS = spectrogram.WINDOW_SAMPLES, spectrogram.FREQUENCY_BIN_COUNT

--: Options = {
--:   memory = memories.Memory,
--:   now_ms = Function({}, { Number }),
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--: }
--: is_data_type(Options)
-- Does some of its work, until the time `until_` at the latest -> whether it has nothing left to do for now.
--: Step = Function({ Number }, { Boolean })
--: Heard = Function({ Optional(spectrogram.SpectrogramStrip), Optional(String) }, {})
-- from, count: the samples that were asked for. first, windows: which spectra are made of them. done: how many of these are. is_taken: the reader has them.
--: Piece = {
--:   samples = memories.Floats,
--:   from = Number,
--:   count = Number,
--:   first = Number,
--:   windows = Number,
--:   done = Number,
--:   is_taken = Boolean,
--: }
-- A strip that is being measured. first: its first sample. per: samples in a column. each: spectra in a column. stride: samples from one spectrum to the next.
-- asked, done: how many spectra are asked for and made. stop: ends what the film was asked.
--: Making = {
--:   key = String,
--:   strip = spectrogram.SpectrogramStrip,
--:   first = Number,
--:   per = Number,
--:   each = Number,
--:   stride = Number,
--:   windows = Number,
--:   asked = Number,
--:   done = Number,
--:   pieces = List(Piece),
--:   hearing = List(Heard),
--:   stop = Optional(Function({}, {})),
--:   is_over = Boolean,
--:   is_working = Boolean,
--: }
--: Wanted = {
--:   key = String,
--:   first = Number,
--:   per = Number,
--:   columns = Number,
--:   hearing = List(Heard),
--: }
--: Kept = {
--:   strip = spectrogram.SpectrogramStrip,
--:   used = Number,
--: }
--: Spectrogram = {
--:   width = Number,
--:   height = Number,
--:   per = Number,
--:   rate = Number,
--:   picture = Function({ String, String, Optional(films.WaveformPeaks) }, { larges.ImageSource }),
--:   close = Function({}, {}),
--: }
--: Service = {
--:   of = Function({ films.OpenVideo, Number, Number, timers.TimerQueue }, { Spectrogram }),
--: }

local Asked = {}
Asked.__index = Asked
function Asked:cancel()
	if self.is_canceled then return end
	self.is_canceled = true
	local ends = self.on_cancel
	if ends then ends() end
end
--: extends(Asked, larges.CancelableRequest)

-- strip(wanted, heard) -> what ends it: the levels of a tile's columns.
local Tiled = {}
Tiled.__index = Tiled
--: StripOf = Function({ Wanted, Heard }, { Function({}, {}) })

function M.new(o)
	--: is(o, Options)
	--: returns(Service)
	-- last: the time of the turn that had its slice. asking: each open spectrogram's way to ask its UI for a turn.
	local steps, last, asking = {}, nil, {} --: is(steps, List(Step)); is(last, Optional(Number)); is(asking, List(Function({}, {})))
	-- time: the one the UIs' timers run with in this turn -> whether something is left to do.
	local function turn(time)
		--: is(time, Number)
		--: returns(Boolean)
		if time ~= last then
			last = time
			local until_ = o.now_ms() + SLICE
			while o.now_ms() < until_ do
				local step = steps[1]
				if not step then break end
				if step(until_) then table.remove(steps, 1) end
			end
		end
		return steps[1] ~= nil
	end
	local function work(step)
		--: is(step, Step)
		--: returns()
		steps[#steps + 1] = step
		for _, ask in ipairs(asking) do ask() end
	end
	local reader = spectrogram.create_analyzer()

	local function of(film, track, samples, clock)
		--: is(film, films.OpenVideo); is(track, Number); is(samples, Number); is(clock, timers.TimerQueue)
		--: returns(Spectrogram)
		local sound = film.sound_tracks[track]
		local rate, channels = sound and sound.samples_per_second or 44100, sound and sound.channels or 1
		local columns, deep = max(1, ceil(samples / HOP)), 0
		while ceil(columns / 2 ^ deep) > WIDEST do deep = deep + 1 end
		local width, per_column = ceil(columns / 2 ^ deep), HOP * 2 ^ deep
		local kept, taken, uses = {}, 0, 0 --: is(kept, Map(String, Kept))
		local making, waiting, is_closed, used_ms = nil, {}, false, 0 --: is(making, Optional(Making)); is(waiting, List(Wanted))
		local go_on = nil --: is(go_on, Optional(Function({}, {})))
		local timer = nil --: is(timer, Optional(timers.Timer))
		local function ask_turn()
			if timer or is_closed then return end
			-- With the timers' next run, which is the next turn also when this is one's end.
			timer = clock:schedule_at(0, function()
				timer = nil
				if turn(clock.last_run_at_ms) then ask_turn() end
			end)
		end
		asking[#asking + 1] = ask_turn
		-- What a closed one left is done by the others, or by the next.
		if steps[1] then ask_turn() end

		local function rest()
			if is_closed or making or o.now_ms() - used_ms < RESTS then return end
			film:stop_idle_processes()
		end
		local function settle(job, strip, why)
			--: is(job, Making); is(strip, Optional(spectrogram.SpectrogramStrip)); is(why, Optional(String))
			--: returns()
			if job.is_over then return end
			job.is_over = true
			local stop = job.stop
			if stop then stop() end
			if making == job then making = nil end
			if strip then
				uses = uses + 1
				local new = { strip = strip, used = uses } --: is(new, Kept)
				kept[job.key], taken = new, taken + strip.column_count * BINS
				while taken > KEPT do
					local oldest, least = nil, math.huge --: is(oldest, Optional(String))
					for key, one in pairs(kept) do if one.used < least and key ~= job.key then oldest, least = key, one.used end end
					local gone = oldest and kept[oldest]
					if not oldest or not gone then break end
					kept[oldest], taken = nil, taken - gone.strip.column_count * BINS
				end
			end
			for _, hear in ipairs(job.hearing) do hear(strip, why) end
			used_ms = o.now_ms()
			o.wake(rest, used_ms + RESTS)
			if go_on then go_on() end
		end
		local measure = nil --: is(measure, Optional(Function({ Making }, { Step })))
		-- Asks for the samples of the next spectra, while fewer than two pieces wait to be measured.
		local function ask(job)
			--: is(job, Making)
			--: returns()
			if job.is_over or job.stop or #job.pieces >= 2 or job.asked >= job.windows then return end
			local stride, first, is_whole = job.stride, job.asked, job.strip.is_complete
			local windows = min(job.windows - first, is_whole and floor(PIECE / stride) or 1)
			-- A spectrum has its middle in the middle of its share of the column.
			local begins = job.first + floor((first + 0.5) * stride) - SIZE / 2
			local from, to = begins, begins + floor((windows - 1) * stride) + SIZE
			-- With all of the spectra's shares, which is more where a share is longer than a spectrum.
			if is_whole then from, to = min(from, job.first + first * stride), max(to, job.first + (first + windows) * stride) end
			from = max(0, from)
			local count = to - from
			job.asked = first + windows
			local request = film:read_samples(track, from, count, function(samples_, why)
				job.stop = nil
				if job.is_over then return end
				if not samples_ then return settle(job, nil, why or "the audio can't be read") end
				job.pieces[#job.pieces + 1] = { samples = samples_, from = from, count = count, first = first, windows = windows, done = 0, is_taken = false }
				ask(job)
				if not job.is_working and measure then
					job.is_working = true
					work(measure(job))
				end
			end)
			job.stop = function() request:cancel() end
		end
		measure = function(job)
			--: is(job, Making)
			--: returns(Step)
			return function(until_)
				while not job.is_over do
					local piece = job.pieces[1]
					if not piece then
						job.is_working = false
						if job.done >= job.windows then settle(job, job.strip, nil) end
						return true
					end
					if not piece.is_taken then
						reader.set_samples(piece.samples, channels, piece.count, piece.from - job.first, job.per, job.strip)
						piece.is_taken = true
					end
					while piece.done < piece.windows do
						if o.now_ms() >= until_ then return false end
						local n = piece.first + piece.done
						reader.analyze_column(job.first + floor((n + 0.5) * job.stride) - SIZE / 2 - piece.from, job.strip, floor(n / job.each))
						piece.done, job.done = piece.done + 1, job.done + 1
					end
					table.remove(job.pieces, 1)
					ask(job)
				end
				return true
			end
		end
		go_on = function()
			if making or is_closed then return end
			local wanted = table.remove(waiting, 1)
			if not wanted then return end
			local seconds, each, least, n = wanted.per / rate, 1, math.huge, WINDOWS
			while n >= 1 do
				local cost = seconds / n < NEAR and seconds or n * SETTLES
				if n <= wanted.per / HOP and cost <= MOST_DECODED then
					each = n
					break
				end
				if n <= wanted.per / HOP and cost < least then each, least = n, cost end
				n = n / 2
			end
			local job = { key = wanted.key, strip = spectrogram.create_strip(o.memory, wanted.columns), first = wanted.first, per = wanted.per, each = each, stride = wanted.per / each,
				windows = wanted.columns * each, asked = 0, done = 0, pieces = {}, hearing = wanted.hearing, stop = nil, is_over = false, is_working = false } --: is(job, Making)
			-- Spectra this near are decoded through anyway.
			job.strip.is_complete = job.stride * 2 <= PIECE
			making = job
			ask(job)
		end
		local function strip_of(wanted, heard)
			--: is(wanted, Wanted); is(heard, Heard)
			local known = kept[wanted.key]
			if known then
				uses = uses + 1
				known.used = uses
				heard(known.strip, nil)
				return function() end
			end
			local job = making
			local hearing = job and job.key == wanted.key and job.hearing or nil
			for _, one in ipairs(waiting) do if one.key == wanted.key then hearing = one.hearing end end
			if not hearing then
				hearing = wanted.hearing
				waiting[#waiting + 1] = wanted
			end
			hearing[#hearing + 1] = heard
			local all = hearing
			if go_on then go_on() end
			return function()
				for i = #all, 1, -1 do if all[i] == heard then table.remove(all, i) end end
				if #all > 0 then return end
				-- Nobody wants it any more.
				local now = making
				if now and now.hearing == all then
					settle(now, nil, nil)
				else
					for i = #waiting, 1, -1 do
						local one = waiting[i]
						if one and one.hearing == all then table.remove(waiting, i) end
					end
				end
			end
		end
		--: is(strip_of, StripOf)

		local sources = {} --: is(sources, Map(String, larges.ImageSource))
		local function picture(scale, colors, peaks)
			--: is(scale, String); is(colors, String); is(peaks, Optional(films.WaveformPeaks))
			--: returns(larges.ImageSource)
			local key = scale .. " " .. colors .. (peaks and " " .. peaks.pair_count .. " " .. peaks.samples_per_pair or "")
			local known = sources[key]
			if known then return known end
			local source = setmetatable({ width = width, height = ROWS, frame_count = 1, has_alpha = false, finest_mipmap_level = -deep, strip = strip_of, scale = scale, colors = spectrogram.get_color_map(colors),
				per = per_column, rate = rate, memory = o.memory, work = work, now_ms = o.now_ms, peaks = peaks }, Tiled)
			--: is(source.peaks, Optional(films.WaveformPeaks))
			sources[key] = source
			return source
		end
		local own = { width = width, height = ROWS, per = per_column, rate = rate, picture = picture, close = function()
			is_closed = true
			local waiting_turn = timer
			if waiting_turn then clock:cancel_timer(waiting_turn) end
			timer = nil
			for i = #asking, 1, -1 do if asking[i] == ask_turn then table.remove(asking, i) end end
			local job = making
			if job then settle(job, nil, nil) end
			waiting, kept, sources = {}, {}, {}
			film:close()
		end } --: is(own, Spectrogram)
		return own
	end
	local service = { of = of } --: is(service, Service)
	return service
end

function Tiled:read(wanted, shown)
	--: is(wanted, pictures.ImageReadOptions); is(shown, pictures.ImageReadCallback)
	--: returns(Asked)
	local part = wanted.crop_rectangle or { x = 0, y = 0, width = self.width, height = self.height }
	local size = wanted.output_size or { width = ceil(part.width), height = ceil(part.height) }
	-- How many of the picture's pixels one of the tile's is. The picture's height is a whole number of tiles in every step, so this is exact, which the width of the
	-- last tile in a row isn't.
	local by = part.height / size.height
	local across, down, per = size.width, size.height, self.per * by
	local request = setmetatable({ is_canceled = false, on_cancel = nil }, Asked)
	--: is(request.on_cancel, Optional(Function({}, {})))
	local first = floor(part.x * self.per + 0.5)
	local heard = function(strip, why)
		--: is(strip, Optional(spectrogram.SpectrogramStrip)); is(why, Optional(String))
		request.on_cancel = nil
		if request.is_canceled then return end
		if not strip then return shown(nil, why) end
		local rows = spectrogram.create_rows(self.scale, self.rate, self.height / by, part.y / by, down)
		local px, at, ticks = self.memory.UInt32s(across * down), 0, part.y == 0 and TICKS or 0
		local peaks, also = self.peaks, nil --: is(also, Optional(memories.Bytes))
		if peaks and ticks > 0 and not strip.is_complete then
			local marked = self.memory.Bytes(across)
			for c = 0, across - 1 do
				for i = floor((first + c * per) / peaks.samples_per_pair), min(peaks.pair_count - 1, floor((first + (c + 1) * per - 1) / peaks.samples_per_pair)) do
					if sound_peaks.is_clipped(peaks, i) then
						marked:set(c, 1)
						break
					end
				end
			end
			also = marked
		end
		self.work(function(until_)
			while at < down and not request.is_canceled do
				if self.now_ms() >= until_ then return false end
				spectrogram.draw_rows(strip, rows, self.colors, px, at, min(down, at + LOOK) - 1, ticks, also)
				at = at + LOOK
			end
			if not request.is_canceled then
				local image = { pixels = px, width = across, height = down, frame_number = 0, frame_duration_seconds = nil, frame_durations_seconds = nil, full_width = self.width, full_height = self.height, image_info = nil, rgba16_pixels = nil } --: is(image, pictures.Image)
				shown(image, nil)
			end
			return true
		end)
	end
	--: is(heard, Heard)
	local hearing = {} --: is(hearing, List(Heard))
	local columns = { key = ("%d %d %d"):format(per, first, across), first = first, per = per, columns = across, hearing = hearing } --: is(columns, Wanted)
	request.on_cancel = self.strip(columns, heard)
	return request
end
--: extends(Tiled, larges.ImageSource)

return M
