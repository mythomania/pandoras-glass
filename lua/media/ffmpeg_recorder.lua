-- Records with FFmpeg, as Matroska with FFV1 or H.264, and with samples as floats. A separate process encodes each segment while it is
-- recorded. With a bitrate, images have 8 bits per channel and no transparency.
local ffmpeg = require("commands.made.ffmpeg")
local files = require("files.file")
local folders = require("folders.folder")
local pixel_buffer = require("media.pixel_buffer")
local matroska = require("media.matroska")
local memories = require("bind.memory")
local recording = require("media.recording")
local results = require("results")
local media_tool_sandbox = require("media.media_tool_sandbox")

local command = ffmpeg.itself
-- How much data can wait for FFmpeg before images are dropped: a quarter of a second at 1920 x 1080 px.
local MAX_BUFFERED_BYTES = 2 ^ 26

-- tool_sandbox: with the program ffmpeg.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns(recording.Recorder)
	return { name = "FFmpeg", supports_images = true, record = function(recording_options, callback)
		local is_transparent = false
		return recording.record_segments(tool_sandbox.event_loop, memory, recording_options, { file_extension = "mkv", supports_images = true, create_writer = function(segment_options)
			local image_format, sound_format, quality, sample_count = segment_options.image_format, segment_options.sound_format, segment_options.quality, 0
			local bits_per_channel = quality.discriminator == "lossless" and 16 or 8
			local waiting_chunks, first_waiting, last_waiting, is_input_complete, provide_requested_chunk = {}, 1, 0, false, nil
			--: is(waiting_chunks, Map(Number, String))
			--: is(provide_requested_chunk, Optional(Function({ Optional(String) }, {})))
			local buffered_bytes, on_finished, on_discarded, segment_result = 0, nil, nil, nil
			--: is(on_finished, Optional(results.ResultCallback(files.File)))
			--: is(on_discarded, Optional(results.ResultCallback(results.NoValue)))
			--: is(segment_result, Optional(results.Result(files.File)))
			local function provide_next_chunk()
				--: returns()
				local provide_chunk = provide_requested_chunk
				if not provide_chunk then return end
				local chunk = waiting_chunks[first_waiting]
				if chunk then
					provide_requested_chunk, waiting_chunks[first_waiting] = nil, nil
					first_waiting, buffered_bytes = first_waiting + 1, buffered_bytes - #chunk
					provide_chunk(chunk)
				elseif is_input_complete then
					provide_requested_chunk = nil
					provide_chunk(nil)
				end
			end
			local function add(chunk)
				--: is(chunk, String)
				--: returns()
				last_waiting = last_waiting + 1
				waiting_chunks[last_waiting], buffered_bytes = chunk, buffered_bytes + #chunk
				provide_next_chunk()
			end
			local function report_end()
				--: returns()
				local known_result, finished_callback, discarded_callback = segment_result, on_finished, on_discarded
				if not known_result then return end
				if finished_callback then
					on_finished = nil
					finished_callback(known_result)
				elseif discarded_callback then
					on_discarded = nil
					discarded_callback(results.success_without_value)
				end
			end

			local call_arguments = { command.hide_banner(), command.loglevel("error"), command.f("matroska"), command.i("pipe:0") } --: is(call_arguments, List(ffmpeg.OfFfmpeg))
			local function add_arguments(...)
				--: is(..., String)
				--: returns()
				for _, argument in ipairs({ ... }) do call_arguments[#call_arguments + 1] = command.raw(argument) end
			end
			if image_format then
				-- The option -r sometimes uses the next frame in place of a missing one.
				local frame_rate_filter = ("fps=%.9g:start_time=0:round=near"):format(segment_options.frames_per_second)
				add_arguments("-map", "0:v:0", "-fps_mode", "passthrough")
				if quality.discriminator == "lossless" then add_arguments("-vf", frame_rate_filter, "-c:v", "ffv1", "-pix_fmt", "gbrap16le")
				else
					add_arguments("-vf", frame_rate_filter .. (",pad=ceil(iw/2)*2:ceil(ih/2)*2,scale=out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_int,format=yuv420p,setparams=range=tv:color_primaries=bt709:color_trc=iec61966-2-1:colorspace=bt709"),
						"-c:v", "libx264", "-preset", "veryfast", "-b:v", ("%d"):format(quality.image_bits_per_second))
				end
				add_arguments("-threads", "4")
			end
			if sound_format then add_arguments("-map", "0:a:0", "-c:a", "pcm_f32le") end
			add_arguments("-fflags", "+bitexact", "-f", "matroska")
			local operation = media_tool_sandbox.run_in_temporary_folder(tool_sandbox, {}, function(session)
				--: is(session, media_tool_sandbox.ToolSession(files.File))
				local output_name = session.create_file_name("mkv")
				call_arguments[#call_arguments + 1] = command.raw(output_name)
				session.run_tool_with_streamed_input(command.call(call_arguments), function(provide_chunk)
					provide_requested_chunk = provide_chunk
					provide_next_chunk()
				end, function()
					if on_discarded then return session.finish({ discriminator = "stopped" }) end
					session.find_file(output_name, function(file)
						session.operation_sequence.set_current_operation(folders.copy_file(file, segment_options.destination, function(copy_result)
							if copy_result.discriminator ~= "done" then return session.finish(copy_result) end
							session.finish(results.success(copy_result.value.value.file))
						end))
					end)
				end)
			end, function(session_result)
				segment_result = session_result
				waiting_chunks, buffered_bytes = {}, 0
				report_end()
			end)
			add(matroska.encode_header({ width_px = image_format and image_format.width_px, height_px = image_format and image_format.height_px, frames_per_second = segment_options.frames_per_second, bits_per_channel = bits_per_channel, samples_per_second = sound_format and sound_format.samples_per_second, channels = sound_format and sound_format.channels }))
			return { add_image = function(image, frame_number)
				local encoded_image = image
				if bits_per_channel == 8 then
					encoded_image = pixel_buffer.composite_on_black(memory, image)
					if encoded_image ~= image then is_transparent = true end
				end
				add(matroska.encode_image(frame_number / segment_options.frames_per_second, bits_per_channel == 16 and pixel_buffer.rgba16_bytes_from_image(encoded_image) or pixel_buffer.rgba8_bytes_from_image(memory, encoded_image)))
			end, add_samples = function(samples)
				add(matroska.encode_samples(sample_count / samples.samples_per_second, samples.interleaved_samples:bytes():text(0, samples.sample_count * samples.channels * 4)))
				sample_count = sample_count + samples.sample_count
			end, is_full = function() return buffered_bytes > MAX_BUFFERED_BYTES end, finish = function(on_segment_finished)
				is_input_complete, on_finished = true, on_segment_finished
				provide_next_chunk()
				if segment_result then tool_sandbox.event_loop.schedule(report_end, tool_sandbox.event_loop.now_ms()) end
			end, discard = function(on_segment_discarded)
				is_input_complete, on_discarded = true, on_segment_discarded
				operation.cancel()
				if segment_result then tool_sandbox.event_loop.schedule(report_end, tool_sandbox.event_loop.now_ms()) end
			end }
		end }, function(recording_result)
			if recording_result.discriminator ~= "done" then return callback(recording_result) end
			if not is_transparent then return callback(recording_result) end
			local losses = {} --: is(losses, List(results.DataLoss))
			for i, data_loss in ipairs(recording_result.value.data_losses) do losses[i] = data_loss end
			losses[#losses + 1] = { lost_item_description = "what could be seen through its pictures", reason = "H.264 has no opacity here. There's black behind them now" }
			callback(results.success_with_data_losses(recording_result.value.value, losses))
		end)
	end }
end
