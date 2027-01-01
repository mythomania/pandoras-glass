-- Analyzes sounds, images and scenes in Lua, in this process, in slices of a few milliseconds.
local media_analysis = require("media.media_analysis")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local images = require("media.images")
local results = require("results")
local sliced_computation = require("media.sliced_computation")
local sounds = require("media.sounds")

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

--: Biquad = { b0 = Number, b1 = Number, b2 = Number, a1 = Number, a2 = Number }

-- How much sound is read at once.
local SECONDS_PER_READ = 5
-- ITU-R BS.1770-5, annex 1: the coefficients of tables 1 and 2, for 48000 Hz. Blocks of 400 ms start every 100 ms. Blocks below -70 LUFS,
-- or 10 LU below the mean of the others, are ignored.
local SHELVING_FILTER = { b0 = 1.53512485958697, b1 = -2.69169618940638, b2 = 1.19839281085285, a1 = -1.69065929318241, a2 = 0.73248077421585 } --: is(SHELVING_FILTER, Biquad)
local HIGH_PASS_FILTER = { b0 = 1, b1 = -2, b2 = 1, a1 = -1.99004745483398, a2 = 0.99007225036621 } --: is(HIGH_PASS_FILTER, Biquad)
local BLOCK_STEP_SAMPLES, STEPS_PER_BLOCK, ABSOLUTE_GATE_LUFS, RELATIVE_GATE_LU, LOUDNESS_OFFSET = 4800, 4, -70, 10, -0.691
-- The constants K1 and K2 and the window of SSIM (Wang and others, 2004).
local LUMINANCE_CONSTANT, CONTRAST_CONSTANT, WINDOW_STANDARD_DEVIATION_PX, WINDOW_RADIUS_PX = 0.01 ^ 2, 0.03 ^ 2, 1.5, 5

local function loudness_from_power(power)
	--: is(power, Number)
	--: returns(Number)
	return LOUDNESS_OFFSET + 10 * math.log(power) / math.log(10)
end

return function(event_loop, memory)
	--: is(event_loop, results.EventLoop)
	--: is(memory, memories.Memory)
	--: returns({ sound_analyzer = media_analysis.SoundAnalyzer, image_analyzer = media_analysis.ImageAnalyzer, scene_analyzer = media_analysis.SceneAnalyzer })

	local function find_silence(silence_search, callback)
		--: is(silence_search, media_analysis.SilenceSearch)
		--: is(callback, results.ResultCallback(List(media_analysis.SilentRange)))
		--: returns(results.Operation)
		local source = silence_search.source
		if not source.duration_seconds then return results.deliver_later(event_loop, callback, results.failed("its duration is unknown")) end
		local silent_ranges, silence_start, end_sample = {}, 0, 0
		--: is(silent_ranges, List(media_analysis.SilentRange))
		local samples_per_second = source.samples_per_second
		local function finish_range(range_end)
			--: is(range_end, Number)
			--: returns()
			if (range_end - silence_start) / samples_per_second >= silence_search.min_duration_seconds and range_end > silence_start then silent_ranges[#silent_ranges + 1] = { start_seconds = silence_start / samples_per_second, duration_seconds = (range_end - silence_start) / samples_per_second } end
		end
		return media_analysis.read_all_samples(source, SECONDS_PER_READ, function(samples, first_sample)
			for n = 0, samples.sample_count - 1 do
				for channel = 0, samples.channels - 1 do
					if abs(samples.interleaved_samples:get(n * samples.channels + channel)) > silence_search.max_amplitude then
						finish_range(first_sample + n)
						silence_start = first_sample + n + 1
						break
					end
				end
			end
			end_sample = first_sample + samples.sample_count
		end, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			finish_range(end_sample)
			callback(results.success(silent_ranges))
		end)
	end

	local function measure_loudness(source, callback)
		--: is(source, sounds.SoundSource)
		--: is(callback, results.ResultCallback(media_analysis.LoudnessMeasurement))
		--: returns(results.Operation)
		local error_message = media_analysis.find_loudness_error(source)
		if error_message then return results.deliver_later(event_loop, callback, results.failed(error_message)) end
		-- The state of both filters for each channel, and the power of each 100 ms, summed over all channels.
		local channel_states, step_powers, square_sum, peak_amplitude = {}, {}, 0, 0
		--: is(channel_states, List({ x1 = Number, x2 = Number, y1 = Number, y2 = Number, z1 = Number, z2 = Number }))
		--: is(step_powers, List(Number))
		for i = 1, source.channels do channel_states[i] = { x1 = 0, x2 = 0, y1 = 0, y2 = 0, z1 = 0, z2 = 0 } end
		return media_analysis.read_all_samples(source, SECONDS_PER_READ, function(samples, first_sample)
			for n = 0, samples.sample_count - 1 do
				for i, state in ipairs(channel_states) do
					local first_mean = samples.interleaved_samples:get(n * samples.channels + i - 1)
					peak_amplitude = max(peak_amplitude, abs(first_mean))
					local second_mean = SHELVING_FILTER.b0 * first_mean + SHELVING_FILTER.b1 * state.x1 + SHELVING_FILTER.b2 * state.x2 - SHELVING_FILTER.a1 * state.y1 - SHELVING_FILTER.a2 * state.y2
					local z = second_mean - 2 * state.y1 + state.y2 - HIGH_PASS_FILTER.a1 * state.z1 - HIGH_PASS_FILTER.a2 * state.z2
					-- Calculating with subnormal numbers would be 30 times as slow.
					if abs(z) < 1e-30 then z = 0 end
					if abs(second_mean) < 1e-30 then second_mean = 0 end
					state.x1, state.x2, state.y1, state.y2, state.z1, state.z2 = first_mean, state.x1, second_mean, state.y1, z, state.z1
					square_sum = square_sum + z * z
				end
				if (first_sample + n + 1) % BLOCK_STEP_SAMPLES == 0 then step_powers[#step_powers + 1], square_sum = square_sum / BLOCK_STEP_SAMPLES, 0 end
			end
		end, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local block_powers = {} --: is(block_powers, List(Number))
			for i = STEPS_PER_BLOCK, #step_powers do
				local power = 0
				for j = i - STEPS_PER_BLOCK + 1, i do power = power + (step_powers[j] or 0) / STEPS_PER_BLOCK end
				block_powers[#block_powers + 1] = power
			end
			local function get_mean_power_above(min_lufs)
				--: is(min_lufs, Number)
				--: returns(Optional(Number))
				local power_sum, block_count = 0, 0
				for _, power in ipairs(block_powers) do if power > 0 and loudness_from_power(power) > min_lufs then power_sum, block_count = power_sum + power, block_count + 1 end end
				return block_count > 0 and power_sum / block_count or nil
			end
			local absolutely_gated_power = get_mean_power_above(ABSOLUTE_GATE_LUFS)
			local relatively_gated_power = absolutely_gated_power and get_mean_power_above(max(ABSOLUTE_GATE_LUFS, loudness_from_power(absolutely_gated_power) - RELATIVE_GATE_LU)) or nil
			local measurement = { integrated_lufs = relatively_gated_power and loudness_from_power(relatively_gated_power) or nil, peak_amplitude = peak_amplitude } --: is(measurement, media_analysis.LoudnessMeasurement)
			callback(results.success(measurement))
		end)
	end

	local function find_content_bounds(search, callback)
		--: is(search, media_analysis.BorderSearch)
		--: is(callback, results.ResultCallback(media_analysis.BorderSearchResult))
		--: returns(results.Operation)
		local image = search.image
		return sliced_computation.run_in_slices(event_loop, function(yield)
			local width, height, rgba_values = image.bounds.width_px, image.bounds.height_px, image.rgba_values
			local border_color = search.border_color
			if not border_color and width * height > 0 then border_color = { red = rgba_values:get(0) / 65535, green = rgba_values:get(1) / 65535, blue = rgba_values:get(2) / 65535, opacity = rgba_values:get(3) / 65535 } end
			local no_content = { content_bounds = nil } --: is(no_content, media_analysis.BorderSearchResult)
			if not border_color then return no_content end
			local red, green, blue, opacity = border_color.red * border_color.opacity, border_color.green * border_color.opacity, border_color.blue * border_color.opacity, border_color.opacity
			local left, top, right, bottom = width, height, -1, -1
			for second_mean = 0, height - 1 do
				for first_mean = 0, width - 1 do
					local offset = (second_mean * width + first_mean) * 4
					local pixel_opacity = rgba_values:get(offset + 3) / 65535
					local difference = max(abs(pixel_opacity - opacity), abs(rgba_values:get(offset) / 65535 * pixel_opacity - red), abs(rgba_values:get(offset + 1) / 65535 * pixel_opacity - green), abs(rgba_values:get(offset + 2) / 65535 * pixel_opacity - blue))
					if difference > search.tolerance then left, right, top, bottom = min(left, first_mean), max(right, first_mean), min(top, second_mean), second_mean end
				end
				yield()
			end
			if right < 0 then return no_content end
			local result = { content_bounds = { left_px = image.bounds.left_px + left, top_px = image.bounds.top_px + top, width_px = right - left + 1, height_px = bottom - top + 1 } } --: is(result, media_analysis.BorderSearchResult)
			return result
		end, callback)
	end

	local function measure_similarity(pair, callback)
		--: is(pair, media_analysis.ImagePair)
		--: is(callback, results.ResultCallback(Number))
		--: returns(results.Operation)
		local first_image, second_image = pair.first_image, pair.second_image
		return sliced_computation.run_in_slices(event_loop, function(yield)
			if first_image.bounds.width_px ~= second_image.bounds.width_px or first_image.bounds.height_px ~= second_image.bounds.height_px then error("these images have different sizes", 0) end
			local width, height = first_image.bounds.width_px, first_image.bounds.height_px
			local pixel_count = max(1, width * height)
			local weights, weight_sum = {}, 0
			--: is(weights, List(Number))
			for i = 0, 2 * WINDOW_RADIUS_PX do
				local weight = math.exp(-((i - WINDOW_RADIUS_PX) / WINDOW_STANDARD_DEVIATION_PX) ^ 2 / 2)
				weights[i + 1], weight_sum = weight, weight_sum + weight
			end
			if width * height == 0 then return 1 end
			local first_values, second_values, products, half_blurred = memory.Doubles(pixel_count), memory.Doubles(pixel_count), memory.Doubles(pixel_count), memory.Doubles(pixel_count)
			-- Writes the Gaussian-weighted mean around each pixel of input to output.
			local function blur(input, output)
				--: is(input, memories.Doubles)
				--: is(output, memories.Doubles)
				--: returns()
				for second_mean = 0, height - 1 do
					local row = second_mean * width
					for first_mean = 0, width - 1 do
						local sum = 0
						for i = 0, 2 * WINDOW_RADIUS_PX do sum = sum + (weights[i + 1] or 0) * input:get(row + max(0, min(width - 1, first_mean + i - WINDOW_RADIUS_PX))) end
						half_blurred:set(row + first_mean, sum / weight_sum)
					end
					if second_mean % 16 == 0 then yield() end
				end
				for second_mean = 0, height - 1 do
					for first_mean = 0, width - 1 do output:set(second_mean * width + first_mean, 0) end
					for i = 0, 2 * WINDOW_RADIUS_PX do
						local row, weight = max(0, min(height - 1, second_mean + i - WINDOW_RADIUS_PX)) * width, (weights[i + 1] or 0) / weight_sum
						for first_mean = 0, width - 1 do output:set(second_mean * width + first_mean, output:get(second_mean * width + first_mean) + weight * half_blurred:get(row + first_mean)) end
					end
					if second_mean % 16 == 0 then yield() end
				end
			end
			local mean_first, mean_second, mean_product, mean_first_square, mean_second_square = memory.Doubles(pixel_count), memory.Doubles(pixel_count), memory.Doubles(pixel_count), memory.Doubles(pixel_count), memory.Doubles(pixel_count)
			local function blur_product(left_values, right_values, output)
				--: is(left_values, memories.Doubles)
				--: is(right_values, memories.Doubles)
				--: is(output, memories.Doubles)
				--: returns()
				for i = 0, pixel_count - 1 do products:set(i, left_values:get(i) * right_values:get(i)) end
				blur(products, output)
			end
			local lowest_similarity = 1
			for channel = 0, 3 do
				pixel_buffer.copy_premultiplied_channel(first_image, channel, first_values)
				pixel_buffer.copy_premultiplied_channel(second_image, channel, second_values)
				blur(first_values, mean_first)
				blur(second_values, mean_second)
				blur_product(first_values, second_values, mean_product)
				blur_product(first_values, first_values, mean_first_square)
				blur_product(second_values, second_values, mean_second_square)
				local sum = 0
				for i = 0, pixel_count - 1 do
					local first_mean, second_mean = mean_first:get(i), mean_second:get(i)
					sum = sum + (2 * first_mean * second_mean + LUMINANCE_CONSTANT) * (2 * (mean_product:get(i) - first_mean * second_mean) + CONTRAST_CONSTANT) / ((first_mean * first_mean + second_mean * second_mean + LUMINANCE_CONSTANT) * (mean_first_square:get(i) - first_mean * first_mean + mean_second_square:get(i) - second_mean * second_mean + CONTRAST_CONSTANT))
				end
				lowest_similarity = min(lowest_similarity, sum / pixel_count)
			end
			return lowest_similarity
		end, callback)
	end

	local function find_scene_changes(search, callback)
		--: is(search, media_analysis.SceneSearch)
		--: is(callback, results.ResultCallback(List(media_analysis.SceneChange)))
		--: returns(results.Operation)
		local source = search.source
		local duration_seconds, scene_changes, operation_sequence, image_number, previous_luma, previous_difference = source.duration_seconds, {}, results.create_operation_sequence_with_progress(), 0, nil, nil
		--: is(scene_changes, List(media_analysis.SceneChange))
		--: is(previous_luma, Optional(memories.Floats))
		--: is(previous_difference, Optional(Number))
		if not duration_seconds then return results.deliver_later(event_loop, callback, results.failed("its duration is unknown")) end
		local image_count, pixel_count = math.ceil(duration_seconds * search.frames_per_second - 1e-6), source.width_px * source.height_px
		local function compare_next_image()
			--: returns()
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			if image_number >= image_count then return callback(results.success(scene_changes)) end
			local position_seconds = image_number / search.frames_per_second
			operation_sequence.set_current_operation(source.read_image(position_seconds, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				local luma, luma_before = pixel_buffer.measure_luma(memory, result.value), previous_luma
				if luma_before then
					local sum = 0
					for i = 0, pixel_count - 1 do sum = sum + abs(luma:get(i) - luma_before:get(i)) end
					local mean_difference, difference_before = sum / max(1, pixel_count), previous_difference
					local min_lufs = min(mean_difference, abs(mean_difference - (difference_before or 0)))
					if min_lufs > search.min_difference then scene_changes[#scene_changes + 1] = { at_seconds = position_seconds, difference = min_lufs } end
					previous_difference = mean_difference
				end
				previous_luma, image_number = luma, image_number + 1
				operation_sequence.report_progress({ completed_count = image_number, total_count = image_count, unit = "pictures" })
				compare_next_image()
			end))
		end
		if image_count == 0 then return results.deliver_later(event_loop, callback, results.success(scene_changes)) end
		compare_next_image()
		return operation_sequence.operation
	end

	return { sound_analyzer = { name = "our own", max_error_seconds = 1e-6, max_error_decibels = 1e-3, find_silence = find_silence, measure_loudness = measure_loudness }, image_analyzer = { name = "our own", max_error = 1e-6, find_content_bounds = find_content_bounds, measure_similarity = measure_similarity },
		scene_analyzer = { name = "our own", max_error = 1e-5, find_scene_changes = find_scene_changes } }
end
