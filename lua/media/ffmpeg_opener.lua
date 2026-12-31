-- Opens films with the programs FFmpeg and ffprobe, as they are installed.
--
--   ffmpeg_opener({ tools, memory, ffmpeg, ffprobe, place, folder, environment }) -> a FilmOpener (media.open_media). ffmpeg, ffprobe: the programs. place and folder: the same one, which is
--     only for this
--   It starts a program for each picture and each piece of sound, which takes 50 ms or more: it's for a few, and not for playing. The programs have to be shut in (linux.commands), as a file can
--   be from anybody: they get that one file, which they can't change, and no network
local copies_of = require("media.temporary_copies")
local commands = require("commands.process_runner")
local ffmpeg = require("commands.made.ffmpeg")
local films = require("media.videos")
local folders = require("folders.folder")
local images = require("media.pixel_buffer")
local memories = require("bind.memory")
local mixing = require("media.audio_mixing")
local opening = require("media.open_media")
local pictures = require("media.images")
local places = require("commands.path_capabilities")
local probed = require("media.ffprobe_output")
local results = require("results")
local sounds = require("media.sounds")
local srt = require("media.srt")
local workshops = require("media.media_tool_sandbox")

local floor, max = math.floor, math.max

--: Options = { tools = results.EventLoop, memory = memories.Memory, ffmpeg = commands.Program, ffprobe = commands.Program, place = places.PathCapability, folder = folders.Folder, environment = List(String) }
--: Arguments = List(ffmpeg.OfFfmpeg)

local command = ffmpeg.itself
-- From here on it doesn't decode the sound from its beginning. It begins so much before what is wanted (seconds).
local FAR, BEFORE = 30, 10
-- Those of FFmpeg's decoders of subtitles that give pictures.
local DRAWN = { dvd_subtitle = true, hdmv_pgs_subtitle = true, dvb_subtitle = true, xsub = true, dvb_teletext = true } --: is(DRAWN, Set(String))

-- What was asked once is kept, and those who ask while it's under way hear of it, too.
local function remembered(tools, ask)
	--: is(tools, results.EventLoop)
	--: is(ask, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: returns(Function({ results.ResultCallback(T) }, { results.Operation }))
	local known, waiting = nil, {}
	--: is(known, Optional(results.Success(T)))
	--: is(waiting, List(results.ResultCallback(T)))
	return function(told)
		--: is(told, results.ResultCallback(T))
		local there = known
		if there then return results.deliver_later(tools, told, there) end
		local is_over = false
		waiting[#waiting + 1] = function(result)
			if is_over then return end
			is_over = true
			told(result)
		end
		if #waiting == 1 then
			ask(function(result)
				if result.discriminator == "done" then known = result else known = nil end
				local all = waiting
				waiting = {}
				for _, one in ipairs(all) do one(result) end
			end)
		end
		return { cancel = function()
			if is_over then return end
			is_over = true
			tools.schedule(function() told({ discriminator = "stopped" }) end, tools.now_ms())
		end }
	end
end

return function(options)
	--: is(options, Options)
	local tools, memory = options.tools, options.memory
	local copies = copies_of.new({ tools = tools, place = options.place, folder = options.folder })
	local workshop = workshops.new({ tools = tools, program = options.ffmpeg, place = options.place, folder = options.folder, environment = options.environment })
	local looking = workshops.new({ tools = tools, program = options.ffprobe, place = options.place, folder = options.folder, environment = options.environment })

	-- What FFmpeg writes when it's told this.
	local function output_of(copy, list, said, told)
		--: is(copy, copies_of.Copy)
		--: is(list, Arguments)
		--: is(said, List(String))
		--: is(told, results.ResultCallback(String))
		--: returns(results.Operation)
		local all = { command.hide_banner(), command.loglevel("error") } --: is(all, Arguments)
		for _, one in ipairs(list) do all[#all + 1] = one end
		all[#all + 1] = command.raw("pipe:1")
		return workshops.ask(workshop, copy.place, command.call(all), function(result)
			if result.discriminator ~= "done" then return told(result) end
			for line in result.value.said:gmatch("[^\n]+") do if #said < 100 then said[#said + 1] = line end end
			told(results.success(result.value.output))
		end)
	end

	local function given_picture(copy, facts, stream, width, height, said)
		--: is(copy, copies_of.Copy)
		--: is(facts, probed.Facts)
		--: is(stream, probed.Stream)
		--: is(width, Number)
		--: is(height, Number)
		--: is(said, List(String))
		--: returns(pictures.Picture)
		local moments = remembered(tools, function(told) return probed.moments(looking, copy, stream.index, told) end)
		return { discriminator = "given", source = { width_px = width, height_px = height, seconds = not stream.is_cover and facts.seconds or nil, read = function(at, told)
			local steps = results.create_operation_sequence()
			steps.set_current_operation(moments(function(result)
				--: is(result, results.Result(List(Number)))
				if result.discriminator ~= "done" then return told(result) end
				if steps.is_canceled() then return told({ discriminator = "stopped" }) end
				-- The last one that is seen by then. -ss gives the first that comes no sooner than it says.
				local moment = 0
				for _, one in ipairs(result.value) do
					local shown = one - facts.starts_at_seconds
					if shown <= at + 1e-6 then moment = shown end
				end
				local list = {} --: is(list, Arguments)
				if moment > 0.0005 and not stream.is_cover then list[#list + 1] = command.ss(("%.6f"):format(moment - 0.0005)) end
				for _, one in ipairs({ command.i(copy.name), command.map(("0:%d"):format(stream.index)), command.frames("1", "v"), command.vf(("scale=%d:%d:flags=bicubic+accurate_rnd+full_chroma_int+full_chroma_inp,format=rgba64le"):format(width, height)), command.f("rawvideo") }) do list[#list + 1] = one end
				steps.set_current_operation(output_of(copy, list, said, function(output)
					--: is(output, results.Result(String))
					if output.discriminator ~= "done" then return told(output) end
					local image = images.of_text(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height }, output.value)
					told(image and results.success(image) or results.failed("this picture can't be read"))
				end))
			end))
			return steps.operation
		end } }
	end

	local function given_sound(copy, facts, stream, said)
		--: is(copy, copies_of.Copy)
		--: is(facts, probed.Facts)
		--: is(stream, probed.Stream)
		--: is(said, List(String))
		--: returns(sounds.Sound)
		local rate, channels = stream.samples_per_second, stream.channels
		return { discriminator = "given", source = { channels = channels, samples_per_second = rate, seconds = stream.seconds or facts.seconds, read = function(stretch, told)
			local from, count = stretch.first, stretch.count
			local begin = from / rate > FAR and floor(from / rate - BEFORE) or 0
			local list = {} --: is(list, Arguments)
			if begin > 0 then list[1] = command.ss(("%d"):format(begin)) end
			local first = from - begin * rate
			-- What the file leaves out is silence, also before its first sample.
			for _, one in ipairs({ command.i(copy.name), command.map(("0:%d"):format(stream.index)), command.af(("aresample=async=1:first_pts=0,atrim=start_sample=%d:end_sample=%d"):format(first, first + count)), command.f("f32le") }) do list[#list + 1] = one end
			return output_of(copy, list, said, function(output)
				--: is(output, results.Result(String))
				if output.discriminator ~= "done" then return told(output) end
				local out, bytes = mixing.new(memory, rate, channels, count), output.value
				-- After its end there's silence.
				out.values:bytes():write_string(0, bytes:sub(1, floor(#bytes / 4 / channels) * 4 * channels):sub(1, count * channels * 4))
				told(results.success(out))
			end)
		end } }
	end

	local function given_texts(copy, stream, said)
		--: is(copy, copies_of.Copy)
		--: is(stream, probed.Stream)
		--: is(said, List(String))
		--: returns(films.Texts)
		local lines_of = remembered(tools, function(told)
			--: is(told, results.ResultCallback(List(films.Line)))
			return output_of(copy, { command.i(copy.name), command.map(("0:%d"):format(stream.index)), command.f("srt") }, said, function(output)
				--: is(output, results.Result(String))
				if output.discriminator ~= "done" then return told(output) end
				told(results.success(srt.read(output.value)))
			end)
		end)
		return { discriminator = "given", read = function(between, told)
			local from, to = between.from_seconds, between.to_seconds
			return lines_of(function(result)
				--: is(result, results.Result(List(films.Line)))
				if result.discriminator ~= "done" then return told(result) end
				local out = {} --: is(out, List(films.Line))
				for _, line in ipairs(result.value) do if line.at_seconds < to and line.at_seconds + (line.seconds or math.huge) > from then out[#out + 1] = line end end
				told(results.success(out))
			end)
		end }
	end

	-- As it's seen: with square pixels, so that nothing is lost, and turned.
	local function size_of(stream)
		--: is(stream, probed.Stream)
		--: returns(Number, Number)
		local width, height, shape = stream.width, stream.height, stream.pixel_shape
		if shape > 1 then width = max(1, floor(width * shape + 0.5)) elseif shape < 1 then height = max(1, floor(height / shape + 0.5)) end
		if floor(stream.degrees_counterclockwise / 90 + 0.5) % 2 == 1 then return height, width end
		return width, height
	end

	local function film_of(copy, facts, said, losses)
		--: is(copy, copies_of.Copy)
		--: is(facts, probed.Facts)
		--: is(said, List(String))
		--: is(losses, List(results.DataLoss))
		--: returns(Optional(films.Film), Optional(String))
		local picture, rate, cover, seconds, tracks, subtitles = nil, nil, nil, facts.seconds, {}, {}
		--: is(picture, Optional(pictures.Picture))
		--: is(rate, Optional(Number))
		--: is(cover, Optional(pictures.Picture))
		--: is(tracks, List(films.Track))
		--: is(subtitles, List(films.Subtitles))
		for _, stream in ipairs(facts.streams) do
			if stream.kind == "video" and stream.width > 0 then
				local width, height = size_of(stream)
				if stream.is_cover then cover = cover or given_picture(copy, facts, stream, width, height, said)
				elseif picture then losses[#losses + 1] = { lost_item_description = "another picture beside the first", reason = "a film has one" }
				else
					picture, rate = given_picture(copy, facts, stream, width, height, said), stream.pictures_per_second
					if stream.transfer == "smpte2084" or stream.transfer == "arib-std-b67" or stream.primaries == "bt2020" then losses[#losses + 1] = { lost_item_description = "what is brighter than white, and colors that sRGB doesn't have", reason = "a picture has the colors of sRGB" } end
				end
			elseif stream.kind == "audio" and stream.channels > 0 and stream.samples_per_second > 0 then
				tracks[#tracks + 1] = { sound = given_sound(copy, facts, stream, said), language = stream.language, title = stream.title }
				if not seconds then seconds = stream.seconds end
			elseif stream.kind == "subtitle" then
				if DRAWN[stream.codec] then losses[#losses + 1] = { lost_item_description = "the subtitles" .. (stream.language and " in " .. stream.language or ""), reason = "they are pictures, and not text" }
				else subtitles[#subtitles + 1] = { texts = given_texts(copy, stream, said), language = stream.language, title = stream.title } end
			end
		end
		if not picture and #tracks == 0 then return nil, "there is neither a picture nor a sound in it" end
		if not seconds then return nil, "nobody can say how long this is" end
		return { seconds = seconds, picture = picture, pictures_per_second = rate, sounds = tracks, subtitles = subtitles, chapters = facts.chapters, about = facts.about, cover = cover }, nil
	end

	return { open = function(file, told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(copies_of.copy(copies, file, function(copied)
			if copied.discriminator ~= "done" then return told(copied) end
			local copy = copied.value
			steps.set_current_operation(probed.probe_file(looking, copy, function(looked)
				if looked.discriminator ~= "done" then
					copy.remove()
					return told(looked)
				end
				local said, losses = {}, {}
				--: is(said, List(String))
				--: is(losses, List(results.DataLoss))
				local film, why = film_of(copy, looked.value, said, losses)
				if not film then
					copy.remove()
					return told(results.failed(why or "this is no film"))
				end
				local opened = { film = film, list_problems = function(hear)
					local all = {} --: is(all, List(opening.Problem))
					for i, line in ipairs(said) do all[i] = { at_seconds = nil, why = line } end
					return results.deliver_later(tools, hear, results.success_with_list_page(all, nil))
				end, close = copy.remove } --: is(opened, opening.OpenedFilm)
				told(results.success_with_data_losses(opened, losses))
			end))
		end))
		return steps.operation
	end }
end
