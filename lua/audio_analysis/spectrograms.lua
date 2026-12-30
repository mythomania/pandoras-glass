-- The spectrogram of an audio file, for who is far from the file: a page shows its picture. pdog.serving_spectrograms has them.
--
--   Spectrograms:
--     look(file, told): what there is of the file's first sound. width, height: of the picture (pixels). seconds: how long what it shows is. rate: samples a
--       second; the picture's top is half of that. scale: how its rows lie (audio_analysis.spectrogram's "log", "mel" or "linear"), as the computer's settings say
--     read(file, told): the picture of all of it, a JPEG, with the colors the computer's settings say
local files = require("files.file")
local results = require("results")

--: local File = files.File
--: local Running = results.Operation
--: SpectrogramInfo = {
--:   width = Number,
--:   height = Number,
--:   seconds = Number,
--:   rate = Number,
--:   scale = String,
--: }
--: Spectrograms = {
--:   read_info = results.ImmutableResult(Function({ File, results.ResultCallback(SpectrogramInfo) }, { Running })),
--:   read = results.ImmutableResult(Function({ File, results.ResultCallback(results.Content(String)) }, { Running })),
--: }

return {}
