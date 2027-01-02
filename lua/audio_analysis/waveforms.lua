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
local Waveforms = {} --: is_interface(Waveforms)
function Waveforms.read_waveform(waveform_audio_file, on_waveforms_read_waveform_result)
	--: is(waveform_audio_file, files.File)
	--: is(on_waveforms_read_waveform_result, results.ResultCallback(Waveform))
	--: returns(results.Operation)
end

local waveforms_interface_function_effects = {
	[Waveforms.read_waveform] = { changes_nothing_observable = true, always_returns_same_result = true },
}
--: is(waveforms_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { COLUMN_COUNT = 128, Waveforms = Waveforms, waveforms_interface_function_effects = waveforms_interface_function_effects }
