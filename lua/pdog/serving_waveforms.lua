-- audio_analysis.waveforms for a device, from what pdog.sound_peaks measures and keeps.
--
--   serving_waveforms.new({ path_of, peaks_of }) -> a Waveforms. path_of(file): where one of the files that the device got is, or nil. peaks_of: sound_peaks' of
local files = require("files.file")
local films = require("video.video_reader")
local results = require("results")
local waveforms = require("audio_analysis.waveforms")

local M = {}

--: Options = {
--:   path_of = Function({ files.File }, { Optional(String) }),
--:   peaks_of = Function({ String, Optional(Function({}, {})) }, { Optional(films.WaveformPeaks), Boolean }),
--: }
--: is_data_type(Options)

local floor, max, min = math.floor, math.max, math.min

local function levels_of(peaks)
	--: is(peaks, films.WaveformPeaks)
	--: returns(List(Number))
	local out, pairs, count, columns = {}, peaks.int8_pairs, peaks.pair_count, waveforms.COLUMN_COUNT --: is(out, List(Number))
	for column = 0, columns - 1 do
		local low, high = 127, -127
		for at = floor(column * count / columns), max(floor(column * count / columns), floor((column + 1) * count / columns) - 1) do
			local least, most = pairs:byte(2 * at + 1) or 0, pairs:byte(2 * at + 2) or 0
			low, high = min(low, least >= 128 and least - 256 or least), max(high, most >= 128 and most - 256 or most)
		end
		out[#out + 1], out[#out + 2] = low, high
	end
	return out
end

function M.new(o)
	--: is(o, Options)
	--: returns(waveforms.Waveforms)
	local own = { read_waveform = function(file, told)
		local path, is_told = o.path_of(file), false
		if not path then
			told(results.failed("not a file on this computer"))
			return { cancel = function() end }
		end
		local function look(hear)
			--: is(hear, Optional(Function({}, {})))
			local peaks, is_settled = o.peaks_of(path, hear)
			if is_told or not is_settled then return end
			is_told = true
			if not peaks or peaks.pair_count == 0 then return told(results.failed("the audio can't be read")) end
			local waveform = { sample_ranges = levels_of(peaks), duration_seconds = peaks.pair_count * peaks.samples_per_pair / peaks.samples_per_second } --: is(waveform, waveforms.Waveform)
			told(results.success(waveform))
		end
		look(function() look(nil) end)
		return { cancel = function() is_told = true end }
	end } --: is(own, waveforms.Waveforms)
	return own
end

return M
