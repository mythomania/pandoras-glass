-- From lua/media/recording.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local recording = require("media.recording")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")
local folder = require("folders.folder")
local folder_watched = require("folders.folder_watched")
local images = require("media.images")
local images_watched = require("media.images_watched")
local values = require("media.values")
local values_watched = require("media.values_watched")
local sounds = require("media.sounds")
local sounds_watched = require("media.sounds_watched")
local live = require("media.live")
local live_watched = require("media.live_watched")
local formulas = require("media.formulas")
local formulas_watched = require("media.formulas_watched")
local pictures = require("media.pictures")
local pictures_watched = require("media.pictures_watched")
local films = require("media.films")
local films_watched = require("media.films_watched")
local saving = require("media.saving")
local saving_watched = require("media.saving_watched")

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "NewFile.content", "NewFileWriting.write", "PictureSaver.save", "PictureToSave.exif", "PictureToSave.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read", "Writing.write")
--: Recorder_record = { does = "recording.Recorder.record", on = recording.Recorder, given = recording.Recording, result = Optional(results.Result(watching.ObservedWithDataLosses(recording.Recorded))) }
--: Call = OneOf(Recorder_record, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_cancel, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, folder_watched.NewFileWriting_write, folder_watched.NewFileWriting_finish, folder_watched.NewFileWriting_cancel, folder_watched.PlacedFile_remove, folder_watched.PlacedFile_rename, folder_watched.PlacedFile_move_to, folder_watched.PlacedFile_make_separate, folder_watched.Folder_list, folder_watched.Folder_find_one, folder_watched.Folder_add_file, folder_watched.Folder_add_file_in_pieces, folder_watched.Folder_add_same_file, folder_watched.Folder_add_folder, folder_watched.Folder_add_link, folder_watched.Folder_follow_changes, folder_watched.Subfolder_remove_if_empty, folder_watched.Subfolder_rename, folder_watched.Subfolder_move_to, folder_watched.Subfolder_list, folder_watched.Subfolder_find_one, folder_watched.Subfolder_add_file, folder_watched.Subfolder_add_file_in_pieces, folder_watched.Subfolder_add_same_file, folder_watched.Subfolder_add_folder, folder_watched.Subfolder_add_link, folder_watched.Subfolder_follow_changes, folder_watched.Link_remove, folder_watched.OtherEntry_remove, folder_watched.SubfolderOnlyFields_remove_if_empty, folder_watched.SubfolderOnlyFields_rename, folder_watched.SubfolderOnlyFields_move_to, sounds_watched.Call, live_watched.On_picture, live_watched.On_sound, live_watched.On_missed, live_watched.Live_follow, pictures_watched.Call, films_watched.GivenTexts_read, saving_watched.PictureSaver_save, saving_watched.NewFile_begin_writing, saving_watched.FilmSaver_save, saving_watched.FilmCutter_cut, saving_watched.FilmCutter_join)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Recorder = Optional(Function({ recording.Recorder }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), On = Optional(Function({ live.On }, {})), Live = Optional(Function({ live.Live }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), GivenTexts = Optional(Function({ films.GivenTexts }, {})), PictureSaver = Optional(Function({ saving.PictureSaver }, {})), NewFile = Optional(Function({ saving.NewFile }, {})), FilmSaver = Optional(Function({ saving.FilmSaver }, {})), FilmCutter = Optional(Function({ saving.FilmCutter }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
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
	--: returns(property_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_watched.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
end
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	--: returns()
	folder_watched.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(folder.Folder, folder.Folder))
	return folder_watched.kinds.Folder(folder_watcher(watcher))
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_watched.Watcher)
	return { keeps_content = watcher.keeps_content }
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(values_watched.Watcher)
	return {  }
end

local function sounds_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(sounds_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function sounds_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(sounds_watched.Visitor)
	return { SoundSource = visitor.SoundSource }
end

local function live_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(live_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function live_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(live_watched.Visitor)
	return { SoundSource = visitor.SoundSource, On = visitor.On, Live = visitor.Live }
end
local function walk_live_Live(value, visitor)
	--: is(value, live.Live)
	--: is(visitor, Visitor)
	--: returns()
	live_watched.walks.Live(value, live_visitor(visitor))
end
local function kind_live_Live(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(live.Live, live.Live))
	return live_watched.kinds.Live(live_watcher(watcher))
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(formulas_watched.Watcher)
	return {  }
end

local function pictures_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pictures_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function pictures_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(pictures_watched.Visitor)
	return { PictureSource = visitor.PictureSource }
end

local function films_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(films_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function films_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(films_watched.Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts }
end

local function saving_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(saving_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function saving_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(saving_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts, PictureSaver = visitor.PictureSaver, NewFile = visitor.NewFile, FilmSaver = visitor.FilmSaver, FilmCutter = visitor.FilmCutter }
end
local function kind_saving_Exact(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.Exact, saving.Exact))
	return saving_watched.kinds.Exact(saving_watcher(watcher))
end

function kinds.PictureBits(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(recording.PictureBits, recording.PictureBits))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PictureBits(value)
	--: is(value, recording.PictureBits)
	--: returns(String)
	return watching.fields("PictureBits", watching.field("pictures", watching.number_text(value.pictures)))
end

function kinds.RecordingQuality(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(recording.RecordingQuality, recording.RecordingQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RecordingQuality(value)
	--: is(value, recording.RecordingQuality)
	--: returns(String)
		if value.discriminator == "exact" then return saving_watched.texts.Exact(value)
		else return texts.PictureBits(value) end
end

function kinds.Recording(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(recording.Recording, recording.Recording))
	local function unwrap(value)
		--: is(value, recording.Recording)
		--: returns(recording.Recording)
		return { live = kind_live_Live(watcher).unwrap(value.live), folder = kind_folder_Folder(watcher).unwrap(value.folder), seconds_per_piece = value.seconds_per_piece, quality = value.quality, pictures_per_second = value.pictures_per_second }
	end
	local function wrap(value)
		--: is(value, recording.Recording)
		--: returns(recording.Recording)
		return {
			live = kind_live_Live(watcher).wrap(value.live),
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
	return watching.fields("Recording", watching.field("live", live_watched.texts.Live(value.live)) .. watching.field("folder", folder_watched.texts.Folder(value.folder)) .. watching.field("seconds_per_piece", watching.number_text(value.seconds_per_piece)) .. watching.field("quality", texts.RecordingQuality(value.quality)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)))
end
function walks.Recording(value, visitor)
	--: is(value, recording.Recording)
	--: is(visitor, Visitor)
	--: returns()
	walk_live_Live(value.live, visitor)
	walk_folder_Folder(value.folder, visitor)
end

function kinds.Recorded(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(recording.Recorded, recording.Recorded))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Recorded(value)
	--: is(value, recording.Recorded)
	--: returns(String)
	return watching.fields("Recorded", watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("count_pieces", watching.number_text(value.count_pieces)))
end

function kinds.Recorder(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(recording.Recorder, recording.Recorder))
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
			return watching.wrap_async_function(function(own_told) return own_record(kinds.Recording(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.Recorded(watcher)), watcher.began, function(result)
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
	return watching.fields("Recorder", watching.field("name", watching.quoted(value.name)) .. watching.field("has_pictures", watching.boolean_text(value.has_pictures)))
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
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.write" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.finish" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.cancel" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.make_separate" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.OtherEntry.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	elseif call.does == "live.On.picture" then
		live_watched.visit(call, live_visitor(visitor))
	elseif call.does == "live.On.sound" then
		live_watched.visit(call, live_visitor(visitor))
	elseif call.does == "live.On.missed" then
		live_watched.visit(call, live_visitor(visitor))
	elseif call.does == "live.Live.follow" then
		live_watched.visit(call, live_visitor(visitor))
	elseif call.does == "pictures.PictureSource.read" then
		pictures_watched.visit(call, pictures_visitor(visitor))
	elseif call.does == "films.GivenTexts.read" then
		films_watched.visit(call, films_visitor(visitor))
	elseif call.does == "saving.PictureSaver.save" then
		saving_watched.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.NewFile.begin_writing" then
		saving_watched.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.FilmSaver.save" then
		saving_watched.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.FilmCutter.cut" then
		saving_watched.visit(call, saving_visitor(visitor))
	elseif call.does == "saving.FilmCutter.join" then
		saving_watched.visit(call, saving_visitor(visitor))
	else
		walks.Recorder(call.on, visitor)
		walks.Recording(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.cancel" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.write" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.finish" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.cancel" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.make_separate" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.OtherEntry.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	elseif call.does == "live.On.picture" then
		return live_watched.to_text(call)
	elseif call.does == "live.On.sound" then
		return live_watched.to_text(call)
	elseif call.does == "live.On.missed" then
		return live_watched.to_text(call)
	elseif call.does == "live.Live.follow" then
		return live_watched.to_text(call)
	elseif call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "films.GivenTexts.read" then
		return films_watched.to_text(call)
	elseif call.does == "saving.PictureSaver.save" then
		return saving_watched.to_text(call)
	elseif call.does == "saving.NewFile.begin_writing" then
		return saving_watched.to_text(call)
	elseif call.does == "saving.FilmSaver.save" then
		return saving_watched.to_text(call)
	elseif call.does == "saving.FilmCutter.cut" then
		return saving_watched.to_text(call)
	elseif call.does == "saving.FilmCutter.join" then
		return saving_watched.to_text(call)
	else
		return texts.Recorder(call.on) .. ": record(" .. texts.Recording(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.Recorded))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
