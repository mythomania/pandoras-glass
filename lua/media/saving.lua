-- Interfaces for saving images and videos, and for cutting files without encoding them again. docs/making.md
--
-- What the format can't store is reported as a data loss.
local videos = require("media.videos")
local files = require("files.file")
local pixel_buffer = require("media.pixel_buffer")
local results = require("results")

local M = {}

-- supports_lossless: only up to bits_per_channel. supports_lossy: whether files can be made smaller by losing quality.
--: ImageFormat = { name = String, file_extension = String, bits_per_channel = Number, has_opacity = Boolean, supports_lossless = Boolean, supports_lossy = Boolean }
-- Fails if the format doesn't support it.
--: LosslessQuality = { discriminator = "lossless" }
-- The best quality that isn't larger than max_bytes. Fails if that is impossible.
--: MaxSizeQuality = { discriminator = "max size", max_bytes = Number }
-- The smallest file with at least this similarity (media.media_analysis). For videos, only some frames are compared. Sound gets a bitrate
-- that is generally considered good.
--: MinSimilarityQuality = { discriminator = "min similarity", min_similarity = Number }
--: ImageQuality = OneOf(LosslessQuality, MaxSizeQuality, MinSimilarityQuality)
-- exif: as in open_media.OpenedImageComposition.
-- icc_profile: the profile that the file gets, sRGB if nil. The colors are converted to it, so they look the same as far as it contains
-- them.
--: ImageToSave = { image = pixel_buffer.RgbaImage, format = ImageFormat, quality = ImageQuality, metadata_tags = videos.MetadataTags, exif = Optional(results.Content(String)), icc_profile = Optional(results.Content(String)) }
-- save_image(image_to_save, callback): returns the content of the file. Fails if the format isn't one of `formats`.
local ImageSaver = {} --: is_interface(ImageSaver)
ImageSaver.name = {} --: is_interface_field(ImageSaver.name, String)
ImageSaver.formats = {} --: is_interface_field(ImageSaver.formats, List(ImageFormat))
function ImageSaver.save_image(image_to_save, on_image_saver_save_image_result)
	--: is(image_to_save, ImageToSave)
	--: is(on_image_saver_save_image_result, results.ResultCallback(results.WithDataLosses(results.Content(String))))
	--: returns(results.Operation)
end
-- Where a new file is written, for example { begin_writing = file.replace_in_chunks }, or one of media.file_destinations. The size is
-- passed if it is known.
local NewFileDestination = {} --: is_interface(NewFileDestination)
function NewFileDestination.begin_writing(expected_content_size, on_new_file_destination_begin_writing_result)
	--: is(expected_content_size, files.ExpectedContentSize)
	--: is(on_new_file_destination_begin_writing_result, results.ResultCallback(files.FileContentWriter))
	--: returns(results.Operation)
end

-- bits_per_channel, bits_per_sample: the precision of lossless files. 0 if the format doesn't store them as integers of a fixed size or
-- doesn't have them.
--: VideoFormat = { name = String, file_extension = String, has_images = Boolean, has_opacity = Boolean, max_sound_tracks = Number, has_subtitles = Boolean, has_chapters = Boolean, has_cover = Boolean, supports_lossless = Boolean, supports_lossy = Boolean, bits_per_channel = Number, bits_per_sample = Number }
-- The average bitrates of the images and of each sound track.
--: BitrateQuality = { discriminator = "bitrate", image_bits_per_second = Number, sound_bits_per_second = Number }
--: VideoQuality = OneOf(LosslessQuality, MaxSizeQuality, BitrateQuality, MinSimilarityQuality)
-- frames_per_second: that of the video if nil. Each frame shows the middle of its time.
-- samples_per_second: 48000 if nil. channels: those of each sound if nil.
--: VideoToSave = { video = videos.VideoComposition, destination = NewFileDestination, format = VideoFormat, quality = VideoQuality, frames_per_second = Optional(Number), samples_per_second = Optional(Number), channels = Optional(Number) }
-- save_video(video_to_save, callback): the progress is in frames, or in seconds if there is no image.
local VideoSaver = {} --: is_interface(VideoSaver)
VideoSaver.name = {} --: is_interface_field(VideoSaver.name, String)
VideoSaver.formats = {} --: is_interface_field(VideoSaver.formats, List(VideoFormat))
function VideoSaver.save_video(video_to_save, on_video_saver_save_video_result)
	--: is(video_to_save, VideoToSave)
	--: is(on_video_saver_save_video_result, results.ResultCallback(results.WithDataLosses(files.File)))
	--: returns(results.Operation)
end
--: VideoCut = { file = files.File, destination = NewFileDestination, start_seconds = Number, end_seconds = Number }
-- start_seconds, end_seconds: the actual times.
--: CutVideoFile = { file = files.File, start_seconds = Number, end_seconds = Number }
--: VideoFilesToJoin = { files = List(files.File), destination = NewFileDestination }
-- Doesn't encode anything again.
-- format_names: for display. The format is detected from the content.
-- cut(video_cut, callback): cuts are only possible at certain frames, so the result begins at or before start_seconds.
-- join(video_files_to_join, callback): fails if the files aren't encoded in the same way.
local VideoCutter = {} --: is_interface(VideoCutter)
VideoCutter.name = {} --: is_interface_field(VideoCutter.name, String)
VideoCutter.format_names = {} --: is_interface_field(VideoCutter.format_names, List(String))
function VideoCutter.cut(video_cut, on_video_cutter_cut_result)
	--: is(video_cut, VideoCut)
	--: is(on_video_cutter_cut_result, results.ResultCallback(results.WithDataLosses(CutVideoFile)))
	--: returns(results.Operation)
end
function VideoCutter.join(video_files_to_join, on_video_cutter_join_result)
	--: is(video_files_to_join, VideoFilesToJoin)
	--: is(on_video_cutter_join_result, results.ResultCallback(results.WithDataLosses(files.File)))
	--: returns(results.Operation)
end

-- Returns what the format can't store. supported_metadata: the names of the metadata tags that can be written, and "EXIF" and "ICC
-- profile". For implementations.
function M.list_image_losses(image_to_save, supported_metadata)
	--: is(image_to_save, ImageToSave)
	--: is(supported_metadata, Set(String))
	--: returns(List(results.DataLoss))
	local image = image_to_save.image
	local losses, pixel_count, values = {}, image.bounds.width_px * image.bounds.height_px, image.rgba_values
	--: is(losses, List(results.DataLoss))
	local is_transparent, needs_16_bits = false, false
	for i = 0, pixel_count - 1 do
		if values:get(i * 4 + 3) < 65535 then is_transparent = true end
		for channel = 0, 3 do if values:get(i * 4 + channel) % 257 ~= 0 then needs_16_bits = true end end
	end
	if is_transparent and not image_to_save.format.has_opacity then losses[#losses + 1] = { lost_item_description = "what could be seen through it", reason = image_to_save.format.name .. " has no opacity. There's black behind it now" } end
	if needs_16_bits and image_to_save.quality.discriminator == "lossless" and image_to_save.format.bits_per_channel < 16 then losses[#losses + 1] = { lost_item_description = "steps of its colors that are finer than " .. image_to_save.format.bits_per_channel .. " bits", reason = image_to_save.format.name .. " has no more" } end
	if image_to_save.exif and not supported_metadata["EXIF"] then losses[#losses + 1] = { lost_item_description = "its EXIF", reason = "it can't be written into " .. image_to_save.format.name .. " here" } end
	if image_to_save.icc_profile and not supported_metadata["ICC profile"] then losses[#losses + 1] = { lost_item_description = "its ICC profile", reason = "it can't be written into " .. image_to_save.format.name .. " here. The colors are what they were, as numbers of sRGB" } end
	for name in pairs(image_to_save.metadata_tags) do if not supported_metadata[name] then losses[#losses + 1] = { lost_item_description = name, reason = "it can't be written into " .. image_to_save.format.name } end end
	return losses
end

-- Returns what the format can't store, except the opacity, which is only known when the images are rendered. For implementations.
function M.list_video_losses(video_to_save)
	--: is(video_to_save, VideoToSave)
	--: returns(List(results.DataLoss))
	local losses, format, video = {}, video_to_save.format, video_to_save.video
	--: is(losses, List(results.DataLoss))
	local function add_loss(lost_item_description, reason)
		--: is(lost_item_description, String); is(reason, Optional(String))
		--: returns()
		losses[#losses + 1] = { lost_item_description = lost_item_description, reason = reason or format.name .. " can't have that" }
	end
	if video.image and not format.has_images then add_loss("the pictures") end
	if #video.sound_tracks > format.max_sound_tracks then add_loss(format.max_sound_tracks == 0 and "the sound" or "all sounds but the first", format.max_sound_tracks == 1 and format.name .. " has only one" or nil) end
	if #video.subtitle_tracks > 0 and not format.has_subtitles then add_loss("the subtitles") end
	if #video.chapters > 0 and not format.has_chapters then add_loss("the chapters") end
	if video.cover_image and not format.has_cover then add_loss("the cover") end
	return losses
end

-- Returns why the video can't be saved in this way, or nil. For implementations.
function M.find_saving_error(video_to_save, formats)
	--: is(video_to_save, VideoToSave)
	--: is(formats, List(VideoFormat))
	--: returns(Optional(String))
	local video = video_to_save.video
	local error_message, is_supported, format, quality = videos.find_video_error(video), false, video_to_save.format, video_to_save.quality
	if error_message then return error_message end
	for _, supported_format in ipairs(formats) do if supported_format.name == format.name then is_supported = true end end
	if not is_supported then return "this saver doesn't write " .. format.name end
	if quality.discriminator == "lossless" and not format.supports_lossless then return format.name .. " can't be exact" end
	if quality.discriminator == "bitrate" and not format.supports_lossy then return format.name .. " is always exact" end
	if quality.discriminator == "min similarity" and not (video.image and format.has_images) then return "how alike two sounds are can't be measured here" end
	if video.image and format.has_images and not (video_to_save.frames_per_second or video.frames_per_second) then return "its frame rate is missing" end
	if not (video.image and format.has_images) and #video.sound_tracks == 0 then return "there's nothing to save" end
	return nil
end

-- Finds the best encoder setting with a binary search from 1 to 100: the highest one within max_bytes, or the lowest one with enough
-- similarity. For implementations.
-- encode(quality_percent, callback): returns the content of the file. measure_similarity(content, callback)
function M.search_encoder_quality(quality, encode, measure_similarity, callback)
	--: is(quality, OneOf(MaxSizeQuality, MinSimilarityQuality))
	--: is(encode, Function({ Number, results.ResultCallback(String) }, { results.Operation }))
	--: is(measure_similarity, Function({ String, results.ResultCallback(Number) }, { results.Operation }))
	--: is(callback, results.ResultCallback(String))
	--: returns(results.Operation)
	local operation_sequence, low_percent, high_percent, best_content = results.create_operation_sequence(), 1, 100, nil
	--: is(best_content, Optional(String))
	local function try_next()
		--: returns()
		if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
		if low_percent > high_percent then
			return callback(best_content and results.success(best_content) or results.failed(quality.discriminator == "max size" and "it can't be made as small as this" or "this format can't be as alike as this"))
		end
		local quality_percent = math.floor((low_percent + high_percent) / 2)
		operation_sequence.set_current_operation(encode(quality_percent, function(encoding_result)
			if encoding_result.discriminator ~= "done" then return callback(encoding_result) end
			local content = encoding_result.value
			if quality.discriminator == "max size" then
				if #content <= quality.max_bytes then best_content, low_percent = content, quality_percent + 1 else high_percent = quality_percent - 1 end
				return try_next()
			end
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			local min_similarity = quality.min_similarity
			operation_sequence.set_current_operation(measure_similarity(content, function(similarity_result)
				if similarity_result.discriminator ~= "done" then return callback(similarity_result) end
				if similarity_result.value >= min_similarity then best_content, high_percent = content, quality_percent - 1 else low_percent = quality_percent + 1 end
				try_next()
			end))
		end))
	end
	try_next()
	return operation_sequence.operation
end

M.ImageSaver, M.NewFileDestination, M.VideoSaver, M.VideoCutter = ImageSaver, NewFileDestination, VideoSaver, VideoCutter
M.saving_interface_function_effects = {
	[ImageSaver.save_image] = { changes_nothing_observable = true },
}
--: is(M.saving_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
