-- sound.waveforms for a device, from what everything.sound_peaks measures and keeps.
--
--   serving_waveforms.new({ path_of, peaks_of }) -> a Waveforms. path_of(file): where one of the files that the device got is, or nil. peaks_of: sound_peaks' of
local files = require("files.file")
local films = require("film.film")
local results = require("results")
local waveforms = require("sound.waveforms")

local M = {}

--: Options = {
--:   path_of = Function({ files.File }, { Optional(String) }),
--:   peaks_of = Function({ String, Optional(Function({}, {})) }, { Optional(films.Peaks), Boolean }),
--: }

local floor, max, min = math.floor, math.max, math.min

local function levels_of(peaks)
	--: is(peaks, films.Peaks)
	local out, pairs, count, columns = {}, peaks.pairs, peaks.count, waveforms.COLUMNS --: is(out, List(Number))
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
--: is_function(levels_of, { films.Peaks }, { List(Number) })

function M.new(o)
	--: is(o, Options)
	local own = { read = function(file, told)
		local path, is_told = o.path_of(file), false
		if not path then
			told(results.failed("not a file on this computer"))
			return { stop = function() end }
		end
		local function look(hear)
			--: is(hear, Optional(Function({}, {})))
			local peaks, is_settled = o.peaks_of(path, hear)
			if is_told or not is_settled then return end
			is_told = true
			if not peaks or peaks.count == 0 then return told(results.failed("the audio can't be read")) end
			local waveform = { levels = levels_of(peaks), seconds = peaks.count * peaks.per / peaks.rate } --: is(waveform, waveforms.Waveform)
			told(results.done(waveform))
		end
		look(function() look(nil) end)
		return { stop = function() is_told = true end }
	end } --: is(own, waveforms.Waveforms)
	return own
end
--: is_function(M.new, { Options }, { waveforms.Waveforms })

return M
