-- audio_io.mixed_sound_output over a made-up line and a clock that only goes when the test says so: what comes out of the line is known to the sample. That the real lines do as this one is in tests/sound_lines_test.lua.
local mixed_output = require("audio_io.mixed_sound_output")
local results = require("results")
local support = ...
local eq, memory = support.eq, support.memory
local T = {}

local RATE = 48000

-- -> { output, line (as it is now), out: the samples that were heard, on the left and on the right, go(ms), break_line(), can_open, opened: how often, is_open }
local function made(options)
	local own = { out = { {}, {} }, can_open = true, opened = 0, is_open = false, logged = {}, now = 1000 }
	local waiting = {}
	local tools = { now_ms = function() return own.now end, schedule = function(f, time) waiting[f] = time end }
	local playback_device = { name = "made up", open_stream = function(wanted, told)
		return results.deliver_later(tools, function(result)
			if result.discriminator ~= "done" then return told(result) end
			if not own.can_open then return told({ discriminator = "not now", error_message = "somebody else has it" }) end
			own.opened, own.is_open = own.opened + 1, true
			local buffer, size = {}, math.floor(wanted.max_delay_ms * RATE / 1000)
			local follower
			local line = { samples_per_second = RATE, channels = wanted.channels, has_exclusive_access = true, is_delay_complete = function() return true end, get_delay_samples = function() return #buffer end, mark_samples_complete = function() end, close = function() own.is_open = false end }
			function line.subscribe(given)
				follower = given
				return { cancel = function() follower = nil end }
			end
			function line.write(samples, count)
				count = math.min(count, size - #buffer, options and options.takes or count)
				for i = 0, count - 1 do buffer[#buffer + 1] = { samples:get(i * 2), samples:get(i * 2 + 1) } end
				return count
			end
			own.play = function(ms)
				local count = ms * RATE / 1000
				local rest = {}
				for i = 1, math.min(count, #buffer) do
					own.out[1][#own.out[1] + 1], own.out[2][#own.out[2] + 1] = buffer[i][1], buffer[i][2]
				end
				for i = count + 1, #buffer do rest[#rest + 1] = buffer[i] end
				buffer = rest
				if follower and size > #buffer then follower.on_event({ discriminator = "writable", writable_samples = size - #buffer }) end
			end
			own.break_line = function()
				own.is_open, own.play = false, nil
				follower.on_interrupted("it was pulled out")
			end
			told(results.success(line))
		end, results.success(true))
	end }
	function own.go(ms)
		for _ = 1, ms do
			own.now = own.now + 1
			for f, time in pairs(waiting) do
				if time <= own.now then
					waiting[f] = nil
					f()
				end
			end
			if own.play then own.play(1) end
		end
	end
	own.output = mixed_output({ playback_device = playback_device, event_loop = tools, memory = memory, log = function(text) own.logged[#own.logged + 1] = text end, channels = 2, max_delay_ms = 100 })
	return own
end

-- value(i, channel) for each sample; asked: from where it was read
local function sound(rate, channels, count, value, is_ready)
	local own = { samples_per_second = rate, channels = channels, sample_count = count, asked = {} }
	function own.read_samples(from, wanted)
		assert(from >= 0 and wanted > 0 and not (count and from + wanted > count), "it was asked for samples that it doesn't have")
		if is_ready and not is_ready() then return nil end
		own.asked[#own.asked + 1] = { from, wanted }
		local all = memory.Floats(wanted * channels)
		for i = 0, wanted - 1 do for channel = 1, channels do all:set(i * channels + channel - 1, value(from + i, channel)) end end
		return all
	end
	return own
end
local function near(a, b, by, what) assert(math.abs(a - b) <= by, ("%s: %s, not %s"):format(what or "", a, b)) end
local function first_heard(out) for i, value in ipairs(out) do if value ~= 0 then return i end end end

function T.several_at_once_each_with_its_volume()
	local own = made()
	local one = own.output:play(sound(RATE, 2, RATE, function(_, channel) return channel == 1 and 0.5 or 0.25 end), { volume = 0.5 })
	local two = own.output:play(sound(RATE, 1, RATE / 2, function() return 0.125 end))
	own.go(300)
	near(own.out[1][5000], 0.375, 1e-6)
	near(own.out[2][5000], 0.25, 1e-6)
	near(one:get_position_samples(), two:get_position_samples(), 0.001)
	own.go(400)
	eq(two.has_ended, true)
	eq(one.has_ended, false)
	local begin = first_heard(own.out[1])
	near(own.out[1][begin + RATE / 2 - 1], 0.375, 1e-6, "the last of the short one")
	near(own.out[1][begin + RATE / 2], 0.25, 1e-6, "after it")
	own.go(500)
	eq(one.has_ended, true)
	eq(one:get_position_samples(), RATE)
	-- Louder than possible is as loud as possible.
	own.output:play(sound(RATE, 1, nil, function() return 0.9 end))
	own.output:play(sound(RATE, 1, nil, function() return 0.9 end))
	own.go(300)
	eq(own.out[1][#own.out[1]], 1)
end

function T.six_channels_on_two()
	local own = made()
	own.output:play(sound(RATE, 6, nil, function(_, channel) return channel == 3 and 0.5 or channel == 5 and 0.25 or 0 end))
	own.go(300)
	near(own.out[1][5000], (0.5 + 0.25) * math.sqrt(0.5), 1e-6)
	near(own.out[2][5000], 0.5 * math.sqrt(0.5), 1e-6)
end

-- A tone at another rate is the same tone: what is left over after taking it away is 60 dB quieter. One that the line can't have is not heard as another one.
function T.other_rates()
	for _, rate in ipairs({ 44100, 22050, 96000, 8000, 47999 }) do
		local own = made()
		own.output:play(sound(rate, 1, nil, function(i) return 0.5 * math.sin(2 * math.pi * 1000 * i / rate) end))
		own.go(1000)
		local a, b, all, from = 0, 0, 0, 12000
		for i = from, from + RATE / 2 - 1 do
			a = a + own.out[1][i] * math.sin(2 * math.pi * 1000 * i / RATE)
			b = b + own.out[1][i] * math.cos(2 * math.pi * 1000 * i / RATE)
		end
		a, b = a * 4 / RATE, b * 4 / RATE
		for i = from, from + RATE / 2 - 1 do all = all + (own.out[1][i] - a * math.sin(2 * math.pi * 1000 * i / RATE) - b * math.cos(2 * math.pi * 1000 * i / RATE)) ^ 2 end
		near(math.sqrt(a * a + b * b), 0.5, 0.001, rate .. " loudness")
		local rest = math.sqrt(all / (RATE / 2)) / (0.5 * math.sqrt(0.5))
		assert(rest < 0.001, rate .. ": " .. rest)
	end
	local own = made()
	own.output:play(sound(96000, 1, nil, function(i) return math.sin(2 * math.pi * 36000 * i / 96000) end))
	own.go(500)
	for i = 12000, 14000 do assert(math.abs(own.out[1][i]) < 0.01, own.out[1][i]) end
end

function T.each_sample_is_asked_for_once_and_in_order()
	for _, rate in ipairs({ RATE, 44100 }) do
		local own, one = made({ takes = 100 }), nil
		one = sound(rate, 1, rate, function(i) return i / rate end)
		local playing = own.output:play(one)
		own.go(1300)
		eq(playing.has_ended, true)
		local at = 0
		for _, asked in ipairs(one.asked) do
			eq(asked[1], at)
			at = at + asked[2]
		end
		eq(at, rate)
		if rate == RATE then
			local begin = first_heard(own.out[1])
			for i = 0, RATE - 2 do near(own.out[1][begin + i], (i + 1) / RATE, 1e-6, "sample " .. i) end
		end
	end
end

function T.the_place_that_is_heard()
	for _, rate in ipairs({ RATE, 44100 }) do
		local own = made()
		-- The sound says which sample it is.
		local playing = own.output:play(sound(rate, 1, nil, function(i) return i / 1e6 end), { start_sample = 1000 })
		for _ = 1, 40 do
			own.go(13)
			local value = own.out[1][#own.out[1]]
			if value and value > 0 then near(playing:get_position_samples(), value * 1e6 + 1, 2, rate .. "") end
		end
		playing:stop()
		local at = playing:get_position_samples()
		own.go(50)
		eq(playing:get_position_samples(), at)
	end
end

function T.a_sound_that_is_not_ready()
	local own, is_ready = made(), true
	local playing = own.output:play(sound(RATE, 1, nil, function(i) return (i + 1) / 1e6 end, function() return is_ready end))
	own.go(200)
	is_ready = false
	own.go(300)
	local stuck = playing:get_position_samples()
	own.go(100)
	eq(playing:get_position_samples(), stuck)
	eq(own.out[1][#own.out[1]], 0)
	is_ready = true
	own.go(300)
	near(playing:get_position_samples(), own.out[1][#own.out[1]] * 1e6, 2)
	-- Nothing of it was left out.
	local last = 0
	for _, value in ipairs(own.out[1]) do
		if value ~= 0 then
			near(value * 1e6, last + 1, 0.1)
			last = value * 1e6
		end
	end
end

function T.one_that_can_not_be_read()
	local own = made()
	local bad = sound(RATE, 1, nil, function() error("it is broken") end)
	local good = own.output:play(sound(RATE, 1, nil, function() return 0.5 end))
	local playing = own.output:play(bad)
	own.go(200)
	eq(playing.has_ended, true)
	assert(playing.error_message:find("it is broken", 1, true), playing.error_message)
	eq(good.has_ended, false)
	eq(own.out[1][#own.out[1]], 0.5)
end

-- Time goes on without a line, and the sound is heard again from where it is by then.
function T.a_line_that_goes_away_and_comes_back()
	local own = made()
	local playing = own.output:play(sound(RATE, 1, nil, function(i) return (i + 1) / 1e6 end))
	own.go(500)
	local at = playing:get_position_samples()
	own.can_open = false
	own.break_line()
	eq(own.output.error_message, "it was pulled out")
	near(playing:get_position_samples(), at, 1)
	own.go(1000)
	near(playing:get_position_samples(), at + RATE, 100)
	eq(own.output.error_message, "somebody else has it")
	local short = own.output:play(sound(RATE, 1, RATE / 10, function() return 0 end))
	own.go(200)
	eq(short.has_ended, true)
	own.can_open = true
	own.go(1200)
	eq(own.opened, 2)
	eq(own.output.error_message, nil)
	near(playing:get_position_samples(), own.out[1][#own.out[1]] * 1e6, 2)
	near(playing:get_position_samples(), at + 2.4 * RATE, 0.12 * RATE)
end

-- Others can't use the device while a line has it alone.
function T.the_line_is_closed_when_nothing_plays()
	local own = made()
	eq(own.opened, 0)
	own.output:play(sound(RATE, 1, 4800, function() return 0.5 end))
	own.go(1000)
	eq(own.is_open, true)
	own.go(2000)
	eq(own.is_open, false)
	own.output:play(sound(RATE, 1, 4800, function() return 0.5 end))
	own.go(100)
	eq(own.opened, 2)
	own.output:close()
	eq(own.is_open, false)
end

function T.nobody_opens_a_line()
	local own = made()
	own.can_open = false
	local playing = own.output:play(sound(RATE, 1, RATE, function() return 0.5 end))
	own.go(1200)
	eq(playing.has_ended, true)
	eq(own.output.error_message, "somebody else has it")
end

return T
