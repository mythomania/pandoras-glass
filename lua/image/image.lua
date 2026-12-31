-- Pictures from files: JPEG, PNG, WebP, AVIF, GIF, TIFF, BMP and what else FFmpeg reads. It does so in locked processes
-- (sandboxed_process.process, image.sandboxed_image_decoder), and if one of those dies or takes too long, that's an error here. docs/media.md has the reasons.
--
--   pictures(opts) -> { open, read }; opts: { files, memory, socket, root, start, now_ms, libraries }: as video.video has them. The small FFmpeg reads
--     all pictures. The full one is only for the first picture of a film, which can be had here, too. drawings: what draws files without pixels, or nil: a Drawings, whose module of a locked process
--     answers the same questions as image.sandboxed_image_decoder. containers: what takes the image out of a file that holds one in another format, or nil: a image.flattened_reading
--   open(from, done): from: { path } or { bytes }. done(picture, why) gets the Picture, or nil and why. Whoever has one closes it: it
--     has an open file, and it can have a process that keeps the picture decoded
--     open(from, done, known): with what is known of it from an earlier time, a Known, done has it at once, and it's only decoded when something is read. If it turns out to be another one,
--     reading fails. format, lengths, profile and problem are there after the first time that something was read
--   read(from, options, done): opens it, reads it once and closes it. For many pictures at once, such as a list. options: as Picture:read's
--
-- Nothing here waits. `done` is called while the program waits for something else; and what asks gives back a request,
-- whose cancel() makes that nobody hears of it any more. At most four processes work at a time, and the others wait their turn, in the
-- order in which they were asked for.
--
--   Picture:
--     width, height: as it's meant to be seen, which can be turned from how it's stored
--     format: as FFmpeg calls it, such as "mjpeg", "png" and "av1"
--     count: how many pictures it has, one after the other; lengths: how long each is seen (seconds), or nil if there's only one
--     finest: 0, or below that if it has no pixels: it can be read 2^-finest times as large as it is, and is as sharp then. image.mipmap_tiles
--     enlarged: how many times as large as its file says width and height are, 1 unless `from` had `enlarged` and it has no pixels. `finest` is 0 then
--     has_alpha: whether it can have transparent pixels
--     profile: the ICC profile, a String, or nil
--     bits: per color, as it's stored, 32 for numbers with a point; is_gray: it has no other colors
--     numbers: its colors by the numbers of ITU-T H.273, "primaries curve", if they aren't sRGB and no profile says what they are; or nil
--     problem: that a part of it may be broken, of the first one if there are several, or why its colors aren't exact, or what of the file isn't shown; or nil
--     shows_preview: it's only a small preview of the image, as its file holds no other; `problem` says so
--     is_packed: it's the image inside a file of another format (opts.containers), so the file itself isn't one that the reader of `format` takes
--     read(options, done): done(image, why). options, all optional:
--       number: which of its pictures, from 0
--       part: { x, y, width, height }: only this part of it
--       size: { width, height } of the image; or fit: { width, height }: as large as it fits in there, but not larger than the part is, if it has pixels
--       is_mean: true: where it gets smaller, each pixel is the mean of those that it covers, and nothing beside the part is needed for it
--       is_stored: true for the colors as they are in the file, whatever they mean, and not multiplied by the alpha: for a program that
--         changes the picture. An image like that isn't one to draw
--       is_deep: true: as is_stored, but with 16 bits per color, in `deep` of the image: red, green, blue and alpha of each pixel. Its `px` is empty. The size can't be a different one
--     close(): what was asked for and isn't there yet never comes
--   Image: { px, w, h }, as draw.list's image takes them; and { number, length, lengths }; and { width, height }: the picture's; and of: a Known, for the next time that it's opened
--
-- An image has the colors of sRGB with 8 bits. More bits in the file are rounded, unless `is_deep` is asked for.
local colors = require("image.colors")
local files = require("files.file_system")
local finishing = require("image.display_conversion")
local turned = require("image.orientation")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local processes = require("sandboxed_process.process")
local raster = require("draw.raster")
local event_loops = require("event_loop")
local libraries_of = require("video.libraries")
local source = require("video.video_source")

local floor, max, min = math.floor, math.max, math.min

-- For how long a process may calculate until it's ready, and for one question (ms, all threads together).
local START_MS, STEP_MS = 20000, 120000
-- What a process may have: addresses, and shared memory. The largest pictures need 4 bytes for each pixel in one piece, and some for the file.
local LIMITS = { max_memory_bytes = 2 ^ 32, max_shared_memory_bytes = 2 ^ 27 }
--: is(LIMITS, processes.SandboxLimits)
-- How many processes work at a time. Beyond that, one that has nothing to do is ended for another one. Only those of animations stay, up to MOST_MOVING in all, since a new one would
-- have to decode everything from the first picture again.
local PROCESSES, MOST_MOVING = 4, 12
-- The most pixels that a process gives at once, and that an image has.
local BAND, MOST = 2 ^ 22, 2 ^ 28
-- For how long this side calculates until the program can do something else (ms), and after how many pixels it looks.
local SLICE, LOOK = 4, 65536
local MOST_TEXT = 2 ^ 25
-- Of a drawing. With it, a tile of image.mipmap_tiles is made of whole pixels.
local FINEST = -9

--: ImageReaderOptions = { files = files.Files, memory = memories.Memory, root = String, socket = event_loops.WaitableEventLoop, start = Function({ processes.SandboxedProcessOptions }, { Optional(processes.SandboxedProcess), Optional(String) }), now_ms = Function({}, { Number }), libraries = Optional(libraries_of.Libraries), drawings = Optional(VectorImageRenderer), containers = Optional(EmbeddedImageExtractor) }
-- begins: whether a file that begins with these bytes holds an image. take(file, fit, done): done(bytes, why, taken): the file of that image. fit: of a Picture that is read once: a small one is enough for this
--: ExtractedImageInfo = { note = Optional(String), width = Optional(Number), height = Optional(Number) }
--: EmbeddedImageExtractor = { can_extract_from = Function({ String }, { Boolean }), extract_image = Function({ files.File, Optional(ImageSize), Function({ Optional(String), Optional(String), Optional(ExtractedImageInfo) }, {}) }, {}) }
-- begins: whether a file that begins with these bytes is one. prepare: its process has said what it lacks: puts it together with the file, for another process. read: for pictures in it, or nil if it is itself
-- in another one, as that could go on without end
--: ReadEmbeddedImage = Function({ String, ImageSize, Function({ Optional(Image) }, {}) }, {})
--: VectorImageRenderer = { module = String, limits = processes.SandboxLimits, step_ms = Number, matches_first_bytes = Function({ String }, { Boolean }), prepare = Function({ String, String, Optional(ReadEmbeddedImage), Function({ String }, {}) }, {}) }
--: ImageSize = { width = Number, height = Number }
--: ImageRectangle = { x = Number, y = Number, width = Number, height = Number }
--: extends(ImageRectangle, turned.Area)
--: local Limits = processes.SandboxLimits
--: ImageReadOptions = { frame_number = Optional(Number), crop_rectangle = Optional(ImageRectangle), output_size = Optional(ImageSize), max_output_size = Optional(ImageSize), should_keep_stored_colors = Optional(Boolean), should_average_pixels = Optional(Boolean), should_read_16_bit_channels = Optional(Boolean) }
--: ImageInfo = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Optional(Number) }
--: Image = { rgba16_pixels = Optional(memories.UInt16s), px = memories.UInt32s, w = Number, h = Number, frame_number = Number, frame_duration_seconds = Optional(Number), frame_durations_seconds = Optional(List(Number)), full_width = Number, full_height = Number, image_info = Optional(ImageInfo) }
--: extends(Image, raster.Image)

-- Of whoever asked for something. ends: what cancelling does besides, or nil.
local Request = {}
Request.__index = Request

local function new_request()
	--: returns(Request)
	return setmetatable({ is_canceled = false, on_cancel = nil }, Request)
end
function Request:cancel()
	if self.is_canceled then return end
	self.is_canceled = true
	local ends = self.on_cancel
	if ends then ends() end
end

local Picture = {}
Picture.__index = Picture

--: ImageReadCallback = Function({ Optional(Image), Optional(String) }, {})
-- run: does it, with a process that knows the picture, and calls the function when it's done, whatever came of it. failed: gets why
-- it couldn't begin.
--: Job = { request = Request, fit = Optional(ImageSize), run = Function({ processes.SandboxedProcess, Function({}, {}) }, {}), failed = Function({ Optional(String) }, {}) }
-- All pictures of a program. waiting: those that have jobs, in the order of these. working: how many processes there are.
--: Pool = { opts = ImageReaderOptions, waiting = List(Picture), working = List(Picture) }

local go_on

-- Processes -----------------------------------------------------------------

local function remove(list, picture)
	--: is(list, List(Picture))
	--: is(picture, Picture)
	--: returns()
	for i = #list, 1, -1 do
		if list[i] == picture then table.remove(list, i) end
	end
end

local function stop(self)
	--: is(self, Picture)
	--: returns()
	local process = self.process
	self.process = nil
	remove(self.pool.working, self)
	if process then process:close() end
end

-- What "about" of image.sandboxed_image_decoder wrote.
local function read_about(self, all, profile)
	--: is(self, Picture)
	--: is(all, String)
	--: is(profile, Optional(String))
	--: returns()
	local list = {}
	--: is(list, List(String))
	for text in all:gmatch("(%Z*)%z") do list[#list + 1] = text end
	local w, h, way = tonumber(list[1]), tonumber(list[2]), tonumber(list[3])
	if not w or not h or not way or not (w >= 1 and h >= 1 and w <= 2 ^ 24 and h <= 2 ^ 24 and w % 1 == 0 and h % 1 == 0 and w * h <= 2 ^ 32)
		or not (way >= 1 and way <= 8 and way % 1 == 0) or #list ~= 11 then
		error("the decoder returned invalid data", 0)
	end
	local lengths = {}
	--: is(lengths, List(Number))
	for length in (list[8] or ""):gmatch("%S+") do
		local seconds = tonumber(length)
		lengths[#lengths + 1] = seconds and seconds >= 0 and seconds < 2 ^ 32 and seconds or 0
	end
	local known = self.expected_image_info
	local width, height = way > 4 and h or w, way > 4 and w or h
	if known and (known.width ~= width or known.height ~= height or known.frame_count ~= max(1, #lengths) or known.has_alpha ~= (list[4] == "1")) then error("the file now contains a different image", 0) end
	self.stored_width, self.stored_height, self.exif_orientation = w, h, way
	self.width, self.height = width, height
	self.has_alpha, self.has_separate_alpha, self.format = list[4] == "1", list[5] == "1", list[6] or ""
	self.frame_count, self.frame_durations_seconds = max(1, #lengths), #lengths > 1 and lengths or nil
	self.display_warning, self.icc_profile_bytes = list[7] ~= "" and list[7] or nil, profile
	self.bits_per_channel, self.is_grayscale, self.cicp_color_codes = tonumber(list[9]) or 8, list[10] == "1", not profile and (list[11] or ""):match("^%d+ %d+$") or nil
	self.color_conversion = nil
	if profile then
		local change, error_message = colors.colors(profile, self.pool.opts.memory)
		self.color_conversion = change
		if error_message then self.display_warning = self.display_warning or "its colors may be inaccurate: " .. error_message end
	end
end

-- Has the process say what is in the file, then goes on. done(why, lacks, wants): lacks: as "about" of image.sandboxed_image_decoder says it; wants: what `prepare` of Drawings gets, or nil.
local function look(self, process, fit, done)
	--: is(self, Picture)
	--: is(process, processes.SandboxedProcess)
	--: is(fit, Optional(ImageSize))
	--: is(done, Function({ Optional(String), Number, Optional(String) }, {}))
	--: returns()
	local drawings = self.is_drawn and self.pool.opts.drawings or nil
	local function whole(v) return min(2 ^ 30, max(1, floor(v))) end
	process:send_request({ fit and whole(fit.width) or 0, fit and whole(fit.height) or 0, self.is_small and 1 or 0 }, "about", self.step_ms, function(answer, error_message)
		if not answer then return done(error_message or "it can't be read", 0) end
		local lacks = answer.numbers[3] or 0
		if lacks > 0 then return done("this file can't be read", lacks) end
		local size, more = answer.numbers[1] or -1, answer.numbers[2] or -1
		if size < 0 or more < 0 or size + more > MOST_TEXT then return done("the decoder returned invalid data", 0) end
		local wants, finest = drawings and answer.numbers[4] or 0, drawings and answer.numbers[5] or 0
		if wants < 0 or wants > (drawings and drawings.limits.max_shared_memory_bytes or 0) or finest < FINEST or finest > 0 then return done("the decoder returned invalid data", 0) end
		local room = self.pool.opts.memory.Bytes(size + more + wants)
		if not process:read_from_shared_memory(0, room) then return done("the decoder returned invalid data", 0) end
		local ok, wrong = pcall(function()
			read_about(self, room:text(0, size), more > 0 and room:text(size, more) or nil)
		end)
		local by = self.from.enlarged
		if ok and by and finest < 0 then
			local across, down = floor(self.width * by + 0.5), floor(self.height * by + 0.5)
			if not (by >= 1 and across <= 2 ^ 24 and down <= 2 ^ 24 and across * down <= 2 ^ 40) then return done("the image would be too large", 0) end
			self.enlargement_factor, finest = by, 0
			local is_turned = self.exif_orientation > 4
			self.width, self.height, self.stored_width, self.stored_height = across, down, is_turned and down or across, is_turned and across or down
			self.finest_mipmap_level = finest
			return process:send_request({ self.stored_width, self.stored_height }, "enlarge", self.step_ms, function(heard, trouble)
				done(not heard and (trouble or "it can't be read") or nil, 0, heard and wants > 0 and room:text(size + more, wants) or nil)
			end)
		end
		self.finest_mipmap_level = finest
		done(not ok and (wrong or "") or nil, 0, ok and wants > 0 and room:text(size + more, wants) or nil)
	end)
end

local function begin(self)
	--: is(self, Picture)
	local pool = self.pool
	local job = table.remove(self.jobs, 1)
	if not job then return end
	self.is_busy, self.running = true, job.request
	local is_ended = false
	local function finish()
		if is_ended then return end
		is_ended = true
		self.is_busy, self.running, job.request.on_cancel = false, nil, nil
		if self.is_once then self:close() end
		pool.opts.socket.schedule(function() go_on(pool) end, 0)
	end
	local function fail(error_message)
		--: is(error_message, Optional(String))
		--: returns()
		if is_ended then return end
		-- The next one gets a new one.
		stop(self)
		if not job.request.is_canceled then job.failed(error_message) end
		finish()
	end
	-- What nobody else wants needn't come to its end.
	if self.is_once then
		job.request.on_cancel = function()
			stop(self)
			finish()
		end
	end
	local process = self.process
	if process and not process:find_exit_error_message() then return job.run(process, finish) end
	if process then stop(self) end
	local file, why = self.file, nil
	if not file then
		file, why = source(pool.opts.files, self.from)
		if not file then return fail(why) end
		self.file = file
	end
	local its_file = file
	--: is(its_file, files.File)
	local drawings, containers = pool.opts.drawings, pool.opts.containers
	local first = (drawings and not self.is_drawn or containers and not self.is_extracted) and file:bytes(0, 4096)
	local begins = first and first:text(0, first:size()) or ""
	if drawings and not self.is_drawn and drawings.matches_first_bytes(begins) then self.is_drawn = true end
	local libraries = pool.opts.libraries
	local small = libraries and libraries.minimal_library
	local function full_one()
		--: returns(Optional(String), Optional(String))
		if not libraries then return "ffmpeg" end
		return libraries.find_full_library()
	end
	local start_with
	-- With what the process of a drawing lacks. Meanwhile it has none, so that the pictures in it can be read.
	local function prepare(wants)
		--: is(wants, String)
		--: returns()
		local all, of = its_file:bytes(0, its_file:size() or 0), drawings
		if not all or not of then return fail("it can't be read") end
		stop(self)
		self.is_prepared = true
		of.prepare(all:text(0, all:size()), wants, not self.is_embedded and self.read_embedded_image or nil, function(bytes)
			if is_ended then return end
			if self.is_closed or job.request.is_canceled then return finish() end
			local new, error_message = pool.opts.files.in_memory("film", bytes)
			if not new then return fail(error_message) end
			its_file:close()
			its_file, self.file = new, new
			start_with("")
		end)
	end
	function start_with(library)
		--: is(library, String)
		--: returns()
		self.library, self.is_small = library, library == small
		local of = self.is_drawn and drawings or nil
		self.step_ms = of and of.step_ms or STEP_MS
		local work = of and { module_folder_path = pool.opts.root .. "/lua/", module_name = of.module, libraries = {}, input_file = its_file, readable_file_paths = {}, limits = of.limits, max_start_cpu_ms = START_MS } or { module_folder_path = pool.opts.root .. "/lua/", module_name = "image/sandboxed_image_decoder", libraries = { library }, input_file = its_file, readable_file_paths = {},
			limits = LIMITS, max_start_cpu_ms = START_MS }
		--: is(work, processes.SandboxedProcessOptions)
		local new, error_message = pool.opts.start(work)
		if not new then return fail(error_message) end
		self.process = new
		pool.working[#pool.working + 1] = self
		look(self, new, job.fit, function(problem, lacks, wants)
			--: is(problem, Optional(String)); is(lacks, Number); is(wants, Optional(String))
			if lacks > 0 and not is_ended and not job.request.is_canceled then
				local full, missing = full_one()
				if full then
					stop(self)
					return start_with(full)
				end
				-- What can be read but not decoded is a film.
				if lacks == 2 then problem = missing end
			end
			if problem then return fail(problem) end
			self.display_warning = self.note or self.display_warning
			if wants and not self.is_prepared and not is_ended and not job.request.is_canceled then return prepare(wants) end
			if job.request.is_canceled then return finish() end
			job.run(new, finish)
		end)
	end
	local function start()
		--: returns()
		if self.is_drawn then return start_with("") end
		local library, missing = self.library or small, nil
		if not library then library, missing = full_one() end
		if not library then return fail(missing) end
		start_with(library)
	end
	if not containers or self.is_extracted or not containers.can_extract_from(begins) then return start() end
	-- From here on the file is the image that was in it.
	containers.extract_image(its_file, self.is_once and job.fit or nil, function(bytes, error_message, taken)
		--: is(taken, Optional(ExtractedImageInfo))
		if is_ended then return end
		if self.is_closed or job.request.is_canceled then return finish() end
		local new, trouble = nil, error_message --: is(new, Optional(files.File))
		if bytes then new, trouble = pool.opts.files.in_memory("film", bytes) end
		if not new then return fail(trouble) end
		its_file:close()
		its_file, self.file, self.is_extracted = new, new, true
		local width, height = taken and taken.width, taken and taken.height
		local outer = width and height and { width = width, height = height } or nil --: is(outer, Optional(ImageSize))
		self.note, self.full_size = taken and taken.note, outer
		self.shows_preview = self.note ~= nil
		start()
	end)
end

function go_on(pool)
	--: is(pool, Pool)
	--: returns()
	local waiting = pool.waiting
	local i = 1
	while i <= #waiting do
		local picture = waiting[i]
		if not picture then return end
		local job = picture.jobs[1]
		while job and job.request.is_canceled do
			table.remove(picture.jobs, 1)
			job = picture.jobs[1]
		end
		if not job or picture.is_closed then
			table.remove(waiting, i)
		elseif picture.is_busy then
			i = i + 1
		else
			local busy = 0
			for _, other_picture in ipairs(pool.working) do if other_picture.is_busy then busy = busy + 1 end end
			if busy >= PROCESSES then return end
			if not picture.process and #pool.working >= PROCESSES then
				-- The one that has done nothing for longest.
				local idle, moving = nil, nil --: is(idle, Optional(Picture)); is(moving, Optional(Picture))
				for _, other_picture in ipairs(pool.working) do
					if not other_picture.is_busy then
						if other_picture.frame_count > 1 then moving = moving or other_picture else idle = idle or other_picture end
					end
				end
				if not idle and #pool.working >= MOST_MOVING then idle = moving end
				if idle then stop(idle) end
			end
			if picture.process then
				remove(pool.working, picture)
				pool.working[#pool.working + 1] = picture
			end
			table.remove(waiting, i)
			if picture.jobs[2] then waiting[#waiting + 1] = picture end
			begin(picture)
		end
	end
end

local function add(self, job)
	--: is(self, Picture)
	--: is(job, Job)
	--: returns()
	local pool = self.pool
	self.jobs[#self.jobs + 1] = job
	if #self.jobs == 1 then pool.waiting[#pool.waiting + 1] = self end
	-- Never before whoever asks has the request.
	pool.opts.socket.schedule(function() go_on(pool) end, 0)
end

-- Reading -------------------------------------------------------------------

local function whole(value, least, most, what)
	--: is(least, Number)
	--: is(most, Number)
	--: is(what, String)
	--: is(value, Number)
	--: returns(Number)
	if not (value >= least and value <= most and value % 1 == 0) then error(what .. " can't be " .. value, 0) end
	return value
end

-- Which part of the picture is wanted and how large, as it's seen. Raises an error if that isn't in it.
local function wanted(self, options)
	--: is(self, Picture)
	--: is(options, ImageReadOptions)
	--: returns(ImageRectangle, Number, Number)
	whole(options.frame_number or 0, 0, self.frame_count - 1, "the number of a picture")
	local all = { x = 0, y = 0, width = self.width, height = self.height }
	--: is(all, ImageRectangle)
	local part = options.crop_rectangle or all
	whole(part.x, 0, self.width - 1, "the left of a part") whole(part.y, 0, self.height - 1, "the top of a part")
	whole(part.width, 1, self.width - part.x, "the width of a part") whole(part.height, 1, self.height - part.y, "the height of a part")
	local w, h, fit = part.width, part.height, options.max_output_size
	if options.output_size then
		w, h = options.output_size.width, options.output_size.height
	elseif fit then
		local by = min(2 ^ -self.finest_mipmap_level, fit.width / w, fit.height / h)
		if not (by > 0) then error("a picture can't fit in " .. fit.width .. "x" .. fit.height, 0) end
		w, h = max(1, floor(w * by + 0.5)), max(1, floor(h * by + 0.5))
	end
	whole(w, 1, 2 ^ 24, "the width of an image") whole(h, 1, 2 ^ 24, "the height of an image")
	if w * h > MOST then error("an image can't have " .. w .. "x" .. h .. " pixels", 0) end
	return part, w, h
end

-- As get_rows and finish, for 16 bits per color: puts the rows into deep, turned. first: where the first pixel goes. done(nil), or done(why).
local function get_deep(self, process, from, count, width, deep, first, right, down, done)
	--: is(self, Picture); is(process, processes.SandboxedProcess); is(from, Number); is(count, Number); is(width, Number); is(deep, memories.UInt16s); is(first, Number); is(right, Number); is(down, Number); is(done, Function({ Optional(String) }, {}))
	--: returns()
	local memory = self.pool.opts.memory
	process:send_request({ from, count, 0 }, "rows", self.step_ms, function(answer, error_message)
		if not answer then return done(error_message or "the image can't be read") end
		local values = memory.UInt16s(width * count * 4)
		if not process:read_from_shared_memory(0, values:bytes()) then return done("the image can't be read") end
		for y = 0, count - 1 do
			for x = 0, width - 1 do
				local offset, to = (y * width + x) * 4, (first + y * down + x * right) * 4
				deep:set(to, values:get(offset)) deep:set(to + 1, values:get(offset + 1)) deep:set(to + 2, values:get(offset + 2)) deep:set(to + 3, values:get(offset + 3))
			end
		end
		if not self.has_separate_alpha then return done(nil) end
		process:send_request({ from, count, 1 }, "rows", self.step_ms, function(its, trouble)
			local alpha = memory.UInt16s(width * count)
			if not its then return done(trouble or "the image can't be read") end
			if not process:read_from_shared_memory(0, alpha:bytes()) then return done("the image can't be read") end
			for y = 0, count - 1 do
				for x = 0, width - 1 do deep:set((first + y * down + x * right) * 4 + 3, alpha:get(y * width + x)) end
			end
			done(nil)
		end)
	end)
end

-- Asks for some rows of the piece. done(pixels, alpha, why).
local function get_rows(self, process, from, count, width, done)
	--: is(self, Picture)
	--: is(process, processes.SandboxedProcess)
	--: is(from, Number)
	--: is(count, Number)
	--: is(width, Number)
	--: is(done, Function({ Optional(memories.UInt32s), Optional(memories.Bytes), Optional(String) }, {}))
	--: returns()
	local memory = self.pool.opts.memory
	process:send_request({ from, count, 0 }, "rows", self.step_ms, function(answer, error_message)
		if not answer then return done(nil, nil, error_message) end
		local px = memory.UInt32s(width * count)
		if not process:read_from_shared_memory(0, px:bytes()) then return done(nil, nil, "the image can't be read") end
		if not self.has_separate_alpha then return done(px, nil, nil) end
		process:send_request({ from, count, 1 }, "rows", self.step_ms, function(its, trouble)
			local alpha = memory.Bytes(width * count)
			if not its then return done(nil, nil, trouble) end
			if not process:read_from_shared_memory(0, alpha) then return done(nil, nil, "the image can't be read") end
			done(px, alpha, nil)
		end)
	end)
end

local read_with
function read_with(self, process, options, request, done)
	--: is(self, Picture)
	--: is(process, processes.SandboxedProcess)
	--: is(options, ImageReadOptions)
	--: is(request, Request)
	--: is(done, ImageReadCallback)
	--: returns()
	local opts = self.pool.opts
	local memory, now_ms, wake = opts.memory, opts.now_ms, opts.socket.schedule
	local part, w, h = wanted(self, options)
	local way, change, is_deep = self.exif_orientation, not options.should_keep_stored_colors and self.color_conversion or nil, options.should_read_16_bit_channels == true
	if is_deep and (w ~= part.width or h ~= part.height) then error("an image with 16 bits per color can't have a different size", 0) end
	local deep = is_deep and memory.UInt16s(w * h * 4) or nil
	-- From here on as it's stored: turned the other way.
	local to_w, to_h, part_w, part_h = w, h, part.width, part.height
	if way > 4 then to_w, to_h, part_w, part_h = h, w, part_h, part_w end
	local place = turned.as_stored(way, self.stored_width, self.stored_height, part)
	local first, right, down = turned.spread(way, to_w, to_h)

	-- The mean of pixels that are transparent isn't what FFmpeg makes of them. But most pictures that could have some don't, above all GIFs. So FFmpeg makes it first, which is much
	-- faster, and only if a pixel comes out as partly transparent, it's made again here, from then on at once.
	local gets_smaller = not self.is_drawn and self.has_alpha and to_w <= part_w and to_h <= part_h and (to_w < part_w or to_h < part_h)
	local reduces = gets_smaller and (self.has_partly_transparent_pixels or self.has_separate_alpha or not options.should_average_pixels)
	local is_tried = gets_smaller and not reduces
	local ask_w, ask_h = reduces and part_w or to_w, reduces and part_h or to_h
	local px = memory.UInt32s(is_deep and 0 or w * h)
	local reducer = reduces and finishing.reducer(memory, part_w, part_h, to_w, to_h) or nil
	local band = max(1, floor(BAND / ask_w))

	local function finish_all()
		local number, lengths, outer = options.frame_number or 0, self.frame_durations_seconds, self.full_size
		done({ rgba16_pixels = deep, px = px, w = w, h = h, frame_number = number, frame_duration_seconds = lengths and lengths[number + 1] or nil, frame_durations_seconds = lengths, full_width = outer and outer.width or self.width, full_height = outer and outer.height or self.height,
			image_info = not outer and { width = self.width, height = self.height, frame_count = self.frame_count, has_alpha = self.has_alpha, finest_mipmap_level = self.finest_mipmap_level } or nil })
	end
	-- Goes through count rows, a few at a time.
	local function rows(count, row, width, after)
		--: is(count, Number)
		--: is(row, Function({ Number }, {}))
		--: is(width, Number)
		--: is(after, Function({}, {}))
		--: returns()
		local y, look_after = 0, max(1, floor(LOOK / width))
		local function some()
			if request.is_canceled then return after() end
			local until_ = now_ms() + SLICE
			while y < count do
				row(y)
				y = y + 1
				if y % look_after == 0 and now_ms() >= until_ and y < count then return wake(some, 0) end
			end
			after()
		end
		some()
	end
	local function get(from)
		--: is(from, Number)
		--: returns()
		if request.is_canceled then return done(nil) end
		if from >= ask_h then
			if not reducer then return finish_all() end
			return rows(to_h, function(y) finishing.finish(reducer.px:subarray(y * to_w, to_w), nil, to_w, change, px, first + y * down, right, options.should_keep_stored_colors) end, to_w, finish_all)
		end
		local count = min(band, ask_h - from)
		if deep then
			return get_deep(self, process, from, count, ask_w, deep, first + from * down, right, down, function(error_message)
				if error_message then return done(nil, error_message) end
				wake(function() get(from + count) end, 0)
			end)
		end
		get_rows(self, process, from, count, ask_w, function(pixels, alpha, error_message)
			if not pixels then return done(nil, error_message) end
			if is_tried and finishing.is_mixed(pixels, count * ask_w) then
				self.has_partly_transparent_pixels = true
				return read_with(self, process, options, request, done)
			end
			rows(count, function(y)
				local row, its_alpha = pixels:subarray(y * ask_w, ask_w), alpha and alpha:subarray(y * ask_w, ask_w)
				if reducer then
					reducer:row(row, its_alpha)
				else
					finishing.finish(row, its_alpha, ask_w, change, px, first + (from + y) * down, right, options.should_keep_stored_colors)
				end
			end, ask_w, function() get(from + count) end)
		end)
	end
	process:send_request({ options.frame_number or 0, place.x, place.y, part_w, part_h, ask_w, ask_h, ((options.should_keep_stored_colors or is_deep) and 1 or 0) + (options.should_average_pixels and 2 or 0) + (is_deep and 4 or 0) }, "piece", self.step_ms,
		function(answer, error_message)
			if not answer then return done(nil, error_message) end
			get(0)
		end)
end

local function read(self, options, done)
	--: is(self, Picture)
	--: is(options, ImageReadOptions)
	--: is(done, ImageReadCallback)
	--: returns(Request)
	local request = new_request()
	local part, size = options.crop_rectangle, options.output_size
	-- Only for a whole picture is it known now how small it may be decoded.
	local fit = not part and (size or options.max_output_size) or nil
	add(self, { request = request, fit = fit or { width = 2 ^ 30, height = 2 ^ 30 }, failed = function(error_message) done(nil, error_message) end, run = function(process, finish)
		--: is(process, processes.SandboxedProcess)
		--: is(finish, Function({}, {}))
		local ok, error_message = pcall(function()
			read_with(self, process, options, request, function(image, why)
				--: is(image, Optional(Image))
				--: is(why, Optional(String))
				finish()
				if not request.is_canceled then done(image, why) end
			end)
		end)
		if ok then return end
		finish()
		if not request.is_canceled then done(nil, error_message) end
	end })
	return request
end

function Picture:read(options, done)
	--: is(options, ImageReadOptions); is(done, ImageReadCallback)
	--: returns(Request)
	if self.is_closed then error("the image is closed") end
	return read(self, options, done)
end

function Picture:close()
	if self.is_closed then return end
	self.is_closed, self.jobs = true, {}
	local running = self.running
	if running then running.is_canceled = true end
	stop(self)
	remove(self.pool.waiting, self)
	local file = self.file
	if file then file:close() end
	self.file = nil
	local pool = self.pool
	pool.opts.socket.schedule(function() go_on(pool) end, 0)
end

-- Opening -------------------------------------------------------------------

--: ImageOpenedCallback = Function({ Optional(Picture), Optional(String) }, {})

local function new(pool, from, is_once, is_inside)
	--: is(pool, Pool)
	--: is(from, source.MediaSource)
	--: is(is_once, Boolean)
	--: is(is_inside, Boolean)
	--: returns(Picture)
	-- running: whose job it does now, if is_busy.
	-- from: what it's opened from, when it's its turn; file: once it is. is_once: closed after its first job. stored_w, stored_h, way: how
	-- large it's stored, and how it's turned (image.display_conversion). alpha_apart: its alpha is another picture. change: of its colors
	-- (image.colors). is_drawn: it's one of opts.drawings, whose file is_prepared once it has what its process lacks. note: what opts.containers said isn't shown of its file. outer: the size of the image in its file, if this is a smaller one of it: then the size and what else is known of this one aren't the image's. is_inside: it's in another one. is_mixed: it has pixels that are partly transparent when it's made smaller.
	local jobs = {}
	--: is(jobs, List(Job))
	local self = setmetatable({ pool = pool, from = from, library = nil, is_small = false, file = nil, is_once = is_once, process = nil, jobs = jobs, is_busy = false, running = nil, is_closed = false,
		width = 0, height = 0, stored_width = 0, stored_height = 0, exif_orientation = 1, format = "", frame_count = 1, frame_durations_seconds = nil, has_alpha = false, bits_per_channel = 8, is_grayscale = false, cicp_color_codes = nil,
		has_separate_alpha = false, finest_mipmap_level = 0, enlargement_factor = 1, is_drawn = false, is_prepared = false, is_embedded = is_inside, read_embedded_image = nil, step_ms = STEP_MS, has_partly_transparent_pixels = false, icc_profile_bytes = nil, color_conversion = nil, display_warning = nil, expected_image_info = nil, is_extracted = false, shows_preview = false, note = nil, full_size = nil }, Picture)
	--: is(self.running, Optional(Request)); is(self.library, Optional(String)); is(self.file, Optional(files.File)); is(self.process, Optional(processes.SandboxedProcess)); is(self.frame_durations_seconds, Optional(List(Number)))
	--: is(self.cicp_color_codes, Optional(String)); is(self.read_embedded_image, Optional(ReadEmbeddedImage)); is(self.note, Optional(String)); is(self.full_size, Optional(ImageSize))
	--: is(self.icc_profile_bytes, Optional(String)); is(self.color_conversion, Optional(colors.Change)); is(self.display_warning, Optional(String)); is(self.expected_image_info, Optional(ImageInfo))
	return self
end

return function(opts)
	--: is(opts, ImageReaderOptions)
	local pool = { opts = opts, waiting = {}, working = {} }
	--: is(pool, Pool)
	local function read_inside(bytes, fit, done)
		read(new(pool, { bytes = bytes }, true, true), { max_output_size = fit, should_average_pixels = true }, function(image) done(image) end)
	end
	--: is(read_inside, ReadEmbeddedImage)
	local function open(from, done, known)
		--: is(from, source.MediaSource)
		--: is(done, ImageOpenedCallback)
		--: is(known, Optional(ImageInfo))
		--: returns(Request)
		local self, request = new(pool, from, false, false), new_request()
		self.read_embedded_image = read_inside
		request.on_cancel = function() self:close() end
		if known then
			self.expected_image_info, self.width, self.height, self.frame_count, self.has_alpha, self.finest_mipmap_level = known, known.width, known.height, known.frame_count, known.has_alpha, known.finest_mipmap_level or 0
			opts.socket.schedule(function() if not request.is_canceled then done(self) end end, 0)
			return request
		end
		add(self, { request = request, fit = nil, failed = function(error_message)
			self:close()
			done(nil, error_message)
		end, run = function(_, finish)
			finish()
			done(self)
		end })
		return request
	end
	local function read_once(from, options, done)
		--: is(from, source.MediaSource)
		--: is(options, ImageReadOptions)
		--: is(done, ImageReadCallback)
		--: returns(Request)
		local self = new(pool, from, true, false)
		self.read_embedded_image = read_inside
		return read(self, options, done)
	end
	return { open = open, read = read_once }
end
