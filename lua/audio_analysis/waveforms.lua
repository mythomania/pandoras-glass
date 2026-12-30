-- The waveform of a whole audio file, for who is far from the file: a page draws it as the timeline. pdog.serving_waveforms has them.
--
--   Waveforms:
--     read(file, told): told once all of the file is measured. levels: for each of COLUMNS stretches of equal length the least and then the largest sample, from -127 to 127,
--       all channels mixed. seconds: how long what they cover is
local files = require("files.file")
local results = require("results")

--: local File = files.File
--: local Running = results.Operation
--: Waveform = {
--:   levels = List(Number),
--:   seconds = Number,
--: }
--: Waveforms = {
--:   read = results.ImmutableResult(Function({ File, results.ResultCallback(Waveform) }, { Running })),
--: }

return { COLUMNS = 128 }
