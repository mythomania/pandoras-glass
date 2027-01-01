-- From lua/media/recording.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local recording = require("media.recording")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
local folder = require("folders.folder")
local folder_observer = require("folders.folder_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")
local live_media = require("media.live_media")
local live_media_observer = require("media.live_media_observer")
local formulas = require("media.formulas")
local formulas_observer = require("media.formulas_observer")
local images = require("media.images")
local images_observer = require("media.images_observer")
local videos = require("media.videos")
local videos_observer = require("media.videos_observer")
local saving = require("media.saving")
local saving_observer = require("media.saving_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "FontContent.content", "ImageSaver.save_image", "ImageToSave.exif", "ImageToSave.icc_profile", "MetadataTags", "NewFile.content", "NewFileWriter.write", "RgbaImage.rgba_values", "SoundSamples.interleaved_samples", "SubtitleLine.text", "SvgImage.content", "TextContains.text", "TextEquals.text", "TextImage.text", "TextProperty.text", "UnreadText.read")
--: Recorder_record = { does = "recording.Recorder.record", on = recording.Recorder, given = recording.RecordingOptions, result = Optional(results.Result(call_observer.ObservedWithDataLosses(recording.RecordingSummary))) }
--: Call = OneOf(Recorder_record, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, folder_observer.NewFileWriter_write, folder_observer.NewFileWriter_finish, folder_observer.NewFileWriter_cancel, folder_observer.FileEntry_remove, folder_observer.FileEntry_rename, folder_observer.FileEntry_move_to, folder_observer.FileEntry_break_hard_link, folder_observer.Folder_list, folder_observer.Folder_find_entry_by_name, folder_observer.Folder_add_file, folder_observer.Folder_add_file_in_chunks, folder_observer.Folder_add_hard_link, folder_observer.Folder_add_folder, folder_observer.Folder_add_link, folder_observer.Folder_subscribe_to_changes, folder_observer.Subfolder_remove_if_empty, folder_observer.Subfolder_rename, folder_observer.Subfolder_move_to, folder_observer.Subfolder_list, folder_observer.Subfolder_find_entry_by_name, folder_observer.Subfolder_add_file, folder_observer.Subfolder_add_file_in_chunks, folder_observer.Subfolder_add_hard_link, folder_observer.Subfolder_add_folder, folder_observer.Subfolder_add_link, folder_observer.Subfolder_subscribe_to_changes, folder_observer.Link_remove, folder_observer.OtherEntry_remove, folder_observer.SubfolderOnlyFields_remove_if_empty, folder_observer.SubfolderOnlyFields_rename, folder_observer.SubfolderOnlyFields_move_to, sounds_observer.Call, live_media_observer.LiveMediaListener_on_image, live_media_observer.LiveMediaListener_on_sound, live_media_observer.LiveMediaListener_on_samples_lost, live_media_observer.LiveMedia_receive, images_observer.Call, videos_observer.SubtitleSource_read_lines, saving_observer.ImageSaver_save_image, saving_observer.NewFileDestination_begin_writing, saving_observer.VideoSaver_save_video, saving_observer.VideoCutter_cut, saving_observer.VideoCutter_join)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Recorder = Optional(Function({ recording.Recorder }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})), NewFileWriter = Optional(Function({ folder.NewFileWriter }, {})), FileEntry = Optional(Function({ folder.FileEntry }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), LiveMediaListener = Optional(Function({ live_media.LiveMediaListener }, {})), LiveMedia = Optional(Function({ live_media.LiveMedia }, {})), MediaImageSource = Optional(Function({ images.MediaImageSource }, {})), SubtitleSource = Optional(Function({ videos.SubtitleSource }, {})), ImageSaver = Optional(Function({ saving.ImageSaver }, {})), NewFileDestination = Optional(Function({ saving.NewFileDestination }, {})), VideoSaver = Optional(Function({ saving.VideoSaver }, {})), VideoCutter = Optional(Function({ saving.VideoCutter }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Recorder_originals = weak_map() --: is(Recorder_originals, Map(recording.Recorder, recording.Recorder))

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

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File, NewFileWriter = visitor.NewFileWriter, FileEntry = visitor.FileEntry, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
end
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	--: returns()
	folder_observer.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Folder, folder.Folder))
	return folder_observer.kinds.Folder(folder_watcher(watcher))
end

local function pixel_buffer_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pixel_buffer_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end

local function animated_values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(animated_values_observer.Watcher)
	return {  }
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

local function live_media_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(live_media_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function live_media_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(live_media_observer.Visitor)
	return { SoundSource = visitor.SoundSource, LiveMediaListener = visitor.LiveMediaListener, LiveMedia = visitor.LiveMedia }
end
local function walk_live_media_LiveMedia(value, visitor)
	--: is(value, live_media.LiveMedia)
	--: is(visitor, Visitor)
	--: returns()
	live_media_observer.walks.LiveMedia(value, live_media_visitor(visitor))
end
local function kind_live_media_LiveMedia(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveMedia, live_media.LiveMedia))
	return live_media_observer.kinds.LiveMedia(live_media_watcher(watcher))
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

local function saving_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(saving_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function saving_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(saving_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File, MediaImageSource = visitor.MediaImageSource, SoundSource = visitor.SoundSource, SubtitleSource = visitor.SubtitleSource, ImageSaver = visitor.ImageSaver, NewFileDestination = visitor.NewFileDestination, VideoSaver = visitor.VideoSaver, VideoCutter = visitor.VideoCutter }
end
local function kind_saving_LosslessQuality(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.LosslessQuality, saving.LosslessQuality))
	return saving_observer.kinds.LosslessQuality(saving_watcher(watcher))
end

function kinds.ImageBitrate(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recording.ImageBitrate, recording.ImageBitrate))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ImageBitrate(value)
	--: is(value, recording.ImageBitrate)
	--: returns(String)
	return call_observer.format_record("ImageBitrate", call_observer.format_field("image_bits_per_second", call_observer.text_from_number(value.image_bits_per_second)))
end

function kinds.RecordingQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recording.RecordingQuality, recording.RecordingQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RecordingQuality(value)
	--: is(value, recording.RecordingQuality)
	--: returns(String)
		if value.discriminator == "lossless" then return saving_observer.texts.LosslessQuality(value)
		else return texts.ImageBitrate(value) end
end

function kinds.RecordingOptions(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(recording.RecordingOptions, recording.RecordingOptions))
	local function unwrap(value)
		--: is(value, recording.RecordingOptions)
		--: returns(recording.RecordingOptions)
		return { live_media = kind_live_media_LiveMedia(watcher).unwrap(value.live_media), folder = kind_folder_Folder(watcher).unwrap(value.folder), segment_duration_seconds = value.segment_duration_seconds, quality = value.quality, frames_per_second = value.frames_per_second }
	end
	local function wrap(value)
		--: is(value, recording.RecordingOptions)
		--: returns(recording.RecordingOptions)
		return {
			live_media = kind_live_media_LiveMedia(watcher).wrap(value.live_media),
			folder = kind_folder_Folder(watcher).wrap(value.folder),
			segment_duration_seconds = value.segment_duration_seconds,
			quality = value.quality,
			frames_per_second = value.frames_per_second,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.RecordingOptions(value)
	--: is(value, recording.RecordingOptions)
	--: returns(String)
	return call_observer.format_record("RecordingOptions", call_observer.format_field("live_media", live_media_observer.texts.LiveMedia(value.live_media)) .. call_observer.format_field("folder", folder_observer.texts.Folder(value.folder)) .. call_observer.format_field("segment_duration_seconds", call_observer.text_from_number(value.segment_duration_seconds)) .. call_observer.format_field("quality", texts.RecordingQuality(value.quality)) .. call_observer.format_field("frames_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.frames_per_second)))
end
function walks.RecordingOptions(value, visitor)
	--: is(value, recording.RecordingOptions)
	--: is(visitor, Visitor)
	--: returns()
	walk_live_media_LiveMedia(value.live_media, visitor)
	walk_folder_Folder(value.folder, visitor)
end

function kinds.RecordingSummary(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recording.RecordingSummary, recording.RecordingSummary))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RecordingSummary(value)
	--: is(value, recording.RecordingSummary)
	--: returns(String)
	return call_observer.format_record("RecordingSummary", call_observer.format_field("duration_seconds", call_observer.text_from_number(value.duration_seconds)) .. call_observer.format_field("segment_count", call_observer.text_from_number(value.segment_count)))
end

function kinds.Recorder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(recording.Recorder, recording.Recorder))
	local function unwrap(value)
		--: is(value, recording.Recorder)
		--: returns(recording.Recorder)
		return Recorder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, recording.Recorder)
		--: returns(recording.Recorder)
		local own_record = value.record
		local kept = {} --: is(kept, List(recording.Recorder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			supports_images = value.supports_images,
			record = function(given, told)
			local given_noted = kinds.RecordingOptions(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_record(kinds.RecordingOptions(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.RecordingSummary(watcher)), watcher.began, function(result)
				local call = { does = "recording.Recorder.record", on = on(), given = given_noted, result = result } --: is(call, Recorder_record)
				return call
			end)(told)
		end,
		} --: is(wrapped, recording.Recorder)
		kept[1] = wrapped
		Recorder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Recorder(value)
	--: is(value, recording.Recorder)
	--: returns(String)
	return call_observer.format_record("Recorder", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("supports_images", call_observer.text_from_boolean(value.supports_images)))
end
function walks.Recorder(value, visitor)
	--: is(value, recording.Recorder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Recorder
	if take then take(value) end
end

function M.Recorder(value, watcher)
	--: is(value, recording.Recorder)
	--: is(watcher, Watcher)
	--: returns(recording.Recorder)
	return kinds.Recorder(watcher).wrap(value)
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
	elseif call.does == "folder.NewFileWriter.write" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.finish" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.cancel" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.break_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_entry_by_name" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.subscribe_to_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.OtherEntry.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "live_media.LiveMediaListener.on_image" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "live_media.LiveMediaListener.on_sound" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "live_media.LiveMediaListener.on_samples_lost" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "live_media.LiveMedia.receive" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "images.MediaImageSource.read_image" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "videos.SubtitleSource.read_lines" then
		videos_observer.visit(call, videos_visitor(visitor))
	elseif call.does == "saving.ImageSaver.save_image" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.NewFileDestination.begin_writing" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.VideoSaver.save_video" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.VideoCutter.cut" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.VideoCutter.join" then
		saving_observer.visit(call, saving_visitor(visitor))
	else
		walks.Recorder(call.on, visitor)
		walks.RecordingOptions(call.given, visitor)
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
	elseif call.does == "folder.NewFileWriter.write" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.finish" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.cancel" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.break_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.find_entry_by_name" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.subscribe_to_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.OtherEntry.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	elseif call.does == "live_media.LiveMediaListener.on_image" then
		return live_media_observer.to_text(call)
	elseif call.does == "live_media.LiveMediaListener.on_sound" then
		return live_media_observer.to_text(call)
	elseif call.does == "live_media.LiveMediaListener.on_samples_lost" then
		return live_media_observer.to_text(call)
	elseif call.does == "live_media.LiveMedia.receive" then
		return live_media_observer.to_text(call)
	elseif call.does == "images.MediaImageSource.read_image" then
		return images_observer.to_text(call)
	elseif call.does == "videos.SubtitleSource.read_lines" then
		return videos_observer.to_text(call)
	elseif call.does == "saving.ImageSaver.save_image" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.NewFileDestination.begin_writing" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.VideoSaver.save_video" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.VideoCutter.cut" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.VideoCutter.join" then
		return saving_observer.to_text(call)
	else
		return texts.Recorder(call.on) .. ": record(" .. texts.RecordingOptions(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.RecordingSummary))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
