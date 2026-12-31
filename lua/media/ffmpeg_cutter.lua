-- Cuts and joins files with FFmpeg without encoding them again.
--
-- Cuts begin at a key frame, and end before one or at the end of the file, so the parts can be joined again. Files with only sound are cut
-- between packets, which usually last 20 to 30 ms.
-- The programs have to be sandboxed (linux.commands), because the files can come from anybody. They get copies of the files in an empty
-- folder, and no network access.
local ffmpeg = require("commands.made.ffmpeg")
local ffprobe = require("commands.made.ffprobe")
local files = require("files.file")
local file_destinations = require("media.file_destinations")
local format_detection = require("media.format_detection")
local results = require("results")
local saving = require("media.saving")
local media_tool_sandbox = require("media.media_tool_sandbox")

local M = {}

-- Both sandboxes use the same folder. ffmpeg_sandbox: with the program ffmpeg. ffprobe_sandbox: with the program ffprobe.
--: FfmpegCutterOptions = { ffmpeg_sandbox = media_tool_sandbox.ToolSandbox, ffprobe_sandbox = media_tool_sandbox.ToolSandbox }
--: Arguments = List(ffmpeg.OfFfmpeg)
--: Packet = { at = Number, ends = Number }
-- encoding_description: text that is equal for two streams only if they can be joined. has_independent_sound_packets: whether each packet
-- of the sound can be decoded without the previous one.
--: EncodedFile = { encoding_description = String, stream_index = Number, is_sound = Boolean, has_independent_sound_packets = Boolean, start_seconds = Number }

local command, ffprobe_command = ffmpeg.itself, ffprobe.itself
-- The minimum copying speed that the time limit assumes, for a slow disk of a server. A file is read and written.
local MIN_BYTES_PER_SECOND = 2 ^ 22
-- Codecs whose packets can be decoded independently.
local INDEPENDENT_PACKET_CODECS = { flac = true, alac = true } --: is(INDEPENDENT_PACKET_CODECS, Set(String))

return function(options)
	--: is(options, FfmpegCutterOptions)
	--: returns(saving.VideoCutter)
	local ffmpeg_sandbox, ffprobe_sandbox = options.ffmpeg_sandbox, options.ffprobe_sandbox
	local event_loop = ffmpeg_sandbox.event_loop
	local no_losses = {} --: is(no_losses, List(results.DataLoss))

	-- Runs ffprobe in the folder of the session.
	local function run_ffprobe(session, requested_arguments, on_success)
		--: is(session, media_tool_sandbox.ToolSession(T))
		--: is(requested_arguments, List(ffprobe.OfFfprobe))
		--: is(on_success, Function({ String }, {}))
		--: returns()
		local ffprobe_arguments = { ffprobe_command.hide_banner(), ffprobe_command.loglevel("error") } --: is(ffprobe_arguments, List(ffprobe.OfFfprobe))
		for _, call_argument in ipairs(requested_arguments) do ffprobe_arguments[#ffprobe_arguments + 1] = call_argument end
		session.operation_sequence.set_current_operation(media_tool_sandbox.run_tool(ffprobe_sandbox, session.path_capability, ffprobe_command.call(ffprobe_arguments), function(result)
			if result.discriminator ~= "done" then return session.finish(result) end
			on_success(result.value.output)
		end))
	end

	local function read_encoding(session, name, on_success)
		--: is(session, media_tool_sandbox.ToolSession(T))
		--: is(name, String)
		--: is(on_success, Function({ EncodedFile }, {}))
		--: returns()
		run_ffprobe(session, { ffprobe_command.raw("-show_data_hash"), ffprobe_command.raw("md5"), ffprobe_command.of("compact=p=0"), ffprobe_command.show_entries("stream=index,codec_type,codec_name,profile,width,height,pix_fmt,sample_fmt,sample_rate,channels,channel_layout,extradata_hash:stream_disposition=attached_pic:format=start_time"), ffprobe_command.raw(name) }, function(output)
			local stream_descriptions, video_stream_index, sound_stream_index, sound_codec, start_seconds = {}, nil, nil, "", 0
			--: is(stream_descriptions, List(String))
			--: is(video_stream_index, Optional(Number))
			--: is(sound_stream_index, Optional(Number))
			for line in output:gmatch("[^\n]+") do
				local index, codec_type = tonumber(line:match("index=(%d+)") or ""), line:match("codec_type=(%a+)")
				-- MP4 also stores chapter titles in a stream, which is created again.
				if index and (codec_type == "video" or codec_type == "audio" or codec_type == "subtitle") then
					stream_descriptions[#stream_descriptions + 1] = line
					if codec_type == "video" and not line:find("attached_pic=1", 1, true) then video_stream_index = video_stream_index or index
					elseif codec_type == "audio" and not sound_stream_index then sound_stream_index, sound_codec = index, line:match("codec_name=([%w_]+)") or "" end
				else start_seconds = tonumber(line:match("start_time=([%d.-]+)") or "") or start_seconds end
			end
			local main_stream_index = video_stream_index or sound_stream_index
			if not main_stream_index then return session.finish(results.failed("there is neither a picture nor a sound in it")) end
			on_success({ encoding_description = table.concat(stream_descriptions, "\n"), stream_index = main_stream_index, is_sound = not video_stream_index, has_independent_sound_packets = not sound_stream_index or INDEPENDENT_PACKET_CODECS[sound_codec] or sound_codec:find("^pcm_") ~= nil, start_seconds = start_seconds })
		end)
	end

	-- Describes for an error message which file is meant.
	local function describe_file(file_number, file_count)
		--: is(file_number, Number); is(file_count, Number)
		--: returns(String)
		return file_count == 1 and "this" or ("number %d of these"):format(file_number)
	end

	-- Copies the files into the folder of a session, calls on_copied, and deletes everything afterward.
	local function run_with_copies(input_files, on_copied, callback)
		--: is(input_files, List(files.File))
		--: is(on_copied, Function({ media_tool_sandbox.ToolSession(T), List(String) }, {}))
		--: is(callback, results.ResultCallback(T))
		--: returns(results.Operation)
		local total_bytes = 0
		for _, input_file in ipairs(input_files) do total_bytes = total_bytes + (input_file.size_bytes or 0) end
		return media_tool_sandbox.run_in_temporary_folder(media_tool_sandbox.extend_time_limit(ffmpeg_sandbox, media_tool_sandbox.MAX_DURATION_SECONDS + 2 * total_bytes / MIN_BYTES_PER_SECOND), {}, function(session)
			local file_names = {} --: is(file_names, List(String))
			local function copy_next_file()
				--: returns()
				local file = input_files[#file_names + 1]
				if not file then return on_copied(session, file_names) end
				session.operation_sequence.set_current_operation(file.read_part({ from_byte = 0, count_bytes = format_detection.MAX_BYTES }, function(read_result)
					if read_result.discriminator ~= "done" then return session.finish(read_result) end
					local video_format = format_detection.detect_video_format(read_result.value)
					if not video_format then return session.finish(results.failed(describe_file(#file_names + 1, #input_files) .. " has a format that isn't known here")) end
					local name = session.create_file_name(video_format.file_extension)
					session.operation_sequence.set_current_operation(file_destinations.copy_file(file, file_destinations.create_folder_destination({ folder = session.folder, name = name }), function(copy_result)
						if copy_result.discriminator ~= "done" then return session.finish(copy_result) end
						file_names[#file_names + 1] = name
						copy_next_file()
					end))
				end))
			end
			copy_next_file()
		end, callback)
	end

	local function copy_to_destination(session, name, destination, on_success)
		--: is(session, media_tool_sandbox.ToolSession(T))
		--: is(name, String)
		--: is(destination, saving.NewFileDestination)
		--: is(on_success, Function({ files.File }, {}))
		--: returns()
		session.find_file(name, function(file)
			session.operation_sequence.set_current_operation(file_destinations.copy_file(file, destination, function(copy_result)
				if copy_result.discriminator ~= "done" then return session.finish(copy_result) end
				on_success(copy_result.value)
			end))
		end)
	end

	return { name = "FFmpeg", format_names = format_detection.VIDEO_FORMAT_NAMES, cut = function(video_cut, callback)
		--: is(video_cut, saving.VideoCut)
		local requested_start_seconds, requested_end_seconds = video_cut.start_seconds, video_cut.end_seconds
		if requested_end_seconds <= requested_start_seconds then return results.deliver_later(event_loop, callback, results.failed("there's nothing between these times")) end
		return run_with_copies({ video_cut.file }, function(session, file_names)
			local name = file_names[1] or ""
			read_encoding(session, name, function(encoded_file)
				run_ffprobe(session, { ffprobe_command.select_streams(("%d"):format(encoded_file.stream_index)), ffprobe_command.of("csv=p=0"), ffprobe_command.show_entries("packet=pts_time,duration_time,flags"), ffprobe_command.raw(name) }, function(output)
					local start_seconds, end_key_frame_seconds, file_end_seconds = 0, nil, 0
					--: is(end_key_frame_seconds, Optional(Number))
					for time_text, duration_text, flags in output:gmatch("([%d.-]+),([%d.]*)[^,\n]*,(%a*)[^\n]*\n") do
						local packet_seconds = (tonumber(time_text) or 0) - encoded_file.start_seconds
						file_end_seconds = math.max(file_end_seconds, packet_seconds + (tonumber(duration_text) or 0))
						if flags:sub(1, 1) == "K" then
							if packet_seconds <= requested_start_seconds + 1e-6 then start_seconds = math.max(start_seconds, packet_seconds) end
							if packet_seconds >= requested_end_seconds - 1e-6 and (not end_key_frame_seconds or packet_seconds < end_key_frame_seconds) then end_key_frame_seconds = packet_seconds end
						end
					end
					if file_end_seconds <= requested_start_seconds then return session.finish(results.failed("it's over by then")) end
					local end_seconds, output_name = end_key_frame_seconds or file_end_seconds, session.create_file_name(name:match("%.(%w+)$") or "")
					local call_arguments = { command.hide_banner(), command.loglevel("error") } --: is(call_arguments, Arguments)
					-- Slightly later, because FFmpeg rounds the times and would otherwise use the previous key frame.
					if start_seconds > 0 then call_arguments[#call_arguments + 1] = command.ss(("%.6f"):format(start_seconds + 1e-5)) end
					call_arguments[#call_arguments + 1] = command.i(name)
					if end_key_frame_seconds then call_arguments[#call_arguments + 1] = command.t(("%.6f"):format(end_seconds - start_seconds - 2e-5)) end
					for _, call_argument in ipairs({ command.map("0:v?"), command.map("0:a?"), command.map("0:s?"), command.raw("-c"), command.raw("copy"), command.map_metadata("0", nil), command.map_chapters("0") }) do call_arguments[#call_arguments + 1] = call_argument end
					-- Frames aren't stored in display order: some that belong after the end are stored before others that belong before it.
					if end_key_frame_seconds and not encoded_file.is_sound then for _, call_argument in ipairs({ "-bsf:v", ("noise=drop='gte(pts*tb,%.6f)'"):format(end_seconds - start_seconds - 1e-3) }) do call_arguments[#call_arguments + 1] = command.raw(call_argument) end end
					-- Otherwise, FFmpeg keeps some hidden sound from before the first frame, which would be heard once the file is joined
					-- to another.
					if start_seconds > 0 and not encoded_file.is_sound then for _, call_argument in ipairs({ "-bsf:a", "noise=drop='lt(pts*tb,-0.001)'" }) do call_arguments[#call_arguments + 1] = command.raw(call_argument) end end
					call_arguments[#call_arguments + 1] = command.raw(output_name)
					session.run_tool(command.call(call_arguments), nil, function()
						copy_to_destination(session, output_name, video_cut.destination, function(saved_file)
							local cut_file = { file = saved_file, start_seconds = start_seconds, end_seconds = end_seconds } --: is(cut_file, saving.CutVideoFile)
							local losses = {} --: is(losses, List(results.DataLoss))
							if start_seconds > 0 and not encoded_file.has_independent_sound_packets then losses[1] = { lost_item_description = "the first hundredth or so of a second of its sound", reason = "it can't be decoded without what was before" } end
							session.finish(results.success_with_data_losses(cut_file, losses))
						end)
					end)
				end)
			end)
		end, callback)
	end, join = function(files_to_join, callback)
		--: is(files_to_join, saving.VideoFilesToJoin)
		if #files_to_join.files == 0 then return results.deliver_later(event_loop, callback, results.failed("there's nothing to join")) end
		return run_with_copies(files_to_join.files, function(session, file_names)
			local checked_count, common_encoding = 0, nil
			--: is(common_encoding, Optional(String))
			local function join_files()
				--: returns()
				local list_lines = {} --: is(list_lines, List(String))
				for i, name in ipairs(file_names) do list_lines[i] = "file " .. name end
				local output_name, list_name = session.create_file_name((file_names[1] or ""):match("%.(%w+)$") or ""), session.create_file_name("txt")
				session.add_file(list_name, table.concat(list_lines, "\n") .. "\n", function()
					session.run_tool(command.call({ command.hide_banner(), command.loglevel("error"), command.f("concat"), command.i(list_name), command.map("0:v?"), command.map("0:a?"), command.map("0:s?"), command.raw("-c"), command.raw("copy"), command.raw(output_name) }), nil, function()
						copy_to_destination(session, output_name, files_to_join.destination, function(saved_file) session.finish(results.success_with_data_losses(saved_file, no_losses)) end)
					end)
				end)
			end
			local function check_next_file()
				--: returns()
				local name = file_names[checked_count + 1]
				if not name then return join_files() end
				read_encoding(session, name, function(encoded_file)
					local previous_encoding = common_encoding
					if previous_encoding and previous_encoding ~= encoded_file.encoding_description then
						return session.finish(results.failed(describe_file(checked_count + 1, #file_names) .. " isn't encoded in the same way as those before"))
					end
					common_encoding, checked_count = encoded_file.encoding_description, checked_count + 1
					check_next_file()
				end)
			end
			check_next_file()
		end, callback)
	end }
end
