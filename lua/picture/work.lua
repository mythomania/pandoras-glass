-- What a locked process does with the file of pictures that it gets: locked.process starts it, and picture.picture asks.
-- Nothing here can be relied on by the side that asks, since a broken file may have taken this over.
--
-- Everything here is as it's stored: not turned, with the colors of the file, and transparent pixels with their own colors. The other side
-- does the rest, because Lua is slow in here (docs/media.md, "Pictures").
--
--   "about" wide, high, is_small -> size, size of the profile, lacks. Written: what is in it (picture.picture reads it), each text followed by a zero byte,
--     and an ICC profile. wide, high: how large the picture is wanted at most, or 0. Then it may be decoded smaller.
--     is_small: 1 if this process has the small FFmpeg. If the full one may do better, lacks isn't 0, and nothing is written: 1: this can't
--     read such a file, 2: it can't decode what is in it
--   "piece" number, x, y, w, h, to_w, to_h, how. This part of the picture (the first is 0) will be asked for in this size.
--     x, y, w and h are for the whole size, whatever it was decoded in. how: 1 if no colors are to be converted, 2
--     more if each pixel is to be the mean of those that it covers, and not made from its neighbors, too, and 4 more for 16 bits per color
--   "rows" from, count, is_alpha -> bytes. Written: these rows of the piece, 4 bytes for a pixel: blue, green, red, alpha; or
--     with is_alpha 1 byte, of the picture that has the alpha for this one. With 16 bits per color: red, green, blue, alpha, little-endian
local ffmpeg = require("c.ffmpeg")
local heif = require("picture.heif")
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
-- The most pictures in a file, the most bytes of a profile, and the most tiles of a picture, which are 256 by 256 in HEIF.
local MOST_PICTURES, MOST_PROFILE, MOST_TILES = 2 ^ 20, 2 ^ 24, 2 ^ 16
-- So many tiles are decoded at the same time, each by as many threads as FFmpeg needs to do that while others begin.
local AT_ONCE, THREADS_OF_TILE = 4, 2
-- So much of the last pictures of an animation is kept (bytes). The next ones are asked for ahead, and then another part of the current one can be needed, but decoding only goes forward.
local MOST_PAST = 2 ^ 25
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
	local f, memory = sys.libraries.ffmpeg, sys.memory

	return function()
		local opener = tracks.new(sys)
		local check = opener.check
		f.av_log_set_level(f.AV_LOG_QUIET)
		f.av_max_alloc(MOST_AT_ONCE)

		-- One track of the file, whose pictures are decoded one after the other. next_number: of the one that comes out next.
		-- lowres: how often it's halved while it's decoded.
		-- past: the pictures before this one that are still there, the oldest first.
		-- Of a picture made of tiles, only the frame is there. profile, matrix: what FFmpeg says of the whole of it.
		--: Past = { number = Number, frame = ffmpeg.AVFrame, bytes = Number }
		--: Decoder = { past = List(Past), track = Number, film = Optional(ffmpeg.AVFormatContext), context = Optional(ffmpeg.AVCodecContext), frame = Optional(ffmpeg.AVFrame), number = Number, lowres = Number, is_over = Boolean, properties = Optional(heif.Properties), profile = Optional(memories.Bytes), matrix = Optional(memories.Bytes) }
		-- streams: which track each tile is, in the order in which they are put on each other. x, y: where, in the picture that is
		-- shown. An offset can be below 0. w, h: its size. background: red, green, blue and alpha, from 0 to 255. colors: what the file says of those of each, by its track.
		-- problem: what can't be shown of it
		--: Tiles = { streams = List(Number), x = List(Number), y = List(Number), w = Number, h = Number, background = List(Number), colors = Map(Number, heif.Colors), problem = Optional(String), profile = Optional(memories.Bytes), matrix = Optional(memories.Bytes) }
		-- properties: what a file with single pictures says of this one, or nil
		--: Source = { track = Number, tiles = Optional(Tiles), properties = Optional(heif.Properties) }

		local function packet_of()
			local packet = f.av_packet_alloc()
			if not packet then error("there isn't enough memory", 0) end
			return packet
		end
		--: is_function(packet_of, {}, { ffmpeg.AVPacket })

		local function frame_of()
			local frame = f.av_frame_alloc()
			if not frame then error("there isn't enough memory", 0) end
			return frame
		end
		--: is_function(frame_of, {}, { ffmpeg.AVFrame })

		-- is_strict: that something seems to be broken is an error then, and otherwise as much is shown as there is.
		local function context_of(film, track, lowres, is_strict, threads)
			--: is(film, ffmpeg.AVFormatContext)
			--: is(track, Number)
			--: is(lowres, Number)
			--: is(is_strict, Boolean)
			--: is(threads, Number)
			local stream = track < f.AVFormatContext_nb_streams(film) and f.AVFormatContext_streams(film, track)
			local about = stream and f.AVStream_codecpar(stream)
			if not stream or not about then error("the file has changed", 0) end
			local id = f.AVCodecParameters_codec_id(about)
			local codec = f.avcodec_find_decoder(id)
			if not codec then error("the format " .. f.avcodec_get_name(id) .. " isn't supported", 0) end
			local context = f.avcodec_alloc_context3(codec)
			if not context then error("there isn't enough memory", 0) end
			local ok, reason = f.avcodec_parameters_to_context(context, about)
			check(ok, "it can't be decoded", reason)
			f.AVCodecContext_set_thread_count(context, threads)
			f.AVCodecContext_set_max_pixels(context, MOST_PIXELS)
			f.AVCodecContext_set_lowres(context, lowres)
			if is_strict then f.AVCodecContext_set_err_recognition(context, f.AV_EF_CRCCHECK + f.AV_EF_EXPLODE) end
			local is_open
			is_open, reason = f.avcodec_open2(context, codec)
			check(is_open, "it can't be decoded", reason)
			return context
		end
		--: is_function(context_of, { ffmpeg.AVFormatContext, Number, Number, Boolean, Number }, { ffmpeg.AVCodecContext })

		-- FFmpeg goes by the colors in the bytes. But "colr" is what counts in such a file.
		local function say_colors(frame, colors)
			--: is(frame, ffmpeg.AVFrame)
			--: is(colors, Optional(heif.Colors))
			if not colors then return end
			f.AVFrame_set_color_range(frame, colors.is_full and f.AVCOL_RANGE_JPEG or f.AVCOL_RANGE_MPEG)
			-- Numbers that nobody knows are refused, and 2 is no answer. Then what the bytes say stays.
			if colors.primaries ~= 2 then attempt(function() f.AVFrame_set_color_primaries(frame, colors.primaries) end) end
			if colors.trc ~= 2 then attempt(function() f.AVFrame_set_color_trc(frame, colors.trc) end) end
			if colors.matrix ~= 2 then attempt(function() f.AVFrame_set_colorspace(frame, colors.matrix) end) end
		end

		-- What of it is shown.
		local function cut(frame, own)
			--: is(frame, ffmpeg.AVFrame)
			--: is(own, heif.Properties)
			if own.left + own.top + own.right + own.bottom == 0 then return end
			f.AVFrame_set_crop_left(frame, own.left)
			f.AVFrame_set_crop_top(frame, own.top)
			f.AVFrame_set_crop_right(frame, own.right)
			f.AVFrame_set_crop_bottom(frame, own.bottom)
			local ok, reason = f.av_frame_apply_cropping(frame, f.AV_FRAME_CROP_UNALIGNED)
			check(ok, "its crop area is invalid", reason)
		end

		local function begin(source, lowres, is_strict)
			--: is(is_strict, Optional(Boolean))
			--: is(source, Source)
			--: is(lowres, Number)
			local film, track = opener.open(true), source.track
			local context = context_of(film, track, lowres, is_strict == true, THREADS)
			local past = {} --: is(past, List(Past))
			local decoder = { past = past, track = track, film = film, context = context, frame = nil, number = -1, lowres = lowres, is_over = false,
				properties = source.properties, profile = nil, matrix = nil }
			--: is(decoder, Decoder)
			return decoder
		end
		--: is_function(begin, { Source, Number, Optional(Boolean) }, { Decoder })

		local function finish(decoder)
			--: is(decoder, Decoder)
			local film, context, frame = decoder.film, decoder.context, decoder.frame
			if film then f.avformat_close_input(film) end
			if context then f.avcodec_free_context(context) end
			if frame then f.av_frame_free(frame) end
			for _, one in ipairs(decoder.past) do f.av_frame_free(one.frame) end
		end

		local why = nil
		--: is(why, Optional(String))
		-- Decodes the next one. Returns false if there is none.
		local function step(decoder)
			--: is(decoder, Decoder)
			local film, context = decoder.film, decoder.context
			if not film or not context then return false end
			local frame = decoder.frame or frame_of()
			decoder.frame = frame
			f.av_frame_unref(frame)
			while true do
				local ok, reason = f.avcodec_receive_frame(context, frame)
				if ok then
					decoder.number = decoder.number + 1
					local own = decoder.properties
					if own then
						say_colors(frame, own.colors)
						cut(frame, own)
					end
					return true
				end
				if reason ~= -f.EAGAIN and reason ~= f.AVERROR_EOF then why = opener.words("it can't be decoded", reason) end
				if decoder.is_over then return false end
				local packet = packet_of()
				local is_there
				is_there, reason = f.av_read_frame(film, packet)
				if not is_there then
					if reason ~= f.AVERROR_EOF then why = opener.words("the rest of the file can't be read", reason) end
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

		-- source, alpha: where the picture is, and its alpha if that's another one. w, h: its whole size.
		--: Found = { source = Source, alpha = Optional(Source), w = Number, h = Number, format = String }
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

		-- How a picture is put together from tiles, if the group says that.
		local function tiles_of(group, properties_of)
			--: is(group, ffmpeg.AVStreamGroup)
			--: is(properties_of, Optional(Function({ Number }, { Optional(heif.Properties) })))
			local tiles = { streams = {}, x = {}, y = {}, w = f.AVStreamGroup_params_tile_grid_width(group) or 0,
				h = f.AVStreamGroup_params_tile_grid_height(group) or 0, background = {}, colors = {}, problem = nil, profile = nil, matrix = nil }
			--: is(tiles, Tiles)
			if tiles.w < 1 or tiles.h < 1 or tiles.w * tiles.h > MOST_PIXELS then error("pictures of this size aren't supported", 0) end
			local left, top = f.AVStreamGroup_params_tile_grid_horizontal_offset(group) or 0, f.AVStreamGroup_params_tile_grid_vertical_offset(group) or 0
			for i = 0, math.min(f.AVStreamGroup_params_tile_grid_nb_tiles(group) or 0, MOST_TILES) - 1 do
				local which = f.AVStreamGroup_params_tile_grid_offsets_idx(group, i) or 0
				if which >= f.AVStreamGroup_nb_entries(group) then error("a tile is missing", 0) end
				if f.AVStreamGroup_entries_type(group, which) ~= f.AV_STREAM_GROUP_ENTRY_STREAM then error("nested tiles aren't supported", 0) end
				local stream = f.AVStreamGroup_entries_stream(group, which)
				local index = stream and f.AVStream_index(stream) or -1
				tiles.streams[i + 1] = index
				local said = stream and properties_of and not tiles.colors[index] and properties_of(f.AVStream_id(stream))
				if said then tiles.colors[index] = said.colors end
				local x, y = f.AVStreamGroup_params_tile_grid_offsets_horizontal(group, i) or 0, f.AVStreamGroup_params_tile_grid_offsets_vertical(group, i) or 0
				-- FFmpeg 9.1 reads those of 16 bits without their sign (read_image_iovl in libavformat/mov.c). As positive ones,
				-- they are outside of any picture that isn't larger.
				if x >= 2 ^ 15 and x < 2 ^ 16 and tiles.w <= 2 ^ 15 then x = x - 2 ^ 16 end
				if y >= 2 ^ 15 and y < 2 ^ 16 and tiles.h <= 2 ^ 15 then y = y - 2 ^ 16 end
				tiles.x[i + 1], tiles.y[i + 1] = x - left, y - top
			end
			for i = 0, 3 do tiles.background[i + 1] = f.AVStreamGroup_params_tile_grid_background(group, i) or 0 end
			for i = 0, f.AVStreamGroup_nb_coded_side_data(group) - 1 do
				local kind = f.AVStreamGroup_coded_side_data_type(group, i)
				if kind == f.AV_PKT_DATA_ICC_PROFILE then tiles.profile = f.AVStreamGroup_coded_side_data_data(group, i) end
				if kind == f.AV_PKT_DATA_DISPLAYMATRIX then tiles.matrix = f.AVStreamGroup_coded_side_data_data(group, i) end
			end
			return tiles
		end
		--: is_function(tiles_of, { ffmpeg.AVStreamGroup, Optional(Function({ Number }, { Optional(heif.Properties) })) }, { Tiles })

		local function choose(film)
			--: is(film, ffmpeg.AVFormatContext)
			local format, count = f.AVFormatContext_iformat_name(film) or "", f.AVFormatContext_nb_streams(film)
			local track = f.av_find_best_stream(film, f.AVMEDIA_TYPE_VIDEO, -1, -1, 0)
			if not track then error("it contains no picture", 0) end
			-- An icon has the same picture in several sizes.
			if format == "ico" then
				for i = 0, count - 1 do
					if area(film, i) > area(film, track) then track = i end
				end
			end
			-- What a group begins with, or has second: a track, or tiles.
			local function entry(group, k)
				--: is(group, ffmpeg.AVStreamGroup)
				--: is(k, Number)
				if k >= f.AVStreamGroup_nb_entries(group) then return nil, nil end
				if f.AVStreamGroup_entries_type(group, k) == f.AV_STREAM_GROUP_ENTRY_STREAM then
					local stream = f.AVStreamGroup_entries_stream(group, k)
					return stream and f.AVStream_index(stream), nil
				end
				local inner = f.AVStreamGroup_entries_stream_group(group, k)
				return nil, inner and f.AVStreamGroup_index(inner)
			end
			--: is_function(entry, { ffmpeg.AVStreamGroup, Number }, { Optional(Number), Optional(Number) })
			-- The picture that the file is about can be a group. If no group says so, it's the one with the track that was found, if any.
			local grid, groups, found_one = nil, f.AVFormatContext_nb_stream_groups(film), f.AVFormatContext_streams(film, track)
			--: is(grid, Optional(Number))
			local is_track = found_one and f.AVStream_disposition(found_one) % (2 * f.AV_DISPOSITION_DEFAULT) >= f.AV_DISPOSITION_DEFAULT
			for i = 0, groups - 1 do
				local group = f.AVFormatContext_stream_groups(film, i)
				if group and f.AVStreamGroup_type(group) == f.AV_STREAM_GROUP_PARAMS_TILE_GRID then
					if f.AVStreamGroup_disposition(group) % (2 * f.AV_DISPOSITION_DEFAULT) >= f.AV_DISPOSITION_DEFAULT then
						grid = i
						break
					end
					for k = 0, f.AVStreamGroup_nb_entries(group) - 1 do
						if not is_track and entry(group, k) == track then grid = grid or i end
					end
				end
			end
			-- FFmpeg gives a track or group the number of its item (mov_read_infe and mov_parse_tiles in libavformat/mov.c).
			local properties_of = format:find("mov", 1, true) and heif(opener.read) or nil
			local function source_of(own_track, own_grid)
				--: is(own_track, Optional(Number))
				--: is(own_grid, Optional(Number))
				local group = own_grid and f.AVFormatContext_stream_groups(film, own_grid)
				local stream = own_track and f.AVFormatContext_streams(film, own_track)
				local id = group and f.AVStreamGroup_id(group) or stream and f.AVStream_id(stream)
				local properties = properties_of and id and properties_of(id) or nil
				if not group then return { track = own_track or -1, tiles = nil, properties = properties } end
				if f.AVStreamGroup_type(group) ~= f.AV_STREAM_GROUP_PARAMS_TILE_GRID then error("this way of combining pictures isn't supported", 0) end
				return { track = -1, tiles = tiles_of(group, properties_of), properties = properties }
			end
			--: is_function(source_of, { Optional(Number), Optional(Number) }, { Source })
			local alpha_source = nil
			--: is(alpha_source, Optional(Source))
			for i = 0, groups - 1 do
				local group = f.AVFormatContext_stream_groups(film, i)
				if group and f.AVStreamGroup_type(group) == f.AV_STREAM_GROUP_PARAMS_ALPHA then
					local base_track, base_grid = entry(group, 0)
					if grid and base_grid == grid or not grid and base_track == track then alpha_source = source_of(entry(group, 1)) end
				end
			end
			local source = source_of(track, grid)
			local tiles = source.tiles
			for i = 0, tiles and groups - 1 or -1 do
				local group = f.AVFormatContext_stream_groups(film, i)
				if tiles and group and f.AVStreamGroup_type(group) == f.AV_STREAM_GROUP_PARAMS_ALPHA then
					local of_tile = entry(group, 0)
					for _, stream in ipairs(tiles.streams) do
						if stream == of_tile then tiles.problem = "some of its parts are transparent, but are shown as opaque" end
					end
				end
			end
			local own, others = source.properties, alpha_source and alpha_source.properties
			-- The alpha is for what is stored, also if only the picture itself says that it's cut.
			if own and others and others.left + others.top + others.right + others.bottom == 0 then
				others.left, others.top, others.right, others.bottom = own.left, own.top, own.right, own.bottom
			end
			return source, alpha_source, format
		end
		--: is_function(choose, { ffmpeg.AVFormatContext }, { Source, Optional(Source), String })

		-- How large the picture is, from the head of the file and without decoding it, for formats that can be decoded smaller.
		local function size_of(track)
			--: is(track, Number)
			local decoder = begin({ track = track, tiles = nil, properties = nil }, 0)
			local context = assert(decoder.context)
			f.AVCodecContext_set_skip_frame(context, f.AVDISCARD_ALL)
			step(decoder)
			local w, h = f.AVCodecContext_coded_width(context), f.AVCodecContext_coded_height(context)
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

		-- What the file says of the picture: each tile can have a profile, but how it's turned is only said of all together.
		local function profile_of(decoder, frame)
			--: is(decoder, Decoder)
			--: is(frame, ffmpeg.AVFrame)
			return decoder.profile or beside(frame, f.AV_FRAME_DATA_ICC_PROFILE)
		end
		--: is_function(profile_of, { Decoder, ffmpeg.AVFrame }, { Optional(memories.Bytes) })

		-- How it has to be turned, as EXIF counts it: from 1 to 8. The matrix says where the axes go (libavutil/display.h).
		local function turned(decoder, frame)
			--: is(decoder, Decoder)
			--: is(frame, ffmpeg.AVFrame)
			local bytes, own = decoder.matrix, decoder.properties
			if own then return own.way end
			if decoder.film then bytes = beside(frame, f.AV_FRAME_DATA_DISPLAYMATRIX) end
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
		--: is_function(turned, { Decoder, ffmpeg.AVFrame }, { Number })

		local function write(bytes, at)
			--: is(bytes, memories.Bytes)
			--: is(at, Number)
			if not sys.place.write(at, bytes) then error("the shared memory can't be written", 0) end
		end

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

		-- Tiles ----------------------------------------------------------------

		-- What decoders of tiles give and an empty picture can be made of. Others become 16 bits for each color.
		local OF_TILES = {}
		--: is(OF_TILES, Map(Number, Boolean))
		for _, format in ipairs({ f.AV_PIX_FMT_YUV420P, f.AV_PIX_FMT_YUVJ420P, f.AV_PIX_FMT_YUV422P, f.AV_PIX_FMT_YUV444P, f.AV_PIX_FMT_YUV420P10LE,
			f.AV_PIX_FMT_YUV422P10LE, f.AV_PIX_FMT_YUV444P10LE, f.AV_PIX_FMT_YUV420P12LE, f.AV_PIX_FMT_YUV422P12LE, f.AV_PIX_FMT_YUV444P12LE,
			f.AV_PIX_FMT_GRAY8, f.AV_PIX_FMT_GRAY10LE, f.AV_PIX_FMT_GRAY12LE, f.AV_PIX_FMT_GBRP, f.AV_PIX_FMT_GBRP10LE, f.AV_PIX_FMT_GBRP12LE }) do
			OF_TILES[format] = true
		end

		-- An empty frame with the colors that another one says it has.
		local function frame_like(frame, w, h, format)
			--: is(frame, ffmpeg.AVFrame)
			--: is(w, Number)
			--: is(h, Number)
			--: is(format, Number)
			local target = frame_of()
			local ok, reason = f.av_frame_copy_props(target, frame)
			check(ok, "the tiles can't be combined", reason)
			f.AVFrame_set_width(target, w)
			f.AVFrame_set_height(target, h)
			f.AVFrame_set_format(target, format)
			-- See `convert`. For tiles nothing is lost by it, as their colors are only copied.
			local primaries = f.AVFrame_color_primaries(target)
			if primaries > f.AVCOL_PRI_SMPTE432 then f.AVFrame_set_color_primaries(target, f.AVCOL_PRI_UNSPECIFIED) end
			return target
		end
		--: is_function(frame_like, { ffmpeg.AVFrame, Number, Number, Number }, { ffmpeg.AVFrame })

		local function empty_for(tiles, frame)
			--: is(tiles, Tiles)
			--: is(frame, ffmpeg.AVFrame)
			local format = f.AVFrame_format(frame)
			local small, whole = frame_like(frame, 16, 16, f.AV_PIX_FMT_RGBA), frame_like(frame, tiles.w, tiles.h, OF_TILES[format] and format or f.AV_PIX_FMT_RGBA64LE)
			local ok, reason = f.av_frame_get_buffer(small, 0)
			check(ok, "the tiles can't be combined", reason)
			local color = memory.UInt32s(4)
			for i = 0, 3 do color:set(i, tiles.background[i + 1] or 0) end
			ok, reason = f.av_image_fill_color(small, color, 0)
			check(ok, "the tiles can't be combined", reason)
			ok, reason = f.sws_scale_frame(scaler, whole, small)
			check(ok, "the tiles can't be combined", reason)
			f.av_frame_free(small)
			return whole
		end
		--: is_function(empty_for, { Tiles, ffmpeg.AVFrame }, { ffmpeg.AVFrame })

		local function put(whole, frame, x, y)
			--: is(whole, ffmpeg.AVFrame)
			--: is(frame, ffmpeg.AVFrame)
			--: is(x, Number)
			--: is(y, Number)
			local from_x, from_y = math.max(0, -x), math.max(0, -y)
			local w = math.min(f.AVFrame_width(frame) - from_x, f.AVFrame_width(whole) - math.max(0, x))
			local h = math.min(f.AVFrame_height(frame) - from_y, f.AVFrame_height(whole) - math.max(0, y))
			if w < 1 or h < 1 then return end
			local source, other = frame, nil
			--: is(other, Optional(ffmpeg.AVFrame))
			if f.AVFrame_format(frame) ~= f.AVFrame_format(whole) then
				other = frame_like(whole, f.AVFrame_width(frame), f.AVFrame_height(frame), f.AVFrame_format(whole))
				if f.AVFrame_color_primaries(frame) > f.AVCOL_PRI_SMPTE432 then f.AVFrame_set_color_primaries(frame, f.AVCOL_PRI_UNSPECIFIED) end
				local ok, reason = f.sws_scale_frame(scaler, other, frame)
				check(ok, "the tiles can't be combined", reason)
				source = other
			end
			local from, to = part_of(source, from_x, from_y, w, h), part_of(whole, math.max(0, x), math.max(0, y), w, h)
			local ok, reason = f.av_frame_copy(to, from)
			check(ok, "the tiles can't be combined", reason)
			f.av_frame_free(from)
			f.av_frame_free(to)
			if other then f.av_frame_free(other) end
		end
		--: is_function(put, { ffmpeg.AVFrame, ffmpeg.AVFrame, Number, Number }, {})

		-- The whole picture. `why` is set if a tile is broken or missing: then the background is there.
		local function compose(source, tiles, is_strict)
			--: is(source, Source)
			--: is(tiles, Tiles)
			--: is(is_strict, Boolean)
			-- For each track that has a tile: where it's needed last. Then what was decoded, and whether that was tried.
			local last, frames = {}, {}
			--: is(last, Map(Number, Number))
			--: is(frames, Map(Number, ffmpeg.AVFrame))
			local is_done = {}
			--: is(is_done, Map(Number, Boolean))
			for i, stream in ipairs(tiles.streams) do last[stream] = i end
			local whole, next_one = nil, 1
			--: is(whole, Optional(ffmpeg.AVFrame))
			--: Pending = { stream = Number, context = ffmpeg.AVCodecContext }
			local pending, has_begun = {}, {}
			--: is(pending, List(Pending))
			--: is(has_begun, Map(Number, Boolean))
			local own = source.properties
			-- They lie on each other in their order, whatever order the file has.
			local function put_ready()
				while next_one <= #tiles.streams do
					local stream = tiles.streams[next_one] or -1
					local frame = frames[stream]
					if not is_done[stream] then return end
					if frame then
						whole = whole or empty_for(tiles, frame)
						put(whole, frame, tiles.x[next_one] or 0, tiles.y[next_one] or 0)
						if last[stream] == next_one then
							f.av_frame_free(frame)
							frames[stream] = nil
						end
					end
					next_one = next_one + 1
				end
			end
			local function take()
				local one = table.remove(pending, 1)
				if not one then return end
				local frame = frame_of()
				local ok, reason = f.avcodec_receive_frame(one.context, frame)
				is_done[one.stream] = true
				if ok then
					say_colors(frame, tiles.colors[one.stream] or own and own.colors)
					frames[one.stream] = frame
				else
					why = opener.words("a tile can't be decoded", reason)
					f.av_frame_free(frame)
				end
				f.avcodec_free_context(one.context)
				put_ready()
			end
			local film, packet = opener.open(true), packet_of()
			while next_one <= #tiles.streams do
				local is_there, reason = f.av_read_frame(film, packet)
				if not is_there then
					if reason ~= f.AVERROR_EOF then why = opener.words("the rest of the file can't be read", reason) end
					break
				end
				local stream = f.AVPacket_stream_index(packet)
				if last[stream] and not has_begun[stream] then
					has_begun[stream] = true
					if #pending >= AT_ONCE then take() end
					local context = context_of(film, stream, 0, is_strict, THREADS_OF_TILE)
					local ok
					ok, reason = f.avcodec_send_packet(context, packet)
					if ok then
						f.avcodec_send_packet(context, nil)
						local one = { stream = stream, context = context }
						--: is(one, Pending)
						pending[#pending + 1] = one
					else
						why = opener.words("a tile can't be decoded", reason)
						is_done[stream] = true
						f.avcodec_free_context(context)
					end
				end
				f.av_packet_unref(packet)
			end
			while #pending > 0 do take() end
			for stream in pairs(last) do
				if not is_done[stream] then
					why, is_done[stream] = why or "a tile is missing", true
				end
			end
			put_ready()
			f.av_packet_free(packet)
			f.avformat_close_input(film)
			if whole and own then cut(whole, own) end
			local past = {} --: is(past, List(Past))
			local decoder = { past = past, track = -1, film = nil, context = nil, frame = whole, number = whole and 0 or -1, lowres = 0, is_over = true,
				properties = own, profile = tiles.profile, matrix = tiles.matrix }
			--: is(decoder, Decoder)
			return decoder
		end
		--: is_function(compose, { Source, Tiles, Boolean }, { Decoder })

		-- The first picture, if it's there.
		local function first_of(source, lowres, is_strict)
			--: is(source, Source)
			--: is(lowres, Number)
			--: is(is_strict, Boolean)
			local tiles = source.tiles
			if tiles then
				local decoder = compose(source, tiles, is_strict)
				return decoder, decoder.frame ~= nil
			end
			local decoder = begin(source, lowres, is_strict)
			return decoder, step(decoder)
		end
		--: is_function(first_of, { Source, Number, Boolean }, { Decoder, Boolean })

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

		-- The colors that it has besides an ICC profile, if they aren't treated as sRGB: the numbers of its primaries and its curve (ITU-T H.273), for the cICP of PNG. "": sRGB, or not known.
		local function color_numbers(frame)
			--: is(frame, ffmpeg.AVFrame)
			local primaries, trc = f.AVFrame_color_primaries(frame), f.AVFrame_color_trc(frame)
			local is_usual = primaries == f.AVCOL_PRI_UNSPECIFIED or primaries == f.AVCOL_PRI_BT709
			if primaries > f.AVCOL_PRI_SMPTE432 and primaries < f.AVCOL_PRI_JEDEC_P22 or is_usual and is_like_srgb(f, trc) then return "" end
			return ("%d %d"):format(is_usual and f.AVCOL_PRI_BT709 or primaries, is_like_srgb(f, trc) and f.AVCOL_TRC_IEC61966_2_1 or trc)
		end
		--: is_function(color_numbers, { ffmpeg.AVFrame }, { String })

		-- Bits per color, and whether it only has gray. Numbers with a point count as 32.
		local function depth_of(kind)
			--: is(kind, Optional(ffmpeg.AVPixFmtDescriptor))
			if not kind then return 8, false end
			local flags = f.AVPixFmtDescriptor_flags(kind)
			if flags % (2 * f.AV_PIX_FMT_FLAG_PAL) >= f.AV_PIX_FMT_FLAG_PAL then return 8, false end
			local is_gray = f.AVPixFmtDescriptor_nb_components(kind) <= 2
			if flags % (2 * f.AV_PIX_FMT_FLAG_FLOAT) >= f.AV_PIX_FMT_FLAG_FLOAT then return 32, is_gray end
			return f.AVPixFmtDescriptor_comp_depth(kind, 0), is_gray
		end
		--: is_function(depth_of, { Optional(ffmpeg.AVPixFmtDescriptor) }, { Number, Boolean })

		local function about(numbers)
			--: is(numbers, List(Number))
			local wide, high = numbers[1] or 0, numbers[2] or 0
			local is_small = numbers[3] == 1
			local film = is_small and attempt(function() return opener.open(true) end) or not is_small and opener.open(true) or nil
			if not film then return { 0, 0, 1 } end
			local source, alpha_source, format = choose(film)
			local track, tiles = source.track, source.tiles
			local stream = f.AVFormatContext_streams(film, tiles and tiles.streams[1] or track)
			local params = stream and f.AVStream_codecpar(stream)
			local id = params and f.AVCodecParameters_codec_id(params) or 0
			f.avformat_close_input(film)
			if is_small and not f.avcodec_find_decoder(id) then return { 0, 0, 2 } end
			local list = { "0" }
			--: is(list, List(String))
			if not tiles and (MOVING[format] or format:find("mov", 1, true)) then list = times(track) end
			local w, h, lowres = 0, 0, 0
			if id == f.AV_CODEC_ID_MJPEG and #list == 1 then
				w, h = size_of(track)
				if w > 0 and h > 0 then lowres = halvings(w, h, wide > 0 and wide or 1, high > 0 and high or 1) end
			end
			-- Not for TIFF, whose good files it takes for broken if they say something that FFmpeg doesn't know.
			local decoder, is_there = first_of(source, lowres, id ~= f.AV_CODEC_ID_TIFF)
			if not is_there or why then
				finish(decoder)
				why = nil
				decoder, is_there = first_of(source, lowres, false)
				if not is_there then error(why or "it contains no picture", 0) end
				-- FFmpeg only promises that it "may misdetect some more or less valid parts as errors" (err_recognition in avcodec.h).
				why = "a part of it may be damaged"
			end
			local frame = decoder.frame
			if not frame then return nil end
			if lowres == 0 then w, h = f.AVFrame_width(frame), f.AVFrame_height(frame) end
			picture = decoder
			found = { source = source, alpha = alpha_source, w = w, h = h, format = format }
			local kind = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
			local flags = kind and f.AVPixFmtDescriptor_flags(kind) or 0
			local has_alpha = alpha_source ~= nil or flags % (2 * f.AV_PIX_FMT_FLAG_ALPHA) >= f.AV_PIX_FMT_FLAG_ALPHA
				or flags % (2 * f.AV_PIX_FMT_FLAG_PAL) >= f.AV_PIX_FMT_FLAG_PAL
			local profile = profile_of(decoder, frame)
			if profile and profile:size() > MOST_PROFILE then profile = nil end
			local bits, is_gray = depth_of(kind)
			local text = table.concat({ ("%d"):format(w), ("%d"):format(h), ("%d"):format(turned(decoder, frame)), has_alpha and "1" or "0", alpha_source and "1" or "0",
				f.avcodec_get_name(id), why or tiles and tiles.problem or "", table.concat(list, " "), ("%d"):format(bits), is_gray and "1" or "0", bits < 32 and color_numbers(frame) or "" }, "\0") .. "\0"
			local bytes = memory.Bytes(#text)
			bytes:put(0, text)
			write(bytes, 0)
			if profile then write(profile, #text) end
			return { #text, profile and profile:size() or 0 }
		end
		--: is_function(about, { List(Number) }, { Optional(List(Number)) })

		-- Pieces ---------------------------------------------------------------

		local function keep(decoder)
			--: is(decoder, Decoder)
			local frame, past, bytes = decoder.frame, decoder.past, 0
			if not frame or decoder.number < 0 or f.AVFrame_width(frame) == 0 then return end
			for i = #past, 1, -1 do
				local one = past[i]
				if one and one.number == decoder.number then
					f.av_frame_free(one.frame)
					table.remove(past, i)
				end
			end
			past[#past + 1] = { number = decoder.number, frame = frame, bytes = f.AVFrame_width(frame) * f.AVFrame_height(frame) * 4 }
			decoder.frame = nil
			for i = #past, 1, -1 do
				local one = past[i]
				bytes = bytes + (one and one.bytes or 0)
				if one and bytes > MOST_PAST then
					f.av_frame_free(one.frame)
					table.remove(past, i)
				end
			end
		end

		-- Its frame is the picture with that number, unless one of `past` is.
		local function decoded(decoder, source, number, lowres)
			--: is(decoder, Optional(Decoder))
			--: is(source, Source)
			--: is(number, Number)
			--: is(lowres, Number)
			if source.tiles then
				if not decoder then
					why = nil
					decoder = first_of(source, 0, false)
				end
				if not decoder.frame or number > 0 then error(why or "it has no picture with this number", 0) end
				return decoder
			end
			if decoder then for _, one in ipairs(decoder.past) do if one.number == number then return decoder, one end end end
			if not decoder or decoder.lowres > lowres or decoder.number > number then
				local past = {} --: is(past, List(Past))
				if decoder and decoder.lowres == lowres then
					keep(decoder)
					past, decoder.past = decoder.past, past
				end
				if decoder then finish(decoder) end
				why = nil
				decoder = begin(source, lowres)
				decoder.past = past
			end
			while decoder.number < number do
				keep(decoder)
				if not step(decoder) then error(why or "it has no picture with this number", 0) end
			end
			return decoder
		end
		--: is_function(decoded, { Optional(Decoder), Source, Number, Number }, { Decoder, Optional(Past) })

		local function is_deep(format) return format == f.AV_PIX_FMT_RGBA64LE or format == f.AV_PIX_FMT_GRAY16LE end
		--: is_function(is_deep, { Number }, { Boolean })
		-- What FFmpeg makes of the colors by itself: those of files that name them by number, to sRGB. Others it leaves alone.
		local function convert(frame, w, h, format, is_stored, is_mean)
			--: is(is_stored, Boolean)
			--: is(is_mean, Boolean)
			--: is(frame, ffmpeg.AVFrame)
			--: is(w, Number)
			--: is(h, Number)
			--: is(format, Number)
			local target = frame_of()
			f.SwsContext_set_flags(scaler, is_mean and f.SWS_AREA or is_deep(format) and f.SWS_BICUBIC + f.SWS_ACCURATE_RND + f.SWS_FULL_CHR_H_INT or f.SWS_BICUBIC)
			f.AVFrame_set_flags(frame, 0)
			local primaries, trc = f.AVFrame_color_primaries(frame), f.AVFrame_color_trc(frame)
			-- Whoever stores numbers with a point means light, as Radiance's HDR does, and FFmpeg says so only for EXR.
			local kind = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
			if trc == f.AVCOL_TRC_UNSPECIFIED and kind and f.AVPixFmtDescriptor_flags(kind) % (2 * f.AV_PIX_FMT_FLAG_FLOAT) >= f.AV_PIX_FMT_FLAG_FLOAT then
				trc = f.AVCOL_TRC_LINEAR
				f.AVFrame_set_color_trc(frame, trc)
			end
			-- Values above 1 can't be stored in whole numbers, so these are always converted.
			if trc == f.AVCOL_TRC_LINEAR and kind and f.AVPixFmtDescriptor_flags(kind) % (2 * f.AV_PIX_FMT_FLAG_FLOAT) >= f.AV_PIX_FMT_FLAG_FLOAT then is_stored = false end
			local is_plain = is_like_srgb(f, trc) and (primaries == f.AVCOL_PRI_UNSPECIFIED or primaries == f.AVCOL_PRI_BT709)
				-- Nobody has given these a meaning yet, and FFmpeg 9.1 ends the process at them.
				or primaries > f.AVCOL_PRI_SMPTE432 and primaries < f.AVCOL_PRI_JEDEC_P22
				or beside(frame, f.AV_FRAME_DATA_ICC_PROFILE) ~= nil or format == f.AV_PIX_FMT_GRAY8 or format == f.AV_PIX_FMT_GRAY16LE or is_stored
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
		--: is_function(convert, { ffmpeg.AVFrame, Number, Number, Number, Boolean, Boolean }, { ffmpeg.AVFrame })

		--: Piece = { number = Number, x = Number, y = Number, w = Number, h = Number, to_w = Number, to_h = Number, is_stored = Boolean, is_mean = Boolean, is_deep = Boolean }
		local piece, scaled, scaled_alpha = nil, nil, nil
		--: is(piece, Optional(Piece))
		--: is(scaled, Optional(ffmpeg.AVFrame))
		--: is(scaled_alpha, Optional(ffmpeg.AVFrame))

		local function want(numbers)
			--: is(numbers, List(Number))
			local one = { number = numbers[1] or 0, x = numbers[2] or 0, y = numbers[3] or 0, w = numbers[4] or 0, h = numbers[5] or 0,
				to_w = numbers[6] or 0, to_h = numbers[7] or 0,
				-- FFmpeg doesn't look for a profile outside of the frame.
				is_stored = (numbers[8] or 0) % 2 == 1 or picture ~= nil and picture.profile ~= nil,
				is_mean = math.floor((numbers[8] or 0) / 2) % 2 == 1, is_deep = (numbers[8] or 0) >= 4 }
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
			if x == 0 and y == 0 and one.w == all.w and one.h == all.h then return convert(frame, one.to_w, one.to_h, format, one.is_stored, one.is_mean) end
			local part = part_of(frame, x, y, right - x, bottom - y)
			local target = convert(part, one.to_w, one.to_h, format, one.is_stored, one.is_mean)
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
			local wide = convert(part, right - x, bottom - y, format, one.is_stored, false)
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
			local decoder, past
			if is_alpha then
				decoder, past = decoded(alpha, assert(all.alpha, "it has no alpha of its own"), one.number, 0)
				alpha = decoder
			else
				decoder, past = decoded(picture, all.source, one.number, lowres)
				picture = decoder
			end
			--: is(decoder, Decoder); is(past, Optional(Past))
			local frame, format = assert(past and past.frame or decoder.frame), one.is_deep and (is_alpha and f.AV_PIX_FMT_GRAY16LE or f.AV_PIX_FMT_RGBA64LE) or is_alpha and f.AV_PIX_FMT_GRAY8 or f.AV_PIX_FMT_BGRA
			local w, h, scale = f.AVFrame_width(frame), f.AVFrame_height(frame), 2 ^ decoder.lowres
			if math.ceil(all.w / scale) ~= w or math.ceil(all.h / scale) ~= h then error("the pictures of it have different sizes", 0) end
			-- A pixel that is only a bit can't be where a part begins.
			local kind = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
			if kind and f.AVPixFmtDescriptor_flags(kind) % (2 * f.AV_PIX_FMT_FLAG_BITSTREAM) >= f.AV_PIX_FMT_FLAG_BITSTREAM then
				local target = convert(frame, w, h, f.AV_PIX_FMT_BGRA, one.is_stored, false)
				f.av_frame_free(frame)
				if past then past.frame = target else decoder.frame = target end
				frame = target
			end
			local target
			if is_same then
				target = show_rows(all, one, frame, format, from, count)
			else
				local large = is_alpha and scaled_alpha or not is_alpha and scaled or show(all, one, frame, format, scale)
				if is_alpha then scaled_alpha = large else scaled = large end
				target = part_of(large, 0, from, one.to_w, count)
			end
			local bytes = memory.Bytes(one.to_w * count * (is_alpha and 1 or 4) * (one.is_deep and 2 or 1))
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
