-- Finds in Lua, on this program's own processor, a few milliseconds at a time.
--
--   own_finder(tools, memory) -> { sounds, pictures, scenes }: a SoundFinder, a PictureFinder and a SceneFinder (media.media_analysis)
local finding = require("media.media_analysis")
local images = require("media.pixel_buffer")
local memories = require("bind.memory")
local pictures = require("media.images")
local results = require("results")
local slices = require("media.slices")
local sounds = require("media.sounds")

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

--: Biquad = { b0 = Number, b1 = Number, b2 = Number, a1 = Number, a2 = Number }

-- How much is read at once (seconds).
local PIECE = 5
-- ITU-R BS.1770-5, annex 1: tables 1 and 2, for 48000 Hz; blocks of 400 ms that begin every 100 ms; what is quieter than -70 LUFS, or by 10 than the mean of the rest, isn't counted.
local SHELF = { b0 = 1.53512485958697, b1 = -2.69169618940638, b2 = 1.19839281085285, a1 = -1.69065929318241, a2 = 0.73248077421585 } --: is(SHELF, Biquad)
local HIGH = { b0 = 1, b1 = -2, b2 = 1, a1 = -1.99004745483398, a2 = 0.99007225036621 } --: is(HIGH, Biquad)
local STEP, STEPS, QUIET, BELOW, SHIFT = 4800, 4, -70, 10, -0.691
-- Wang and others: K1, K2, and the window.
local C1, C2, DEVIATION, REACH = 0.01 ^ 2, 0.03 ^ 2, 1.5, 5

local function loudness(power)
	--: is(power, Number)
	--: returns(Number)
	return SHIFT + 10 * math.log(power) / math.log(10)
end

return function(tools, memory)
	--: is(tools, results.EventLoop)
	--: is(memory, memories.Memory)

	local function find_silence(wanted, told)
		--: is(wanted, finding.SilenceSearch)
		--: is(told, results.ResultCallback(List(finding.Silence)))
		--: returns(results.Operation)
		local source = wanted.source
		if not source.seconds then return results.deliver_later(tools, told, results.failed("its duration is unknown")) end
		local found, since, last = {}, 0, 0
		--: is(found, List(finding.Silence))
		local rate = source.samples_per_second
		local function finish(at)
			--: is(at, Number)
			--: returns()
			if (at - since) / rate >= wanted.at_least_seconds and at > since then found[#found + 1] = { from_seconds = since / rate, seconds = (at - since) / rate } end
		end
		return finding.read_all(source, PIECE, function(samples, from)
			for n = 0, samples.count - 1 do
				for channel = 0, samples.channels - 1 do
					if abs(samples.values:get(n * samples.channels + channel)) > wanted.quieter_than then
						finish(from + n)
						since = from + n + 1
						break
					end
				end
			end
			last = from + samples.count
		end, function(result)
			if result.discriminator ~= "done" then return told(result) end
			finish(last)
			told(results.success(found))
		end)
	end

	local function measure_loudness(source, told)
		--: is(source, sounds.SoundSource)
		--: is(told, results.ResultCallback(finding.Loudness))
		--: returns(results.Operation)
		local problem = finding.problem_of_loudness(source)
		if problem then return results.deliver_later(tools, told, results.failed(problem)) end
		-- For each channel, what two filters one after the other remember, and the power of each 100 ms, of all channels together.
		local states, powers, sum, largest = {}, {}, 0, 0
		--: is(states, List({ x1 = Number, x2 = Number, y1 = Number, y2 = Number, z1 = Number, z2 = Number }))
		--: is(powers, List(Number))
		for i = 1, source.channels do states[i] = { x1 = 0, x2 = 0, y1 = 0, y2 = 0, z1 = 0, z2 = 0 } end
		return finding.read_all(source, PIECE, function(samples, from)
			for n = 0, samples.count - 1 do
				for i, state in ipairs(states) do
					local x = samples.values:get(n * samples.channels + i - 1)
					largest = max(largest, abs(x))
					local y = SHELF.b0 * x + SHELF.b1 * state.x1 + SHELF.b2 * state.x2 - SHELF.a1 * state.y1 - SHELF.a2 * state.y2
					local z = y - 2 * state.y1 + state.y2 - HIGH.a1 * state.z1 - HIGH.a2 * state.z2
					-- Numbers this small would be 30 times as slow.
					if abs(z) < 1e-30 then z = 0 end
					if abs(y) < 1e-30 then y = 0 end
					state.x1, state.x2, state.y1, state.y2, state.z1, state.z2 = x, state.x1, y, state.y1, z, state.z1
					sum = sum + z * z
				end
				if (from + n + 1) % STEP == 0 then powers[#powers + 1], sum = sum / STEP, 0 end
			end
		end, function(result)
			if result.discriminator ~= "done" then return told(result) end
			local blocks = {} --: is(blocks, List(Number))
			for i = STEPS, #powers do
				local power = 0
				for j = i - STEPS + 1, i do power = power + (powers[j] or 0) / STEPS end
				blocks[#blocks + 1] = power
			end
			local function mean_above(least)
				--: is(least, Number)
				--: returns(Optional(Number))
				local all, count = 0, 0
				for _, power in ipairs(blocks) do if power > 0 and loudness(power) > least then all, count = all + power, count + 1 end end
				return count > 0 and all / count or nil
			end
			local first = mean_above(QUIET)
			local second = first and mean_above(max(QUIET, loudness(first) - BELOW)) or nil
			local measured = { integrated_lufs = second and loudness(second) or nil, largest = largest } --: is(measured, finding.Loudness)
			told(results.success(measured))
		end)
	end

	local function find_inside(wanted, told)
		--: is(wanted, finding.BorderSearch)
		--: is(told, results.ResultCallback(finding.Inside))
		--: returns(results.Operation)
		local image = wanted.image
		return slices.run(tools, function(pause)
			local width, height, all = image.frame.width_px, image.frame.height_px, image.values
			local color = wanted.color
			if not color and width * height > 0 then color = { red = all:get(0) / 65535, green = all:get(1) / 65535, blue = all:get(2) / 65535, opacity = all:get(3) / 65535 } end
			local none = { frame = nil } --: is(none, finding.Inside)
			if not color then return none end
			local red, green, blue, opacity = color.red * color.opacity, color.green * color.opacity, color.blue * color.opacity, color.opacity
			local left, top, right, bottom = width, height, -1, -1
			for y = 0, height - 1 do
				for x = 0, width - 1 do
					local i = (y * width + x) * 4
					local own = all:get(i + 3) / 65535
					local most = max(abs(own - opacity), abs(all:get(i) / 65535 * own - red), abs(all:get(i + 1) / 65535 * own - green), abs(all:get(i + 2) / 65535 * own - blue))
					if most > wanted.tolerance then left, right, top, bottom = min(left, x), max(right, x), min(top, y), y end
				end
				pause()
			end
			if right < 0 then return none end
			local inside = { frame = { left_px = image.frame.left_px + left, top_px = image.frame.top_px + top, width_px = right - left + 1, height_px = bottom - top + 1 } } --: is(inside, finding.Inside)
			return inside
		end, told)
	end

	local function measure_similarity(pair, told)
		--: is(pair, finding.Pair)
		--: is(told, results.ResultCallback(Number))
		--: returns(results.Operation)
		local one, other = pair.one, pair.other
		return slices.run(tools, function(pause)
			if one.frame.width_px ~= other.frame.width_px or one.frame.height_px ~= other.frame.height_px then error("these images have different sizes", 0) end
			local width, height = one.frame.width_px, one.frame.height_px
			local count = max(1, width * height)
			local weights, total = {}, 0
			--: is(weights, List(Number))
			for i = 0, 2 * REACH do
				local weight = math.exp(-((i - REACH) / DEVIATION) ^ 2 / 2)
				weights[i + 1], total = weight, total + weight
			end
			if width * height == 0 then return 1 end
			local a, b, product, between = memory.Doubles(count), memory.Doubles(count), memory.Doubles(count), memory.Doubles(count)
			-- Puts the Gaussian mean of what is in `from` for each pixel into `to`.
			local function blur(from, to)
				--: is(from, memories.Doubles)
				--: is(to, memories.Doubles)
				--: returns()
				for y = 0, height - 1 do
					local row = y * width
					for x = 0, width - 1 do
						local sum = 0
						for i = 0, 2 * REACH do sum = sum + (weights[i + 1] or 0) * from:get(row + max(0, min(width - 1, x + i - REACH))) end
						between:set(row + x, sum / total)
					end
					if y % 16 == 0 then pause() end
				end
				for y = 0, height - 1 do
					for x = 0, width - 1 do to:set(y * width + x, 0) end
					for i = 0, 2 * REACH do
						local row, weight = max(0, min(height - 1, y + i - REACH)) * width, (weights[i + 1] or 0) / total
						for x = 0, width - 1 do to:set(y * width + x, to:get(y * width + x) + weight * between:get(row + x)) end
					end
					if y % 16 == 0 then pause() end
				end
			end
			local mean_a, mean_b, both, square_a, square_b = memory.Doubles(count), memory.Doubles(count), memory.Doubles(count), memory.Doubles(count), memory.Doubles(count)
			local function blur_product(p, q, to)
				--: is(p, memories.Doubles)
				--: is(q, memories.Doubles)
				--: is(to, memories.Doubles)
				--: returns()
				for i = 0, count - 1 do product:set(i, p:get(i) * q:get(i)) end
				blur(product, to)
			end
			local least = 1
			for channel = 0, 3 do
				images.channel(one, channel, a)
				images.channel(other, channel, b)
				blur(a, mean_a)
				blur(b, mean_b)
				blur_product(a, b, both)
				blur_product(a, a, square_a)
				blur_product(b, b, square_b)
				local sum = 0
				for i = 0, count - 1 do
					local x, y = mean_a:get(i), mean_b:get(i)
					sum = sum + (2 * x * y + C1) * (2 * (both:get(i) - x * y) + C2) / ((x * x + y * y + C1) * (square_a:get(i) - x * x + square_b:get(i) - y * y + C2))
				end
				least = min(least, sum / count)
			end
			return least
		end, told)
	end

	local function find_scene_changes(wanted, told)
		--: is(wanted, finding.SceneSearch)
		--: is(told, results.ResultCallback(List(finding.SceneChange)))
		--: returns(results.Operation)
		local source = wanted.source
		local seconds, found, steps, number, before, difference = source.seconds, {}, results.create_operation_sequence_with_progress(), 0, nil, nil
		--: is(found, List(finding.SceneChange))
		--: is(before, Optional(memories.Floats))
		--: is(difference, Optional(Number))
		if not seconds then return results.deliver_later(tools, told, results.failed("its duration is unknown")) end
		local total, count = math.ceil(seconds * wanted.pictures_per_second - 1e-6), source.width_px * source.height_px
		local function go_on()
			--: returns()
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			if number >= total then return told(results.success(found)) end
			local at = number / wanted.pictures_per_second
			steps.set_current_operation(source.read(at, function(result)
				if result.discriminator ~= "done" then return told(result) end
				local now, old = images.brightness(memory, result.value), before
				if old then
					local sum = 0
					for i = 0, count - 1 do sum = sum + abs(now:get(i) - old:get(i)) end
					local own, last = sum / max(1, count), difference
					local least = min(own, abs(own - (last or 0)))
					if least > wanted.least then found[#found + 1] = { at_seconds = at, difference = least } end
					difference = own
				end
				before, number = now, number + 1
				steps.report_progress({ completed_count = number, total_count = total, unit = "pictures" })
				go_on()
			end))
		end
		if total == 0 then return results.deliver_later(tools, told, results.success(found)) end
		go_on()
		return steps.operation
	end

	return { sounds = { name = "our own", most_off_seconds = 1e-6, most_off_decibels = 1e-3, find_silence = find_silence, measure_loudness = measure_loudness }, pictures = { name = "our own", most_off = 1e-6, find_inside = find_inside, measure_similarity = measure_similarity },
		scenes = { name = "our own", most_off = 1e-5, find_scene_changes = find_scene_changes } }
end
