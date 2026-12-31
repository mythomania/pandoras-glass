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
--: SpectrogramImages = {
--:   read_info = results.ImmutableResult(Function({ files.File, results.ResultCallback(SpectrogramInfo) }, { results.Operation })),
--:   read_image = results.ImmutableResult(Function({ files.File, results.ResultCallback(results.Content(String)) }, { results.Operation })),
--: }

return {}
