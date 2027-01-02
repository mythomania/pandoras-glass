-- The spectrograms of audio files as images, for clients that can't read the files themselves, such as pages. The computer's settings choose the frequency scale and the color map.
--
-- Remote windows and pages can use SpectrogramImages (spectrogram_images_codec.lua, which lua/web/codecs_from_annotations/write_codecs.lua generates).
local files = require("files.file")
local results = require("results")

-- duration_seconds: how much of the file the image covers.
-- samples_per_second: of the audio. The highest frequency in the image is half of it.
-- frequency_scale: "linear", "log" or "mel", see audio_analysis.spectrogram_axes.
--: SpectrogramInfo = {
--:   width_px = Number,
--:   height_px = Number,
--:   duration_seconds = Number,
--:   samples_per_second = Number,
--:   frequency_scale = String,
--: }
-- Both functions use the first audio track of the file.
-- read_image(file, callback): returns a JPEG of the whole track.
local SpectrogramImages = {} --: is_interface(SpectrogramImages)
function SpectrogramImages.read_info(spectrogram_audio_file, on_spectrogram_images_read_info_result)
	--: is(spectrogram_audio_file, files.File)
	--: is(on_spectrogram_images_read_info_result, results.ResultCallback(SpectrogramInfo))
	--: returns(results.Operation)
end
function SpectrogramImages.read_image(spectrogram_audio_file, on_spectrogram_images_read_image_result)
	--: is(spectrogram_audio_file, files.File)
	--: is(on_spectrogram_images_read_image_result, results.ResultCallback(results.Content(String)))
	--: returns(results.Operation)
end

local spectrogram_images_interface_function_effects = {
	[SpectrogramImages.read_info] = { changes_nothing_observable = true, always_returns_same_result = true },
	[SpectrogramImages.read_image] = { changes_nothing_observable = true, always_returns_same_result = true },
}
--: is(spectrogram_images_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { SpectrogramImages = SpectrogramImages, spectrogram_images_interface_function_effects = spectrogram_images_interface_function_effects }
