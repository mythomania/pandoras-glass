-- Interfaces for measuring images and sounds. docs/making.md
--
-- max_error, max_error_seconds, max_error_decibels: the largest deviation from the definition.
local pixel_buffer = require("media.pixel_buffer")
local images = require("media.images")
local results = require("results")
local sounds = require("media.sounds")

local M = {}

--: SilentRange = { start_seconds = Number, duration_seconds = Number }
-- Finds ranges of at least min_duration_seconds in which no sample of any channel is above max_amplitude.
--: SilenceSearch = { source = sounds.SoundSource, max_amplitude = Number, min_duration_seconds = Number }
-- integrated_lufs: of the whole sound, gated as in ITU-R BS.1770-5. nil if everything is quieter than -70 LUFS or if the sound is shorter
-- than 0.4 s.
--: LoudnessMeasurement = { integrated_lufs = Optional(Number), peak_amplitude = Number }
-- measure_loudness(sound_source, callback): fails if find_loudness_error() returns an error.
--: SoundAnalyzer = { name = String, max_error_seconds = Number, max_error_decibels = Number, find_silence = results.ReadOnly(Function({ SilenceSearch, results.ResultCallback(List(SilentRange)) }, { results.Operation })), measure_loudness = results.ReadOnly(Function({ sounds.SoundSource, results.ResultCallback(LoudnessMeasurement) }, { results.Operation })) }
-- border_color: the color of the top left pixel if nil.
-- tolerance: pixels belong to the border if none of their premultiplied channels and not their opacity differ by more than this, from 0 to
-- 1.
--: BorderSearch = { image = pixel_buffer.RgbaImage, border_color = Optional(pixel_buffer.RgbaColor), tolerance = Number }
-- content_bounds: the smallest bounds that contain everything except the border. nil if there is nothing else.
--: BorderSearchResult = { content_bounds = Optional(pixel_buffer.ImageBounds) }
--: ImagePair = { first_image = pixel_buffer.RgbaImage, second_image = pixel_buffer.RgbaImage }
-- measure_similarity(image_pair, callback): 1 if the images are identical. Fails if the sizes differ. The structural similarity (SSIM) of
-- Wang et al., "Image Quality Assessment: From Error Visibility to Structural Similarity", 2004, with a Gaussian window of 1.5 px standard
-- deviation and 5 px radius, extended at the edges with the edge color. Calculated from the premultiplied sRGB channels and the opacity.
-- The lowest of these four counts, so images with different colors aren't similar.
--: ImageAnalyzer = { name = String, max_error = Number, find_content_bounds = results.ReadOnly(Function({ BorderSearch, results.ResultCallback(BorderSearchResult) }, { results.Operation })), measure_similarity = results.ReadOnly(Function({ ImagePair, results.ResultCallback(Number) }, { results.Operation })) }
-- difference: min(d, |d − e|), where d is the mean difference of the luma from the previous image, and e that between the two images
-- before. So fast motion isn't mistaken for cuts.
--: SceneChange = { at_seconds = Number, difference = Number }
-- frames_per_second: how often an image is compared. min_difference: from 0 to 1. 0.1 finds most cuts. A small image is sufficient.
--: SceneSearch = { source = images.MediaImageSource, min_difference = Number, frames_per_second = Number }
--: SceneAnalyzer = { name = String, max_error = Number, find_scene_changes = results.ReadOnly(Function({ SceneSearch, results.ResultCallback(List(SceneChange)) }, { results.Operation })) }

-- The filter coefficients in ITU-R BS.1770-5 are for this sample rate.
M.LOUDNESS_SAMPLES_PER_SECOND = 48000

-- Reads a source from start to end and reports the progress. process(samples, first_sample): called for each part. For implementations.
function M.read_all_samples(source, seconds_per_read, process, callback)
	--: is(source, sounds.SoundSource)
	--: is(seconds_per_read, Number)
	--: is(process, Function({ sounds.SoundSamples, Number }, {}))
	--: is(callback, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
	local operation_sequence, read_count = results.create_operation_sequence_with_progress(), 0
	local duration_seconds, samples_per_second = source.duration_seconds or 0, source.samples_per_second
	local total_count = math.floor(duration_seconds * samples_per_second + 0.5)
	local function read_next()
		--: returns()
		if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
		local sample_count = math.min(total_count - read_count, math.max(1, math.floor(seconds_per_read * samples_per_second)))
		operation_sequence.set_current_operation(source.read_samples({ first_sample = read_count, sample_count = sample_count }, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			process(result.value, read_count)
			read_count = read_count + sample_count
			operation_sequence.report_progress({ completed_count = read_count / samples_per_second, total_count = duration_seconds, unit = "seconds" })
			if read_count >= total_count then return callback(results.success_without_value) end
			read_next()
		end))
	end
	read_next()
	return operation_sequence.operation
end

-- Returns why the loudness of this source can't be measured, or nil. For implementations.
function M.find_loudness_error(source)
	--: is(source, sounds.SoundSource)
	--: returns(Optional(String))
	if source.samples_per_second ~= M.LOUDNESS_SAMPLES_PER_SECOND then return "loudness is defined for 48000 samples a second: mix it to that first" end
	if source.channels > 2 then return "the positions of more than 2 channels aren't known: mix it to 2 channels first" end
	if not source.duration_seconds then return "its duration is unknown" end
	return nil
end

return M
