-- What a locked process does with the file of pictures that it gets: locked.process starts it, and picture.picture asks.
-- Nothing here can be relied on by the side that asks, since a broken file may have taken this over.
--
-- Everything here is as it's stored: not turned, with the colors of the file, and transparent pixels with their own colors. The other side
-- does the rest, because Lua is slow in here (docs/media.md, "Pictures").
--
--   "about" wide, high -> size, size of the profile. Written: what is in it (picture.picture reads it), each text followed by a zero byte,
--     and an ICC profile. wide, high: how large the picture is wanted at most, or 0. Then it may be decoded smaller
--   "piece" number, x, y, w, h, to_w, to_h, is_stored. This part of the picture (the first is 0) will be asked for in this size.
--     x, y, w and h are for the whole size, whatever it was decoded in. is_stored: 1 if no colors are to be converted
--   "rows" from, count, is_alpha -> bytes. Written: these rows of the piece, 4 bytes for a pixel: blue, green, red, alpha; or
--     with is_alpha 1 byte, of the picture that has the alpha for this one
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local message = require("locked.message")
local tracks = require("film.track")

-- FFmpeg gets no more than this at once (bytes): one color of the largest picture, or all of them. It's what an int can say.
local MOST_AT_ONCE = 2 ^ 31 - 1
-- The most pixels of a picture. FFmpeg itself has less for most formats: see docs/media.md.
local MOST_PIXELS = 2 ^ 29
local THREADS = 4
-- Rows beside those that are wanted, as the colors of a pixel can be made from those of its neighbors.
local BESIDE = 16
-- The most pictures in a file, and the most bytes of a profile.
local MOST_PICTURES, MOST_PROFILE = 2 ^ 20, 2 ^ 24
-- The formats that can have several pictures, one after the other.
local MOVING = { gif = true, apng = true, webp_anim = true }

-- Curves that differ so little from that of sRGB, and are meant for the same screens, that browsers don't change them either.
local function is_like_srgb(f, trc)
	--: is(f, ffmpeg.Library)
	return trc == f.AVCOL_TRC_UNSPECIFIED or trc == f.AVCOL_TRC_BT709 or trc == f.AVCOL_TRC_SMPTE170M or trc == f.AVCOL_TRC_BT2020_10
		or trc == f.AVCOL_TRC_BT2020_12 or trc == f.AVCOL_TRC_IEC61966_2_1 or trc == f.AVCOL_TRC_GAMMA22
end

return function(sys)
	--: is(sys, tracks.System)
	local c, f, memory = sys.c, sys.libraries.ffmpeg, sys.memory

	return function(place)
		local opener = tracks.new(sys)
		local check = opener.check
		f.av_log_set_level(f.AV_LOG_QUIET)
		f.av_max_alloc(MOST_AT_ONCE)

		-- One track of the file, whose pictures are decoded one after the other. next_number: of the one that comes out next.
		-- lowres: how often it's halved while it's decoded.
		--: Decoder = { track = Number, film = ffmpeg.AVFormatContext, context = ffmpeg.AVCodecContext, frame = Optional(ffmpeg.AVFrame), number = Number, lowres = Number, is_over = Boolean }

		local function packet_of()
			local packet = f.av_packet_alloc()
			if not packet then error("there isn't enough memory", 0) end
			return packet
		end
		--: is_function(packet_of, {}, { ffmpeg.AVPacket })

		-- is_strict: that something seems to be broken is an error then, and otherwise as much is shown as there is.
		local function begin(track, lowres, is_strict)
			--: is(is_strict, Optional(Boolean))
			--: is(track, Number)
			--: is(lowres, Number)
			local film = opener.open(true)
			local stream = track < f.AVFormatContext_nb_streams(film) and f.AVFormatContext_streams(film, track)
			local about = stream and f.AVStream_codecpar(stream)
			if not stream or not about then error("the file has changed", 0) end
			local id = f.AVCodecParameters_codec_id(about)
			local codec = f.avcodec_find_decoder(id)
			if not codec then error("nothing here can decode " .. f.avcodec_get_name(id), 0) end
			local context = f.avcodec_alloc_context3(codec)
			if not context then error("there isn't enough memory", 0) end
			local ok, reason = f.avcodec_parameters_to_context(context, about)
			check(ok, "nothing can be decoded", reason)
			f.AVCodecContext_set_thread_count(context, THREADS)
			f.AVCodecContext_set_max_pixels(context, MOST_PIXELS)
			f.AVCodecContext_set_lowres(context, lowres)
			if is_strict then f.AVCodecContext_set_err_recognition(context, f.AV_EF_CRCCHECK + f.AV_EF_EXPLODE) end
			local is_open
			is_open, reason = f.avcodec_open2(context, codec)
			check(is_open, "nothing can be decoded", reason)
			local decoder = { track = track, film = film, context = context, frame = nil, number = -1, lowres = lowres, is_over = false }
			--: is(decoder, Decoder)
			return decoder
		end
		--: is_function(begin, { Number, Number, Optional(Boolean) }, { Decoder })

		local function finish(decoder)
			--: is(decoder, Decoder)
			f.avformat_close_input(decoder.film)
			f.avcodec_free_context(decoder.context)
			local frame = decoder.frame
			if frame then f.av_frame_free(frame) end
		end

		local why = nil
		--: is(why, Optional(String))
		-- Decodes the next one. Returns false if there is none.
		local function step(decoder)
			--: is(decoder, Decoder)
			local context = decoder.context
			local frame = decoder.frame or f.av_frame_alloc()
			if not frame then error("there isn't enough memory", 0) end
			decoder.frame = frame
			f.av_frame_unref(frame)
			while true do
				local ok, reason = f.avcodec_receive_frame(context, frame)
				if ok then
					decoder.number = decoder.number + 1
					return true
				end
				if reason ~= -c.EAGAIN and reason ~= f.AVERROR_EOF then why = opener.words("it can't be decoded", reason) end
				if decoder.is_over then return false end
				local packet = packet_of()
				local is_there
				is_there, reason = f.av_read_frame(decoder.film, packet)
				if not is_there then
					if reason ~= f.AVERROR_EOF then why = opener.words("the file can't be read any further", reason) end
					decoder.is_over = true
					f.avcodec_send_packet(context, nil)
				elseif f.AVPacket_stream_index(packet) == decoder.track then
					ok, reason = f.avcodec_send_packet(context, packet)
					if not ok then why = opener.words("it can't be decoded", reason) end
				else
					-- Of another track.
				end
				f.av_packet_free(packet)
			end
		end
		--: is_function(step, { Decoder }, { Boolean })

		-- What is in the file --------------------------------------------------

		-- track, alpha: which tracks have the picture, and its alpha if that's another one. w, h: its whole size.
		--: Found = { track = Number, alpha = Optional(Number), w = Number, h = Number, format = String }
		local found, picture, alpha = nil, nil, nil
		--: is(found, Optional(Found))
		--: is(picture, Optional(Decoder))
		--: is(alpha, Optional(Decoder))

		local function area(film, i)
			--: is(film, ffmpeg.AVFormatContext)
			--: is(i, Number)
			local stream = f.AVFormatContext_streams(film, i)
			local about = stream and f.AVStream_codecpar(stream)
			if not about or f.AVCodecParameters_codec_type(about) ~= f.AVMEDIA_TYPE_VIDEO then return -1 end
			return f.AVCodecParameters_width(about) * f.AVCodecParameters_height(about)
		end
		--: is_function(area, { ffmpeg.AVFormatContext, Number }, { Number })

		local function choose(film)
			--: is(film, ffmpeg.AVFormatContext)
			local format, count = f.AVFormatContext_iformat_name(film) or "", f.AVFormatContext_nb_streams(film)
			local track, alpha_track = f.av_find_best_stream(film, f.AVMEDIA_TYPE_VIDEO, -1, -1, 0), nil
			--: is(alpha_track, Optional(Number))
			if not track then error("there is no picture in it", 0) end
			-- An icon has the same picture in several sizes.
			if format == "ico" then
				for i = 0, count - 1 do
					if area(film, i) > area(film, track) then track = i end
				end
			end
			for i = 0, f.AVFormatContext_nb_stream_groups(film) - 1 do
				local group = f.AVFormatContext_stream_groups(film, i)
				if group then
					local kind, first, second = f.AVStreamGroup_type(group), nil, nil
					for k = 0, f.AVStreamGroup_nb_streams(group) - 1 do
						local stream = f.AVStreamGroup_streams(group, k)
						local index = stream and f.AVStream_index(stream)
						if k == 0 then first = index elseif k == 1 then second = index end
						if kind == f.AV_STREAM_GROUP_PARAMS_TILE_GRID and index == track then
							error("it's made of tiles, which can't be put together yet", 0)
						end
					end
					if kind == f.AV_STREAM_GROUP_PARAMS_ALPHA and first == track then alpha_track = second end
				end
			end
			return track, alpha_track, format
		end
		--: is_function(choose, { ffmpeg.AVFormatContext }, { Number, Optional(Number), String })

		-- How large the picture is, from the head of the file and without decoding it, for formats that can be decoded smaller.
		local function size_of(track)
			--: is(track, Number)
			local decoder = begin(track, 0)
			f.AVCodecContext_set_skip_frame(decoder.context, f.AVDISCARD_ALL)
			step(decoder)
			local w, h = f.AVCodecContext_coded_width(decoder.context), f.AVCodecContext_coded_height(decoder.context)
			finish(decoder)
			return w, h
		end
		--: is_function(size_of, { Number }, { Number, Number })

		-- How long each picture is seen (seconds), as text.
		local function times(track)
			--: is(track, Number)
			local film, list = opener.open(true), {}
			--: is(list, List(String))
			local stream = f.AVFormatContext_streams(film, track)
			local unit = stream and f.AVStream_time_base_num(stream) / math.max(1, f.AVStream_time_base_den(stream)) or 0
			local packet = packet_of()
			while (f.av_read_frame(film, packet)) and #list < MOST_PICTURES do
				if f.AVPacket_stream_index(packet) == track then
					local _, _, duration = opener.packet_times(packet)
					list[#list + 1] = ("%.6f"):format(duration * unit)
				end
				f.av_packet_unref(packet)
			end
			f.av_packet_free(packet)
			f.avformat_close_input(film)
			return list
		end
		--: is_function(times, { Number }, { List(String) })

		-- What is beside the picture in memory, or nil.
		local function beside(frame, kind)
			--: is(frame, ffmpeg.AVFrame)
			--: is(kind, Number)
			for i = 0, f.AVFrame_nb_side_data(frame) - 1 do
				if f.AVFrame_side_data_type(frame, i) == kind then return f.AVFrame_side_data_data(frame, i) end
			end
			return nil
		end
		--: is_function(beside, { ffmpeg.AVFrame, Number }, { Optional(memories.Bytes) })

		-- How it has to be turned, as EXIF counts it: from 1 to 8. The matrix says where the axes go (libavutil/display.h).
		local function turned(frame)
			--: is(frame, ffmpeg.AVFrame)
			local bytes = beside(frame, f.AV_FRAME_DATA_DISPLAYMATRIX)
			if not bytes or bytes:size() < 36 then return 1 end
			local words = memory.words(bytes:text(0, 20))
			local function sign(i)
				--: is(i, Number)
				local v = words:get(i)
				return v == 0 and 0 or v < 2 ^ 31 and 1 or -1
			end
			local a, b, d, e = sign(0), sign(1), sign(3), sign(4)
			if a ~= 0 and e ~= 0 then return a > 0 and (e > 0 and 1 or 4) or (e > 0 and 2 or 3) end
			if b ~= 0 and d ~= 0 then return b > 0 and (d > 0 and 5 or 6) or (d > 0 and 8 or 7) end
			return 1
		end
		--: is_function(turned, { ffmpeg.AVFrame }, { Number })

		local function write(bytes, at)
			--: is(bytes, memories.Bytes)
			--: is(at, Number)
			local sent = 0
			while sent < bytes:size() do
				local n, reason = c.pwrite(place, bytes:part(sent, bytes:size() - sent), at + sent)
				if not n and reason ~= c.EINTR then error("the shared memory can't be written", 0) end
				sent = sent + (n or 0)
			end
		end

		-- How often it can be halved while it's decoded and stays at least as large as it's wanted.
		local function halvings(w, h, wide, high)
			--: is(w, Number)
			--: is(h, Number)
			--: is(wide, Number)
			--: is(high, Number)
			-- Whether it's turned isn't known yet.
			local by, count = math.max(math.min(wide / w, high / h), math.min(wide / h, high / w)), 0
			while by > 0 and count < 3 and by <= 0.5 ^ (count + 1) do count = count + 1 end
			return count
		end
		--: is_function(halvings, { Number, Number, Number, Number }, { Number })

		local function about(numbers)
			--: is(numbers, List(Number))
			local wide, high = numbers[1] or 0, numbers[2] or 0
			local film = opener.open(true)
			local track, alpha_track, format = choose(film)
			local stream = f.AVFormatContext_streams(film, track)
			local params = stream and f.AVStream_codecpar(stream)
			local id = params and f.AVCodecParameters_codec_id(params) or 0
			f.avformat_close_input(film)
			local list = { "0" }
			--: is(list, List(String))
			if MOVING[format] or format:find("mov", 1, true) then list = times(track) end
			local w, h, lowres = 0, 0, 0
			if id == f.AV_CODEC_ID_MJPEG and #list == 1 then
				w, h = size_of(track)
				if w > 0 and h > 0 then lowres = halvings(w, h, wide > 0 and wide or 1, high > 0 and high or 1) end
			end
			-- Not for TIFF, whose good files it takes for broken if they say something that FFmpeg doesn't know.
			local decoder = begin(track, lowres, id ~= f.AV_CODEC_ID_TIFF)
			local is_whole = step(decoder) and not why
			if not is_whole then
				finish(decoder)
				why = nil
				decoder = begin(track, lowres)
				if not step(decoder) then error(why or "there is no picture in it", 0) end
				-- FFmpeg only promises that it "may misdetect some more or less valid parts as errors" (err_recognition in avcodec.h).
				why = "a part of it may be broken"
			end
			local frame = decoder.frame
			if not frame then return nil end
			if lowres == 0 then w, h = f.AVFrame_width(frame), f.AVFrame_height(frame) end
			picture = decoder
			found = { track = track, alpha = alpha_track, w = w, h = h, format = format }
			local kind = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
			local flags = kind and f.AVPixFmtDescriptor_flags(kind) or 0
			local has_alpha = alpha_track ~= nil or flags % (2 * f.AV_PIX_FMT_FLAG_ALPHA) >= f.AV_PIX_FMT_FLAG_ALPHA
				or flags % (2 * f.AV_PIX_FMT_FLAG_PAL) >= f.AV_PIX_FMT_FLAG_PAL
			local profile = beside(frame, f.AV_FRAME_DATA_ICC_PROFILE)
			if profile and profile:size() > MOST_PROFILE then profile = nil end
			local text = table.concat({ ("%d"):format(w), ("%d"):format(h), ("%d"):format(turned(frame)), has_alpha and "1" or "0", alpha_track and "1" or "0",
				f.avcodec_get_name(id), why or "", table.concat(list, " ") }, "\0") .. "\0"
			local bytes = memory.Bytes(#text)
			bytes:put(0, text)
			write(bytes, 0)
			if profile then write(profile, #text) end
			return { #text, profile and profile:size() or 0 }
		end
		--: is_function(about, { List(Number) }, { Optional(List(Number)) })

		-- Pieces ---------------------------------------------------------------

		local function decoded(decoder, track, number, lowres)
			--: is(decoder, Optional(Decoder))
			--: is(track, Number)
			--: is(number, Number)
			--: is(lowres, Number)
			if not decoder or decoder.lowres > lowres or decoder.number > number then
				if decoder then finish(decoder) end
				why = nil
				decoder = begin(track, lowres)
			end
			while decoder.number < number do
				if not step(decoder) then error(why or "there is no such picture in it", 0) end
			end
			return decoder
		end
		--: is_function(decoded, { Optional(Decoder), Number, Number, Number }, { Decoder })

		local scaler = f.sws_alloc_context()
		if not scaler then error("there isn't enough memory", 0) end
		f.SwsContext_set_threads(scaler, THREADS)

		-- Another frame that shows a part of this one.
		local function part_of(frame, x, y, w, h)
			--: is(frame, ffmpeg.AVFrame)
			--: is(x, Number)
			--: is(y, Number)
			--: is(w, Number)
			--: is(h, Number)
			local part = f.av_frame_clone(frame)
			if not part then error("there isn't enough memory", 0) end
			f.AVFrame_set_crop_left(part, x)
			f.AVFrame_set_crop_top(part, y)
			f.AVFrame_set_crop_right(part, f.AVFrame_width(frame) - x - w)
			f.AVFrame_set_crop_bottom(part, f.AVFrame_height(frame) - y - h)
			local ok, reason = f.av_frame_apply_cropping(part, f.AV_FRAME_CROP_UNALIGNED)
			check(ok, "this part can't be shown", reason)
			return part
		end
		--: is_function(part_of, { ffmpeg.AVFrame, Number, Number, Number, Number }, { ffmpeg.AVFrame })

		-- What FFmpeg makes of the colors by itself: those of files that name them by number, to sRGB. Others it leaves alone.
		local function convert(frame, w, h, format, is_stored)
			--: is(is_stored, Boolean)
			--: is(frame, ffmpeg.AVFrame)
			--: is(w, Number)
			--: is(h, Number)
			--: is(format, Number)
			local target = f.av_frame_alloc()
			if not target then error("there isn't enough memory", 0) end
			f.AVFrame_set_flags(frame, 0)
			local primaries, trc = f.AVFrame_color_primaries(frame), f.AVFrame_color_trc(frame)
			-- Whoever stores numbers with a point means light, as Radiance's HDR does, and FFmpeg says so only for EXR.
			local kind = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
			if trc == f.AVCOL_TRC_UNSPECIFIED and kind and f.AVPixFmtDescriptor_flags(kind) % (2 * f.AV_PIX_FMT_FLAG_FLOAT) >= f.AV_PIX_FMT_FLAG_FLOAT then
				trc = f.AVCOL_TRC_LINEAR
				f.AVFrame_set_color_trc(frame, trc)
			end
			local is_plain = is_like_srgb(f, trc) and (primaries == f.AVCOL_PRI_UNSPECIFIED or primaries == f.AVCOL_PRI_BT709)
				-- Nobody has given these a meaning yet, and FFmpeg 9.1 ends the process at them.
				or primaries > f.AVCOL_PRI_SMPTE432 and primaries < f.AVCOL_PRI_JEDEC_P22
				or beside(frame, f.AV_FRAME_DATA_ICC_PROFILE) ~= nil or format == f.AV_PIX_FMT_GRAY8 or is_stored
			local function try(plain)
				--: is(plain, Boolean)
				f.av_frame_unref(target)
				f.AVFrame_set_width(target, w)
				f.AVFrame_set_height(target, h)
				f.AVFrame_set_format(target, format)
				if plain then
					f.AVFrame_set_color_primaries(frame, f.AVCOL_PRI_UNSPECIFIED)
					f.AVFrame_set_color_trc(frame, f.AVCOL_TRC_UNSPECIFIED)
				else
					if is_like_srgb(f, trc) then f.AVFrame_set_color_trc(frame, f.AVCOL_TRC_IEC61966_2_1) end
					f.AVFrame_set_color_primaries(target, f.AVCOL_PRI_BT709)
					f.AVFrame_set_color_trc(target, f.AVCOL_TRC_IEC61966_2_1)
				end
				return f.sws_scale_frame(scaler, target, frame)
			end
			--: is_function(try, { Boolean }, { Optional(Number), Optional(Number) })
			local ok, reason = try(is_plain)
			if not ok then
				f.AVFrame_set_colorspace(frame, f.AVCOL_SPC_UNSPECIFIED)
				ok, reason = try(true)
			end
			check(ok, "the picture can't be shown", reason)
			return target
		end
		--: is_function(convert, { ffmpeg.AVFrame, Number, Number, Number, Boolean }, { ffmpeg.AVFrame })

		--: Piece = { number = Number, x = Number, y = Number, w = Number, h = Number, to_w = Number, to_h = Number, is_stored = Boolean }
		local piece, scaled, scaled_alpha = nil, nil, nil
		--: is(piece, Optional(Piece))
		--: is(scaled, Optional(ffmpeg.AVFrame))
		--: is(scaled_alpha, Optional(ffmpeg.AVFrame))

		local function want(numbers)
			--: is(numbers, List(Number))
			local one = { number = numbers[1] or 0, x = numbers[2] or 0, y = numbers[3] or 0, w = numbers[4] or 0, h = numbers[5] or 0,
				to_w = numbers[6] or 0, to_h = numbers[7] or 0, is_stored = numbers[8] == 1 }
			--: is(one, Piece)
			piece = one
			if scaled then f.av_frame_free(scaled) end
			if scaled_alpha then f.av_frame_free(scaled_alpha) end
			scaled, scaled_alpha = nil, nil
			return {}
		end

		local function show(all, one, frame, format, scale)
			--: is(all, Found)
			--: is(one, Piece)
			--: is(frame, ffmpeg.AVFrame)
			--: is(format, Number)
			--: is(scale, Number)
			-- A frame that was decoded smaller.
			local x, y = math.floor(one.x / scale), math.floor(one.y / scale)
			local right, bottom = math.min(f.AVFrame_width(frame), math.ceil((one.x + one.w) / scale)), math.min(f.AVFrame_height(frame), math.ceil((one.y + one.h) / scale))
			if x == 0 and y == 0 and one.w == all.w and one.h == all.h then return convert(frame, one.to_w, one.to_h, format, one.is_stored) end
			local part = part_of(frame, x, y, right - x, bottom - y)
			local target = convert(part, one.to_w, one.to_h, format, one.is_stored)
			f.av_frame_free(part)
			return target
		end
		--: is_function(show, { Found, Piece, ffmpeg.AVFrame, Number, Number }, { ffmpeg.AVFrame })

		-- Rows of a piece that keeps its size, so that a large one is never there twice.
		local function show_rows(all, one, frame, format, from, count)
			--: is(all, Found)
			--: is(one, Piece)
			--: is(frame, ffmpeg.AVFrame)
			--: is(format, Number)
			--: is(from, Number)
			--: is(count, Number)
			local x, y = math.max(0, one.x - BESIDE), math.max(0, one.y + from - BESIDE)
			-- Colors are often there for two pixels together.
			x, y = x - x % 2, y - y % 2
			local right, bottom = math.min(all.w, one.x + one.w + BESIDE), math.min(all.h, one.y + from + count + BESIDE)
			local part = part_of(frame, x, y, right - x, bottom - y)
			local wide = convert(part, right - x, bottom - y, format, one.is_stored)
			f.av_frame_free(part)
			local target = part_of(wide, one.x - x, one.y + from - y, one.w, count)
			f.av_frame_free(wide)
			return target
		end
		--: is_function(show_rows, { Found, Piece, ffmpeg.AVFrame, Number, Number, Number }, { ffmpeg.AVFrame })

		local function rows(numbers)
			--: is(numbers, List(Number))
			local from, count, is_alpha = numbers[1] or 0, numbers[2] or 0, numbers[3] == 1
			local all, one = assert(found, "nothing was asked"), assert(piece, "no piece was asked for")
			local is_same = one.w == one.to_w and one.h == one.to_h
			local lowres = is_same and 0 or all.format:find("jpeg", 1, true) and halvings(all.w, all.h, one.to_w / one.w * all.w, one.to_h / one.h * all.h) or 0
			local decoder
			if is_alpha then
				decoder = decoded(alpha, all.alpha or -1, one.number, 0)
				alpha = decoder
			else
				decoder = decoded(picture, all.track, one.number, lowres)
				picture = decoder
			end
			--: is(decoder, Decoder)
			local frame, format = assert(decoder.frame), is_alpha and f.AV_PIX_FMT_GRAY8 or f.AV_PIX_FMT_BGRA
			local w, h, scale = f.AVFrame_width(frame), f.AVFrame_height(frame), 2 ^ decoder.lowres
			if math.ceil(all.w / scale) ~= w or math.ceil(all.h / scale) ~= h then error("the pictures of it have different sizes", 0) end
			-- A pixel that is only a bit can't be where a part begins.
			local kind = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
			if kind and f.AVPixFmtDescriptor_flags(kind) % (2 * f.AV_PIX_FMT_FLAG_BITSTREAM) >= f.AV_PIX_FMT_FLAG_BITSTREAM then
				local target = convert(frame, w, h, f.AV_PIX_FMT_BGRA, one.is_stored)
				f.av_frame_free(frame)
				decoder.frame, frame = target, target
			end
			local target
			if is_same then
				target = show_rows(all, one, frame, format, from, count)
			else
				local large = is_alpha and scaled_alpha or not is_alpha and scaled or show(all, one, frame, format, scale)
				if is_alpha then scaled_alpha = large else scaled = large end
				target = part_of(large, 0, from, one.to_w, count)
			end
			local bytes = memory.Bytes(one.to_w * count * (is_alpha and 1 or 4))
			local ok, reason = f.av_image_copy_to_buffer(bytes, target, 1)
			check(ok, "the picture can't be shown", reason)
			f.av_frame_free(target)
			write(bytes, 0)
			return { bytes:size() }
		end
		--: is_function(rows, { List(Number) }, { List(Number) })

		local words = { about = about, piece = want, rows = rows }
		--: is(words, Map(String, Function({ List(Number) }, { Optional(List(Number)) })))
		return function(numbers, text)
			return assert(words[text], "nobody asks that")(numbers) or {}, ""
		end
	end
end
