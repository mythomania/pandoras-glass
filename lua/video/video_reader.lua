-- Videos, and files with only audio or subtitles: their streams, and each frame and sample
-- exactly. FFmpeg reads them in locked processes (sandboxed_process.process, video.sandboxed_video_decoder), and if
-- one of those dies or takes too long, that's an error here. docs/media.md has the
-- reasons.
--
--   films(opts) -> open; opts: { files, memory, root, socket, start, now_ms, libraries }: as linux.system
--     has them; files: linux.files; start: sandboxed_process.process'. libraries: video.ffmpeg_libraries', which say which FFmpeg
--     reads what: the small one everything that is audio only, the full one the rest. nil: "ffmpeg" in native/ all
--   open(from, done): from: { path } or { bytes }. done(film, why) gets the Film, or
--     nil and why. Whoever has one closes it: it has processes and an open file
--
-- Nothing here waits. What takes time gets a function `done`, which is called
-- while the app waits for something else, with what was asked for, or with nil and why
-- there is none; and it gives back a request, whose cancel() makes that nobody
-- hears of it any more. Frames are read one after the other, and so is each audio track.
--
--   Film:
--     length: how many seconds it has, or nil. Files can be wrong about this
--     pictures: { width, height, rate, turned, codec, count }, or nil. width,
--       height: as it is seen, with square pixels. rate: frames per second, on average,
--       or nil. turned: by how many degrees they have to be turned clockwise: 0,
--       90, 180 or 270. count: once count_pictures or picture_number has found it
--     sounds: the audio tracks, a list of { rate, channels, language, title, codec, length, is_measured }.
--       channels: 1, 2, 6 or 8, as audio_io.pulse_sound_output takes them. length: seconds, or nil.
--       is_measured: the length isn't what the file says, but where the samples ended
--     texts: a list of the subtitles, { language, title, codec, is_text }. is_text: they are text, and not
--       bitmaps, as on DVD and Blu-ray
--     chapters: a list of { at, title }
--     about: what the file says of itself, by lower-case names such as "title" and "artist"
--     has_cover: whether it has cover art, such as an album's
--     problems: a list of { at, why }: what couldn't be read. at: when, or nil. At most 100, and
--       problem_count: how many there were
--     picture(at, done, size): the frame shown at that time: a Picture. size:
--       { width, height } that it gets, or nil for its own
--     picture_after(picture, done, size), picture_before(...): the one next to it. Without
--       a frame and a reason, there is none
--     Whoever draws with draw.video_frame_planes passes true after size, to picture, picture_after, picture_before and key_picture: then most frames come as
--       the decoder returned them, in the video's resolution
--     key_picture(at, done, size): one that is seen then or before, which is found
--       sooner, for as long as somebody drags
--     picture_number(n, done, size): the first is 0. The file has to be read once for this
--     count_pictures(done)
--     cover(done, size)
--     sound(n, from, count, done): samples of the n-th audio track, as
--       bind.memory's Floats, those of one moment beside each other, from -1 to 1.
--       Sample 0 is where the video begins. Where the track has none, there's silence
--     peaks(n, told) -> a request: the waveform of the whole n-th audio track, from a process of its own, so that playing isn't held up. told(Peaks, why) is called
--       several times, each time with more of the file, until is_complete, or once with nil and why
--     lines(n, from, to, done): those of the n-th of texts, also if they are bitmaps, that are shown at some moment from one time to before the
--       other: a list of Lines, in their order. One that began more than 10 seconds before `from` can be missing, as no file says that it's there
--     give(px): pixels of a frame that nobody holds anymore. The next one of this size is written over them, as new memory of that size takes longer than
--       filling it
--     room(count): such memory, or new, with anything in it
--     rest(): ends the processes that have nothing to do, which frees their memory. The next question starts them again, which takes about 0.1 s
--     close()
--   Line: { at, length, pictures } and video.ass_events's { text, parts, place, event }. pictures: if it isn't text, which is "" then: a list of
--     { px, w, h, left, top, width, height }: px, w, h as draw.display_list's image takes them; and where that is on the video's frame, whose
--     left and upper edges are 0 and whose right and lower ones are 1. It can be beyond them, if a video's black bars were cropped. length: nil if the file doesn't say and no other
--     line comes soon after `to`: then it's seen beyond that
--   Peaks: pairs: `count` times two bytes, the least and the largest sample (int8, -127 to 127, all channels mixed) of each stretch of `per` samples from the start on;
--     rate: samples a second. count is at most 4096. clipped: a bit for each stretch, the first the lowest of the first byte: one of the samples that were looked
--     at in it was at full scale in a channel (video.peak_finder' FULL; pdog.sound_peaks' is_clipped reads it). fine: the same pairs as int16 (the low byte
--     first, -32767 to 32767), four bytes a stretch. Before is_complete it has the beginning of a short track, and all of a long one coarsely (video.peak_finder):
--     is_whole says that the pairs cover the whole track, and `decoded` how many of the stretches were decoded; the others have the values of the one before
--   Picture: { px, w, h }, as draw.display_list's image takes them, and { at, length }:
--     when it is seen and for how long, or nil; has_alpha: whether it can have transparent pixels.
--     With `planes`, it's draw.video_frame_planes' Planes, already with the turn that the film needs, and px are their words
--
-- Times are seconds from where the video begins, which needn't be 0 in the file. A
-- Number has 53 bits, so a time that comes from here says exactly which frame
-- it was.
local files = require("files.file_system")
local libraries_of = require("video.ffmpeg_libraries")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local pixel_images = require("draw.pixel_image")
local planes = require("draw.video_frame_planes")
local processes = require("sandboxed_process.process")
local rewritten = require("draw.changed_pixels")
local event_loops = require("event_loop")
local source = require("video.media_source")
local styled = require("video.ass_events")

-- For how long a process may calculate until it's ready, for one step, until a question has its answer, and until a film is
-- read once (ms, all threads together).
local START_MS, STEP_MS, MOST_MS, INDEX_MS = 20000, 20000, 120000, 600000
-- What a process may have: addresses, and shared memory. Pictures of 3840x2160 with 10 bits and four threads take 1 GB.
local LIMITS = { max_memory_bytes = 3 * 2 ^ 30, max_shared_memory_bytes = 2 ^ 28 }
--: is(LIMITS, processes.SandboxLimits)
-- The most bytes that all texts of a film may have, and the most problems that are kept.
local MOST_TEXT, MOST_PROBLEMS = 2 ^ 24, 100
-- How many colors a picture of the subtitles has. For how long this side makes their pixels until the program can do something else (ms).
local COLORS, SLICE = 256, 4
-- As many pictures' memory is kept for the next ones.
local GIVEN = 4
-- video.peak_finder' MOST.
local MOST_PEAKS = 4096

local floor, max = math.floor, math.max

-- Of whoever asked for something. A question can lead to others, which have the same one.
local Request = {}
Request.__index = Request
local function new_request() return setmetatable({ is_cancelled = false }, Request) end
function Request:cancel() self.is_cancelled = true end

--: VideoOpenerOptions = { files = files.Files, memory = memories.Memory, root = String, socket = event_loops.WaitableEventLoop, start = Function({ processes.SandboxedProcessOptions }, { Optional(processes.SandboxedProcess), Optional(String) }), now_ms = Function({}, { Number }), libraries = Optional(libraries_of.Libraries) }
--: VideoSource = { path = Optional(String), bytes = Optional(String), enlarged = Optional(Number) }
--: extends(VideoSource, source.MediaSource)
--: Size = { width = Number, height = Number }
--: Pictures = { width = Number, height = Number, rate = Optional(Number), rotation_degrees_clockwise = Number, codec = String, count = Optional(Number) }
--: Sound = { rate = Number, channels = Number, language = String, title = String, codec = String, length = Optional(Number), is_measured = Boolean }
--: Text = { language = String, title = String, codec = String, is_text = Boolean }
--: Drawn = { pixels = memories.UInt32s, width = Number, height = Number, left = Number, top = Number, width_fraction = Number, height_fraction = Number }
--: extends(Drawn, pixel_images.PixelImage)
--: Line = { start_seconds = Number, length = Optional(Number), text = String, parts = List(styled.Part), place = Number, event = String, pictures = List(Drawn) }
--: Chapter = { start_seconds = Number, title = String }
--: Problem = { position_seconds = Optional(Number), error_message = String }
-- tick: `at` in the unit of the file.
--: Picture = { pixels = memories.UInt32s, width = Number, height = Number, at = Number, length = Optional(Number), tick = Number, has_alpha = Boolean, planes = Optional(planes.VideoFramePlanes) }
--: extends(Picture, pixel_images.PixelImage)
--: Answered = Function({ Optional(message.Message), Optional(String) }, {})
-- What a process is asked, as video.sandboxed_video_decoder says. answered: gets the answer when it's done.
--: Question = { word = String, numbers = List(Number), most_ms = Number, before_ms = Number, answered = Answered, request = Request }
-- A process for one track of the film, which is started when it's needed. word, track: what it's told first.
-- num, den: seconds in a tick of it. is_told: the process knows its track.
--: Worker = { word = String, track = Number, num = Number, den = Number, process = Optional(processes.SandboxedProcess), questions = List(Question), is_busy = Boolean, problems = Number, is_told = Boolean }

local Film = {}
Film.__index = Film

-- Asking --------------------------------------------------------------------

local go_on

local function stop(worker)
	--: is(worker, Worker)
	--: returns()
	local process = worker.process
	worker.process = nil
	if process then process:close() end
end

local function finish(self, worker, question, answer, why)
	--: is(self, Film)
	--: is(worker, Worker)
	--: is(question, Question)
	--: is(answer, Optional(message.Message))
	--: is(why, Optional(String))
	--: returns()
	table.remove(worker.questions, 1)
	worker.is_busy = false
	-- Before the next question, which writes over what this one had written. The next one is asked even if `answered` fails.
	local ok, trouble = pcall(function()
		if not question.request.is_cancelled then question.answered(answer, why) end
	end)
	go_on(self, worker)
	if not ok then error(trouble, 0) end
end

local function heard(self, worker, question, answer, why)
	--: is(self, Film)
	--: is(worker, Worker)
	--: is(question, Question)
	--: is(answer, Optional(message.Message))
	--: is(why, Optional(String))
	--: returns()
	if self.is_closed then return end
	local process = worker.process
	if not answer or not process then
		-- The next question gets a new one.
		if process and process:find_exit_error_message() then worker.process = nil end
		return finish(self, worker, question, nil, why)
	end
	local numbers = answer.numbers
	local problems, tick = numbers[7] or 0, numbers[8] or -1
	if problems > worker.problems then
		self.problem_count = self.problem_count + problems - worker.problems
		if #self.problems < MOST_PROBLEMS then
			local problem = { position_seconds = tick ~= -1 and tick * worker.num / worker.den - self.start or nil, error_message = answer.text }
			--: is(problem, Problem)
			self.problems[#self.problems + 1] = problem
		end
	end
	worker.problems = problems
	if numbers[1] == 1 then return finish(self, worker, question, answer) end
	if question.request.is_cancelled then return finish(self, worker, question) end
	if process:get_cpu_ms() - question.before_ms > question.most_ms then
		stop(worker)
		return finish(self, worker, question, nil, "it took too long")
	end
	process:send_request({}, "more", STEP_MS, function(said, trouble) heard(self, worker, question, said, trouble) end)
end

-- Asks the process of the worker, which is there, what this is about, or whatever has to be said to it before.
local function say(self, worker, question)
	--: is(self, Film)
	--: is(worker, Worker)
	--: is(question, Question)
	local process = worker.process
	if not process then return end
	if worker.is_told then
		return process:send_request(question.numbers, question.word, STEP_MS, function(answer, why) heard(self, worker, question, answer, why) end)
	end
	process:send_request({ worker.track }, worker.word, STEP_MS, function(answer, why)
		if not answer then return heard(self, worker, question, nil, why) end
		worker.is_told = true
		say(self, worker, question)
	end)
end

function go_on(self, worker)
	--: is(self, Film)
	--: is(worker, Worker)
	--: returns()
	local file, opts = self.file, self.opts
	if not file or worker.is_busy or self.is_closed then return end
	local question = worker.questions[1]
	while question and question.request.is_cancelled do
		table.remove(worker.questions, 1)
		question = worker.questions[1]
	end
	if not question then return end
	worker.is_busy = true
	local process, why = worker.process, nil
	if not process then
		local work = { module_folder_path = opts.root .. "/lua/", module_name = "video/sandboxed_video_decoder", libraries = { self.library }, input_file = file, readable_file_paths = {},
			limits = LIMITS, max_start_cpu_ms = START_MS }
		--: is(work, processes.SandboxedProcessOptions)
		process, why = opts.start(work)
		if not process then return finish(self, worker, question, nil, why) end
		worker.process, worker.problems, worker.is_told = process, 0, worker.word == "about" or worker.word == "index"
	end
	question.before_ms = process:get_cpu_ms()
	say(self, worker, question)
end

local function ask(self, worker, request, word, numbers, most_ms, answered)
	--: is(self, Film)
	--: is(worker, Worker)
	--: is(request, Request)
	--: is(word, String)
	--: is(numbers, List(Number))
	--: is(most_ms, Number)
	--: is(answered, Answered)
	--: returns()
	if self.is_closed then error("the film is closed") end
	local question = { word = word, numbers = numbers, most_ms = most_ms, before_ms = 0, answered = answered, request = request }
	--: is(question, Question)
	worker.questions[#worker.questions + 1] = question
	-- Never before whoever asks has the request.
	self.opts.socket.schedule(function() go_on(self, worker) end, 0)
end

local function worker_for(word, track, num, den)
	--: is(word, String); is(track, Number); is(num, Number); is(den, Number)
	--: returns(Worker)
	local worker = { word = word, track = track, num = num, den = den, process = nil, questions = {}, is_busy = false, problems = 0, is_told = false }
	--: is(worker, Worker)
	return worker
end

-- Pictures ------------------------------------------------------------------

-- The colors times their alpha, as everything that is drawn has them (draw.raster).
local function multiply(px, count)
	--: is(px, memories.UInt32s)
	--: is(count, Number)
	--: returns()
	for i = 0, count - 1 do
		local v = px:get(i)
		local a = floor(v / 2 ^ 24)
		if a < 255 then
			local r, g, b = floor(v / 65536) % 256, floor(v / 256) % 256, v % 256
			px:set(i, a * 2 ^ 24 + floor(r * a / 255 + 0.5) * 65536 + floor(g * a / 255 + 0.5) * 256 + floor(b * a / 255 + 0.5))
		end
	end
end

--: Shown = Function({ Optional(Picture), Optional(String) }, {})

local function show(self, worker, request, word, tick, size, done, takes_planes)
	--: is(self, Film)
	--: is(worker, Worker)
	--: is(request, Request)
	--: is(word, String)
	--: is(tick, Number)
	--: is(size, Size)
	--: is(done, Shown)
	--: is(takes_planes, Optional(Boolean))
	--: returns(Request)
	local w, h = size.width, size.height
	if not (w >= 1 and h >= 1 and w % 1 == 0 and h % 1 == 0 and w * h * 4 <= LIMITS.max_shared_memory_bytes) then
		error("a picture can't be " .. w .. "x" .. h .. " large")
	end
	-- What is beyond all times of files is before or after all pictures.
	tick = max(-message.MAX_INTEGER, math.min(message.MAX_INTEGER, tick))
	ask(self, worker, request, word, { tick, w, h, takes_planes and 1 or 0 }, MOST_MS, function(answer, why)
		local process = worker.process
		if not answer or not process then return done(nil, why) end
		local numbers = answer.numbers
		local is = numbers[4]
		if is == 2 then return done(nil) end
		local format, own, size_of = nil, nil, w * h * 4
		--: is(format, Optional(planes.VideoFrameFormat)); is(own, Optional(planes.VideoFramePlanes))
		if is == 3 then
			format = planes.unpack_format(numbers[5] or 0, numbers[6] or 0)
			size_of = format and planes.calculate_layout(format).size_bytes or math.huge
			if not takes_planes or size_of > LIMITS.max_shared_memory_bytes then return done(nil, "the frame can't be read") end
		end
		local px = self:room(math.ceil(size_of / 4))
		if not process:read_from_shared_memory(0, px:bytes()) then return done(nil, "the frame can't be read") end
		if is == 1 then multiply(px, w * h) end
		if format then
			own = { sample_data = px, clockwise_quarter_turns = (self.pictures and self.pictures.rotation_degrees_clockwise or 0) / 90, width = format.width, height = format.height, bits_per_sample = format.bits_per_sample, unused_low_bits = format.unused_low_bits, chroma_sample_stride = format.chroma_sample_stride, chroma_shift_x = format.chroma_shift_x,
				chroma_shift_y = format.chroma_shift_y, chroma_siting_x = format.chroma_siting_x, chroma_siting_y = format.chroma_siting_y, matrix_index = format.matrix_index, has_full_range = format.has_full_range }
		end
		local at, length = numbers[2] or 0, numbers[3] or -1
		done({ pixels = px, width = format and format.width or w, height = format and format.height or h, planes = own, has_alpha = is == 1, tick = at, at = at * worker.num / worker.den - self.start,
			length = length >= 0 and length * worker.num / worker.den or nil })
	end)
	return request
end

-- The process for the pictures, and the size that they get.
local function looking(self, size)
	--: is(self, Film)
	--: is(size, Optional(Size))
	--: returns(Worker, Size)
	local pictures, worker = self.pictures, self.looking
	if not pictures or not worker then error("this film has no pictures") end
	return worker, size or { width = pictures.width, height = pictures.height }
end

local function tick_at(self, worker, at)
	--: is(self, Film)
	--: is(worker, Worker)
	--: is(at, Number)
	--: returns(Number)
	local ticks = (at + self.start) * worker.den / worker.num
	-- The time of a picture is this picture, although a Number rounds it.
	return floor(ticks + 1e-6 + math.abs(ticks) * 1e-15)
end

function Film:picture(at, done, size, takes_planes)
	--: is(at, Number)
	--: is(done, Shown)
	--: is(size, Optional(Size))
	--: is(takes_planes, Optional(Boolean))
	--: returns(Request)
	local worker, its_size = looking(self, size)
	return show(self, worker, new_request(), "at", tick_at(self, worker, at), its_size, done, takes_planes)
end

function Film:key_picture(at, done, size, takes_planes)
	--: is(at, Number)
	--: is(done, Shown)
	--: is(size, Optional(Size))
	--: is(takes_planes, Optional(Boolean))
	--: returns(Request)
	local worker, its_size = looking(self, size)
	return show(self, worker, new_request(), "key", tick_at(self, worker, at), its_size, done, takes_planes)
end

function Film:picture_after(picture, done, size, takes_planes)
	--: is(picture, Picture)
	--: is(done, Shown)
	--: is(size, Optional(Size))
	--: is(takes_planes, Optional(Boolean))
	--: returns(Request)
	local worker, its_size = looking(self, size)
	return show(self, worker, new_request(), "after", picture.tick, its_size, done, takes_planes)
end

function Film:picture_before(picture, done, size, takes_planes)
	--: is(picture, Picture)
	--: is(done, Shown)
	--: is(size, Optional(Size))
	--: is(takes_planes, Optional(Boolean))
	--: returns(Request)
	local worker, its_size = looking(self, size)
	return show(self, worker, new_request(), "at", picture.tick - 1, its_size, function(found, why)
		-- Before the first there's none, and then the first is what is seen.
		if found and found.tick >= picture.tick then return done(nil) end
		done(found, why)
	end, takes_planes)
end

function Film:cover(done, size)
	--: is(done, Shown)
	--: is(size, Optional(Size))
	--: returns(Request)
	local worker, own = self.covering, self.cover_size
	if not worker or not own then error("this film has no cover") end
	return show(self, worker, new_request(), "at", 0, size or own, done)
end

-- The index -----------------------------------------------------------------

--: Counted = Function({ Optional(Number), Optional(String) }, {})

-- done(ticks, why): the times of all pictures.
local function with_index(self, request, done)
	--: is(self, Film)
	--: is(request, Request)
	--: is(done, Function({ Optional(memories.Doubles), Optional(String) }, {}))
	--: returns()
	local looker, pictures = self.looking, self.pictures
	if not looker or not pictures then error("this film has no pictures") end
	if self.ticks then
		-- `done` is never called before whoever asks has the request.
		self.opts.socket.schedule(function()
			if not request.is_cancelled then done(self.ticks) end
		end, 0)
		return
	end
	local indexer = self.indexing or worker_for("index", looker.track, looker.num, looker.den)
	self.indexing = indexer
	ask(self, indexer, request, "index", { indexer.track }, INDEX_MS, function(answer, why)
		-- Of two that asked before there was one.
		if self.ticks then return done(self.ticks) end
		local process = indexer.process
		if not answer or not process then return done(nil, why) end
		local count = answer.numbers[2] or 0
		local is_right = count >= 0 and count * 8 <= LIMITS.max_shared_memory_bytes
		local ticks = self.opts.memory.Doubles(is_right and count or 0)
		if not is_right or not process:read_from_shared_memory(0, ticks:bytes()) then return done(nil, "the frame timestamps can't be read") end
		stop(indexer)
		self.ticks, pictures.count = ticks, count
		done(ticks)
	end)
end

function Film:count_pictures(done)
	--: is(done, Counted)
	--: returns(Request)
	local request = new_request()
	with_index(self, request, function(ticks, why) done(ticks and ticks:size(), why) end)
	return request
end

function Film:picture_number(n, done, size)
	--: is(n, Number)
	--: is(done, Shown)
	--: is(size, Optional(Size))
	--: returns(Request)
	local worker, its_size = looking(self, size)
	local request = new_request()
	with_index(self, request, function(ticks, why)
		if not ticks then return done(nil, why) end
		if not (n >= 0 and n < ticks:size() and n % 1 == 0) then return done(nil, "there is no frame " .. n) end
		local tick = ticks:get(n)
		if tick % 1 ~= 0 then return done(nil, "the frame timestamps are invalid") end
		show(self, worker, request, "at", tick, its_size, done)
	end)
	return request
end

-- Sound ---------------------------------------------------------------------

--: Heard = Function({ Optional(memories.Floats), Optional(String) }, {})

function Film:sound(n, from, count, done)
	--: is(n, Number)
	--: is(from, Number)
	--: is(count, Number)
	--: is(done, Heard)
	--: returns(Request)
	local sound, worker = self.sounds[n], self.listening[n]
	if not sound or not worker then error("this film has no sound " .. n) end
	local size = count * sound.channels
	if not (from >= 0 and from % 1 == 0 and from < 2 ^ 50) then error("there is no sample " .. from) end
	if not (count >= 1 and count % 1 == 0 and size * 4 <= LIMITS.max_shared_memory_bytes) then error("samples can't be given " .. count .. " at once") end
	local request = new_request()
	ask(self, worker, request, "samples", { from, count }, MOST_MS, function(answer, why)
		local process = worker.process
		if not answer or not process then return done(nil, why) end
		local floats = self.opts.memory.Floats(size)
		if not process:read_from_shared_memory(0, floats:bytes()) then return done(nil, "the audio can't be read") end
		local ends_at = answer.numbers[2] or -1
		if ends_at >= 0 then sound.length, sound.is_measured = ends_at / sound.rate, true end
		done(floats)
	end)
	return request
end

--: Peaks = {
--:   pairs = String,
--:   clipped = String,
--:   fine = String,
--:   count = Number,
--:   per = Number,
--:   rate = Number,
--:   is_complete = Boolean,
--:   covers_full_track = Boolean,
--:   decoded = Number,
--: }
--: Measured = Function({ Optional(Peaks), Optional(String) }, {})

function Film:peaks(n, told)
	--: is(n, Number)
	--: is(told, Measured)
	--: returns(Request)
	local sound, listener = self.sounds[n], self.listening[n]
	if not sound or not listener then error("this film has no sound " .. n) end
	local worker = self.measuring[n] or worker_for("sound", listener.track, listener.num, listener.den)
	self.measuring[n] = worker
	local request = new_request()
	local expected = floor((sound.length or self.length or 0) * sound.rate)
	local function some()
		ask(self, worker, request, "peaks", { expected }, MOST_MS, function(answer, why)
			local process = worker.process
			if not answer or not process then return told(nil, why) end
			local numbers = answer.numbers
			local count, per, rate = numbers[2] or 0, numbers[3] or 0, numbers[5] or 0
			local is_right = count >= 0 and count <= MOST_PEAKS and count % 1 == 0 and per >= 1 and rate >= 1
			local bits = math.ceil(count / 8)
			local room = self.opts.memory.Bytes(is_right and 6 * count + bits or 0)
			if not is_right or count > 0 and not process:read_from_shared_memory(0, room) then
				stop(worker)
				return told(nil, "the audio can't be read")
			end
			local is_complete = numbers[4] == 1
			if is_complete then stop(worker) end
			told({ pairs = room:text(0, 2 * count), clipped = room:text(2 * count, bits), fine = room:text(2 * count + bits, 4 * count), count = count, per = per, rate = rate, is_complete = is_complete, covers_full_track = is_complete or numbers[4] == 2, decoded = numbers[6] or count })
			if not is_complete and not request.is_cancelled then some() end
		end)
	end
	some()
	return request
end


-- Subtitles -----------------------------------------------------------------

--: Told = Function({ Optional(List(Line)), Optional(String) }, {})

--: Unpainted = { drawn = Drawn, from = Number }
--   A picture whose pixels are still to be made. from: where its bytes begin

-- What "between" of video.sandboxed_video_decoder wrote, from the tick `start` on. room: all of it, whose text ends before `texts`.
-- nothing: some memory, which its pictures have until paint() has made their own.
local function read_lines(room, texts, start, worker, nothing)
	--: is(nothing, memories.UInt32s)
	--: is(room, memories.Bytes)
	--: is(texts, Number)
	--: is(start, Number)
	--: is(worker, Worker)
	--: returns(Optional(List(Line)), Optional(List(Unpainted)))
	local list, unpainted, all = {}, {}, room:text(0, texts)
	local pixels_at = texts
	--: is(list, List(Line))
	--: is(unpainted, List(Unpainted))
	local head, at = all:match("^(%Z*)%z()")
	local styles = styled.styles(head or "")
	while at and at <= #all do
		local from, length, event, count, after = all:match("^(%-?%d+)%z(%-?%d+)%z(%Z*)%z(%d+)%z()", at)
		local tick, ticks, how_many = tonumber(from), tonumber(length), tonumber(count)
		if not tick or not ticks or not event or not how_many then return nil end
		local one = how_many == 0 and styled.styled(event, styles) or { text = "", parts = {}, place = 2, event = "" }
		--: is(one, styled.Styled)
		local line = { start_seconds = tick * worker.num / worker.den - start, length = ticks >= 0 and ticks * worker.num / worker.den or nil,
			text = one.text, parts = one.parts, place = one.place, event = event, pictures = {} }
		--: is(line, Line)
		for _ = 1, how_many do
			local left, top, width, height, w, h, next_at = all:match("^(%-?%d+%.%d+)%z(%-?%d+%.%d+)%z(%-?%d+%.%d+)%z(%-?%d+%.%d+)%z(%d+)%z(%d+)%z()", after)
			local wide, high = tonumber(w), tonumber(h)
			if not wide or not high or wide < 1 or high < 1 or pixels_at + wide * high + COLORS * 4 > room:size() then return nil end
			local drawn = { pixels = nothing, width = wide, height = high, left = tonumber(left) or 0, top = tonumber(top) or 0, width_fraction = tonumber(width) or 0,
				height_fraction = tonumber(height) or 0 }
			--: is(drawn, Drawn)
			local later = { drawn = drawn, from = pixels_at }
			--: is(later, Unpainted)
			line.pictures[#line.pictures + 1], unpainted[#unpainted + 1] = drawn, later
			pixels_at, after = pixels_at + wide * high + COLORS * 4, next_at
		end
		-- Those that only draw something have no text.
		if line.text ~= "" or how_many > 0 then list[#list + 1] = line end
		at = after
	end
	return at and list or nil, unpainted
end

-- Makes the pixels of all pictures in the list, a few rows at a time.
local function paint(self, room, list, request, done)
	--: is(self, Film)
	--: is(room, memories.Bytes)
	--: is(list, List(Unpainted))
	--: is(request, Request)
	--: is(done, Function({}, {}))
	--: returns()
	local opts, number, y = self.opts, 1, 0
	local colors = opts.memory.UInt32s(COLORS)
	local function some()
		if request.is_cancelled or self.is_closed then return end
		local until_ = opts.now_ms() + SLICE
		while true do
			local one = list[number]
			if not one then return done() end
			local drawn = one.drawn
			local w, h, from = drawn.width, drawn.height, one.from
			if y == 0 then
				drawn.pixels = opts.memory.UInt32s(w * h)
				colors:bytes():copy(0, room, from + w * h, COLORS * 4)
				multiply(colors, COLORS)
			end
			local px = drawn.pixels
			while y < h do
				local at = y * w
				for i = at, at + w - 1 do px:set(i, colors:get(room:get(from + i))) end
				y = y + 1
				if y % 16 == 0 and y < h and opts.now_ms() >= until_ then return opts.socket.schedule(some, 0) end
			end
			number, y = number + 1, 0
		end
	end
	some()
end

function Film:lines(n, from, to, done)
	--: is(n, Number)
	--: is(from, Number)
	--: is(to, Number)
	--: is(done, Told)
	--: returns(Request)
	local text, worker = self.texts[n], self.reading[n]
	if not text or not worker then error("this film has no subtitles " .. n) end
	if not (from <= to) then error("there is nothing from " .. from .. " to " .. to) end
	local function tick(at)
		--: is(at, Number)
		--: returns(Number)
		return max(-message.MAX_INTEGER, math.min(message.MAX_INTEGER, tick_at(self, worker, at)))
	end
	local request = new_request()
	-- One tick more, as `to` can be in the middle of one.
	ask(self, worker, request, "between", { tick(from), tick(to) + 1 }, MOST_MS, function(answer, why)
		local process = worker.process
		if not answer or not process then return done(nil, why) end
		local size, texts = answer.numbers[2] or -1, answer.numbers[3] or -1
		local is_right = texts >= 0 and size >= texts and size <= LIMITS.max_shared_memory_bytes and size % 1 == 0 and texts % 1 == 0
		local room = self.opts.memory.Bytes(is_right and size or 0)
		local all, unpainted = nil, nil
		if is_right and process:read_from_shared_memory(0, room) then all, unpainted = read_lines(room, texts, self.start, worker, self.opts.memory.UInt32s(0)) end
		if not all then return done(nil, "the subtitles can't be read") end
		local list = {}
		--: is(list, List(Line))
		for _, line in ipairs(all) do
			if line.start_seconds < to and (not line.length or line.start_seconds + line.length > from) then list[#list + 1] = line end
		end
		paint(self, room, unpainted or {}, request, function() done(list) end)
	end)
	return request
end

-- Opening -------------------------------------------------------------------

function Film:give(px)
	--: is(px, memories.UInt32s)
	--: returns()
	local first = self.given[1]
	if first and first:size() ~= px:size() then self.given = {} end
	if #self.given < GIVEN then self.given[#self.given + 1] = px end
end

function Film:room(count)
	--: is(count, Number)
	--: returns(memories.UInt32s)
	local first = self.given[1]
	if first and first:size() == count then
		local again = table.remove(self.given) or first
		rewritten.mark_changed(again)
		return again
	end
	return self.opts.memory.UInt32s(count)
end

function Film:stop_idle_processes()
	self.given = {}
	for _, all in ipairs({ { self.asking, self.looking or self.asking, self.covering or self.asking, self.indexing or self.asking }, self.listening, self.reading }) do
		for _, worker in ipairs(all) do
			if not worker.is_busy and not worker.questions[1] then stop(worker) end
		end
	end
end

function Film:close()
	if self.is_closed then return end
	self.is_closed = true
	for _, worker in ipairs({ self.asking, self.looking or self.asking, self.covering or self.asking, self.indexing or self.asking }) do stop(worker) end
	for _, worker in ipairs(self.listening) do stop(worker) end
	for _, worker in ipairs(self.reading) do stop(worker) end
	for _, worker in pairs(self.measuring) do stop(worker) end
	local file = self.file
	if file then file:close() end
	self.file = nil
end

-- What "about" of video.sandboxed_video_decoder wrote, one value after the other.
local Reader = {}
Reader.__index = Reader

function Reader:text()
	--: returns(String)
	local text, after = self.all:match("^(%Z*)%z()", self.at)
	if not text or not after then error("the decoder returned invalid data", 0) end
	self.at = after
	return text
end

-- Whole, but maybe larger than any that is exact.
function Reader:number()
	local text = self:text()
	if not text:match("^%-?%d+$") or #text > 20 then error("the decoder returned invalid data", 0) end
	return tonumber(text) or 0
end

-- What FFmpeg says instead of a time that it doesn't know.
local NONE = -2 ^ 63

local function read_about(self, all)
	--: is(self, Film)
	--: is(all, String)
	--: returns()
	local reader = setmetatable({ all = all, at = 1 }, Reader)
	local function seconds(ticks, num, den)
		--: is(ticks, Number); is(num, Number); is(den, Number)
		--: returns(Optional(Number))
		if ticks == NONE or num <= 0 or den <= 0 then return nil end
		return ticks * num / den
	end
	local function track(word, number, num, den)
		--: is(word, String); is(number, Number); is(num, Number); is(den, Number)
		--: returns(Worker)
		if num <= 0 or den <= 0 or number < 0 then error("the decoder returned invalid data", 0) end
		return worker_for(word, number, num, den)
	end
	local function fits(w, h)
		--: is(w, Number); is(h, Number)
		--: returns(Boolean)
		return w >= 1 and h >= 1 and w * h * 4 <= LIMITS.max_shared_memory_bytes
	end
	local function problem(why)
		--: is(why, String)
		--: returns()
		local one = { position_seconds = nil, error_message = why }
		--: is(one, Problem)
		self.problems[#self.problems + 1] = one
		self.problem_count = self.problem_count + 1
	end
	while reader.at <= #all do
		local kind = reader:text()
		if kind == "film" then
			self.start = seconds(reader:number(), 1, 1e6) or 0
			self.length = seconds(reader:number(), 1, 1e6)
			self.format = reader:text()
		elseif kind == "pictures" then
			local worker = track("pictures", reader:number(), reader:number(), reader:number())
			local w, h, wide, high = reader:number(), reader:number(), reader:number(), reader:number()
			local rate_num, rate_den = reader:number(), reader:number()
			local length, turned, codec = seconds(reader:number(), worker.num, worker.den), reader:number(), reader:text()
			-- Pixels that aren't square: so that nothing is lost, one side gets longer. What is said to be longer than eight times is wrong.
			if wide > 0 and high > 0 and wide / high <= 8 and high / wide <= 8 then
				local seen_w, seen_h = max(w, floor(w * wide / high + 0.5)), max(h, floor(h * high / wide + 0.5))
				if fits(seen_w, seen_h) then w, h = seen_w, seen_h end
			end
			if fits(w, h) then
				self.looking = worker
				self.pictures = { width = w, height = h, rate = rate_num > 0 and rate_den > 0 and rate_num / rate_den or nil, rotation_degrees_clockwise = turned,
					codec = codec, count = nil }
				self.length = self.length or length
			else
				problem("a resolution of " .. w .. " × " .. h .. " px isn't supported")
			end
		elseif kind == "cover" then
			local worker = track("pictures", reader:number(), reader:number(), reader:number())
			local w, h = reader:number(), reader:number()
			if not self.covering and fits(w, h) then
				self.covering, self.cover_size, self.has_cover = worker, { width = w, height = h }, true
			end
		elseif kind == "sound" then
			local worker = track("sound", reader:number(), reader:number(), reader:number())
			local sound = { rate = reader:number(), channels = reader:number(), length = seconds(reader:number(), worker.num, worker.den) or self.length,
				language = reader:text(), title = reader:text(), codec = reader:text(), is_measured = false }
			--: is(sound, Sound)
			local channels = sound.channels
			if sound.rate >= 1 and sound.rate <= 2 ^ 24 and (channels == 1 or channels == 2 or channels == 6 or channels == 8) then
				self.sounds[#self.sounds + 1] = sound
				self.listening[#self.listening + 1] = worker
			else
				problem("a sample rate of " .. sound.rate .. " Hz isn't supported")
			end
		elseif kind == "text" then
			local number, num, den = reader:number(), reader:number(), reader:number()
			local text = { is_text = reader:number() == 1, language = reader:text(), title = reader:text(), codec = reader:text() }
			--: is(text, Text)
			self.texts[#self.texts + 1] = text
			self.reading[#self.reading + 1] = track("lines", number, num, den)
		elseif kind == "chapter" then
			local at = seconds(reader:number(), reader:number(), reader:number())
			local chapter = { start_seconds = (at or 0) - self.start, title = reader:text() }
			--: is(chapter, Chapter)
			self.chapters[#self.chapters + 1] = chapter
		elseif kind == "about" then
			local key = reader:text()
			self.metadata_tags[key] = reader:text()
		else
			error("the decoder returned invalid data", 0)
		end
	end
	if not self.pictures and not self.sounds[1] then
		if not self.texts[1] then error("it contains no pictures, sounds or subtitles", 0) end
		-- A file of subtitles counts from where its film begins, and not from its first line.
		self.start = 0
	end
end

--: VideoOpenedCallback = Function({ Optional(Film), Optional(String) }, {})

local function films(opts)
	--: is(opts, VideoOpenerOptions)
	--: returns(Function({ VideoSource, VideoOpenedCallback }, {}))
	local memory = opts.memory
	local function full_of(libraries)
		--: is(libraries, Optional(libraries_of.Libraries))
		--: returns(Optional(String), Optional(String))
		if not libraries then return "ffmpeg" end
		return libraries.find_full_library()
	end
	local function open(from, done)
		--: is(from, VideoSource)
		--: is(done, VideoOpenedCallback)
		--: returns()
		local file, trouble = source(opts.files, from)
		if not file then
			opts.socket.schedule(function() done(nil, trouble) end, 0)
			return
		end
		-- With the small library first, as most of what is opened is sound or no film at all. Without the full one, whatever the small one can do has to be enough.
		local full, missing = full_of(opts.libraries)
		local small = opts.libraries and opts.libraries.minimal_library
		local function open_with(library)
			--: is(library, String)
			--: returns()
			-- start: where the film begins in its own time (seconds). library: which FFmpeg reads it (linux.lua). file: open until it's closed. asking: the process that said what
			-- is in it, which then finds the pictures. looking, covering, indexing, listening, reading: for the pictures, the cover, the
			-- index, each sound and each of the texts. ticks: when each picture is seen.
			local self = setmetatable({ opts = opts, library = library, file = file, is_closed = false, start = 0, length = nil, format = "", given = {}, pictures = nil, sounds = {}, texts = {},
				chapters = {}, metadata_tags = {}, has_cover = false, cover_size = nil, problems = {}, problem_count = 0, asking = worker_for("about", -1, 1, 1),
				looking = nil, covering = nil, indexing = nil, listening = {}, reading = {}, measuring = {}, ticks = nil }, Film)
			--: is(self.length, Optional(Number)); is(self.pictures, Optional(Pictures)); is(self.sounds, List(Sound))
			--: is(self.texts, List(Text)); is(self.chapters, List(Chapter)); is(self.metadata_tags, Map(String, String)); is(self.problems, List(Problem))
			--: is(self.cover_size, Optional(Size)); is(self.looking, Optional(Worker)); is(self.covering, Optional(Worker))
			--: is(self.indexing, Optional(Worker)); is(self.listening, List(Worker)); is(self.reading, List(Worker)); is(self.measuring, Map(Number, Worker)); is(self.ticks, Optional(memories.Doubles))
			local asking = self.asking
			local is_small = library == small
			ask(self, asking, new_request(), "about", { is_small and 1 or 0 }, MOST_MS, function(answer, why)
				local process, lacks = asking.process, answer and answer.numbers[3] or 0
				if is_small and full and (not answer or lacks > 0) then
					self.file = nil
					self:close()
					return open_with(full)
				end
				if lacks == 2 then
					why = missing
				elseif not answer and is_small then
					why = (why or "it can't be read") .. ". " .. (missing or "")
				elseif not answer and opts.libraries then
					why = opts.libraries.broken(library, why or "") or why
				elseif answer and process then
					local size = answer.numbers[2] or 0
					local is_right = size >= 0 and size <= MOST_TEXT
					local room = memory.Bytes(is_right and size or 0)
					is_right = is_right and process:read_from_shared_memory(0, room)
					local ok, wrong = pcall(function()
						if not is_right then error("the decoder returned invalid data", 0) end
						read_about(self, room:text(0, size))
					end)
					local worker = self.looking
					if ok and worker then
						-- It has the film open already.
						worker.process, asking.process = process, nil
					elseif ok then
						stop(asking)
					end
					if ok then return done(self) end
					why = wrong
				end
				self:close()
				done(nil, why)
			end)
		end
		local first = small or full
		if first then return open_with(first) end
		file:close()
		opts.socket.schedule(function() done(nil, missing) end, 0)
	end
	return open
end

return films
