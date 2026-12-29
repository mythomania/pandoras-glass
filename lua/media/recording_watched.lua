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

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "NewFile.content", "NewFileWriting.write", "PictureSaver.save", "PictureToSave.exif", "PictureToSave.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read", "Writing.write")
--: Recorder_record = { does = "recording.Recorder.record", on = recording.Recorder, given = recording.Recording, result = Optional(results.Result(watching.SeenWithLosses(recording.Recorded))) }
--: Call = OneOf(Recorder_record, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_give_up, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, folder_watched.NewFileWriting_write, folder_watched.NewFileWriting_finish, folder_watched.NewFileWriting_give_up, folder_watched.PlacedFile_remove, folder_watched.PlacedFile_rename, folder_watched.PlacedFile_move_to, folder_watched.PlacedFile_make_separate, folder_watched.Folder_list, folder_watched.Folder_find_one, folder_watched.Folder_add_file, folder_watched.Folder_add_file_in_pieces, folder_watched.Folder_add_same_file, folder_watched.Folder_add_folder, folder_watched.Folder_add_link, folder_watched.Folder_follow_changes, folder_watched.Subfolder_remove_if_empty, folder_watched.Subfolder_rename, folder_watched.Subfolder_move_to, folder_watched.Subfolder_list, folder_watched.Subfolder_find_one, folder_watched.Subfolder_add_file, folder_watched.Subfolder_add_file_in_pieces, folder_watched.Subfolder_add_same_file, folder_watched.Subfolder_add_folder, folder_watched.Subfolder_add_link, folder_watched.Subfolder_follow_changes, folder_watched.Link_remove, folder_watched.Other_remove, folder_watched.InAnother_remove_if_empty, folder_watched.InAnother_rename, folder_watched.InAnother_move_to, sounds_watched.Call, live_watched.On_picture, live_watched.On_sound, live_watched.On_missed, live_watched.Live_follow, pictures_watched.Call, films_watched.GivenTexts_read, saving_watched.PictureSaver_save, saving_watched.NewFile_begin_writing, saving_watched.FilmSaver_save, saving_watched.FilmCutter_cut, saving_watched.FilmCutter_join)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Recorder = Optional(Function({ recording.Recorder }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), Other = Optional(Function({ folder.Other }, {})), InAnother = Optional(Function({ folder.InAnother }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), On = Optional(Function({ live.On }, {})), Live = Optional(Function({ live.Live }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), GivenTexts = Optional(Function({ films.GivenTexts }, {})), PictureSaver = Optional(Function({ saving.PictureSaver }, {})), NewFile = Optional(Function({ saving.NewFile }, {})), FilmSaver = Optional(Function({ saving.FilmSaver }, {})), FilmCutter = Optional(Function({ saving.FilmCutter }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Recorder_originals = weak_map() --: is(Recorder_originals, Map(recording.Recorder, recording.Recorder))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(property_watcher, { Watcher }, { property_watched.Watcher })
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText }
end
--: is_function(property_visitor, { Visitor }, { property_watched.Visitor })

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(file_watcher, { Watcher }, { file_watched.Watcher })
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
--: is_function(file_visitor, { Visitor }, { file_watched.Visitor })

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(folder_watcher, { Watcher }, { folder_watched.Watcher })
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, Other = visitor.Other, InAnother = visitor.InAnother }
end
--: is_function(folder_visitor, { Visitor }, { folder_watched.Visitor })
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	folder_watched.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	return folder_watched.kinds.Folder(folder_watcher(watcher))
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	return { keeps_content = watcher.keeps_content }
end
--: is_function(images_watcher, { Watcher }, { images_watched.Watcher })

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(values_watcher, { Watcher }, { values_watched.Watcher })

local function sounds_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(sounds_watcher, { Watcher }, { sounds_watched.Watcher })
local function sounds_visitor(visitor)
	--: is(visitor, Visitor)
	return { SoundSource = visitor.SoundSource }
end
--: is_function(sounds_visitor, { Visitor }, { sounds_watched.Visitor })

local function live_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(live_watcher, { Watcher }, { live_watched.Watcher })
local function live_visitor(visitor)
	--: is(visitor, Visitor)
	return { SoundSource = visitor.SoundSource, On = visitor.On, Live = visitor.Live }
end
--: is_function(live_visitor, { Visitor }, { live_watched.Visitor })
local function walk_live_Live(value, visitor)
	--: is(value, live.Live)
	--: is(visitor, Visitor)
	live_watched.walks.Live(value, live_visitor(visitor))
end
local function kind_live_Live(watcher)
	--: is(watcher, Watcher)
	return live_watched.kinds.Live(live_watcher(watcher))
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(formulas_watcher, { Watcher }, { formulas_watched.Watcher })

local function pictures_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(pictures_watcher, { Watcher }, { pictures_watched.Watcher })
local function pictures_visitor(visitor)
	--: is(visitor, Visitor)
	return { PictureSource = visitor.PictureSource }
end
--: is_function(pictures_visitor, { Visitor }, { pictures_watched.Visitor })

local function films_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(films_watcher, { Watcher }, { films_watched.Watcher })
local function films_visitor(visitor)
	--: is(visitor, Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts }
end
--: is_function(films_visitor, { Visitor }, { films_watched.Visitor })

local function saving_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(saving_watcher, { Watcher }, { saving_watched.Watcher })
local function saving_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts, PictureSaver = visitor.PictureSaver, NewFile = visitor.NewFile, FilmSaver = visitor.FilmSaver, FilmCutter = visitor.FilmCutter }
end
--: is_function(saving_visitor, { Visitor }, { saving_watched.Visitor })
local function kind_saving_Exact(watcher)
	--: is(watcher, Watcher)
	return saving_watched.kinds.Exact(saving_watcher(watcher))
end

function kinds.PictureBits(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PictureBits, { Watcher }, { watching.Kind(recording.PictureBits, recording.PictureBits) })
function texts.PictureBits(value)
	--: is(value, recording.PictureBits)
	return watching.fields("PictureBits", watching.field("pictures", watching.number_text(value.pictures)))
end

function kinds.RecordingQuality(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.RecordingQuality, { Watcher }, { watching.Kind(recording.RecordingQuality, recording.RecordingQuality) })
function texts.RecordingQuality(value)
	--: is(value, recording.RecordingQuality)
		if value.is == "exact" then return saving_watched.texts.Exact(value)
		else return texts.PictureBits(value) end
end

function kinds.Recording(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, recording.Recording)
		return { live = kind_live_Live(watcher).unwrap(value.live), folder = kind_folder_Folder(watcher).unwrap(value.folder), seconds_per_piece = value.seconds_per_piece, quality = value.quality, pictures_per_second = value.pictures_per_second }
	end
	--: is_function(unwrap, { recording.Recording }, { recording.Recording })
	local function wrap(value)
		--: is(value, recording.Recording)
		return {
			live = kind_live_Live(watcher).wrap(value.live),
			folder = kind_folder_Folder(watcher).wrap(value.folder),
			seconds_per_piece = value.seconds_per_piece,
			quality = value.quality,
			pictures_per_second = value.pictures_per_second,
		}
	end
	--: is_function(wrap, { recording.Recording }, { recording.Recording })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Recording, { Watcher }, { watching.Kind(recording.Recording, recording.Recording) })
function texts.Recording(value)
	--: is(value, recording.Recording)
	return watching.fields("Recording", watching.field("live", live_watched.texts.Live(value.live)) .. watching.field("folder", folder_watched.texts.Folder(value.folder)) .. watching.field("seconds_per_piece", watching.number_text(value.seconds_per_piece)) .. watching.field("quality", texts.RecordingQuality(value.quality)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)))
end
function walks.Recording(value, visitor)
	--: is(value, recording.Recording)
	--: is(visitor, Visitor)
	walk_live_Live(value.live, visitor)
	walk_folder_Folder(value.folder, visitor)
end

function kinds.Recorded(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Recorded, { Watcher }, { watching.Kind(recording.Recorded, recording.Recorded) })
function texts.Recorded(value)
	--: is(value, recording.Recorded)
	return watching.fields("Recorded", watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("count_pieces", watching.number_text(value.count_pieces)))
end

function kinds.Recorder(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, recording.Recorder)
		return Recorder_originals[value] or value
	end
	--: is_function(unwrap, { recording.Recorder }, { recording.Recorder })
	local function wrap(value)
		--: is(value, recording.Recorder)
		local own_record = value.record
		local kept = {} --: is(kept, List(recording.Recorder))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			has_pictures = value.has_pictures,
			record = function(given, told)
			local given_noted = kinds.Recording(watcher).note(given)
			return watching.called(function(own_told) return own_record(kinds.Recording(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.Recorded(watcher)), watcher.began, function(result)
				local call = { does = "recording.Recorder.record", on = on(), given = given_noted, result = result } --: is(call, Recorder_record)
				return call
			end)(told)
		end,
		} --: is(wrapped, recording.Recorder)
		kept[1] = wrapped
		Recorder_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { recording.Recorder }, { recording.Recorder })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Recorder, { Watcher }, { watching.Kind(recording.Recorder, recording.Recorder) })
function texts.Recorder(value)
	--: is(value, recording.Recorder)
	return watching.fields("Recorder", watching.field("name", watching.quoted(value.name)) .. watching.field("has_pictures", watching.boolean_text(value.has_pictures)))
end
function walks.Recorder(value, visitor)
	--: is(value, recording.Recorder)
	--: is(visitor, Visitor)
	local take = visitor.Recorder
	if take then take(value) end
end

function M.Recorder(value, watcher)
	--: is(value, recording.Recorder)
	--: is(watcher, Watcher)
	return kinds.Recorder(watcher).wrap(value)
end
--: is_function(M.Recorder, { recording.Recorder, Watcher }, { recording.Recorder })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.give_up" then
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
	elseif call.does == "folder.NewFileWriting.give_up" then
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
	elseif call.does == "folder.Other.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.move_to" then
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
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.give_up" then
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
	elseif call.does == "folder.NewFileWriting.give_up" then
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
	elseif call.does == "folder.Other.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.move_to" then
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
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
