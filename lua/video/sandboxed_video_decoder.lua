-- Reads a video in a sandboxed process, which sandboxed_process.process starts. video.video_reader sends the requests and must not trust
-- the responses, because a malicious file could have taken over the process.
--
-- A request has a name and numbers. The first number of a response is 1 if the request is finished. If it's 0, "continue" continues it.
-- That way, no response takes long unless a single call of FFmpeg does, and another request can be sent instead. The numbers 7 and 8 are
-- the number of problems so far and the timestamp of the last one, or -1. The text describes that problem. The other numbers and what is
-- written to the shared memory depend on the request:
--
-- - "read_info" is_minimal: size, missing_support. Writes the description of the file, with a zero byte after each value. `is_minimal` is 1
-- if the process has the minimal FFmpeg library. `missing_support` is 0 if everything can be decoded, 1 if some tracks can't, and 2 if the
-- library is of no use for the file, because it has video or because none of its sound can be decoded. In that case, nothing is written.
-- - "select_video_track", "select_sound_track", "select_subtitle_track" stream_index: chooses the track for the following requests.
-- - "read_frame_at", "read_frame_after", "read_key_frame" timestamp, width, height, can_return_planes: timestamp, duration, kind, format,
-- size. `kind` is 0 for opaque, 1 for alpha, 2 for none, 3 for planes and 4 for premultiplied_alpha. Writes the frame
-- (video.frame_decoder).
-- - "read_samples" first_sample, sample_count: end_sample. Writes the samples (video.sound_decoder).
-- - "read_peaks" expected_sample_count: pair_count, samples_per_pair, progress, samples_per_second, decoded_pair_count. Writes the pairs
-- (video.peak_finder). It responds with what it has every quarter of a second, and the same request continues.
-- - "read_subtitles" start, end: size, text_size. Writes the lines (video.subtitle_decoder).
-- - "read_frame_timestamps" stream_index: count. Writes the timestamps of all frames in ascending order, as doubles.
local ffmpeg = require("c.ffmpeg")
local subtitle_decoders = require("video.subtitle_decoder")
local memories = require("bind.memory")
local sandboxed_child = require("sandboxed_process.child")
local sandbox_message = require("sandboxed_process.message")
local peak_finders = require("video.peak_finder")
local frame_decoders = require("video.frame_decoder")
local sound_decoders = require("video.sound_decoder")
local track_decoders = require("video.track_decoder")

-- For how long the process works before it responds that it isn't finished (ms).
local SLICE_MS = 20
-- The maximum size of a single allocation in FFmpeg. A frame of the maximum size with 16 bits per color component fits.
local MAX_ALLOCATION_BYTES = 2 ^ 29
-- The maximum size of the name and of the value of a metadata tag.
local MAX_TAG_BYTES = 65536

-- Returns the numbers of the response, or nil if the time slice ended before that.
--: ContinueRequest = Function({ Function({}, { Boolean }) }, { Optional(List(Number)) })

return function(sys)
	--: is(sys, track_decoders.DecoderPlatform)
	--: returns(sandboxed_child.PrepareRequestHandler)
	local f, memory, now_ms = sys.libraries.ffmpeg, sys.memory, sys.now_ms

	-- Returns the names and values of an AVDictionary alternately, in the order of the file.
	local function parse_dictionary(has_dictionary, dictionary_text)
		--: is(has_dictionary, Boolean)
		--: is(dictionary_text, Optional(String))
		--: returns(List(String))
		local names_and_values = {}
		--: is(names_and_values, List(String))
		if not has_dictionary or not dictionary_text then return names_and_values end
		-- The separators are \1 and \2, which don't occur in texts. FFmpeg writes a backslash before separators and backslashes in names
		-- and values.
		local parts, current_part, position = {}, "", 1
		--: is(parts, List(String))
		while position <= #dictionary_text do
			local plain_text, separator = dictionary_text:match("^([^\1\2\\]*)(.?)", position)
			local next_position = position + #(plain_text or "") + 1
			local added_text = plain_text or ""
			if separator == "\\" then
				added_text = added_text .. dictionary_text:sub(next_position, next_position)
				next_position = next_position + 1
			end
			current_part, position = current_part .. added_text, next_position
			if separator == "\1" or separator == "\2" then
				parts[#parts + 1], current_part = current_part, ""
			end
		end
		parts[#parts + 1] = current_part
		for i = 1, #parts - 1, 2 do
			names_and_values[#names_and_values + 1] = (parts[i] or ""):lower():sub(1, MAX_TAG_BYTES)
			names_and_values[#names_and_values + 1] = (parts[i + 1] or ""):sub(1, MAX_TAG_BYTES)
		end
		return names_and_values
	end
	local function get_dictionary_value(names_and_values, name)
		--: is(names_and_values, List(String))
		--: returns(String)
		for i = 1, #names_and_values - 1, 2 do
			if names_and_values[i] == name then return names_and_values[i + 1] or "" end
		end
		return ""
	end

	-- Returns the rotation that is needed for display, rounded to a multiple of 90 degrees (libavutil/display.h, av_display_rotation_get).
	local function get_rotation_degrees_clockwise(codec_parameters)
		for i = 0, f.AVCodecParameters_nb_coded_side_data(codec_parameters) - 1 do
			local side_data = f.AVCodecParameters_coded_side_data_type(codec_parameters, i) == f.AV_PKT_DATA_DISPLAYMATRIX and f.AVCodecParameters_coded_side_data_data(codec_parameters, i)
			if side_data and side_data:size() >= 36 then
				local matrix_values = memory.uint32s_from_string(side_data:text(0, 8))
				local function to_signed(value) return value >= 2 ^ 31 and value - 2 ^ 32 or value end
				local quarter_turns = math.floor(math.atan2(to_signed(matrix_values:get(1)), to_signed(matrix_values:get(0))) / (math.pi / 2) + 0.5)
				return quarter_turns % 4 * 90
			end
		end
		return 0
	end

	local function is_cover_image(stream)
		return f.AVStream_disposition(stream) % (2 * f.AV_DISPOSITION_ATTACHED_PIC) >= f.AV_DISPOSITION_ATTACHED_PIC
	end

	local function describe_container(format_context, read_message_number)
		--: is(format_context, ffmpeg.AVFormatContext)
		--: is(read_message_number, Function({ Function({}, { Number }), Number }, { Number }))
		--: returns(String)
		local values = {}
		--: is(values, List(String))
		local function add_values(...)
			for _, value in ipairs({ ... }) do
				values[#values + 1] = type(value) == "string" and value or type(value) == "number" and ("%.0f"):format(value) or ""
			end
		end
		local UNKNOWN = f.AV_NOPTS_VALUE
		add_values("container", read_message_number(function() return f.AVFormatContext_start_time(format_context) end, UNKNOWN), read_message_number(function() return f.AVFormatContext_duration(format_context) end, UNKNOWN),
			f.AVFormatContext_iformat_name(format_context) or "")
		local best_stream_index = f.av_find_best_stream(format_context, f.AVMEDIA_TYPE_VIDEO, -1, -1, 0) or -1
		local stream_count = f.AVFormatContext_nb_streams(format_context)
		local best_stream = best_stream_index >= 0 and f.AVFormatContext_streams(format_context, best_stream_index)
		if best_stream and is_cover_image(best_stream) then best_stream_index = -1 end
		for i = 0, stream_count - 1 do
			local stream = f.AVFormatContext_streams(format_context, i)
			local codec_parameters = stream and f.AVStream_codecpar(stream)
			if stream and codec_parameters then
				local media_type, codec_name = f.AVCodecParameters_codec_type(codec_parameters), f.avcodec_get_name(f.AVCodecParameters_codec_id(codec_parameters))
				local time_base_numerator, time_base_denominator = f.AVStream_time_base_num(stream), f.AVStream_time_base_den(stream)
				local stream_tags = parse_dictionary(f.av_dict_get_string_AVStream(stream, 1, 2))
				local language, title = get_dictionary_value(stream_tags, "language"), get_dictionary_value(stream_tags, "title")
				local duration_ticks = read_message_number(function() return f.AVStream_duration(stream) end, UNKNOWN)
				if media_type == f.AVMEDIA_TYPE_VIDEO then
					local sample_aspect_numerator, sample_aspect_denominator = f.AVStream_sample_aspect_ratio_num(stream), f.AVStream_sample_aspect_ratio_den(stream)
					if sample_aspect_numerator <= 0 then
						sample_aspect_numerator, sample_aspect_denominator = f.AVCodecParameters_sample_aspect_ratio_num(codec_parameters), f.AVCodecParameters_sample_aspect_ratio_den(codec_parameters)
					end
					if is_cover_image(stream) then
						add_values("cover_image", i, time_base_numerator, time_base_denominator, f.AVCodecParameters_width(codec_parameters), f.AVCodecParameters_height(codec_parameters))
					elseif i == best_stream_index then
						add_values("video_track", i, time_base_numerator, time_base_denominator, f.AVCodecParameters_width(codec_parameters), f.AVCodecParameters_height(codec_parameters), sample_aspect_numerator, sample_aspect_denominator,
							f.AVStream_avg_frame_rate_num(stream), f.AVStream_avg_frame_rate_den(stream), duration_ticks, get_rotation_degrees_clockwise(codec_parameters), codec_name)
					end
				elseif media_type == f.AVMEDIA_TYPE_AUDIO then
					add_values("sound_track", i, time_base_numerator, time_base_denominator, f.AVCodecParameters_sample_rate(codec_parameters),
						sound_decoders.OUTPUT_CHANNELS[f.AVCodecParameters_ch_layout_nb_channels(codec_parameters)] or 8, duration_ticks, language, title, codec_name)
				elseif media_type == f.AVMEDIA_TYPE_SUBTITLE then
					local codec_id = f.AVCodecParameters_codec_id(codec_parameters)
					local codec_descriptor = f.avcodec_descriptor_get(codec_id)
					local codec_properties = codec_descriptor and f.AVCodecDescriptor_props(codec_descriptor) or 0
					local is_text = codec_properties % (2 * f.AV_CODEC_PROP_TEXT_SUB) >= f.AV_CODEC_PROP_TEXT_SUB and f.avcodec_find_decoder(codec_id) ~= nil
					add_values("subtitle_track", i, time_base_numerator, time_base_denominator, is_text and 1 or 0, language, title, codec_name)
				end
			end
		end
		for i = 0, f.AVFormatContext_nb_chapters(format_context) - 1 do
			local chapter = f.AVFormatContext_chapters(format_context, i)
			if chapter then
				add_values("chapter", read_message_number(function() return f.AVChapter_start(chapter) end, UNKNOWN), f.AVChapter_time_base_num(chapter), f.AVChapter_time_base_den(chapter),
					get_dictionary_value(parse_dictionary(f.av_dict_get_string_AVChapter(chapter, 1, 2)), "title"))
			end
		end
		local metadata_tags = parse_dictionary(f.av_dict_get_string_AVFormatContext(format_context, 1, 2))
		-- Some formats have the tags in the sound track instead of the container (Ogg).
		for i = 0, stream_count - 1 do
			local stream = f.AVFormatContext_streams(format_context, i)
			local stream_tags = stream and parse_dictionary(f.av_dict_get_string_AVStream(stream, 1, 2)) or {}
			if #metadata_tags == 0 and get_dictionary_value(stream_tags, "title") .. get_dictionary_value(stream_tags, "artist") ~= "" then metadata_tags = stream_tags end
		end
		for i = 1, #metadata_tags - 1, 2 do add_values("metadata_tag", metadata_tags[i], metadata_tags[i + 1]) end
		return table.concat(values, "\0") .. "\0"
	end

	return function()
		local track_opener = track_decoders.create_track_opener(sys)
		f.av_log_set_level(f.AV_LOG_QUIET)
		f.av_max_alloc(MAX_ALLOCATION_BYTES)

		local format_context, track_decoder, continue_request = nil, nil, nil
		--: is(format_context, Optional(ffmpeg.AVFormatContext))
		--: is(track_decoder, Optional(track_decoders.TrackDecoder))
		--: is(continue_request, Optional(ContinueRequest))
		local function get_format_context()
			local open_format_context = format_context or track_opener.open_container()
			format_context = open_format_context
			return open_format_context
		end
		local function write_response(response_bytes)
			--: is(response_bytes, memories.Bytes)
			--: returns()
			if not sys.shared_memory.write(0, response_bytes) then error("the shared memory can't be written", 0) end
		end
		local function get_track_decoder(stream_index, clock_stream_index)
			--: is(stream_index, Optional(Number))
			--: is(clock_stream_index, Optional(Number))
			--: returns(track_decoders.TrackDecoder)
			-- From now on, the format context belongs to the track decoder, which may open it again.
			local selected_decoder = track_decoder or track_decoders.create_track_decoder(sys, track_opener, get_format_context(), stream_index or -1, clock_stream_index)
			track_decoder = selected_decoder
			return selected_decoder
		end

		-- Reads the timestamps of all frames and sorts them. The packets are in decoding order, which is nearly the display order. The
		-- result has the same timestamps as video.track_decoder returns while decoding.
		local function find_frame_timestamps(video_decoder)
			--: is(video_decoder, track_decoders.TrackDecoder)
			--: returns(ContinueRequest)
			local timestamps, packet, has_pts, is_reference_waiting = {}, video_decoder.packet, nil, false
			--: is(timestamps, List(Number))
			local function add_timestamp(timestamp)
				--: is(timestamp, Number)
				--: returns()
				local position = #timestamps
				while position > 0 and (timestamps[position] or 0) > timestamp do
					timestamps[position + 1] = timestamps[position] or 0
					position = position - 1
				end
				timestamps[position + 1] = timestamp
			end
			local function add_packet_timestamp()
				local pts, dts, packet_duration = track_opener.read_packet_timestamps(packet)
				local timestamp = track_opener.get_known_timestamp(pts, dts)
				if has_pts == nil then has_pts = pts ~= f.AV_NOPTS_VALUE end
				if not has_pts and dts ~= f.AV_NOPTS_VALUE then return add_timestamp(dts) end
				if not timestamp then return add_timestamp((timestamps[#timestamps] or -packet_duration) + packet_duration) end
				-- A reference frame is shown when the next one is decoded. Until then, only the frames in between are shown.
				local is_decoded_early = has_pts and pts ~= dts
				if is_decoded_early and is_reference_waiting and dts ~= f.AV_NOPTS_VALUE then
					is_reference_waiting = false
					add_timestamp(dts)
				end
				if is_decoded_early and pts == f.AV_NOPTS_VALUE then is_reference_waiting = true else add_timestamp(timestamp) end
			end
			return function(is_slice_over)
				repeat
					local has_packet = f.av_read_frame(video_decoder.format_context, packet)
					if not has_packet then
						if is_reference_waiting then add_timestamp((timestamps[#timestamps] or 0) + math.max(1, (timestamps[#timestamps] or 0) - (timestamps[#timestamps - 1] or 0))) end
						local timestamp_doubles, timestamp_count = memory.Doubles(math.max(1, #timestamps)), 0
						for i, timestamp in ipairs(timestamps) do
							if timestamp ~= timestamps[i - 1] then
								timestamp_doubles:set(timestamp_count, timestamp)
								timestamp_count = timestamp_count + 1
							end
						end
						write_response(timestamp_doubles:bytes())
						return { timestamp_count }
					end
					-- An edit list can exclude the packet.
					if f.AVPacket_stream_index(packet) == video_decoder.stream_index and f.AVPacket_flags(packet) % (2 * f.AV_PKT_FLAG_DISCARD) < f.AV_PKT_FLAG_DISCARD then
						add_packet_timestamp()
					end
					f.av_packet_unref(packet)
				until is_slice_over()
				return nil
			end
		end

		local frame_decoder, sound_decoder, subtitle_decoder = nil, nil, nil
		--: is(subtitle_decoder, Optional(subtitle_decoders.SubtitleDecoder))
		--: is(frame_decoder, Optional(frame_decoders.FrameDecoder))
		--: is(sound_decoder, Optional(sound_decoders.SoundDecoder))
		local function create_frame_request_handler(mode)
			--: is(mode, OneOf("at", "after", "key_frame"))
			return function(arguments)
				--: is(arguments, List(Number))
				local selected_decoder = assert(frame_decoder, "no pictures were chosen")
				selected_decoder:start_search(mode, arguments[1] or 0, arguments[2] or 0, arguments[3] or 0, arguments[4] == 1)
				continue_request = function(is_slice_over)
					local found_frame = selected_decoder:continue_search(is_slice_over)
					return found_frame and { found_frame.timestamp_ticks, found_frame.duration_ticks, ({ opaque = 0, alpha = 1, none = 2, planes = 3, premultiplied_alpha = 4 })[found_frame.discriminator], found_frame.packed_format, found_frame.packed_size }
				end
				return nil
			end
		end
		-- Returns `missing_support` of "read_info".
		local function find_missing_support(input_context)
			--: is(input_context, ffmpeg.AVFormatContext)
			--: returns(Number)
			local can_decode_all, can_decode_sound = true, false
			for i = 0, f.AVFormatContext_nb_streams(input_context) - 1 do
				local stream = f.AVFormatContext_streams(input_context, i)
				local codec_parameters = stream and f.AVStream_codecpar(stream)
				if stream and codec_parameters then
					local media_type, can_decode = f.AVCodecParameters_codec_type(codec_parameters), f.avcodec_find_decoder(f.AVCodecParameters_codec_id(codec_parameters)) ~= nil
					if media_type == f.AVMEDIA_TYPE_VIDEO and not is_cover_image(stream) then return 2 end
					if media_type == f.AVMEDIA_TYPE_AUDIO and can_decode then can_decode_sound = true end
					if not can_decode and (media_type == f.AVMEDIA_TYPE_VIDEO or media_type == f.AVMEDIA_TYPE_AUDIO or media_type == f.AVMEDIA_TYPE_SUBTITLE) then can_decode_all = false end
				end
			end
			return not can_decode_sound and 2 or can_decode_all and 0 or 1
		end
		local function has_video_track()
			local quick_format_context = track_opener.open_container_without_stream_info()
			local has_video = false
			for i = 0, f.AVFormatContext_nb_streams(quick_format_context) - 1 do
				local stream = f.AVFormatContext_streams(quick_format_context, i)
				local codec_parameters = stream and f.AVStream_codecpar(stream)
				if stream and codec_parameters and f.AVCodecParameters_codec_type(codec_parameters) == f.AVMEDIA_TYPE_VIDEO and not is_cover_image(stream) then has_video = true end
			end
			f.avformat_close_input(quick_format_context)
			return has_video
		end
		local function read_info(arguments)
			--: is(arguments, List(Number))
			local missing_support = 0
			if arguments[1] == 1 then
				-- Most files state their tracks at the beginning. Searching for the rest takes long without the decoders.
				if has_video_track() then return { 0, 2 } end
				missing_support = find_missing_support(get_format_context())
				if missing_support == 2 then return { 0, 2 } end
			end
			local info_text = describe_container(get_format_context(), track_opener.read_message_number)
			local info_bytes = memory.Bytes(#info_text)
			info_bytes:write_string(0, info_text)
			write_response(info_bytes)
			return { #info_text, missing_support }
		end
		local function select_video_track(arguments)
			--: is(arguments, List(Number))
			frame_decoder = frame_decoders.create_frame_decoder(sys, get_track_decoder(arguments[1]), write_response, track_opener.describe_error)
			return {}
		end
		local function get_start_microseconds(input_context)
			--: is(input_context, ffmpeg.AVFormatContext)
			return track_opener.read_message_number(function() return f.AVFormatContext_start_time(input_context) end, 0)
		end
		local function select_sound_track(arguments)
			--: is(arguments, List(Number))
			local input_context = get_format_context()
			sound_decoder = sound_decoders.create_sound_decoder(sys, get_track_decoder(arguments[1]), get_start_microseconds(input_context), write_response, track_opener.describe_error)
			return {}
		end
		-- Returns the first track of this type that isn't a cover image, and its time base in seconds.
		local function find_first_stream(media_type)
			--: is(media_type, Number)
			--: returns(Optional(Number), Optional(Number))
			local input_context = get_format_context()
			for i = 0, f.AVFormatContext_nb_streams(input_context) - 1 do
				local stream = f.AVFormatContext_streams(input_context, i)
				local codec_parameters = stream and f.AVStream_codecpar(stream)
				if stream and codec_parameters and f.AVCodecParameters_codec_type(codec_parameters) == media_type and not is_cover_image(stream)
					and f.AVStream_time_base_num(stream) > 0 and f.AVStream_time_base_den(stream) > 0 then
					return i, f.AVStream_time_base_num(stream) / f.AVStream_time_base_den(stream)
				end
			end
			return nil, nil
		end
		local function select_subtitle_track(arguments)
			--: is(arguments, List(Number))
			local clock_stream_index, clock_tick_seconds = find_first_stream(f.AVMEDIA_TYPE_AUDIO)
			if not clock_stream_index then clock_stream_index, clock_tick_seconds = find_first_stream(f.AVMEDIA_TYPE_VIDEO) end
			local start_microseconds = get_start_microseconds(get_format_context())
			local video_stream_index = find_first_stream(f.AVMEDIA_TYPE_VIDEO)
			local stream = video_stream_index and f.AVFormatContext_streams(get_format_context(), video_stream_index)
			local codec_parameters = stream and f.AVStream_codecpar(stream)
			local stored_frame_size = { width = codec_parameters and f.AVCodecParameters_width(codec_parameters) or 0, height = codec_parameters and f.AVCodecParameters_height(codec_parameters) or 0 }
			--: is(stored_frame_size, subtitle_decoders.StoredFrameSize)
			subtitle_decoder = subtitle_decoders.create_subtitle_decoder(sys, get_track_decoder(arguments[1], clock_stream_index), clock_tick_seconds, start_microseconds / f.AV_TIME_BASE, write_response, track_opener, stored_frame_size)
			return {}
		end
		local function read_subtitles(arguments)
			--: is(arguments, List(Number))
			local selected_decoder = assert(subtitle_decoder, "no subtitles were chosen")
			selected_decoder:start_search(arguments[1] or 0, arguments[2] or 0)
			continue_request = function(is_slice_over)
				local response_size, text_size = selected_decoder:continue_search(is_slice_over)
				return response_size and { response_size, text_size or 0 }
			end
			return nil
		end
		local function read_frame_timestamps(arguments)
			--: is(arguments, List(Number))
			continue_request = find_frame_timestamps(get_track_decoder(arguments[1]))
			return nil
		end
		local function read_samples(arguments)
			--: is(arguments, List(Number))
			local selected_decoder = assert(sound_decoder, "no sound was chosen")
			selected_decoder:start_search(arguments[1] or 0, arguments[2] or 0)
			continue_request = function(is_slice_over)
				local track_end_sample = selected_decoder:continue_search(is_slice_over)
				return track_end_sample and { track_end_sample }
			end
			return nil
		end
		local peak_finder = nil --: is(peak_finder, Optional(peak_finders.PeakFinder))
		local function read_peaks(arguments)
			--: is(arguments, List(Number))
			local selected_finder = peak_finder or peak_finders.create_peak_finder(sys, get_track_decoder(nil), get_start_microseconds(get_format_context()), arguments[1] or 0, write_response, track_opener.describe_error)
			peak_finder = selected_finder
			continue_request = function(is_slice_over)
				local pair_count, samples_per_pair, progress, decoded_pair_count = selected_finder.continue_search(is_slice_over)
				return pair_count and { pair_count, samples_per_pair or 1, progress or 0, selected_finder.samples_per_second, decoded_pair_count or 0 }
			end
			return nil
		end
		local request_handlers = { read_info = read_info, read_peaks = read_peaks, select_video_track = select_video_track, select_sound_track = select_sound_track, select_subtitle_track = select_subtitle_track, read_subtitles = read_subtitles, read_frame_timestamps = read_frame_timestamps, read_samples = read_samples, read_frame_at = create_frame_request_handler("at"), read_frame_after = create_frame_request_handler("after"),
			read_key_frame = create_frame_request_handler("key_frame"), continue = function() return nil end }
		--: is(request_handlers, Map(String, Function({ List(Number) }, { Optional(List(Number)) })))

		return function(arguments, request_name)
			local previous_problem_count = track_decoder and track_decoder.problem_count or 0
			local handle_request = assert(request_handlers[request_name], "nobody asks that")
			local results = handle_request(arguments)
			local slice_end_ms = now_ms() + SLICE_MS
			if not results then results = assert(continue_request, "nothing was asked")(function() return now_ms() >= slice_end_ms end) end
			local response = { results and 1 or 0 }
			for i = 1, 5 do response[i + 1] = results and results[i] or 0 end
			local problem_count = track_decoder and track_decoder.problem_count or 0
			local problem_timestamp = track_decoder and track_decoder.last_problem_timestamp or -1
			-- A sandbox message can't have larger numbers.
			if math.abs(problem_timestamp) > sandbox_message.MAX_INTEGER then problem_timestamp = -1 end
			response[7], response[8] = problem_count, problem_timestamp
			return response, track_decoder and problem_count > previous_problem_count and track_decoder.last_error_message or ""
		end
	end
end
