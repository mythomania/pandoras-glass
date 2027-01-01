-- From lua/media/saving.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local saving = require("media.saving")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local formulas = require("media.formulas")
local formulas_observer = require("media.formulas_observer")
local images = require("media.images")
local images_observer = require("media.images_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")
local videos = require("media.videos")
local videos_observer = require("media.videos_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "FontContent.content", "ImageSaver.save_image", "ImageToSave.exif", "ImageToSave.icc_profile", "MetadataTags", "RgbaImage.rgba_values", "SoundSamples.interleaved_samples", "SubtitleLine.text", "SvgImage.content", "TextContains.text", "TextEquals.text", "TextImage.text", "TextProperty.text", "UnreadText.read")
--: ImageToSave = { image = pixel_buffer_observer.RgbaImage, format = saving.ImageFormat, quality = saving.ImageQuality, metadata_tags = videos_observer.MetadataTags, exif = Optional(call_observer.ObservedContent), icc_profile = Optional(call_observer.ObservedContent) }
--: VideoToSave = { video = videos_observer.VideoComposition, destination = saving.NewFileDestination, format = saving.VideoFormat, quality = saving.VideoQuality, frames_per_second = Optional(Number), samples_per_second = Optional(Number), channels = Optional(Number) }
--: ImageSaver_save_image = { does = "saving.ImageSaver.save_image", on = saving.ImageSaver, given = ImageToSave, result = Optional(results.Result(call_observer.ObservedWithDataLosses(call_observer.ObservedContent))) }
--: NewFileDestination_begin_writing = { does = "saving.NewFileDestination.begin_writing", on = saving.NewFileDestination, given = file.ExpectedContentSize, result = Optional(results.Result(file.FileContentWriter)) }
--: VideoSaver_save_video = { does = "saving.VideoSaver.save_video", on = saving.VideoSaver, given = VideoToSave, result = Optional(results.Result(call_observer.ObservedWithDataLosses(file.File))) }
--: VideoCutter_cut = { does = "saving.VideoCutter.cut", on = saving.VideoCutter, given = saving.VideoCut, result = Optional(results.Result(call_observer.ObservedWithDataLosses(saving.CutVideoFile))) }
--: VideoCutter_join = { does = "saving.VideoCutter.join", on = saving.VideoCutter, given = saving.VideoFilesToJoin, result = Optional(results.Result(call_observer.ObservedWithDataLosses(file.File))) }
--: Call = OneOf(ImageSaver_save_image, NewFileDestination_begin_writing, VideoSaver_save_video, VideoCutter_cut, VideoCutter_join, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, images_observer.Call, sounds_observer.Call, videos_observer.SubtitleSource_read_lines)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { ImageSaver = Optional(Function({ saving.ImageSaver }, {})), NewFileDestination = Optional(Function({ saving.NewFileDestination }, {})), VideoSaver = Optional(Function({ saving.VideoSaver }, {})), VideoCutter = Optional(Function({ saving.VideoCutter }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})), MediaImageSource = Optional(Function({ images.MediaImageSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), SubtitleSource = Optional(Function({ videos.SubtitleSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local ImageSaver_originals = weak_map() --: is(ImageSaver_originals, Map(saving.ImageSaver, saving.ImageSaver))
local NewFileDestination_originals = weak_map() --: is(NewFileDestination_originals, Map(saving.NewFileDestination, saving.NewFileDestination))
local VideoSaver_originals = weak_map() --: is(VideoSaver_originals, Map(saving.VideoSaver, saving.VideoSaver))
local VideoCutter_originals = weak_map() --: is(VideoCutter_originals, Map(saving.VideoCutter, saving.VideoCutter))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File }
end
local function kind_file_ExpectedContentSize(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.ExpectedContentSize, file.ExpectedContentSize))
	return file_observer.kinds.ExpectedContentSize(file_watcher(watcher))
end
local function walk_file_FileContentWriter(value, visitor)
	--: is(value, file.FileContentWriter)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.FileContentWriter(value, file_visitor(visitor))
end
local function kind_file_FileContentWriter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.FileContentWriter, file.FileContentWriter))
	return file_observer.kinds.FileContentWriter(file_watcher(watcher))
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.File, file.File))
	return file_observer.kinds.File(file_watcher(watcher))
end

local function pixel_buffer_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pixel_buffer_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_pixel_buffer_RgbaImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaImage, pixel_buffer_observer.RgbaImage))
	return pixel_buffer_observer.kinds.RgbaImage(pixel_buffer_watcher(watcher))
end

local function animated_values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(animated_values_observer.Watcher)
	return {  }
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(formulas_observer.Watcher)
	return {  }
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function images_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(images_observer.Visitor)
	return { MediaImageSource = visitor.MediaImageSource }
end

local function sounds_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(sounds_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function sounds_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(sounds_observer.Visitor)
	return { SoundSource = visitor.SoundSource }
end

local function videos_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(videos_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function videos_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(videos_observer.Visitor)
	return { MediaImageSource = visitor.MediaImageSource, SoundSource = visitor.SoundSource, SubtitleSource = visitor.SubtitleSource }
end
local function kind_videos_MetadataTags(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.MetadataTags, videos_observer.MetadataTags))
	return videos_observer.kinds.MetadataTags(videos_watcher(watcher))
end
local function walk_videos_VideoComposition(value, visitor)
	--: is(value, videos_observer.VideoComposition)
	--: is(visitor, Visitor)
	--: returns()
	videos_observer.walks.VideoComposition(value, videos_visitor(visitor))
end
local function kind_videos_VideoComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.VideoComposition, videos_observer.VideoComposition))
	return videos_observer.kinds.VideoComposition(videos_watcher(watcher))
end

function kinds.ImageFormat(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.ImageFormat, saving.ImageFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ImageFormat(value)
	--: is(value, saving.ImageFormat)
	--: returns(String)
	return call_observer.format_record("ImageFormat", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("file_extension", call_observer.quote_text(value.file_extension)) .. call_observer.format_field("bits_per_channel", call_observer.text_from_number(value.bits_per_channel)) .. call_observer.format_field("has_opacity", call_observer.text_from_boolean(value.has_opacity)) .. call_observer.format_field("supports_lossless", call_observer.text_from_boolean(value.supports_lossless)) .. call_observer.format_field("supports_lossy", call_observer.text_from_boolean(value.supports_lossy)))
end

function kinds.LosslessQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.LosslessQuality, saving.LosslessQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LosslessQuality(_)
	--: is(_, saving.LosslessQuality)
	--: returns(String)
	return "LosslessQuality"
end

function kinds.MaxSizeQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.MaxSizeQuality, saving.MaxSizeQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MaxSizeQuality(value)
	--: is(value, saving.MaxSizeQuality)
	--: returns(String)
	return call_observer.format_record("MaxSizeQuality", call_observer.format_field("max_bytes", call_observer.text_from_number(value.max_bytes)))
end

function kinds.MinSimilarityQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.MinSimilarityQuality, saving.MinSimilarityQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MinSimilarityQuality(value)
	--: is(value, saving.MinSimilarityQuality)
	--: returns(String)
	return call_observer.format_record("MinSimilarityQuality", call_observer.format_field("min_similarity", call_observer.text_from_number(value.min_similarity)))
end

function kinds.ImageQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.ImageQuality, saving.ImageQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ImageQuality(value)
	--: is(value, saving.ImageQuality)
	--: returns(String)
		if value.discriminator == "lossless" then return texts.LosslessQuality(value)
		elseif value.discriminator == "max size" then return texts.MaxSizeQuality(value)
		else return texts.MinSimilarityQuality(value) end
end

function kinds.ImageToSave(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.ImageToSave, ImageToSave))
	local function create_observed_value(value)
		--: is(value, saving.ImageToSave)
		--: returns(ImageToSave)
		local own = { image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.image), format = value.format, quality = value.quality, metadata_tags = kind_videos_MetadataTags(watcher).create_observed_value(value.metadata_tags), exif = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "ImageToSave.exif"))).create_observed_value(value.exif), icc_profile = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "ImageToSave.icc_profile"))).create_observed_value(value.icc_profile) } --: is(own, ImageToSave)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ImageToSave(value)
	--: is(value, ImageToSave)
	--: returns(String)
	return call_observer.format_record("ImageToSave", call_observer.format_field("image", pixel_buffer_observer.texts.RgbaImage(value.image)) .. call_observer.format_field("format", texts.ImageFormat(value.format)) .. call_observer.format_field("quality", texts.ImageQuality(value.quality)) .. call_observer.format_field("metadata_tags", videos_observer.texts.MetadataTags(value.metadata_tags)) .. call_observer.format_field("exif", call_observer.create_optional_formatter(call_observer.text_from_content)(value.exif)) .. call_observer.format_field("icc_profile", call_observer.create_optional_formatter(call_observer.text_from_content)(value.icc_profile)))
end

function kinds.ImageSaver(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.ImageSaver, saving.ImageSaver))
	local function unwrap(value)
		--: is(value, saving.ImageSaver)
		--: returns(saving.ImageSaver)
		return ImageSaver_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.ImageSaver)
		--: returns(saving.ImageSaver)
		local own_save_image = value.save_image
		local kept = {} --: is(kept, List(saving.ImageSaver))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			save_image = function(given, told)
			local given_noted = kinds.ImageToSave(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_save_image(kinds.ImageToSave(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(call_observer.create_content_wrapper(keeps(watcher, "ImageSaver.save_image"))), watcher.began, function(result)
				local call = { does = "saving.ImageSaver.save_image", on = on(), given = given_noted, result = result } --: is(call, ImageSaver_save_image)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.ImageSaver)
		kept[1] = wrapped
		ImageSaver_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ImageSaver(value)
	--: is(value, saving.ImageSaver)
	--: returns(String)
	return call_observer.format_record("ImageSaver", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("formats", call_observer.create_list_formatter(texts.ImageFormat)(value.formats)))
end
function walks.ImageSaver(value, visitor)
	--: is(value, saving.ImageSaver)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ImageSaver
	if take then take(value) end
end

function kinds.NewFileDestination(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.NewFileDestination, saving.NewFileDestination))
	local function unwrap(value)
		--: is(value, saving.NewFileDestination)
		--: returns(saving.NewFileDestination)
		return NewFileDestination_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.NewFileDestination)
		--: returns(saving.NewFileDestination)
		local own_begin_writing = value.begin_writing
		local kept = {} --: is(kept, List(saving.NewFileDestination))
		local function on() return kept[1] or value end
		local wrapped = {
			begin_writing = function(given, told)
			local given_noted = kind_file_ExpectedContentSize(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_begin_writing(kind_file_ExpectedContentSize(watcher).unwrap(given), own_told) end, kind_file_FileContentWriter(watcher), watcher.began, function(result)
				local call = { does = "saving.NewFileDestination.begin_writing", on = on(), given = given_noted, result = result } --: is(call, NewFileDestination_begin_writing)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.NewFileDestination)
		kept[1] = wrapped
		NewFileDestination_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NewFileDestination(_)
	--: is(_, saving.NewFileDestination)
	--: returns(String)
	return "NewFileDestination"
end
function walks.NewFileDestination(value, visitor)
	--: is(value, saving.NewFileDestination)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NewFileDestination
	if take then take(value) end
end

function kinds.VideoFormat(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.VideoFormat, saving.VideoFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.VideoFormat(value)
	--: is(value, saving.VideoFormat)
	--: returns(String)
	return call_observer.format_record("VideoFormat", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("file_extension", call_observer.quote_text(value.file_extension)) .. call_observer.format_field("has_images", call_observer.text_from_boolean(value.has_images)) .. call_observer.format_field("has_opacity", call_observer.text_from_boolean(value.has_opacity)) .. call_observer.format_field("max_sound_tracks", call_observer.text_from_number(value.max_sound_tracks)) .. call_observer.format_field("has_subtitles", call_observer.text_from_boolean(value.has_subtitles)) .. call_observer.format_field("has_chapters", call_observer.text_from_boolean(value.has_chapters)) .. call_observer.format_field("has_cover", call_observer.text_from_boolean(value.has_cover)) .. call_observer.format_field("supports_lossless", call_observer.text_from_boolean(value.supports_lossless)) .. call_observer.format_field("supports_lossy", call_observer.text_from_boolean(value.supports_lossy)) .. call_observer.format_field("bits_per_channel", call_observer.text_from_number(value.bits_per_channel)) .. call_observer.format_field("bits_per_sample", call_observer.text_from_number(value.bits_per_sample)))
end

function kinds.BitrateQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.BitrateQuality, saving.BitrateQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.BitrateQuality(value)
	--: is(value, saving.BitrateQuality)
	--: returns(String)
	return call_observer.format_record("BitrateQuality", call_observer.format_field("image_bits_per_second", call_observer.text_from_number(value.image_bits_per_second)) .. call_observer.format_field("sound_bits_per_second", call_observer.text_from_number(value.sound_bits_per_second)))
end

function kinds.VideoQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.VideoQuality, saving.VideoQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.VideoQuality(value)
	--: is(value, saving.VideoQuality)
	--: returns(String)
		if value.discriminator == "lossless" then return texts.LosslessQuality(value)
		elseif value.discriminator == "max size" then return texts.MaxSizeQuality(value)
		elseif value.discriminator == "bitrate" then return texts.BitrateQuality(value)
		else return texts.MinSimilarityQuality(value) end
end

function kinds.VideoToSave(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.VideoToSave, VideoToSave))
	local function create_observed_value(value)
		--: is(value, saving.VideoToSave)
		--: returns(VideoToSave)
		local own = { video = kind_videos_VideoComposition(watcher).create_observed_value(value.video), destination = value.destination, format = value.format, quality = value.quality, frames_per_second = value.frames_per_second, samples_per_second = value.samples_per_second, channels = value.channels } --: is(own, VideoToSave)
		return own
	end
	local function unwrap(value)
		--: is(value, saving.VideoToSave)
		--: returns(saving.VideoToSave)
		return { video = kind_videos_VideoComposition(watcher).unwrap(value.video), destination = kinds.NewFileDestination(watcher).unwrap(value.destination), format = value.format, quality = value.quality, frames_per_second = value.frames_per_second, samples_per_second = value.samples_per_second, channels = value.channels }
	end
	local function wrap(value)
		--: is(value, saving.VideoToSave)
		--: returns(saving.VideoToSave)
		return {
			video = kind_videos_VideoComposition(watcher).wrap(value.video),
			destination = kinds.NewFileDestination(watcher).wrap(value.destination),
			format = value.format,
			quality = value.quality,
			frames_per_second = value.frames_per_second,
			samples_per_second = value.samples_per_second,
			channels = value.channels,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.VideoToSave(value)
	--: is(value, VideoToSave)
	--: returns(String)
	return call_observer.format_record("VideoToSave", call_observer.format_field("video", videos_observer.texts.VideoComposition(value.video)) .. call_observer.format_field("destination", texts.NewFileDestination(value.destination)) .. call_observer.format_field("format", texts.VideoFormat(value.format)) .. call_observer.format_field("quality", texts.VideoQuality(value.quality)) .. call_observer.format_field("frames_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.frames_per_second)) .. call_observer.format_field("samples_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.samples_per_second)) .. call_observer.format_field("channels", call_observer.create_optional_formatter(call_observer.text_from_number)(value.channels)))
end
function walks.VideoToSave(value, visitor)
	--: is(value, VideoToSave)
	--: is(visitor, Visitor)
	--: returns()
	walk_videos_VideoComposition(value.video, visitor)
	walks.NewFileDestination(value.destination, visitor)
end

function kinds.VideoSaver(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.VideoSaver, saving.VideoSaver))
	local function unwrap(value)
		--: is(value, saving.VideoSaver)
		--: returns(saving.VideoSaver)
		return VideoSaver_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.VideoSaver)
		--: returns(saving.VideoSaver)
		local own_save_video = value.save_video
		local kept = {} --: is(kept, List(saving.VideoSaver))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			save_video = function(given, told)
			local given_noted = kinds.VideoToSave(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_save_video(kinds.VideoToSave(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kind_file_File(watcher)), watcher.began, function(result)
				local call = { does = "saving.VideoSaver.save_video", on = on(), given = given_noted, result = result } --: is(call, VideoSaver_save_video)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.VideoSaver)
		kept[1] = wrapped
		VideoSaver_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.VideoSaver(value)
	--: is(value, saving.VideoSaver)
	--: returns(String)
	return call_observer.format_record("VideoSaver", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("formats", call_observer.create_list_formatter(texts.VideoFormat)(value.formats)))
end
function walks.VideoSaver(value, visitor)
	--: is(value, saving.VideoSaver)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.VideoSaver
	if take then take(value) end
end

function kinds.VideoCut(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.VideoCut, saving.VideoCut))
	local function unwrap(value)
		--: is(value, saving.VideoCut)
		--: returns(saving.VideoCut)
		return { file = kind_file_File(watcher).unwrap(value.file), destination = kinds.NewFileDestination(watcher).unwrap(value.destination), start_seconds = value.start_seconds, end_seconds = value.end_seconds }
	end
	local function wrap(value)
		--: is(value, saving.VideoCut)
		--: returns(saving.VideoCut)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			destination = kinds.NewFileDestination(watcher).wrap(value.destination),
			start_seconds = value.start_seconds,
			end_seconds = value.end_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.VideoCut(value)
	--: is(value, saving.VideoCut)
	--: returns(String)
	return call_observer.format_record("VideoCut", call_observer.format_field("file", file_observer.texts.File(value.file)) .. call_observer.format_field("destination", texts.NewFileDestination(value.destination)) .. call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("end_seconds", call_observer.text_from_number(value.end_seconds)))
end
function walks.VideoCut(value, visitor)
	--: is(value, saving.VideoCut)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
	walks.NewFileDestination(value.destination, visitor)
end

function kinds.CutVideoFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.CutVideoFile, saving.CutVideoFile))
	local function unwrap(value)
		--: is(value, saving.CutVideoFile)
		--: returns(saving.CutVideoFile)
		return { file = kind_file_File(watcher).unwrap(value.file), start_seconds = value.start_seconds, end_seconds = value.end_seconds }
	end
	local function wrap(value)
		--: is(value, saving.CutVideoFile)
		--: returns(saving.CutVideoFile)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			start_seconds = value.start_seconds,
			end_seconds = value.end_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.CutVideoFile(value)
	--: is(value, saving.CutVideoFile)
	--: returns(String)
	return call_observer.format_record("CutVideoFile", call_observer.format_field("file", file_observer.texts.File(value.file)) .. call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("end_seconds", call_observer.text_from_number(value.end_seconds)))
end
function walks.CutVideoFile(value, visitor)
	--: is(value, saving.CutVideoFile)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
end

function kinds.VideoFilesToJoin(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.VideoFilesToJoin, saving.VideoFilesToJoin))
	local function unwrap(value)
		--: is(value, saving.VideoFilesToJoin)
		--: returns(saving.VideoFilesToJoin)
		return { files = call_observer.create_list_wrapper(kind_file_File(watcher)).unwrap(value.files), destination = kinds.NewFileDestination(watcher).unwrap(value.destination) }
	end
	local function wrap(value)
		--: is(value, saving.VideoFilesToJoin)
		--: returns(saving.VideoFilesToJoin)
		return {
			files = call_observer.create_list_wrapper(kind_file_File(watcher)).wrap(value.files),
			destination = kinds.NewFileDestination(watcher).wrap(value.destination),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.VideoFilesToJoin(value)
	--: is(value, saving.VideoFilesToJoin)
	--: returns(String)
	return call_observer.format_record("VideoFilesToJoin", call_observer.format_field("files", call_observer.create_list_formatter(file_observer.texts.File)(value.files)) .. call_observer.format_field("destination", texts.NewFileDestination(value.destination)))
end
function walks.VideoFilesToJoin(value, visitor)
	--: is(value, saving.VideoFilesToJoin)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walk_file_File)(value.files, visitor)
	walks.NewFileDestination(value.destination, visitor)
end

function kinds.VideoCutter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.VideoCutter, saving.VideoCutter))
	local function unwrap(value)
		--: is(value, saving.VideoCutter)
		--: returns(saving.VideoCutter)
		return VideoCutter_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.VideoCutter)
		--: returns(saving.VideoCutter)
		local own_cut = value.cut
		local own_join = value.join
		local kept = {} --: is(kept, List(saving.VideoCutter))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			format_names = value.format_names,
			cut = function(given, told)
			local given_noted = kinds.VideoCut(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_cut(kinds.VideoCut(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.CutVideoFile(watcher)), watcher.began, function(result)
				local call = { does = "saving.VideoCutter.cut", on = on(), given = given_noted, result = result } --: is(call, VideoCutter_cut)
				return call
			end)(told)
		end,
			join = function(given, told)
			local given_noted = kinds.VideoFilesToJoin(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_join(kinds.VideoFilesToJoin(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kind_file_File(watcher)), watcher.began, function(result)
				local call = { does = "saving.VideoCutter.join", on = on(), given = given_noted, result = result } --: is(call, VideoCutter_join)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.VideoCutter)
		kept[1] = wrapped
		VideoCutter_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.VideoCutter(value)
	--: is(value, saving.VideoCutter)
	--: returns(String)
	return call_observer.format_record("VideoCutter", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("format_names", call_observer.create_list_formatter(call_observer.quote_text)(value.format_names)))
end
function walks.VideoCutter(value, visitor)
	--: is(value, saving.VideoCutter)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.VideoCutter
	if take then take(value) end
end

function M.ImageSaver(value, watcher)
	--: is(value, saving.ImageSaver)
	--: is(watcher, Watcher)
	--: returns(saving.ImageSaver)
	return kinds.ImageSaver(watcher).wrap(value)
end

function M.NewFileDestination(value, watcher)
	--: is(value, saving.NewFileDestination)
	--: is(watcher, Watcher)
	--: returns(saving.NewFileDestination)
	return kinds.NewFileDestination(watcher).wrap(value)
end

function M.VideoSaver(value, watcher)
	--: is(value, saving.VideoSaver)
	--: is(watcher, Watcher)
	--: returns(saving.VideoSaver)
	return kinds.VideoSaver(watcher).wrap(value)
end

function M.VideoCutter(value, watcher)
	--: is(value, saving.VideoCutter)
	--: is(watcher, Watcher)
	--: returns(saving.VideoCutter)
	return kinds.VideoCutter(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.FileContentWriter.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_chunks" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "images.MediaImageSource.read_image" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "videos.SubtitleSource.read_lines" then
		videos_observer.visit(call, videos_visitor(visitor))
	elseif call.does == "saving.ImageSaver.save_image" then
		walks.ImageSaver(call.on, visitor)
	elseif call.does == "saving.NewFileDestination.begin_writing" then
		walks.NewFileDestination(call.on, visitor)
		call_observer.walk_result(walk_file_FileContentWriter)(call.result, visitor)
	elseif call.does == "saving.VideoSaver.save_video" then
		walks.VideoSaver(call.on, visitor)
		walks.VideoToSave(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walk_file_File))(call.result, visitor)
	elseif call.does == "saving.VideoCutter.cut" then
		walks.VideoCutter(call.on, visitor)
		walks.VideoCut(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.CutVideoFile))(call.result, visitor)
	else
		walks.VideoCutter(call.on, visitor)
		walks.VideoFilesToJoin(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walk_file_File))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_chunks" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_observer.to_text(call)
	elseif call.does == "images.MediaImageSource.read_image" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	elseif call.does == "videos.SubtitleSource.read_lines" then
		return videos_observer.to_text(call)
	elseif call.does == "saving.ImageSaver.save_image" then
		return texts.ImageSaver(call.on) .. ": save_image(" .. texts.ImageToSave(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.text_from_content))(call.result)
	elseif call.does == "saving.NewFileDestination.begin_writing" then
		return texts.NewFileDestination(call.on) .. ": begin_writing(" .. file_observer.texts.ExpectedContentSize(call.given) .. ")" .. call_observer.create_result_formatter(file_observer.texts.FileContentWriter)(call.result)
	elseif call.does == "saving.VideoSaver.save_video" then
		return texts.VideoSaver(call.on) .. ": save_video(" .. texts.VideoToSave(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(file_observer.texts.File))(call.result)
	elseif call.does == "saving.VideoCutter.cut" then
		return texts.VideoCutter(call.on) .. ": cut(" .. texts.VideoCut(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.CutVideoFile))(call.result)
	else
		return texts.VideoCutter(call.on) .. ": join(" .. texts.VideoFilesToJoin(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(file_observer.texts.File))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
