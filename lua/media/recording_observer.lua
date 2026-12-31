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

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "NewFile.content", "NewFileWriter.write", "PictureSaver.save", "PictureToSave.exif", "PictureToSave.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read", "Writing.write")
--: Recorder_record = { does = "recording.Recorder.record", on = recording.Recorder, given = recording.Recording, result = Optional(results.Result(call_observer.ObservedWithDataLosses(recording.Recorded))) }
--: Call = OneOf(Recorder_record, property_observer.Call, file_observer.Writing_write, file_observer.Writing_finish, file_observer.Writing_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_pieces, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, folder_observer.NewFileWriter_write, folder_observer.NewFileWriter_finish, folder_observer.NewFileWriter_cancel, folder_observer.FileEntry_remove, folder_observer.FileEntry_rename, folder_observer.FileEntry_move_to, folder_observer.FileEntry_break_hard_link, folder_observer.Folder_list, folder_observer.Folder_find_entry_by_name, folder_observer.Folder_add_file, folder_observer.Folder_add_file_in_chunks, folder_observer.Folder_add_hard_link, folder_observer.Folder_add_folder, folder_observer.Folder_add_link, folder_observer.Folder_subscribe_to_changes, folder_observer.Subfolder_remove_if_empty, folder_observer.Subfolder_rename, folder_observer.Subfolder_move_to, folder_observer.Subfolder_list, folder_observer.Subfolder_find_entry_by_name, folder_observer.Subfolder_add_file, folder_observer.Subfolder_add_file_in_chunks, folder_observer.Subfolder_add_hard_link, folder_observer.Subfolder_add_folder, folder_observer.Subfolder_add_link, folder_observer.Subfolder_subscribe_to_changes, folder_observer.Link_remove, folder_observer.OtherEntry_remove, folder_observer.SubfolderOnlyFields_remove_if_empty, folder_observer.SubfolderOnlyFields_rename, folder_observer.SubfolderOnlyFields_move_to, sounds_observer.Call, live_media_observer.On_picture, live_media_observer.On_sound, live_media_observer.On_missed, live_media_observer.Live_follow, images_observer.Call, videos_observer.GivenTexts_read, saving_observer.PictureSaver_save, saving_observer.NewFile_begin_writing, saving_observer.FilmSaver_save, saving_observer.FilmCutter_cut, saving_observer.FilmCutter_join)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Recorder = Optional(Function({ recording.Recorder }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriter = Optional(Function({ folder.NewFileWriter }, {})), FileEntry = Optional(Function({ folder.FileEntry }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), On = Optional(Function({ live_media.On }, {})), Live = Optional(Function({ live_media.Live }, {})), PictureSource = Optional(Function({ images.PictureSource }, {})), GivenTexts = Optional(Function({ videos.GivenTexts }, {})), PictureSaver = Optional(Function({ saving.PictureSaver }, {})), NewFile = Optional(Function({ saving.NewFile }, {})), FilmSaver = Optional(Function({ saving.FilmSaver }, {})), FilmCutter = Optional(Function({ saving.FilmCutter }, {})) }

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
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriter = visitor.NewFileWriter, FileEntry = visitor.FileEntry, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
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
	return { SoundSource = visitor.SoundSource, On = visitor.On, Live = visitor.Live }
end
local function walk_live_media_Live(value, visitor)
	--: is(value, live_media.Live)
	--: is(visitor, Visitor)
	--: returns()
	live_media_observer.walks.Live(value, live_media_visitor(visitor))
end
local function kind_live_media_Live(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.Live, live_media.Live))
	return live_media_observer.kinds.Live(live_media_watcher(watcher))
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
	return { PictureSource = visitor.PictureSource }
end

local function videos_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(videos_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function videos_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(videos_observer.Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts }
end

local function saving_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(saving_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function saving_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(saving_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts, PictureSaver = visitor.PictureSaver, NewFile = visitor.NewFile, FilmSaver = visitor.FilmSaver, FilmCutter = visitor.FilmCutter }
end
local function kind_saving_Exact(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.Exact, saving.Exact))
	return saving_observer.kinds.Exact(saving_watcher(watcher))
end

function kinds.PictureBits(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recording.PictureBits, recording.PictureBits))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PictureBits(value)
	--: is(value, recording.PictureBits)
	--: returns(String)
	return call_observer.format_record("PictureBits", call_observer.format_field("pictures", call_observer.text_from_number(value.pictures)))
end

function kinds.RecordingQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recording.RecordingQuality, recording.RecordingQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RecordingQuality(value)
	--: is(value, recording.RecordingQuality)
	--: returns(String)
		if value.discriminator == "exact" then return saving_observer.texts.Exact(value)
		else return texts.PictureBits(value) end
end

function kinds.Recording(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(recording.Recording, recording.Recording))
	local function unwrap(value)
		--: is(value, recording.Recording)
		--: returns(recording.Recording)
		return { live = kind_live_media_Live(watcher).unwrap(value.live), folder = kind_folder_Folder(watcher).unwrap(value.folder), seconds_per_piece = value.seconds_per_piece, quality = value.quality, pictures_per_second = value.pictures_per_second }
	end
	local function wrap(value)
		--: is(value, recording.Recording)
		--: returns(recording.Recording)
		return {
			live = kind_live_media_Live(watcher).wrap(value.live),
			folder = kind_folder_Folder(watcher).wrap(value.folder),
			seconds_per_piece = value.seconds_per_piece,
			quality = value.quality,
			pictures_per_second = value.pictures_per_second,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Recording(value)
	--: is(value, recording.Recording)
	--: returns(String)
	return call_observer.format_record("Recording", call_observer.format_field("live", live_media_observer.texts.Live(value.live)) .. call_observer.format_field("folder", folder_observer.texts.Folder(value.folder)) .. call_observer.format_field("seconds_per_piece", call_observer.text_from_number(value.seconds_per_piece)) .. call_observer.format_field("quality", texts.RecordingQuality(value.quality)) .. call_observer.format_field("pictures_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.pictures_per_second)))
end
function walks.Recording(value, visitor)
	--: is(value, recording.Recording)
	--: is(visitor, Visitor)
	--: returns()
	walk_live_media_Live(value.live, visitor)
	walk_folder_Folder(value.folder, visitor)
end

function kinds.Recorded(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(recording.Recorded, recording.Recorded))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Recorded(value)
	--: is(value, recording.Recorded)
	--: returns(String)
	return call_observer.format_record("Recorded", call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)) .. call_observer.format_field("count_pieces", call_observer.text_from_number(value.count_pieces)))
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
			has_pictures = value.has_pictures,
			record = function(given, told)
			local given_noted = kinds.Recording(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_record(kinds.Recording(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Recorded(watcher)), watcher.began, function(result)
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
	return call_observer.format_record("Recorder", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("has_pictures", call_observer.text_from_boolean(value.has_pictures)))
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
	elseif call.does == "file.Writing.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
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
	elseif call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "live_media.On.picture" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "live_media.On.sound" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "live_media.On.missed" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "live_media.Live.follow" then
		live_media_observer.visit(call, live_media_visitor(visitor))
	elseif call.does == "images.PictureSource.read" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "videos.GivenTexts.read" then
		videos_observer.visit(call, videos_visitor(visitor))
	elseif call.does == "saving.PictureSaver.save" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.NewFile.begin_writing" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.FilmSaver.save" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.FilmCutter.cut" then
		saving_observer.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.FilmCutter.join" then
		saving_observer.visit(call, saving_visitor(visitor))
	else
		walks.Recorder(call.on, visitor)
		walks.Recording(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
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
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	elseif call.does == "live_media.On.picture" then
		return live_media_observer.to_text(call)
	elseif call.does == "live_media.On.sound" then
		return live_media_observer.to_text(call)
	elseif call.does == "live_media.On.missed" then
		return live_media_observer.to_text(call)
	elseif call.does == "live_media.Live.follow" then
		return live_media_observer.to_text(call)
	elseif call.does == "images.PictureSource.read" then
		return images_observer.to_text(call)
	elseif call.does == "videos.GivenTexts.read" then
		return videos_observer.to_text(call)
	elseif call.does == "saving.PictureSaver.save" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.NewFile.begin_writing" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.FilmSaver.save" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.FilmCutter.cut" then
		return saving_observer.to_text(call)
	elseif call.does == "saving.FilmCutter.join" then
		return saving_observer.to_text(call)
	else
		return texts.Recorder(call.on) .. ": record(" .. texts.Recording(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Recorded))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
