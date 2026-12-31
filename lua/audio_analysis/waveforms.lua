-- The waveforms of whole audio files, for clients that can't read the files themselves, such as pages.
--
-- Remote windows and pages can use Waveforms (waveforms_codec.lua, which lua/web/codecs_from_annotations/write_codecs.lua generates).
local files = require("files.file")
local results = require("results")

-- sample_ranges: the smallest and the largest sample of each of COLUMN_COUNT parts of equal length, so 2 * COLUMN_COUNT numbers from -127 to 127. All channels are mixed.
-- duration_seconds: how much of the file the columns cover.
--: Waveform = {
--:   sample_ranges = List(Number),
--:   duration_seconds = Number,
--: }
-- read_waveform(file, callback): takes as long as decoding the whole file.
--: Waveforms = {
--:   read_waveform = results.ImmutableResult(Function({ files.File, results.ResultCallback(Waveform) }, { results.Operation })),
--: }

return { COLUMN_COUNT = 128 }
