-- Measures the frequencies of a sound over time and draws them.
--
-- Measuring and drawing are separate: a SpectrogramStrip has all measured frequencies, so another frequency scale or color map doesn't need another measurement.
local memories = require("bind.memory")
local spectrogram_axes = require("audio_analysis.spectrogram_axes")
local spectrum = require("audio_analysis.spectrum")

local M = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

-- How many samples one spectrum covers, and how many frequencies it has. At 44.1 kHz, these are 46 ms and steps of 21.5 Hz.
M.WINDOW_SAMPLES, M.FREQUENCY_BIN_COUNT = 2048, 1024
-- A sample with at least this absolute value counts as clipped. The largest 16-bit sample is 32767 / 32768.
M.CLIPPING_THRESHOLD = 0.999

local WINDOW_SAMPLES, FREQUENCY_BIN_COUNT, CLIPPING_THRESHOLD = M.WINDOW_SAMPLES, M.FREQUENCY_BIN_COUNT, M.CLIPPING_THRESHOLD
-- The decibels of level 0. A tone at -120 dB is below what 16 bits can represent (-98 dB), so the noise of a file is visible, unlike digital silence.
local MIN_DECIBELS = -120
local MAX_LEVEL = 255
local CLIPPING_MARK_COLOR, CLIPPING_MARK_EDGE_COLOR = 0xFFFF2A2A, 0xFF000000

-- The measurements of consecutive points in time, which are the columns.
-- levels: FREQUENCY_BIN_COUNT bytes per column, from the lowest frequency to the highest. 0 is MIN_DECIBELS or less, 255 is 0 dB, a sine at full scale.
-- is_column_clipped: 1 for columns with a clipped sample, otherwise 0.
-- is_complete: whether all samples were passed to set_samples(), so that no clipped sample is missing. The caller sets it.
--: SpectrogramStrip = {
--:   column_count = Number,
--:   levels = memories.Bytes,
--:   is_column_clipped = memories.Bytes,
--:   is_complete = Boolean,
--: }
-- set_samples(samples, channels, sample_count, strip_offset, samples_per_column, strip): replaces the samples that analyze_column() reads, and marks columns with clipped samples. samples: interleaved, mixed down to mono for the analysis.
-- sample_count: per channel. strip_offset: the position of the first sample, relative to the start of the strip.
-- analyze_column(first_sample, strip, column): measures WINDOW_SAMPLES samples from first_sample on, which is relative to the last set_samples(). Samples outside of these are silent. A level only changes if the new one is higher, so a column can
-- combine several measurements.
--: SpectrogramAnalyzer = {
--:   set_samples = Function({ memories.Floats, Number, Number, Number, Number, SpectrogramStrip }, {}),
--:   analyze_column = Function({ Number, SpectrogramStrip, Number }, {}),
--: }
-- Which frequency bins a row shows. Bins count from 0.
-- last_bin_weight: if it is negative, the row shows the loudest of the bins. Otherwise it interpolates between first_bin and last_bin, with this weight for last_bin.
--: SpectrogramRow = {
--:   first_bin = Number,
--:   last_bin = Number,
--:   last_bin_weight = Number,
--: }

-- Creates a silent strip.
function M.create_strip(memory, column_count)
	--: is(memory, memories.Memory); is(column_count, Number)
	--: returns(SpectrogramStrip)
	local strip = { column_count = column_count, levels = memory.Bytes(column_count * FREQUENCY_BIN_COUNT), is_column_clipped = memory.Bytes(column_count), is_complete = false } --: is(strip, SpectrogramStrip)
	return strip
end

function M.create_analyzer()
	--: returns(SpectrogramAnalyzer)
	local measure_spectrum = spectrum.create_spectrum_analyzer(WINDOW_SAMPLES)
	local mono_samples, mono_sample_count, window_samples = {}, 0, {} --: is(mono_samples, List(Number)); is(window_samples, List(Number))
	for index = 1, WINDOW_SAMPLES do window_samples[index] = 0 end
	local levels_per_decibel = MAX_LEVEL / -MIN_DECIBELS
	local function set_samples(samples, channels, sample_count, strip_offset, samples_per_column, strip)
		--: is(samples, memories.Floats); is(channels, Number); is(sample_count, Number); is(strip_offset, Number); is(samples_per_column, Number); is(strip, SpectrogramStrip)
		--: returns()
		local is_column_clipped, column_count, channel_weight = strip.is_column_clipped, strip.column_count, 1 / channels
		for index = 0, sample_count - 1 do
			local sum, peak = 0, 0
			for channel = 0, channels - 1 do
				local value = samples:get(index * channels + channel)
				sum, peak = sum + value, max(peak, abs(value))
			end
			mono_samples[index + 1] = sum * channel_weight
			if peak >= CLIPPING_THRESHOLD then
				local column = floor((strip_offset + index) / samples_per_column)
				if column >= 0 and column < column_count then is_column_clipped:set(column, 1) end
			end
		end
		mono_sample_count = sample_count
	end
	local function analyze_column(first_sample, strip, column)
		--: is(first_sample, Number); is(strip, SpectrogramStrip); is(column, Number)
		--: returns()
		local peak = 0
		for index = 1, WINDOW_SAMPLES do
			local mono_index = first_sample + index
			local value = mono_index >= 1 and mono_index <= mono_sample_count and mono_samples[mono_index] or 0
			window_samples[index], peak = value, max(peak, abs(value))
		end
		if peak == 0 then return end
		local decibels, levels, offset = measure_spectrum(window_samples), strip.levels, column * FREQUENCY_BIN_COUNT - 1
		for bin = 1, FREQUENCY_BIN_COUNT do
			local level = floor(((decibels[bin] or MIN_DECIBELS) - MIN_DECIBELS) * levels_per_decibel + 0.5)
			if level > MAX_LEVEL then level = MAX_LEVEL end
			if level > levels:get(offset + bin) then levels:set(offset + bin, level) end
		end
	end
	local analyzer = { set_samples = set_samples, analyze_column = analyze_column } --: is(analyzer, SpectrogramAnalyzer)
	return analyzer
end

-- Returns the rows from first_row on, of a spectrogram with total_row_count rows. Row 0 is at the top, with the highest frequency.
-- frequency_scale: see audio_analysis.spectrogram_axes.
function M.create_rows(frequency_scale, samples_per_second, total_row_count, first_row, row_count)
	--: is(frequency_scale, String); is(samples_per_second, Number); is(total_row_count, Number); is(first_row, Number); is(row_count, Number)
	--: returns(List(SpectrogramRow))
	local rows, bin_width_hz = {}, samples_per_second / WINDOW_SAMPLES --: is(rows, List(SpectrogramRow))
	for index = 0, row_count - 1 do
		local lowest_bin = spectrogram_axes.frequency_from_height(frequency_scale, samples_per_second, 1 - (first_row + index + 1) / total_row_count) / bin_width_hz
		local highest_bin = spectrogram_axes.frequency_from_height(frequency_scale, samples_per_second, 1 - (first_row + index) / total_row_count) / bin_width_hz
		local row = nil --: is(row, Optional(SpectrogramRow))
		if highest_bin - lowest_bin >= 1 then
			local first_bin = max(0, min(FREQUENCY_BIN_COUNT - 1, floor(lowest_bin + 0.5)))
			row = { first_bin = first_bin, last_bin = max(first_bin, min(FREQUENCY_BIN_COUNT - 1, floor(highest_bin + 0.5) - 1)), last_bin_weight = -1 }
		else
			local center_bin = max(0, min(FREQUENCY_BIN_COUNT - 1, (lowest_bin + highest_bin) / 2))
			local first_bin = min(FREQUENCY_BIN_COUNT - 2, floor(center_bin))
			row = { first_bin = first_bin, last_bin = first_bin + 1, last_bin_weight = center_bin - first_bin }
		end
		rows[index + 1] = row
	end
	return rows
end

-- Evenly spaced colors from the lowest value to the highest. "magma" and "viridis" are matplotlib's (van der Walt and Smith, 2015; CC0), as returned by magma(10) and viridis(10) of R's viridisLite. Linear interpolation between them in sRGB differs
-- from the originals by less than what is visible.
local BASE_COLORS_BY_NAME = {
	magma = { 0x000004, 0x180F3E, 0x451077, 0x721F81, 0x9F2F7F, 0xCD4071, 0xF1605D, 0xFD9567, 0xFEC98D, 0xFCFDBF },
	viridis = { 0x440154, 0x482878, 0x3E4A89, 0x31688E, 0x26828E, 0x1F9E89, 0x35B779, 0x6DCD59, 0xB4DE2C, 0xFDE725 },
	gray = { 0x000000, 0xFFFFFF },
}
--: is(BASE_COLORS_BY_NAME, Map(String, List(Number)))
local color_map_by_name = {} --: is(color_map_by_name, Map(String, List(Number)))

-- Returns 256 colors (0xAARRGGBB), from the lowest level to the highest.
-- name: "magma", "viridis" or "gray". Any other name returns "magma", so that settings of another version still work.
function M.get_color_map(name)
	--: is(name, String)
	--: returns(List(Number))
	local cached_color_map = color_map_by_name[name]
	if cached_color_map then return cached_color_map end
	local base_colors = BASE_COLORS_BY_NAME[name] or BASE_COLORS_BY_NAME.magma or {}
	local color_map = {} --: is(color_map, List(Number))
	for level = 0, MAX_LEVEL do
		local position = level / MAX_LEVEL * (#base_colors - 1)
		local base_index = min(#base_colors - 2, floor(position))
		local weight, lower_color, upper_color = position - base_index, base_colors[base_index + 1] or 0, base_colors[base_index + 2] or 0
		local color = 0xFF
		for _, divisor in ipairs({ 65536, 256, 1 }) do
			local lower_component, upper_component = floor(lower_color / divisor) % 256, floor(upper_color / divisor) % 256
			color = color * 256 + floor(lower_component + (upper_component - lower_component) * weight + 0.5)
		end
		color_map[level + 1] = color
	end
	color_map_by_name[name] = color_map
	return color_map
end

-- Draws rows into an image that is as wide as the strip has columns. first_row, last_row: from 0, in `rows` and in the image.
-- clipping_mark_rows: the height of the marks at the top of the image that show clipped columns. A mark also covers the columns next to it, because the image can be displayed at half its size.
-- more_clipped_columns: like strip.is_column_clipped, for clipped samples that are known from elsewhere, or nil.
function M.draw_rows(strip, rows, color_map, pixels, first_row, last_row, clipping_mark_rows, more_clipped_columns)
	--: is(strip, SpectrogramStrip); is(rows, List(SpectrogramRow)); is(color_map, List(Number)); is(pixels, memories.UInt32s); is(first_row, Number); is(last_row, Number); is(clipping_mark_rows, Number)
	--: is(more_clipped_columns, Optional(memories.Bytes))
	--: returns()
	local levels, is_column_clipped, column_count = strip.levels, strip.is_column_clipped, strip.column_count
	local function is_clipped(column)
		--: is(column, Number)
		--: returns(Boolean)
		return column >= 0 and column < column_count and (is_column_clipped:get(column) ~= 0 or more_clipped_columns ~= nil and more_clipped_columns:get(column) ~= 0)
	end
	for row_index = first_row, last_row do
		local row = rows[row_index + 1]
		if not row then return end
		local first_bin, last_bin, last_bin_weight, row_offset = row.first_bin, row.last_bin, row.last_bin_weight, row_index * column_count
		for column = 0, column_count - 1 do
			local column_offset, level = column * FREQUENCY_BIN_COUNT, 0
			if last_bin_weight < 0 then
				for bin = first_bin, last_bin do
					local bin_level = levels:get(column_offset + bin)
					if bin_level > level then level = bin_level end
				end
			else level = floor(levels:get(column_offset + first_bin) * (1 - last_bin_weight) + levels:get(column_offset + last_bin) * last_bin_weight + 0.5) end
			local color = color_map[level + 1] or 0
			if row_index < clipping_mark_rows and (is_clipped(column) or is_clipped(column - 1) or is_clipped(column + 1)) then
				-- The dark last row separates the mark from loud high frequencies.
				color = row_index < clipping_mark_rows - 1 and CLIPPING_MARK_COLOR or CLIPPING_MARK_EDGE_COLOR
			end
			pixels:set(row_offset + column, color)
		end
	end
end

return M
