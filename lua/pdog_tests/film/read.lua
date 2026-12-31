-- What the locked processes of lua/pdog_tests/ffmpeg_test.lua do with FFmpeg: whatever
-- the text of a question says. Each failure is an error with FFmpeg's words.

-- -EAGAIN, as FFmpeg says it on Linux.
local AGAIN = -11

local tracks = require("video.track_decoder")

return function(sys)
	--: is(sys, tracks.DecoderPlatform)
	local memory, f = sys.memory, sys.libraries.ffmpeg
	return function()
		f.av_log_set_level(f.AV_LOG_QUIET)

		local function check(ok, reason, what)
			if ok then return end
			local room = memory.Bytes(200)
			if reason then f.av_strerror(reason, room) end
			local why = room:text(0, 200):match("^%Z*")
			error(what .. ": " .. why, 0)
		end

		local film
		local function open()
			local ok, context, reason = f.avformat_open_input("fd:")
			check(ok, reason, "open")
			film = assert(context)
			ok, reason = f.avformat_find_stream_info(film)
			check(ok, reason, "find")
		end

		-- Calls got(frame, packet) for all of the first track of this kind.
		local function decode(kind, got, before)
			local number, reason = f.av_find_best_stream(film, kind, -1, -1, 0)
			check(number, reason, "best")
			local track = assert(f.AVFormatContext_streams(film, number))
			local about = assert(f.AVStream_codecpar(track))
			local codec = f.avcodec_find_decoder(f.AVCodecParameters_codec_id(about))
			if not codec then error("decoder: none", 0) end
			local context = assert(f.avcodec_alloc_context3(codec))
			local ok
			ok, reason = f.avcodec_parameters_to_context(context, about)
			check(ok, reason, "parameters")
			f.AVCodecContext_set_thread_count(context, 2)
			f.AVCodecContext_pkt_timebase_set_num(context, f.AVStream_time_base_num(track))
			f.AVCodecContext_pkt_timebase_set_den(context, f.AVStream_time_base_den(track))
			ok, reason = f.avcodec_open2(context, codec)
			check(ok, reason, "decoder")
			if before then before(context, number) end
			local packet, frame = assert(f.av_packet_alloc()), assert(f.av_frame_alloc())
			local is_there = true
			while is_there do
				is_there, reason = f.av_read_frame(film, packet)
				if not is_there and reason ~= f.AVERROR_EOF then check(false, reason, "read") end
				if not is_there or f.AVPacket_stream_index(packet) == number then
					if kind == f.AVMEDIA_TYPE_SUBTITLE then
						if is_there then got(context, packet) end
					else
						ok, reason = f.avcodec_send_packet(context, is_there and packet or nil)
						check(ok, reason, "send")
						while true do
							ok, reason = f.avcodec_receive_frame(context, frame)
							if not ok then break end
							got(frame)
						end
						if reason ~= AGAIN and reason ~= f.AVERROR_EOF then check(false, reason, "receive") end
					end
				end
				f.av_packet_unref(packet)
			end
			f.avcodec_free_context(context)
		end

		-- One after the other into the memory that both have.
		local at = 0
		local function keep(bytes)
			assert(sys.shared_memory.write(at, bytes))
			at = at + bytes:size()
		end

		local answers = {}
		function answers.about()
			open()
			local numbers = { f.AVFormatContext_nb_streams(film), f.AVFormatContext_nb_chapters(film), f.AVFormatContext_duration(film) }
			-- As a picture has none.
			if numbers[3] == f.AV_NOPTS_VALUE then numbers[3] = -1 end
			local texts = { f.AVFormatContext_iformat_name(film) or "" }
			for i = 0, numbers[1] - 1 do
				local track = assert(f.AVFormatContext_streams(film, i))
				texts[#texts + 1] = f.avcodec_get_name(f.AVCodecParameters_codec_id(assert(f.AVStream_codecpar(track))))
			end
			return numbers, table.concat(texts, "|")
		end
		function answers.names()
			open()
			local texts = {}
			local function tell(...)
				local ok, text = ...
				texts[#texts + 1] = ok and text or "?"
			end
			tell(f.av_dict_get_string_AVStream(assert(f.AVFormatContext_streams(film, 1)), 61, 59))
			tell(f.av_dict_get_string_AVFormatContext(film, 61, 59))
			for i = 0, f.AVFormatContext_nb_chapters(film) - 1 do tell(f.av_dict_get_string_AVChapter(assert(f.AVFormatContext_chapters(film, i)), 61, 59)) end
			-- There is only room for the start of each.
			for i, text in ipairs(texts) do texts[i] = text:sub(1, 40) end
			return {}, table.concat(texts, "|")
		end
		-- The middle of each picture, and its time.
		function answers.pictures(from)
			open()
			local count, wrong = from or 0, 0
			decode(f.AVMEDIA_TYPE_VIDEO, function(frame)
				-- Those before the place that was asked for come as well.
				if from and f.AVFrame_pts(frame) < from * 1001 / 24 - 1 then return end
				local size = assert(f.av_image_get_buffer_size(frame, 1))
				local bytes = memory.Bytes(size)
				assert(f.av_image_copy_to_buffer(bytes, frame, 1) == size)
				local row = assert(f.AVFrame_data(frame, 0))
				local wanted = 16 + 4 * count
				local time = math.floor(count * 1001 / 24 + 0.5)
				if bytes:get(24 * 64 + 32) ~= wanted or row:get(32) ~= wanted or math.abs(f.AVFrame_pts(frame) - time) > 1 then wrong = wrong + 1 end
				count = count + 1
			end, function(context, number)
				if not from then return end
				local time = math.floor(from * 1001 / 24)
				local ok, reason = f.avformat_seek_file(film, number, -2 ^ 53 + 1, time, time, 0)
				check(ok, reason, "seek")
				f.avcodec_flush_buffers(context)
			end)
			return { count, wrong }, ""
		end
		-- The first picture in red, green, blue and one more, half as large.
		function answers.colors()
			open()
			local scaler, target, is_done = assert(f.sws_alloc_context()), assert(f.av_frame_alloc()), false
			local size = 0
			decode(f.AVMEDIA_TYPE_VIDEO, function(frame)
				if is_done then return end
				is_done = true
				f.AVFrame_set_width(target, 32)
				f.AVFrame_set_height(target, 24)
				f.AVFrame_set_format(target, f.AV_PIX_FMT_RGBA)
				local ok, reason = f.sws_scale_frame(scaler, target, frame)
				check(ok, reason, "scale")
				size = assert(f.av_image_get_buffer_size(target, 1))
				local bytes = memory.Bytes(size)
				assert(f.av_image_copy_to_buffer(bytes, target, 1))
				keep(bytes)
			end)
			return { size }, ""
		end
		-- All samples as floats, twice, for two channels.
		function answers.sound()
			open()
			local changer, target, count = assert(f.swr_alloc()), assert(f.av_frame_alloc()), 0
			local rate = 0
			local function change(frame)
				f.av_frame_unref(target)
				f.AVFrame_set_format(target, f.AV_SAMPLE_FMT_FLT)
				f.AVFrame_set_sample_rate(target, rate)
				f.av_channel_layout_default(target, 2)
				local ok, reason = f.swr_convert_frame(changer, target, frame)
				check(ok, reason, "change")
				local samples = f.AVFrame_nb_samples(target)
				if samples > 0 then keep(assert(f.AVFrame_data(target, 0)):subarray(0, samples * 8)) end
				count = count + samples
			end
			decode(f.AVMEDIA_TYPE_AUDIO, function(frame)
				rate = f.AVFrame_sample_rate(frame)
				change(frame)
			end)
			return { count, rate }, ""
		end
		function answers.texts()
			open()
			local texts = {}
			decode(f.AVMEDIA_TYPE_SUBTITLE, function(context, packet)
				local used, texts_, got, reason = f.avcodec_decode_subtitle2(context, packet)
				check(used, reason, "text")
				if texts_ and got ~= 0 then
					for i = 0, f.AVSubtitle_num_rects(texts_) - 1 do
						texts[#texts + 1] = f.AVPacket_pts(packet) .. " " .. (f.AVSubtitle_rects_ass(texts_, i) or "")
					end
				end
			end)
			return { #texts }, table.concat(texts, "|")
		end
		-- What must not get through, although the program around it wouldn't notice.
		function answers.refused()
			open()
			local frame, other = assert(f.av_frame_alloc()), assert(f.av_frame_alloc())
			local context = assert(f.avcodec_alloc_context3(assert(f.avcodec_find_decoder(f.AV_CODEC_ID_H264))))
			local passed = {}
			for name, try in pairs({
				["no format"] = function() f.sws_scale_frame(assert(f.sws_alloc_context()), frame, other) end,
				["no picture"] = function() f.av_image_copy_to_buffer(memory.Bytes(100), frame, 1) end,
				["not open"] = function() f.avcodec_flush_buffers(context) end,
				["no track"] = function() f.AVFormatContext_streams(film, 1000) end,
				["a wrong width"] = function() f.AVFrame_set_width(frame, 0) end,
			}) do
				if pcall(function() try() end) then passed[#passed + 1] = name end
			end
			return {}, table.concat(passed, ", ")
		end
		return function(numbers, text)
			return answers[text](text == "pictures" and numbers[1] > 0 and numbers[1] or nil)
		end
	end
end
