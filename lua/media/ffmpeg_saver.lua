-- Saves videos and sounds with FFmpeg.
--
-- First mixes the sounds, then renders the images one at a time while FFmpeg encodes them. To limit the file size, it encodes in two
-- passes, and again if the file is still too large. Until then, the images are in a lossless temporary file, which needs disk space. For a
-- minimum similarity, it searches for the encoder setting with a few seconds of the video, then usually encodes all of it once.
local ffmpeg = require("commands.made.ffmpeg")
local videos = require("media.videos")
local media_analysis = require("media.media_analysis")
local files = require("files.file")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local rendering = require("media.rendering")
local images = require("media.images")
local file_destinations = require("media.file_destinations")
local results = require("results")
local saving = require("media.saving")
local sounds = require("media.sounds")
local srt = require("media.srt")
local argument_list = require("commands.argument_list")
local media_tool_sandbox = require("media.media_tool_sandbox")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- tool_sandbox: with the program ffmpeg. image_analyzer: measures the similarity of the saved frames.
--: FfmpegSaverOptions = { tool_sandbox = media_tool_sandbox.ToolSandbox, memory = memories.Memory, renderer = rendering.StepRenderer, mixer = audio_mixing.StepMixer, image_analyzer = media_analysis.ImageAnalyzer }
--: Arguments = List(ffmpeg.OfFfmpeg)
-- One pass of two-pass encoding. log_file_name: the statistics that the first pass writes for the second.
--: EncodingPass = { pass_number = Number, log_file_name = String }
-- A frame that is compared with the rendered one. frame_number: from 0. file_name: the rendered frame. first_sample_frame,
-- last_sample_frame: the range of frames that is encoded to find out the quality level. sample_frame_number: the position of the frame
-- among all frames of these ranges.
--: ComparedFrame = { frame_number = Number, file_name = String, first_sample_frame = Number, last_sample_frame = Number, sample_frame_number = Number }
-- muxer, image_codec, sound_codec, subtitle_codec: FFmpeg's names. sample_rates: the ones that the sound codec supports, or nil for any.
--: FfmpegEncoder = { format = saving.VideoFormat, muxer = String, image_codec = Optional(String), pixel_format = String, sound_codec = String, sample_rates = Optional(List(Number)), max_channels = Number, min_sound_bits_per_second = Number, max_sound_bits_per_second = Number, subtitle_codec = Optional(String), extra_arguments = List(String) }

local command = ffmpeg.itself
-- How much sound is mixed at once.
local SECONDS_PER_CHUNK = 5
-- The number of attempts to stay below a maximum size, and the share of the remaining size that is aimed at.
local MAX_ATTEMPTS, TARGET_SHARE = 5, 0.97
-- The bitrate of each sound track if only the maximum size of the file is given, and the share of that size that a track gets at most.
local DEFAULT_SOUND_BITS_PER_SECOND, MAX_SOUND_SHARE = 128000, 0.25
-- Below this bitrate, no usable image is possible.
local MIN_IMAGE_BITS_PER_SECOND = 2000
-- How many frames are compared for a minimum similarity, and how much is encoded around each to find the quality level.
local MAX_COMPARED_FRAMES, SAMPLE_SECONDS = 8, 1
-- How many quality levels better the video is encoded if the whole is less similar than the samples were. This takes about 50% more bits.
local QUALITY_STEP = 3
-- The time limit of an encoding pass, as a multiple of the duration of the video.
local MAX_SECONDS_PER_VIDEO_SECOND = 200
-- The maximum distance between key frames, at which players can seek and cutters can cut.
local KEY_FRAME_INTERVAL_SECONDS = 5
local OPUS_SAMPLE_RATES = { 8000, 12000, 16000, 24000, 48000 } --: is(OPUS_SAMPLE_RATES, List(Number))
local MP3_SAMPLE_RATES = { 8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000 } --: is(MP3_SAMPLE_RATES, List(Number))
local AAC_SAMPLE_RATES = { 7350, 8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000, 64000, 88200, 96000 } --: is(AAC_SAMPLE_RATES, List(Number))

local ENCODERS = {
	{ muxer = "matroska", image_codec = "ffv1", pixel_format = "gbrap16le", sound_codec = "pcm_f32le", sample_rates = nil, max_channels = 8, min_sound_bits_per_second = 0, max_sound_bits_per_second = 0, subtitle_codec = "srt", extra_arguments = {},
		format = { name = "FFV1 in Matroska", file_extension = "mkv", has_images = true, has_opacity = true, max_sound_tracks = 32, has_subtitles = true, has_chapters = true, has_cover = false, supports_lossless = true, supports_lossy = false, bits_per_channel = 16, bits_per_sample = 32 } },
	{ muxer = "mp4", image_codec = "libx264", pixel_format = "yuv420p", sound_codec = "aac", sample_rates = AAC_SAMPLE_RATES, max_channels = 8, min_sound_bits_per_second = 16000, max_sound_bits_per_second = 512000, subtitle_codec = "mov_text", extra_arguments = { "-movflags", "+faststart" },
		format = { name = "H.264 in MP4", file_extension = "mp4", has_images = true, has_opacity = false, max_sound_tracks = 32, has_subtitles = true, has_chapters = true, has_cover = true, supports_lossless = false, supports_lossy = true, bits_per_channel = 8, bits_per_sample = 0 } },
	{ muxer = "webm", image_codec = "libvpx-vp9", pixel_format = "yuv420p", sound_codec = "libopus", sample_rates = OPUS_SAMPLE_RATES, max_channels = 8, min_sound_bits_per_second = 8000, max_sound_bits_per_second = 512000, subtitle_codec = "webvtt", extra_arguments = {},
		format = { name = "VP9 in WebM", file_extension = "webm", has_images = true, has_opacity = false, max_sound_tracks = 32, has_subtitles = true, has_chapters = true, has_cover = false, supports_lossless = false, supports_lossy = true, bits_per_channel = 8, bits_per_sample = 0 } },
	{ muxer = "wav", image_codec = nil, pixel_format = "", sound_codec = "pcm_f32le", sample_rates = nil, max_channels = 8, min_sound_bits_per_second = 0, max_sound_bits_per_second = 0, subtitle_codec = nil, extra_arguments = {},
		format = { name = "WAV", file_extension = "wav", has_images = false, has_opacity = false, max_sound_tracks = 1, has_subtitles = false, has_chapters = false, has_cover = false, supports_lossless = true, supports_lossy = false, bits_per_channel = 0, bits_per_sample = 32 } },
	{ muxer = "mp3", image_codec = nil, pixel_format = "", sound_codec = "libmp3lame", sample_rates = MP3_SAMPLE_RATES, max_channels = 2, min_sound_bits_per_second = 32000, max_sound_bits_per_second = 320000, subtitle_codec = nil, extra_arguments = {},
		format = { name = "MP3", file_extension = "mp3", has_images = false, has_opacity = false, max_sound_tracks = 1, has_subtitles = false, has_chapters = true, has_cover = true, supports_lossless = false, supports_lossy = true, bits_per_channel = 0, bits_per_sample = 0 } },
	{ muxer = "ogg", image_codec = nil, pixel_format = "", sound_codec = "libopus", sample_rates = OPUS_SAMPLE_RATES, max_channels = 8, min_sound_bits_per_second = 8000, max_sound_bits_per_second = 512000, subtitle_codec = nil, extra_arguments = {},
		format = { name = "Opus", file_extension = "opus", has_images = false, has_opacity = false, max_sound_tracks = 1, has_subtitles = false, has_chapters = true, has_cover = false, supports_lossless = false, supports_lossy = true, bits_per_channel = 0, bits_per_sample = 0 } },
	-- The samples are 24-bit integers.
	{ muxer = "flac", image_codec = nil, pixel_format = "", sound_codec = "flac", sample_rates = nil, max_channels = 8, min_sound_bits_per_second = 0, max_sound_bits_per_second = 0, subtitle_codec = nil, extra_arguments = { "-sample_fmt", "s32", "-bits_per_raw_sample", "24" },
		format = { name = "FLAC", file_extension = "flac", has_images = false, has_opacity = false, max_sound_tracks = 1, has_subtitles = false, has_chapters = false, has_cover = true, supports_lossless = true, supports_lossy = false, bits_per_channel = 0, bits_per_sample = 24 } },
	{ muxer = "webp", image_codec = "libwebp_anim", pixel_format = "bgra", sound_codec = "", sample_rates = nil, max_channels = 0, min_sound_bits_per_second = 0, max_sound_bits_per_second = 0, subtitle_codec = nil, extra_arguments = { "-loop", "0" },
		format = { name = "WebP that moves", file_extension = "webp", has_images = true, has_opacity = true, max_sound_tracks = 0, has_subtitles = false, has_chapters = false, has_cover = false, supports_lossless = true, supports_lossy = true, bits_per_channel = 8, bits_per_sample = 0 } },
	-- Pixels can be fully transparent, but not translucent.
	{ muxer = "gif", image_codec = "gif", pixel_format = "bgra", sound_codec = "", sample_rates = nil, max_channels = 0, min_sound_bits_per_second = 0, max_sound_bits_per_second = 0, subtitle_codec = nil, extra_arguments = { "-loop", "0" },
		format = { name = "GIF that moves", file_extension = "gif", has_images = true, has_opacity = false, max_sound_tracks = 0, has_subtitles = false, has_chapters = false, has_cover = false, supports_lossless = false, supports_lossy = true, bits_per_channel = 8, bits_per_sample = 0 } },
} --: is(ENCODERS, List(FfmpegEncoder))
-- For each encoder, the number of quality levels, where 0 is the best. For x264 and VP9, the level is the CRF; for WebP, 100 minus the
-- quality; for GIF, each level has 3 colors fewer.
local QUALITY_LEVEL_COUNTS = { libx264 = 52, ["libvpx-vp9"] = 64, libwebp_anim = 101, gif = 85 } --: is(QUALITY_LEVEL_COUNTS, Map(String, Number))
-- Codecs that encode RGB, and whose quality is a single number that doesn't depend on the size.
local RGB_IMAGE_CODECS = { libwebp_anim = true, gif = true } --: is(RGB_IMAGE_CODECS, Set(String))

-- Escapes text for FFmpeg's metadata format.
local function escape(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[=;#\\\n]", "\\%0"))
end
local function serialize_ffmetadata(video)
	--: is(video, videos.VideoComposition)
	--: returns(String)
	local lines = { ";FFMETADATA1" } --: is(lines, List(String))
	for i, chapter in ipairs(video.chapters) do
		local next_chapter = video.chapters[i + 1]
		-- FFmpeg's parser treats the line break after an escaped backslash as escaped.
		local title = chapter.title:gsub("\\+$", "")
		lines[#lines + 1] = ("[CHAPTER]\nTIMEBASE=1/1000\nSTART=%d\nEND=%d\ntitle=%s"):format(floor(chapter.start_seconds * 1000 + 0.5), floor((next_chapter and next_chapter.start_seconds or video.duration_seconds) * 1000 + 0.5), escape(title))
	end
	return table.concat(lines, "\n") .. "\n"
end
-- Returns the tags that the file really has, with lower-case names.
local function parse_ffmetadata(text)
	--: is(text, String)
	--: returns(videos.MetadataTags)
	local metadata_tags, global_section = {}, text:match("^(.-)\n%[") or text
	--: is(metadata_tags, videos.MetadataTags)
	-- Encodes escaped characters so that an escaped line break isn't taken for the end of a line.
	local protected_text = global_section:gsub("\\(.)", function(character) return ("\1%d\2"):format(character:byte() or 0) end)
	for name, value in protected_text:gmatch("([^\n=]+)=([^\n]*)") do
		local function unescape(protected)
			--: is(protected, String)
			--: returns(String)
			return (protected:gsub("\1(%d+)\2", function(code) return string.char(tonumber(code) or 32) end))
		end
		metadata_tags[unescape(name):lower()] = unescape(value)
	end
	return metadata_tags
end

return function(options)
	--: is(options, FfmpegSaverOptions)
	--: returns(saving.VideoSaver)
	local tool_sandbox, memory = options.tool_sandbox, options.memory
	local event_loop, formats = tool_sandbox.event_loop, {}
	--: is(formats, List(saving.VideoFormat))
	for i, encoder in ipairs(ENCODERS) do formats[i] = encoder.format end

	local function find_error(video_to_save, encoder, samples_per_second)
		--: is(video_to_save, saving.VideoToSave)
		--: is(encoder, Optional(FfmpegEncoder))
		--: is(samples_per_second, Number)
		--: returns(Optional(String))
		local video, error_message = video_to_save.video, saving.find_saving_error(video_to_save, formats)
		if error_message or not encoder then return error_message or "FFmpeg doesn't write this here" end
		if #video.sound_tracks > 0 then
			local sample_rates, is_supported = encoder.sample_rates, samples_per_second % 1 == 0
			if sample_rates then
				is_supported = false
				for _, supported_rate in ipairs(sample_rates) do if supported_rate == samples_per_second then is_supported = true end end
			end
			if not is_supported then return ("%s can't have %g samples per second"):format(encoder.format.name, samples_per_second) end
			for i = 1, min(#video.sound_tracks, encoder.format.max_sound_tracks) do
				local sound_track = video.sound_tracks[i]
				if sound_track and (video_to_save.channels or sounds.get_channels(sound_track.sound)) > encoder.max_channels then return ("%s can't have more than %d channels"):format(encoder.format.name, encoder.max_channels) end
			end
		end
		local image = video.image
		if encoder.image_codec == "gif" and (video_to_save.frames_per_second or video.frames_per_second or 0) > 50 then return "programs show GIFs with more than 50 pictures a second slower than they should" end
		if image and encoder.image_codec and not images.get_initial_bounds(image) then return "the picture has no edges" end
		return nil
	end

	local function save(video_to_save, callback)
		--: is(video_to_save, saving.VideoToSave)
		--: is(callback, results.ResultCallback(results.WithDataLosses(files.File)))
		--: returns(results.Operation)
		local video, found_encoder, samples_per_second = video_to_save.video, nil, video_to_save.samples_per_second or 48000
		--: is(found_encoder, Optional(FfmpegEncoder))
		for _, candidate in ipairs(ENCODERS) do if candidate.format.name == video_to_save.format.name then found_encoder = candidate end end
		local error_message = find_error(video_to_save, found_encoder, samples_per_second)
		if error_message or not found_encoder then return results.deliver_later(event_loop, callback, results.failed(error_message or "")) end
		local encoder = found_encoder
		local format, quality, losses, operation_sequence = encoder.format, video_to_save.quality, saving.list_video_losses(video_to_save), results.create_operation_sequence_with_progress()
		local is_rounded = false
		local is_lossless = quality.discriminator == "lossless" or quality.discriminator == "min similarity" and not format.supports_lossy
		local composition = encoder.image_codec and video.image or nil
		local sound_track_count = min(#video.sound_tracks, format.max_sound_tracks)
		if encoder.muxer == "mp4" then
			local is_titled = false
			for _, sound_track in ipairs(video.sound_tracks) do if sound_track.title then is_titled = true end end
			for _, subtitle_track in ipairs(video.subtitle_tracks) do if subtitle_track.title then is_titled = true end end
			if is_titled then losses[#losses + 1] = { lost_item_description = "the titles of its sounds and subtitles", reason = "FFmpeg doesn't write them into MP4" } end
		end
		if format.has_chapters then
			for _, chapter in ipairs(video.chapters) do if chapter.title:sub(-1) == "\\" then losses[#losses + 1] = { lost_item_description = "the \\ at the end of the chapter " .. chapter.title, reason = "FFmpeg can't read that" } end end
		end
		local frames_per_second = video_to_save.frames_per_second or video.frames_per_second or 1
		if encoder.image_codec == "gif" and 100 % frames_per_second ~= 0 then losses[#losses + 1] = { lost_item_description = "when exactly each picture is seen", reason = "GIF counts hundredths of a second" } end
		local frame_count = max(1, ceil(video.duration_seconds * frames_per_second - 1e-6))

		operation_sequence.set_current_operation(media_tool_sandbox.run_in_temporary_folder(media_tool_sandbox.extend_time_limit(tool_sandbox, video.duration_seconds * MAX_SECONDS_PER_VIDEO_SECOND), {}, function(session)
			--: is(session, media_tool_sandbox.ToolSession(files.File))
			local sound_file_names, subtitle_file_names, cover_file_name, metadata_file_name = {}, {}, nil, session.create_file_name("txt")
			--: is(sound_file_names, List(String))
			--: is(subtitle_file_names, List(String))
			--: is(cover_file_name, Optional(String))

			local function finish(file_name)
				--: is(file_name, String)
				--: returns()
				-- Reads the tags of the finished file to find out which ones are lost.
				session.run_tool(command.call({ command.hide_banner(), command.loglevel("error"), command.i(file_name), command.raw("-map_metadata"), command.raw(encoder.muxer == "ogg" and "0:s:0" or "0"), command.f("ffmetadata"), command.raw("pipe:1") }), nil, function(output)
					local saved_tags = parse_ffmetadata(output)
					for tag_name, value in pairs(video.metadata_tags) do if saved_tags[tag_name:lower()] ~= value then losses[#losses + 1] = { lost_item_description = tag_name, reason = "it can't be written into " .. format.name .. (saved_tags[tag_name:lower()] and " as it is" or "") } end end
					session.find_file(file_name, function(file)
						session.operation_sequence.set_current_operation(file_destinations.copy_file(file, video_to_save.destination, session.finish))
					end)
				end)
			end

			-- quality_level: see QUALITY_LEVEL_COUNTS. filters: applied to the images first, or "".
			local function create_image_arguments(bits_per_second, quality_level, filters)
				--: is(bits_per_second, Optional(Number))
				--: is(quality_level, Optional(Number))
				--: is(filters, String)
				--: returns(List(String))
				local image_arguments = {} --: is(image_arguments, List(String))
				local function add_arguments(...)
					--: is(..., String)
					--: returns()
					for _, argument in ipairs({ ... }) do image_arguments[#image_arguments + 1] = argument end
				end
				if encoder.image_codec == "gif" then
					local colors = ("split[a][b];[a]palettegen=max_colors=%d:reserve_transparent=0[c];[b][c]paletteuse"):format(256 - 3 * (quality_level or 0))
					add_arguments("-filter:v:0", filters == "" and colors or filters .. "," .. colors)
					return image_arguments
				end
				if filters ~= "" then add_arguments("-filter:v:0", filters) end
				if encoder.image_codec == "libwebp_anim" then
					add_arguments("-quality:v:0", ("%d"):format(100 - (quality_level or 0)), "-pix_fmt:v:0", "yuva420p")
					return image_arguments
				end
				add_arguments("-g", ("%d"):format(max(1, floor(KEY_FRAME_INTERVAL_SECONDS * frames_per_second + 0.5))))
				if bits_per_second then add_arguments("-b:v:0", ("%d"):format(bits_per_second)) end
				if quality_level then
					add_arguments("-crf:v:0", ("%d"):format(quality_level))
					-- Without this, VP9 limits the bitrate, and the quality level is only an upper bound.
					if encoder.image_codec == "libvpx-vp9" then add_arguments("-b:v:0", "0") end
				end
				if encoder.image_codec == "libvpx-vp9" then add_arguments("-row-mt", "1", "-cpu-used", "2") end
				return image_arguments
			end
			local lossless_arguments = { "-pix_fmt:v:0", encoder.pixel_format } --: is(lossless_arguments, List(String))
			if encoder.image_codec == "libwebp_anim" then for _, argument in ipairs({ "-lossless:v:0", "1", "-quality:v:0", "100" }) do lossless_arguments[#lossless_arguments + 1] = argument end end

			-- Creates the command that writes everything into one file. image_input_arguments: nil without images.
			-- image_encoding_arguments: from create_image_arguments, or nil for lossless. sound_bits_per_second: nil for the default.
			local function create_tool_call(image_input_arguments, image_encoding_arguments, sound_bits_per_second, encoding_pass, output_name)
				--: is(image_input_arguments, Optional(Arguments))
				--: is(image_encoding_arguments, Optional(List(String)))
				--: is(sound_bits_per_second, Optional(Number))
				--: is(encoding_pass, Optional(EncodingPass))
				--: is(output_name, String)
				--: returns(argument_list.Call)
				local input_arguments, output_arguments, input_count = { command.hide_banner(), command.loglevel("error") }, {}, 0
				--: is(input_arguments, Arguments)
				--: is(output_arguments, Arguments)
				local function add_arguments(...)
					--: is(..., String)
					--: returns()
					for _, argument in ipairs({ ... }) do input_arguments[#input_arguments + 1] = command.raw(argument) end
				end
				local function add_output_arguments(...)
					--: is(..., String)
					--: returns()
					for _, argument in ipairs({ ... }) do output_arguments[#output_arguments + 1] = command.raw(argument) end
				end
				if image_input_arguments then
					for _, argument in ipairs(image_input_arguments) do input_arguments[#input_arguments + 1] = argument end
					input_count = 1
					add_output_arguments("-map", "0:v:0", "-c:v:0", encoder.image_codec or "")
					for _, argument in ipairs(image_encoding_arguments or lossless_arguments) do add_output_arguments(argument) end
					add_output_arguments("-threads", "4")
					if encoding_pass then add_output_arguments("-pass", ("%d"):format(encoding_pass.pass_number), "-passlogfile", encoding_pass.log_file_name) end
				end
				if encoding_pass and encoding_pass.pass_number == 1 then
					for _, argument in ipairs(output_arguments) do input_arguments[#input_arguments + 1] = argument end
					add_arguments("-f", "null", "-")
					return command.call(input_arguments)
				end
				for i, sound_file_name in ipairs(sound_file_names) do
					local sound_track = video.sound_tracks[i]
					if sound_track then
						local channels = video_to_save.channels or sounds.get_channels(sound_track.sound)
						add_arguments("-f", "f32le", "-ar", ("%d"):format(samples_per_second), "-ch_layout", ("%dc"):format(channels), "-i", sound_file_name)
						add_output_arguments("-map", ("%d:a:0"):format(input_count), ("-c:a:%d"):format(i - 1), encoder.sound_codec, ("-metadata:s:a:%d"):format(i - 1), "language=" .. (sound_track.language or "und"), ("-metadata:s:a:%d"):format(i - 1), "title=" .. (sound_track.title or ""))
						if sound_bits_per_second then add_output_arguments(("-b:a:%d"):format(i - 1), ("%d"):format(sound_bits_per_second)) end
						input_count = input_count + 1
					end
				end
				for i, subtitle_file_name in ipairs(subtitle_file_names) do
					local subtitle_track = video.subtitle_tracks[i]
					if subtitle_track then
						add_arguments("-f", "srt", "-i", subtitle_file_name)
						add_output_arguments("-map", ("%d:s:0"):format(input_count), ("-c:s:%d"):format(i - 1), encoder.subtitle_codec or "", ("-metadata:s:s:%d"):format(i - 1), "language=" .. (subtitle_track.language or "und"), ("-metadata:s:s:%d"):format(i - 1), "title=" .. (subtitle_track.title or ""))
						input_count = input_count + 1
					end
				end
				if cover_file_name then
					local stream_number = image_input_arguments and 1 or 0
					add_arguments("-i", cover_file_name)
					add_output_arguments("-map", ("%d:v:0"):format(input_count), ("-c:v:%d"):format(stream_number), "copy", ("-disposition:v:%d"):format(stream_number), "attached_pic")
					input_count = input_count + 1
				end
				add_arguments("-f", "ffmetadata", "-i", metadata_file_name)
				for tag_name, value in pairs(video.metadata_tags) do add_output_arguments("-metadata", tag_name .. "=" .. value) end
				add_output_arguments("-map_metadata", ("%d"):format(input_count), "-map_chapters", format.has_chapters and ("%d"):format(input_count) or "-1")
				for _, argument in ipairs(output_arguments) do input_arguments[#input_arguments + 1] = argument end
				for _, extra_argument in ipairs(encoder.extra_arguments) do add_arguments(extra_argument) end
				add_arguments("-fflags", "+bitexact", "-f", encoder.muxer, output_name)
				return command.call(input_arguments)
			end

			local function limit_sound_bitrate(bits_per_second)
				--: is(bits_per_second, Number)
				--: returns(Number)
				return floor(max(encoder.min_sound_bits_per_second, min(encoder.max_sound_bits_per_second, bits_per_second)))
			end

			local function encode_at_bitrate(master_file_name)
				--: is(master_file_name, Optional(String))
				--: returns()
				local image_input_arguments = nil --: is(image_input_arguments, Optional(Arguments))
				if master_file_name then image_input_arguments = { command.i(master_file_name) } end
				local image_bits_per_second, sound_bits_per_second, attempt_count = 0, 0, 0
				if quality.discriminator == "bitrate" then image_bits_per_second, sound_bits_per_second = floor(quality.image_bits_per_second), limit_sound_bitrate(quality.sound_bits_per_second)
				elseif quality.discriminator == "max size" then
					local total_bits_per_second = quality.max_bytes * 8 / video.duration_seconds * TARGET_SHARE
					sound_bits_per_second = limit_sound_bitrate(image_input_arguments and min(DEFAULT_SOUND_BITS_PER_SECOND, total_bits_per_second * MAX_SOUND_SHARE / max(1, sound_track_count)) or total_bits_per_second / max(1, sound_track_count))
					image_bits_per_second = floor(total_bits_per_second - sound_bits_per_second * sound_track_count)
				else return session.finish(results.failed(format.name .. " can't be exact")) end
				local function encode_once()
					--: returns()
					attempt_count = attempt_count + 1
					if image_input_arguments and image_bits_per_second < MIN_IMAGE_BITS_PER_SECOND then return session.finish(results.failed("it can't be made as small as this")) end
					local output_name = session.create_file_name(format.file_extension)
					local function check_size()
						--: returns()
						if quality.discriminator ~= "max size" then return finish(output_name) end
						local max_bytes = quality.max_bytes
						session.find_file(output_name, function(file)
							local size_bytes = file.size_bytes or 0
							if size_bytes <= max_bytes then return finish(output_name) end
							-- Subtracts the excess from the bitrate of the images, or of the sound if there are no images, and a little
							-- more with each attempt.
							local excess_bits_per_second = (size_bytes - max_bytes) * 8 / video.duration_seconds + max_bytes * 8 / video.duration_seconds * 0.01 * attempt_count
							if attempt_count >= MAX_ATTEMPTS or not image_input_arguments and sound_bits_per_second <= encoder.min_sound_bits_per_second then return session.finish(results.failed("it can't be made as small as this")) end
							if image_input_arguments then image_bits_per_second = floor(image_bits_per_second - excess_bits_per_second) else sound_bits_per_second = limit_sound_bitrate(sound_bits_per_second - excess_bits_per_second) end
							encode_once()
						end)
					end
					if not image_input_arguments then return session.run_tool(create_tool_call(nil, nil, sound_bits_per_second, nil, output_name), nil, check_size) end
					local log_file_name, image_encoding_arguments = session.create_file_name("log"), create_image_arguments(image_bits_per_second, nil, "")
					session.run_tool(create_tool_call(image_input_arguments, image_encoding_arguments, sound_bits_per_second, { pass_number = 1, log_file_name = log_file_name }, output_name), nil, function()
						session.run_tool(create_tool_call(image_input_arguments, image_encoding_arguments, sound_bits_per_second, { pass_number = 2, log_file_name = log_file_name }, output_name), nil, check_size)
					end)
				end
				encode_once()
			end

			-- Encodes with the best quality level of one of the RGB_IMAGE_CODECS whose file has at most max_bytes.
			local function encode_rgb_within(master_file_name, max_bytes)
				--: is(master_file_name, String)
				--: is(max_bytes, Number)
				--: returns()
				local fitting_file_name = nil --: is(fitting_file_name, Optional(String))
				-- best_level: the best one that can still fit. fitting_level: one that fits, or the number of levels if none is known.
				local function search(best_level, fitting_level)
					--: is(best_level, Number)
					--: is(fitting_level, Number)
					--: returns()
					if fitting_level - best_level <= 1 then
						local found_file_name = fitting_file_name
						if not found_file_name then return session.finish(results.failed("it can't be made as small as this")) end
						return finish(found_file_name)
					end
					local quality_level, output_name = floor((best_level + fitting_level) / 2), session.create_file_name(format.file_extension)
					session.run_tool(create_tool_call({ command.i(master_file_name) }, create_image_arguments(nil, quality_level, ""), nil, nil, output_name), nil, function()
						session.find_file(output_name, function(file)
							if (file.size_bytes or math.huge) > max_bytes then return search(quality_level, fitting_level) end
							fitting_file_name = output_name
							search(best_level, quality_level)
						end)
					end)
				end
				search(-1, QUALITY_LEVEL_COUNTS[encoder.image_codec or ""] or 0)
			end

			-- Encodes the smallest video whose compared frames have at least this similarity to the rendered ones.
			local function encode_with_min_similarity(master_file_name, min_similarity, width_px, height_px, compared_frames)
				--: is(master_file_name, String)
				--: is(min_similarity, Number)
				--: is(width_px, Number)
				--: is(height_px, Number)
				--: is(compared_frames, List(ComparedFrame))
				--: returns()
				local image_bytes, sound_bits_per_second = width_px * height_px * 8, limit_sound_bitrate(DEFAULT_SOUND_BITS_PER_SECOND)
				-- is_whole_video: whether the file has the whole video, not only the samples.
				local function check_similarity(file_name, is_whole_video, on_success)
					--: is(file_name, String)
					--: is(is_whole_video, Boolean)
					--: is(on_success, Function({ Boolean }, {}))
					--: returns()
					local frame_conditions, raw_file_name = {}, session.create_file_name("raw")
					--: is(frame_conditions, List(String))
					for i, compared_frame in ipairs(compared_frames) do frame_conditions[i] = ("eq(n,%d)"):format(is_whole_video and compared_frame.frame_number or compared_frame.sample_frame_number) end
					session.run_tool(command.call({ command.hide_banner(), command.loglevel("error"), command.i(file_name), command.raw("-map"), command.raw("0:v:0"),
						-- An encoder can merge several identical frames into a long one.
						command.vf(("fps=%.9g:start_time=0:round=near,select='%s',scale=%sflags=bicubic+accurate_rnd+full_chroma_int,format=%s,crop=%d:%d:0:0:exact=1"):format(frames_per_second, table.concat(frame_conditions, "+"),
							RGB_IMAGE_CODECS[encoder.image_codec or ""] and "" or "in_color_matrix=bt709:in_range=tv:", format.has_opacity and "gbrap16le" or "gbrp16le", width_px, height_px)),
						command.raw("-fps_mode"), command.raw("passthrough"), command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.raw(raw_file_name) }), nil, function()
						session.find_file(raw_file_name, function(file)
							local function compare_next(i)
								--: is(i, Number)
								--: returns()
								local compared_frame = compared_frames[i]
								if not compared_frame then return on_success(true) end
								session.operation_sequence.set_current_operation(file.read_part({ from_byte = (i - 1) * image_bytes, count_bytes = image_bytes }, function(saved_result)
									if saved_result.discriminator ~= "done" then return session.finish(saved_result) end
									session.find_file(compared_frame.file_name, function(rendered_file) session.operation_sequence.set_current_operation(rendered_file.read(function(rendered_result)
										if rendered_result.discriminator ~= "done" then return session.finish(rendered_result) end
										local bounds = { left_px = 0, top_px = 0, width_px = width_px, height_px = height_px } --: is(bounds, pixel_buffer.ImageBounds)
										local rendered_image, saved_image = pixel_buffer.image_from_rgba16_bytes(memory, bounds, rendered_result.value), pixel_buffer.image_from_rgba16_bytes(memory, bounds, saved_result.value)
										if not rendered_image or not saved_image then return session.finish(results.failed("FFmpeg saved another film")) end
										session.operation_sequence.set_current_operation(options.image_analyzer.measure_similarity({ first_image = rendered_image, second_image = saved_image }, function(similarity_result)
											if similarity_result.discriminator ~= "done" then return session.finish(similarity_result) end
											if similarity_result.value < min_similarity then return on_success(false) end
											compare_next(i + 1)
										end))
									end)) end)
								end))
							end
							compare_next(1)
						end)
					end)
				end

				local function encode_whole_video(quality_level)
					--: is(quality_level, Number)
					--: returns()
					local output_name = session.create_file_name(format.file_extension)
					session.run_tool(create_tool_call({ command.i(master_file_name) }, create_image_arguments(nil, quality_level, ""), sound_bits_per_second, nil, output_name), nil, function()
						check_similarity(output_name, true, function(is_enough)
							if is_enough then return finish(output_name) end
							if quality_level == 0 then return session.finish(results.failed(format.name .. " can't be as alike as this")) end
							encode_whole_video(max(0, quality_level - QUALITY_STEP))
						end)
					end)
				end
				local sample_conditions = {} --: is(sample_conditions, List(String))
				for i, compared_frame in ipairs(compared_frames) do sample_conditions[i] = ("between(n,%d,%d)"):format(compared_frame.first_sample_frame, compared_frame.last_sample_frame) end
				-- sufficient_level: one that is similar enough. insufficient_level: one that isn't.
				local function search(sufficient_level, insufficient_level)
					--: is(sufficient_level, Number)
					--: is(insufficient_level, Number)
					--: returns()
					if insufficient_level - sufficient_level <= 1 then return encode_whole_video(sufficient_level) end
					local quality_level, output_name = floor((sufficient_level + insufficient_level) / 2), session.create_file_name(format.file_extension)
					local call_arguments = { command.hide_banner(), command.loglevel("error"), command.i(master_file_name), command.raw("-r"), command.raw(("%.9g"):format(frames_per_second)),
						command.c(encoder.image_codec or "", "v") } --: is(call_arguments, Arguments)
					for _, argument in ipairs(create_image_arguments(nil, quality_level, ("select='%s',setpts=N/(%.9g*TB)"):format(table.concat(sample_conditions, "+"), frames_per_second))) do call_arguments[#call_arguments + 1] = command.raw(argument) end
					for _, argument in ipairs({ command.raw("-threads"), command.raw("4"), command.f(encoder.muxer), command.raw(output_name) }) do call_arguments[#call_arguments + 1] = argument end
					session.run_tool(command.call(call_arguments), nil, function()
						check_similarity(output_name, false, function(is_enough) if is_enough then search(quality_level, insufficient_level) else search(sufficient_level, quality_level) end end)
					end)
				end
				search(0, QUALITY_LEVEL_COUNTS[encoder.image_codec or ""] or 0)
			end

			local function render_all(rendered_composition)
				--: is(rendered_composition, images.ImageComposition)
				--: returns()
				local image_source = rendering.create_image_source({ event_loop = event_loop, memory = memory, renderer = options.renderer }, rendered_composition, 1, video.duration_seconds)
				if not image_source then return session.finish(results.failed("the picture has no edges")) end
				local frame_number, is_transparent, width_px, height_px = 0, false, image_source.width_px, image_source.height_px
				if width_px < 1 or height_px < 1 then return session.finish(results.failed("the picture is empty")) end
				local has_8_bits, needs_16_bits = format.bits_per_channel <= 8 and RGB_IMAGE_CODECS[encoder.image_codec or ""] ~= nil, false
				local image_input_arguments = { command.f("rawvideo"), command.pix_fmt(has_8_bits and "rgba" or "rgba64le", nil), command.s(("%dx%d"):format(width_px, height_px), nil), command.raw("-framerate"), command.raw(("%.9g"):format(frames_per_second)), command.i("pipe:0") } --: is(image_input_arguments, Arguments)
				local tool_call, output_name = nil, ""
				--: is(tool_call, Optional(argument_list.Call))
				-- The compared frames by their frame numbers.
				local compared_frames, compared_frames_by_number, frames_around = {}, {}, floor(frames_per_second * SAMPLE_SECONDS / 2)
				--: is(compared_frames, List(ComparedFrame))
				--: is(compared_frames_by_number, Map(Number, ComparedFrame))
				local is_comparing = quality.discriminator == "min similarity" and not is_lossless
				if is_comparing then
					local sample_frame_count, compared_count = 0, min(MAX_COMPARED_FRAMES, frame_count)
					for i = 1, compared_count do
						local frame_index, previous_compared = floor((i - 0.5) * frame_count / compared_count), compared_frames[i - 1]
						local first_frame, last_frame = max(previous_compared and previous_compared.last_sample_frame + 1 or 0, frame_index - frames_around), min(frame_count - 1, frame_index + frames_around)
						local compared_frame = { frame_number = frame_index, file_name = session.create_file_name("raw"), first_sample_frame = first_frame, last_sample_frame = last_frame, sample_frame_number = sample_frame_count + frame_index - first_frame } --: is(compared_frame, ComparedFrame)
						sample_frame_count = sample_frame_count + last_frame - first_frame + 1
						compared_frames[i], compared_frames_by_number[frame_index] = compared_frame, compared_frame
					end
				end
				if is_lossless then
					output_name = session.create_file_name(format.file_extension)
					tool_call = create_tool_call(image_input_arguments, nil, nil, nil, output_name)
				else
					output_name = session.create_file_name("mkv")
					-- Pairs of pixels share their color in this format, so the size has to be even.
					local even_width_px, even_height_px = width_px + width_px % 2, height_px + height_px % 2
					if encoder.image_codec == "libx264" and (even_width_px > width_px or even_height_px > height_px) then losses[#losses + 1] = { lost_item_description = ("its size: it has %d x %d pixels now, the last of them black"):format(even_width_px, even_height_px), reason = format.name .. " only has even sizes" }
					else even_width_px, even_height_px = width_px, height_px end
					local call_arguments = { command.hide_banner(), command.loglevel("error") } --: is(call_arguments, Arguments)
					for _, argument in ipairs(image_input_arguments) do call_arguments[#call_arguments + 1] = argument end
					local conversion_filters = has_8_bits and "format=bgra" or ("format=gbrp16le,pad=%d:%d,scale=out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_int,format=%s,setparams=range=tv:color_primaries=bt709:color_trc=iec61966-2-1:colorspace=bt709"):format(even_width_px, even_height_px, encoder.pixel_format)
					for _, argument in ipairs({ command.vf(conversion_filters), command.c("ffv1", "v"), command.f("matroska"), command.raw(output_name) }) do call_arguments[#call_arguments + 1] = argument end
					tool_call = command.call(call_arguments)
				end
				if not tool_call then return end
				session.run_tool_with_streamed_input(tool_call, function(provide_chunk)
					if frame_number >= frame_count then return provide_chunk(nil) end
					session.operation_sequence.set_current_operation(image_source.read_image(min((frame_number + 0.5) / frames_per_second, video.duration_seconds), function(result)
						if result.discriminator ~= "done" then return session.finish(result) end
						local image = result.value
						if not format.has_opacity then
							local image_on_black = pixel_buffer.composite_on_black(memory, image)
							if image_on_black ~= image then is_transparent, image = true, image_on_black end
						end
						if has_8_bits and is_lossless and not needs_16_bits then
							for i = 0, width_px * height_px * 4 - 1 do if image.rgba_values:get(i) % 257 ~= 0 then needs_16_bits = true end end
						end
						local content, compared_frame = has_8_bits and pixel_buffer.rgba8_bytes_from_image(memory, image) or pixel_buffer.rgba16_bytes_from_image(image), compared_frames_by_number[frame_number]
						frame_number = frame_number + 1
						operation_sequence.report_progress({ completed_count = frame_number, total_count = frame_count, unit = "pictures" })
						if compared_frame then return session.add_file(compared_frame.file_name, pixel_buffer.rgba16_bytes_from_image(image), function() provide_chunk(content) end) end
						provide_chunk(content)
					end))
				end, function()
					if is_transparent then losses[#losses + 1] = { lost_item_description = "what could be seen through its pictures", reason = format.name .. " has no opacity here. There's black behind them now" } end
					if needs_16_bits then losses[#losses + 1] = { lost_item_description = "steps of its colors that are finer than 8 bits", reason = format.name .. " has no more" } end
					if is_lossless then finish(output_name)
					elseif RGB_IMAGE_CODECS[encoder.image_codec or ""] and quality.discriminator == "max size" then encode_rgb_within(output_name, quality.max_bytes)
					elseif RGB_IMAGE_CODECS[encoder.image_codec or ""] and quality.discriminator == "bitrate" then encode_rgb_within(output_name, quality.image_bits_per_second * video.duration_seconds / 8)
					elseif quality.discriminator == "min similarity" then encode_with_min_similarity(output_name, quality.min_similarity, width_px, height_px, compared_frames) else encode_at_bitrate(output_name) end
				end)
			end

			local function encode()
				--: returns()
				if composition then return render_all(composition) end
				if not is_lossless then return encode_at_bitrate(nil) end
				local output_name = session.create_file_name(format.file_extension)
				session.run_tool(create_tool_call(nil, nil, nil, nil, output_name), nil, function() finish(output_name) end)
			end

			local function add_metadata()
				--: returns()
				session.add_file(metadata_file_name, serialize_ffmetadata(video), encode)
			end

			local function add_cover()
				--: returns()
				local cover_image = video.cover_image
				if not cover_image or not format.has_cover then return add_metadata() end
				local image_source = rendering.create_image_source({ event_loop = event_loop, memory = memory, renderer = options.renderer }, cover_image, 1, nil)
				if not image_source then return session.finish(results.failed("the cover has no edges")) end
				session.operation_sequence.set_current_operation(image_source.read_image(0, function(result)
					if result.discriminator ~= "done" then return session.finish(result) end
					local file_name = session.create_file_name("png")
					session.run_tool(command.call({ command.hide_banner(), command.loglevel("error"), command.f("rawvideo"), command.pix_fmt("rgba", nil), command.s(("%dx%d"):format(image_source.width_px, image_source.height_px), nil), command.i("pipe:0"), command.c("png", "v"), command.f("image2"), command.raw("-update"), command.raw("1"),
						command.raw(file_name) }), pixel_buffer.rgba8_bytes_from_image(memory, result.value), function()
						cover_file_name = file_name
						add_metadata()
					end)
				end))
			end

			local function add_subtitles()
				--: returns()
				local subtitle_track = video.subtitle_tracks[#subtitle_file_names + 1]
				if not subtitle_track or not format.has_subtitles then return add_cover() end
				session.operation_sequence.set_current_operation(videos.read_subtitle_lines(event_loop, subtitle_track.subtitles, 0, video.duration_seconds, function(lines_result)
					if lines_result.discriminator ~= "done" then return session.finish(lines_result) end
					local file_name, limited_lines = session.create_file_name("srt"), {}
					--: is(limited_lines, List(videos.SubtitleLine))
					-- A subtitle that ends after the video would extend the file.
					for i, line in ipairs(lines_result.value) do
						local next_line = lines_result.value[i + 1]
						local start_seconds = max(0, line.start_seconds)
						local end_seconds = min(video.duration_seconds, line.duration_seconds and line.start_seconds + line.duration_seconds or next_line and next_line.start_seconds or video.duration_seconds)
						limited_lines[#limited_lines + 1] = { start_seconds = start_seconds, duration_seconds = end_seconds - start_seconds, text = line.text }
					end
					session.add_file(file_name, srt.serialize_srt(limited_lines), function()
						subtitle_file_names[#subtitle_file_names + 1] = file_name
						add_subtitles()
					end)
				end))
			end

			local function add_sounds()
				--: returns()
				local sound_track = #sound_file_names < sound_track_count and video.sound_tracks[#sound_file_names + 1] or nil
				if not sound_track then return add_subtitles() end
				local channels, total_samples, next_sample, file_name = video_to_save.channels or sounds.get_channels(sound_track.sound), floor(video.duration_seconds * samples_per_second + 0.5), 0, session.create_file_name("raw")
				local finished_seconds = #sound_file_names * video.duration_seconds
				session.operation_sequence.set_current_operation(file_destinations.write_file(file_destinations.create_folder_destination({ folder = session.folder, name = file_name }), { size_bytes = total_samples * channels * 4 }, function(provide_chunk)
					if next_sample >= total_samples then return provide_chunk(nil, nil) end
					local sample_count = min(total_samples - next_sample, SECONDS_PER_CHUNK * samples_per_second)
					session.operation_sequence.set_current_operation(audio_mixing.mix_sound({ event_loop = event_loop, memory = memory, mixer = options.mixer }, { sound = sound_track.sound, samples_per_second = samples_per_second, channels = channels, first_sample = next_sample, sample_count = sample_count }, function(result)
						if result.discriminator ~= "done" then return provide_chunk(nil, result) end
						next_sample = next_sample + sample_count
						if format.bits_per_sample == 24 and not is_rounded then
							local values = result.value.interleaved_samples
							for i = 0, sample_count * channels - 1 do
								local value = values:get(i) * 2 ^ 23
								if value % 1 ~= 0 or value < -2 ^ 23 or value >= 2 ^ 23 then is_rounded = true end
							end
							if is_rounded then losses[#losses + 1] = { lost_item_description = "what is finer than 24 bits, or louder than 1", reason = format.name .. " only has that" } end
						end
						if not composition then operation_sequence.report_progress({ completed_count = finished_seconds + next_sample / samples_per_second, total_count = video.duration_seconds * sound_track_count, unit = "seconds" }) end
						provide_chunk(result.value.interleaved_samples:bytes():text(0, sample_count * channels * 4), nil)
					end))
				end, function(write_result)
					if write_result.discriminator ~= "done" then return session.finish(write_result) end
					sound_file_names[#sound_file_names + 1] = file_name
					add_sounds()
				end))
			end
			add_sounds()
		end, function(result)
			--: is(result, results.Result(files.File))
			if result.discriminator ~= "done" then return callback(result) end
			callback(results.success_with_data_losses(result.value, losses))
		end))
		return operation_sequence.operation
	end

	return { name = "FFmpeg", formats = formats, save_video = save }
end
