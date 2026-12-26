-- Finds with the program FFmpeg.
--
--   ffmpeg_finder(workshop) -> { sounds, scenes }: a SoundFinder and a SceneFinder (media.finding). workshop: media.workshop's, with the program `ffmpeg`
--   It has no PictureFinder: cropdetect only knows black borders, and ssim takes squares of 8 px instead of a Gaussian
local ffmpeg = require("commands.made.ffmpeg")
local finding = require("media.finding")
local images = require("media.images")
local memories = require("bind.memory")
local pictures = require("media.pictures")
local results = require("results")
local sounds = require("media.sounds")
local workshops = require("media.workshop")

local abs, min = math.abs, math.min

local command = ffmpeg.itself
-- How much sound is read at once (seconds).
local PIECE = 5

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	local tools = workshop.tools

	-- Sends all of the source through these filters, and gives what FFmpeg said about it.
	local function listen(source, filters, told)
		--: is(source, sounds.SoundSource)
		--: is(filters, String)
		--: is(told, results.Told(String))
		local seconds, rate = source.seconds or 0, source.samples_per_second
		local total, at, progress = math.floor(seconds * rate + 0.5), 0, results.steps_with_progress()
		progress.now(workshops.work(workshop, {}, function(bench)
			bench.feed(command.call({ command.hide_banner(), command.raw("-nostats"), command.f("f32le"), command.ar(("%d"):format(rate), nil), command.ch_layout(("%dc"):format(source.channels), nil), command.i("pipe:0"), command.af(filters), command.f("null"), command.raw("-") }), function(give)
				if at >= total then return give(nil) end
				local count = min(total - at, math.floor(PIECE * rate))
				bench.steps.now(source.read(at, count, function(result)
					if result.is ~= "done" then return bench.tell(result) end
					at = at + count
					progress.tell_progress({ done = at / rate, total = seconds, unit = "seconds" })
					give(result.value.values:bytes():text(0, count * source.channels * 4))
				end))
			end, function(_, said) bench.tell(results.done(said)) end)
		end, told))
		return progress.running
	end
	--: is_function(listen, { sounds.SoundSource, String, results.Told(String) }, { results.Running })

	local function problem_of(source)
		--: is(source, sounds.SoundSource)
		if not source.seconds then return "nobody says how long it is" end
		if source.samples_per_second % 1 ~= 0 then return "FFmpeg only knows whole rates" end
		return nil
	end
	--: is_function(problem_of, { sounds.SoundSource }, { Optional(String) })

	local function find_silence(source, limit, told)
		--: is(source, sounds.SoundSource)
		--: is(limit, finding.SilenceLimit)
		--: is(told, results.Told(List(finding.Silence)))
		local problem = problem_of(source)
		if problem then return results.later(tools, told, results.failed(problem)) end
		local rate = source.samples_per_second
		-- Just above, as it wants samples below it. And it doesn't tell a piece that is exactly as long as wanted.
		return listen(source, ("silencedetect=noise=%.12g:duration=%.6f"):format(limit.quieter_than * (1 + 1e-6) + 1e-12, math.max(0, limit.at_least_seconds - 1 / rate)), function(result)
			--: is(result, results.Result(String))
			if result.is ~= "done" then return told(result) end
			local found, from = {}, nil
			--: is(found, List(finding.Silence))
			--: is(from, Optional(Number))
			for what, value in result.value:gmatch("silence_(%a+): (%-?[%d.e+-]+)") do
				local seconds, start = tonumber(value), from
				-- What it writes are samples but for its rounding.
				if seconds then seconds = math.floor(seconds * rate + 0.5) / rate end
				if what == "start" then from = seconds
				elseif seconds and start then
					if seconds - start >= limit.at_least_seconds - 1e-9 then found[#found + 1] = { from_seconds = math.max(0, start), seconds = seconds - math.max(0, start) } end
					from = nil
				end
			end
			told(results.done(found))
		end)
	end
	--: is_function(find_silence, { sounds.SoundSource, finding.SilenceLimit, results.Told(List(finding.Silence)) }, { results.Running })

	local function measure_loudness(source, told)
		--: is(source, sounds.SoundSource)
		--: is(told, results.Told(finding.Loudness))
		local problem = finding.problem_of_loudness(source)
		if problem then return results.later(tools, told, results.failed(problem)) end
		return listen(source, "astats=measure_perchannel=none:measure_overall=Peak_level,ebur128=framelog=quiet:metadata=1,ametadata=print:key=lavfi.r128.I:file=/dev/stderr", function(result)
			--: is(result, results.Result(String))
			if result.is ~= "done" then return told(result) end
			-- What it is for all until then, again and again. Its summary has only one digit after the point.
			local lufs = nil
			--: is(lufs, Optional(Number))
			for value in result.value:gmatch("r128%.I=(%-?[%d.]+)") do lufs = tonumber(value) end
			local peak = result.value:match("Peak level dB: (%-?[%w.]+)")
			local decibels = tonumber(peak or "")
			-- It says -70 where nothing is louder than that.
			local measured = { integrated_lufs = lufs and lufs > -70 and lufs or nil, largest = decibels and decibels > -math.huge and 10 ^ (decibels / 20) or 0 } --: is(measured, finding.Loudness)
			told(results.done(measured))
		end)
	end
	--: is_function(measure_loudness, { sounds.SoundSource, results.Told(finding.Loudness) }, { results.Running })

	local function find_scene_changes(source, how, told)
		--: is(source, pictures.PictureSource)
		--: is(how, finding.SceneLimit)
		--: is(told, results.Told(List(finding.SceneChange)))
		local seconds = source.seconds
		if not seconds then return results.later(tools, told, results.failed("nobody says how long it is")) end
		local total, number, progress, count = math.ceil(seconds * how.pictures_per_second - 1e-6), 0, results.steps_with_progress(), source.width_px * source.height_px
		if total < 2 then
			local none = {} --: is(none, List(finding.SceneChange))
			return results.later(tools, told, results.done(none))
		end
		progress.now(workshops.work(workshop, {}, function(bench)
			local size = ("%dx%d"):format(source.width_px, source.height_px)
			bench.feed(command.call({ command.hide_banner(), command.loglevel("error"), command.f("rawvideo"), command.pix_fmt("gray16le", nil), command.s(size, nil), command.i("pipe:0"),
				command.vf("scale=in_range=pc:out_range=pc,format=yuv444p16le,tblend=c0_mode=difference:c1_mode=normal:c2_mode=normal,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=-"), command.f("null"), command.raw("-") }), function(give)
				if number >= total then return give(nil) end
				bench.steps.now(source.read(number / how.pictures_per_second, function(result)
					if result.is ~= "done" then return bench.tell(result) end
					local brightness, values = images.brightness(memory, result.value), memory.UInt16s(count)
					for i = 0, count - 1 do values:set(i, math.floor(brightness:get(i) * 65535 + 0.5)) end
					number = number + 1
					progress.tell_progress({ done = number, total = total, unit = "pictures" })
					give(values:bytes():text(0, count * 2))
				end))
			end, function(output)
				local found, last, n = {}, 0, 0
				--: is(found, List(finding.SceneChange))
				-- The first is that of the second picture to the first.
				for value in output:gmatch("YAVG=([%d.e+-]+)") do
					n = n + 1
					local own = (tonumber(value) or 0) / 65535
					local least = min(own, abs(own - last))
					if least > how.least then found[#found + 1] = { at_seconds = n / how.pictures_per_second, difference = least } end
					last = own
				end
				bench.tell(results.done(found))
			end)
		end, told))
		return progress.running
	end
	--: is_function(find_scene_changes, { pictures.PictureSource, finding.SceneLimit, results.Told(List(finding.SceneChange)) }, { results.Running })

	return { sounds = { name = "FFmpeg", most_off_seconds = 1e-6, most_off_decibels = 0.01, find_silence = find_silence, measure_loudness = measure_loudness }, scenes = { name = "FFmpeg", most_off = 5e-5, find_scene_changes = find_scene_changes } }
end
