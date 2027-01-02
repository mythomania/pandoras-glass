-- audio_analysis.spectrogram_images for a device, from what pdog.sound_spectrograms measures: the picture as a window sees it first, in one piece.
--
--   serving_spectrograms.new({ path_of, open, tiles, look, written, tools }) -> a SpectrogramImages
--     path_of(file): where one of the files that the device got is, or nil. open: linux.system's open_film. tiles: pdog.sound_spectrograms' Service
--     look() -> scale, colors: what the settings say. written: a image.encoded_image_cache. tools: now_ms and wake
--
-- A file stays open for STAYS_MS after it was last asked for, so that the picture follows its look without the file being opened twice. Nobody's window gives the
-- turns here (pdog.sound_spectrograms), so timers of its own do, which the system's clock runs: several of them can come in a turn of the app's loop.
local files = require("files.file")
local films = require("video.video_reader")
local media_source = require("video.media_source")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local sound_spectrograms = require("pdog.sound_spectrograms")
local spectrograms = require("audio_analysis.spectrogram_images")
local timers = require("ui.timer")
local writtens = require("image.encoded_image_cache")

local M = {}

local ceil = math.ceil

-- For how long a file stays open after it was last asked for (ms).
local STAYS_MS = 10000

--: Options = {
--:   path_of = Function({ files.File }, { Optional(String) }),
--:   open = Function({ media_source.MediaSource, films.VideoOpenedCallback }, {}),
--:   tiles = sound_spectrograms.Service,
--:   look = Function({}, { String, String }),
--:   written = writtens.EncodedImageCache,
--:   tools = results.EventLoop,
--: }
--: is_data_type(Options)
--: Open = {
--:   of = sound_spectrograms.Spectrogram,
--:   used_ms = Number,
--: }
--: Heard = Function({ Optional(Open), Optional(String) }, {})

function M.new(o)
	--: is(o, Options)
	--: returns(spectrograms.SpectrogramImages)
	local now_ms, wake = o.tools.now_ms, o.tools.schedule
	local clock = timers.new()
	local function run()
		local next_ms = clock:run_due_timers(now_ms())
		if next_ms then wake(run, now_ms() + next_ms) end
	end
	clock.on_timer_added = function() wake(run, 0) end
	local open, opening = {}, {} --: is(open, Map(String, Open)); is(opening, Map(String, List(Heard)))
	local function close_old()
		local now, soonest = now_ms(), nil --: is(soonest, Optional(Number))
		for path, one in pairs(open) do
			if now - one.used_ms >= STAYS_MS then
				open[path] = nil
				one.of.close()
			elseif not soonest or one.used_ms < soonest then soonest = one.used_ms end
		end
		if soonest then wake(close_old, soonest + STAYS_MS) end
	end
	local function with(file, hear)
		--: is(file, files.File); is(hear, Heard)
		--: returns()
		local path = o.path_of(file)
		if not path then return hear(nil, "not a file on this computer") end
		local known, waiting = open[path], opening[path]
		if known then
			known.used_ms = now_ms()
			return hear(known, nil)
		end
		if waiting then
			waiting[#waiting + 1] = hear
			return
		end
		local all = { hear } --: is(all, List(Heard))
		opening[path] = all
		o.open({ path = path, bytes = nil, vector_image_scale = nil }, function(film, why)
			opening[path] = nil
			local sound = film and film.sound_tracks[1]
			local seconds = sound and (sound.duration_seconds or film and film.duration_seconds) or 0
			local new = nil --: is(new, Optional(Open))
			if film and sound and not film.video_track and seconds > 0 then
				new = { of = o.tiles.of(film, 1, ceil(seconds * sound.samples_per_second), clock), used_ms = now_ms() }
				open[path] = new
				wake(close_old, now_ms() + STAYS_MS)
			elseif film then
				film:close()
				why = "the file has no sound alone"
			end
			for _, one in ipairs(all) do one(new, why or "the audio can't be read") end
		end)
	end

	local own = { read_info = function(file, told)
		local is_over = false
		with(file, function(there, why)
			if is_over then return end
			if not there then return told(results.failed(why or "the audio can't be read")) end
			local of, scale = there.of, o.look()
			local look = { width_px = of.width, height_px = of.height, duration_seconds = of.width * of.per / of.rate, samples_per_second = of.rate, frequency_scale = scale } --: is(look, spectrograms.SpectrogramInfo)
			told(results.success(look))
		end)
		return { cancel = function() is_over = true end }
	end, read_image = function(file, told)
		local is_over, stop = false, nil --: is(stop, Optional(Function({}, {})))
		with(file, function(there, why)
			if is_over then return end
			if not there then return told(results.failed(why or "the audio can't be read")) end
			local scale, colors = o.look()
			local request = there.of.picture(scale, colors, nil):read({ frame_number = nil, crop_rectangle = nil, output_size = nil, max_output_size = nil, should_keep_stored_colors = nil, should_average_pixels = nil, should_read_16_bit_channels = nil }, function(image, trouble)
				if is_over then return end
				there.used_ms = now_ms()
				if not image then return told(results.failed(trouble or "the audio can't be read")) end
				local pixels = { pixels = image.pixels, width = image.width, height = image.height } --: is(pixels, pixel_images.PixelImage)
				local writing = o.written.encode(pixels, told)
				stop = writing.cancel
			end)
			stop = function() request:cancel() end
		end)
		return { cancel = function()
			is_over = true
			if stop then stop() end
		end }
	end } --: is(own, spectrograms.SpectrogramImages)
	return own
end

return M
