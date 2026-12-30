-- Records with FFmpeg: files of Matroska with FFV1 or H.264, and samples as floats.
--
--   ffmpeg_recorder(workshop, memory) -> a Recorder (media.recording). workshop: media.media_tool_sandbox's, with the program `ffmpeg`
--   Each piece is encoded by a program of its own while it comes. With "bits per second", pictures have 8 bits and no opacity
local ffmpeg = require("commands.made.ffmpeg")
local files = require("files.file")
local folders = require("folders.folder")
local images = require("media.pixel_buffer")
local matroska = require("media.matroska")
local memories = require("bind.memory")
local recording = require("media.recording")
local results = require("results")
local workshops = require("media.media_tool_sandbox")

local command = ffmpeg.itself
-- What may wait for the program (bytes), before pictures are left out: a quarter of a second of 1920 x 1080 px.
local MOST_WAITING = 2 ^ 26

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	return { name = "FFmpeg", has_pictures = true, record = function(wanted, told)
		local is_clear = false
		return recording.record(workshop.tools, memory, wanted, { ending = "mkv", has_pictures = true, begin = function(piece)
			local shown, sounding, quality, count_samples = piece.shown, piece.sounding, piece.quality, 0
			local bits = quality.discriminator == "exact" and 16 or 8
			local waiting, first, last, is_done, asked = {}, 1, 0, false, nil
			--: is(waiting, Map(Number, String))
			--: is(asked, Optional(Function({ Optional(String) }, {})))
			local bytes, ending, gave_up, result = 0, nil, nil, nil
			--: is(ending, Optional(results.ResultCallback(files.File)))
			--: is(gave_up, Optional(results.ResultCallback(results.NoValue)))
			--: is(result, Optional(results.Result(files.File)))
			local function hand_over()
				--: returns()
				local give = asked
				if not give then return end
				local content = waiting[first]
				if content then
					asked, waiting[first] = nil, nil
					first, bytes = first + 1, bytes - #content
					give(content)
				elseif is_done then
					asked = nil
					give(nil)
				end
			end
			local function add(content)
				--: is(content, String)
				--: returns()
				last = last + 1
				waiting[last], bytes = content, bytes + #content
				hand_over()
			end
			local function look_for_end()
				--: returns()
				local there, finished, left = result, ending, gave_up
				if not there then return end
				if finished then
					ending = nil
					finished(there)
				elseif left then
					gave_up = nil
					left(results.success_without_value)
				end
			end

			local list = { command.hide_banner(), command.loglevel("error"), command.f("matroska"), command.i("pipe:0") } --: is(list, List(ffmpeg.OfFfmpeg))
			local function more(...)
				--: is(..., String)
				--: returns()
				for _, one in ipairs({ ... }) do list[#list + 1] = command.raw(one) end
			end
			if shown then
				-- The option -r sometimes takes the next picture for one that is missing.
				local steady = ("fps=%.9g:start_time=0:round=near"):format(piece.pictures_per_second)
				more("-map", "0:v:0", "-fps_mode", "passthrough")
				if quality.discriminator == "exact" then more("-vf", steady, "-c:v", "ffv1", "-pix_fmt", "gbrap16le")
				else
					more("-vf", steady .. (",pad=ceil(iw/2)*2:ceil(ih/2)*2,scale=out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_int,format=yuv420p,setparams=range=tv:color_primaries=bt709:color_trc=iec61966-2-1:colorspace=bt709"),
						"-c:v", "libx264", "-preset", "veryfast", "-b:v", ("%d"):format(quality.pictures))
				end
				more("-threads", "4")
			end
			if sounding then more("-map", "0:a:0", "-c:a", "pcm_f32le") end
			more("-fflags", "+bitexact", "-f", "matroska")
			local running = workshops.work(workshop, {}, function(bench)
				--: is(bench, workshops.Bench(files.File))
				local name = bench.name("mkv")
				list[#list + 1] = command.raw(name)
				bench.feed(command.call(list), function(give)
					asked = give
					hand_over()
				end, function()
					if gave_up then return bench.tell({ discriminator = "stopped" }) end
					bench.find(name, function(file)
						bench.steps.set_current_operation(folders.copy_file(file, piece.place, function(copied)
							if copied.discriminator ~= "done" then return bench.tell(copied) end
							bench.tell(results.success(copied.value.value.file))
						end))
					end)
				end)
			end, function(ended)
				result = ended
				waiting, bytes = {}, 0
				look_for_end()
			end)
			add(matroska.head({ width_px = shown and shown.width_px, height_px = shown and shown.height_px, pictures_per_second = piece.pictures_per_second, bits = bits, samples_per_second = sounding and sounding.samples_per_second, channels = sounding and sounding.channels }))
			return { add_picture = function(image, number)
				local own = image
				if bits == 8 then
					own = images.on_black(memory, image)
					if own ~= image then is_clear = true end
				end
				add(matroska.picture(number / piece.pictures_per_second, bits == 16 and images.text(own) or images.text_of_8_bits(memory, own)))
			end, add_samples = function(samples)
				add(matroska.samples(count_samples / samples.samples_per_second, samples.values:bytes():text(0, samples.count * samples.channels * 4)))
				count_samples = count_samples + samples.count
			end, is_full = function() return bytes > MOST_WAITING end, finish = function(finished)
				is_done, ending = true, finished
				hand_over()
				if result then workshop.tools.schedule(look_for_end, workshop.tools.now_ms()) end
			end, give_up = function(left)
				is_done, gave_up = true, left
				running.cancel()
				if result then workshop.tools.schedule(look_for_end, workshop.tools.now_ms()) end
			end }
		end }, function(recorded)
			if recorded.discriminator ~= "done" then return told(recorded) end
			if not is_clear then return told(recorded) end
			local losses = {} --: is(losses, List(results.DataLoss))
			for i, one in ipairs(recorded.value.data_losses) do losses[i] = one end
			losses[#losses + 1] = { lost_item_description = "what could be seen through its pictures", reason = "H.264 has no opacity here. There's black behind them now" }
			told(results.success_with_data_losses(recorded.value.value, losses))
		end)
	end }
end
