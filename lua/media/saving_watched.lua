-- From lua/media/saving.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local saving = require("media.saving")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")
local values = require("media.values")
local values_watched = require("media.values_watched")
local formulas = require("media.formulas")
local formulas_watched = require("media.formulas_watched")
local images = require("media.images")
local images_watched = require("media.images_watched")
local pictures = require("media.pictures")
local pictures_watched = require("media.pictures_watched")
local sounds = require("media.sounds")
local sounds_watched = require("media.sounds_watched")
local films = require("media.films")
local films_watched = require("media.films_watched")

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "PictureSaver.save", "PictureToSave.exif", "PictureToSave.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read", "Writing.write")
--: PictureToSave = { image = images_watched.Image, format = saving.PictureFormat, quality = saving.Quality, about = films_watched.About, exif = Optional(watching.Content), icc_profile = Optional(watching.Content) }
--: FilmToSave = { film = films_watched.Film, to = saving.NewFile, format = saving.FilmFormat, quality = saving.FilmQuality, pictures_per_second = Optional(Number), samples_per_second = Optional(Number), channels = Optional(Number) }
--: PictureSaver_save = { does = "saving.PictureSaver.save", on = saving.PictureSaver, given = PictureToSave, result = Optional(results.Result(watching.SeenWithLosses(watching.Content))) }
--: NewFile_begin_writing = { does = "saving.NewFile.begin_writing", on = saving.NewFile, given = file.Coming, result = Optional(results.Result(file.Writing)) }
--: FilmSaver_save = { does = "saving.FilmSaver.save", on = saving.FilmSaver, given = FilmToSave, result = Optional(results.Result(watching.SeenWithLosses(file.File))) }
--: FilmCutter_cut = { does = "saving.FilmCutter.cut", on = saving.FilmCutter, given = saving.FileToCut, result = Optional(results.Result(watching.SeenWithLosses(saving.Cut))) }
--: FilmCutter_join = { does = "saving.FilmCutter.join", on = saving.FilmCutter, given = saving.FilesToJoin, result = Optional(results.Result(watching.SeenWithLosses(file.File))) }
--: Call = OneOf(PictureSaver_save, NewFile_begin_writing, FilmSaver_save, FilmCutter_cut, FilmCutter_join, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_give_up, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, pictures_watched.Call, sounds_watched.Call, films_watched.GivenTexts_read)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { PictureSaver = Optional(Function({ saving.PictureSaver }, {})), NewFile = Optional(Function({ saving.NewFile }, {})), FilmSaver = Optional(Function({ saving.FilmSaver }, {})), FilmCutter = Optional(Function({ saving.FilmCutter }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), GivenTexts = Optional(Function({ films.GivenTexts }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local PictureSaver_originals = weak_map() --: is(PictureSaver_originals, Map(saving.PictureSaver, saving.PictureSaver))
local NewFile_originals = weak_map() --: is(NewFile_originals, Map(saving.NewFile, saving.NewFile))
local FilmSaver_originals = weak_map() --: is(FilmSaver_originals, Map(saving.FilmSaver, saving.FilmSaver))
local FilmCutter_originals = weak_map() --: is(FilmCutter_originals, Map(saving.FilmCutter, saving.FilmCutter))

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
local function kind_file_Coming(watcher)
	--: is(watcher, Watcher)
	return file_watched.kinds.Coming(file_watcher(watcher))
end
local function walk_file_Writing(value, visitor)
	--: is(value, file.Writing)
	--: is(visitor, Visitor)
	file_watched.walks.Writing(value, file_visitor(visitor))
end
local function kind_file_Writing(watcher)
	--: is(watcher, Watcher)
	return file_watched.kinds.Writing(file_watcher(watcher))
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	file_watched.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	return file_watched.kinds.File(file_watcher(watcher))
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(values_watcher, { Watcher }, { values_watched.Watcher })

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(formulas_watcher, { Watcher }, { formulas_watched.Watcher })

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	return { keeps_content = watcher.keeps_content }
end
--: is_function(images_watcher, { Watcher }, { images_watched.Watcher })
local function kind_images_Image(watcher)
	--: is(watcher, Watcher)
	return images_watched.kinds.Image(images_watcher(watcher))
end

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
local function kind_films_About(watcher)
	--: is(watcher, Watcher)
	return films_watched.kinds.About(films_watcher(watcher))
end
local function walk_films_Film(value, visitor)
	--: is(value, films_watched.Film)
	--: is(visitor, Visitor)
	films_watched.walks.Film(value, films_visitor(visitor))
end
local function kind_films_Film(watcher)
	--: is(watcher, Watcher)
	return films_watched.kinds.Film(films_watcher(watcher))
end

function kinds.PictureFormat(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PictureFormat, { Watcher }, { watching.Kind(saving.PictureFormat, saving.PictureFormat) })
function texts.PictureFormat(value)
	--: is(value, saving.PictureFormat)
	return watching.fields("PictureFormat", watching.field("name", watching.quoted(value.name)) .. watching.field("ending", watching.quoted(value.ending)) .. watching.field("bits", watching.number_text(value.bits)) .. watching.field("has_opacity", watching.boolean_text(value.has_opacity)) .. watching.field("can_be_exact", watching.boolean_text(value.can_be_exact)) .. watching.field("can_be_smaller", watching.boolean_text(value.can_be_smaller)))
end

function kinds.Exact(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Exact, { Watcher }, { watching.Kind(saving.Exact, saving.Exact) })
function texts.Exact(_)
	--: is(_, saving.Exact)
	return "Exact"
end

function kinds.AtMost(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AtMost, { Watcher }, { watching.Kind(saving.AtMost, saving.AtMost) })
function texts.AtMost(value)
	--: is(value, saving.AtMost)
	return watching.fields("AtMost", watching.field("bytes", watching.number_text(value.bytes)))
end

function kinds.Alike(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Alike, { Watcher }, { watching.Kind(saving.Alike, saving.Alike) })
function texts.Alike(value)
	--: is(value, saving.Alike)
	return watching.fields("Alike", watching.field("similarity", watching.number_text(value.similarity)))
end

function kinds.Quality(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Quality, { Watcher }, { watching.Kind(saving.Quality, saving.Quality) })
function texts.Quality(value)
	--: is(value, saving.Quality)
		if value.is == "exact" then return texts.Exact(value)
		elseif value.is == "at most" then return texts.AtMost(value)
		else return texts.Alike(value) end
end

function kinds.PictureToSave(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, saving.PictureToSave)
		local own = { image = kind_images_Image(watcher).note(value.image), format = value.format, quality = value.quality, about = kind_films_About(watcher).note(value.about), exif = watching.optional(watching.content(keeps(watcher, "PictureToSave.exif"))).note(value.exif), icc_profile = watching.optional(watching.content(keeps(watcher, "PictureToSave.icc_profile"))).note(value.icc_profile) } --: is(own, PictureToSave)
		return own
	end
	--: is_function(note, { saving.PictureToSave }, { PictureToSave })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.PictureToSave, { Watcher }, { watching.Kind(saving.PictureToSave, PictureToSave) })
function texts.PictureToSave(value)
	--: is(value, PictureToSave)
	return watching.fields("PictureToSave", watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("format", texts.PictureFormat(value.format)) .. watching.field("quality", texts.Quality(value.quality)) .. watching.field("about", films_watched.texts.About(value.about)) .. watching.field("exif", watching.optional_text(watching.content_text)(value.exif)) .. watching.field("icc_profile", watching.optional_text(watching.content_text)(value.icc_profile)))
end

function kinds.PictureSaver(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, saving.PictureSaver)
		return PictureSaver_originals[value] or value
	end
	--: is_function(unwrap, { saving.PictureSaver }, { saving.PictureSaver })
	local function wrap(value)
		--: is(value, saving.PictureSaver)
		local own_save = value.save
		local kept = {} --: is(kept, List(saving.PictureSaver))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			save = function(given, told)
			local given_noted = kinds.PictureToSave(watcher).note(given)
			return watching.called(function(own_told) return own_save(kinds.PictureToSave(watcher).unwrap(given), own_told) end, watching.with_losses(watching.content(keeps(watcher, "PictureSaver.save"))), watcher.began, function(result)
				local call = { does = "saving.PictureSaver.save", on = on(), given = given_noted, result = result } --: is(call, PictureSaver_save)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.PictureSaver)
		kept[1] = wrapped
		PictureSaver_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { saving.PictureSaver }, { saving.PictureSaver })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.PictureSaver, { Watcher }, { watching.Kind(saving.PictureSaver, saving.PictureSaver) })
function texts.PictureSaver(value)
	--: is(value, saving.PictureSaver)
	return watching.fields("PictureSaver", watching.field("name", watching.quoted(value.name)) .. watching.field("formats", watching.list_text(texts.PictureFormat)(value.formats)))
end
function walks.PictureSaver(value, visitor)
	--: is(value, saving.PictureSaver)
	--: is(visitor, Visitor)
	local take = visitor.PictureSaver
	if take then take(value) end
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, saving.NewFile)
		return NewFile_originals[value] or value
	end
	--: is_function(unwrap, { saving.NewFile }, { saving.NewFile })
	local function wrap(value)
		--: is(value, saving.NewFile)
		local own_begin_writing = value.begin_writing
		local kept = {} --: is(kept, List(saving.NewFile))
		local function on() return kept[1] or value end
		local wrapped = {
			begin_writing = function(given, told)
			local given_noted = kind_file_Coming(watcher).note(given)
			return watching.called(function(own_told) return own_begin_writing(kind_file_Coming(watcher).unwrap(given), own_told) end, kind_file_Writing(watcher), watcher.began, function(result)
				local call = { does = "saving.NewFile.begin_writing", on = on(), given = given_noted, result = result } --: is(call, NewFile_begin_writing)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.NewFile)
		kept[1] = wrapped
		NewFile_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { saving.NewFile }, { saving.NewFile })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(saving.NewFile, saving.NewFile) })
function texts.NewFile(_)
	--: is(_, saving.NewFile)
	return "NewFile"
end
function walks.NewFile(value, visitor)
	--: is(value, saving.NewFile)
	--: is(visitor, Visitor)
	local take = visitor.NewFile
	if take then take(value) end
end

function kinds.FilmFormat(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.FilmFormat, { Watcher }, { watching.Kind(saving.FilmFormat, saving.FilmFormat) })
function texts.FilmFormat(value)
	--: is(value, saving.FilmFormat)
	return watching.fields("FilmFormat", watching.field("name", watching.quoted(value.name)) .. watching.field("ending", watching.quoted(value.ending)) .. watching.field("has_picture", watching.boolean_text(value.has_picture)) .. watching.field("has_opacity", watching.boolean_text(value.has_opacity)) .. watching.field("most_sounds", watching.number_text(value.most_sounds)) .. watching.field("has_subtitles", watching.boolean_text(value.has_subtitles)) .. watching.field("has_chapters", watching.boolean_text(value.has_chapters)) .. watching.field("has_cover", watching.boolean_text(value.has_cover)) .. watching.field("can_be_exact", watching.boolean_text(value.can_be_exact)) .. watching.field("can_be_smaller", watching.boolean_text(value.can_be_smaller)) .. watching.field("picture_bits", watching.number_text(value.picture_bits)) .. watching.field("sample_bits", watching.number_text(value.sample_bits)))
end

function kinds.BitsPerSecond(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.BitsPerSecond, { Watcher }, { watching.Kind(saving.BitsPerSecond, saving.BitsPerSecond) })
function texts.BitsPerSecond(value)
	--: is(value, saving.BitsPerSecond)
	return watching.fields("BitsPerSecond", watching.field("pictures", watching.number_text(value.pictures)) .. watching.field("each_sound", watching.number_text(value.each_sound)))
end

function kinds.FilmQuality(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.FilmQuality, { Watcher }, { watching.Kind(saving.FilmQuality, saving.FilmQuality) })
function texts.FilmQuality(value)
	--: is(value, saving.FilmQuality)
		if value.is == "exact" then return texts.Exact(value)
		elseif value.is == "at most" then return texts.AtMost(value)
		elseif value.is == "bits per second" then return texts.BitsPerSecond(value)
		else return texts.Alike(value) end
end

function kinds.FilmToSave(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, saving.FilmToSave)
		local own = { film = kind_films_Film(watcher).note(value.film), to = value.to, format = value.format, quality = value.quality, pictures_per_second = value.pictures_per_second, samples_per_second = value.samples_per_second, channels = value.channels } --: is(own, FilmToSave)
		return own
	end
	--: is_function(note, { saving.FilmToSave }, { FilmToSave })
	local function unwrap(value)
		--: is(value, saving.FilmToSave)
		return { film = kind_films_Film(watcher).unwrap(value.film), to = kinds.NewFile(watcher).unwrap(value.to), format = value.format, quality = value.quality, pictures_per_second = value.pictures_per_second, samples_per_second = value.samples_per_second, channels = value.channels }
	end
	--: is_function(unwrap, { saving.FilmToSave }, { saving.FilmToSave })
	local function wrap(value)
		--: is(value, saving.FilmToSave)
		return {
			film = kind_films_Film(watcher).wrap(value.film),
			to = kinds.NewFile(watcher).wrap(value.to),
			format = value.format,
			quality = value.quality,
			pictures_per_second = value.pictures_per_second,
			samples_per_second = value.samples_per_second,
			channels = value.channels,
		}
	end
	--: is_function(wrap, { saving.FilmToSave }, { saving.FilmToSave })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.FilmToSave, { Watcher }, { watching.Kind(saving.FilmToSave, FilmToSave) })
function texts.FilmToSave(value)
	--: is(value, FilmToSave)
	return watching.fields("FilmToSave", watching.field("film", films_watched.texts.Film(value.film)) .. watching.field("to", texts.NewFile(value.to)) .. watching.field("format", texts.FilmFormat(value.format)) .. watching.field("quality", texts.FilmQuality(value.quality)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)) .. watching.field("samples_per_second", watching.optional_text(watching.number_text)(value.samples_per_second)) .. watching.field("channels", watching.optional_text(watching.number_text)(value.channels)))
end
function walks.FilmToSave(value, visitor)
	--: is(value, FilmToSave)
	--: is(visitor, Visitor)
	walk_films_Film(value.film, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.FilmSaver(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, saving.FilmSaver)
		return FilmSaver_originals[value] or value
	end
	--: is_function(unwrap, { saving.FilmSaver }, { saving.FilmSaver })
	local function wrap(value)
		--: is(value, saving.FilmSaver)
		local own_save = value.save
		local kept = {} --: is(kept, List(saving.FilmSaver))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			save = function(given, told)
			local given_noted = kinds.FilmToSave(watcher).note(given)
			return watching.called(function(own_told) return own_save(kinds.FilmToSave(watcher).unwrap(given), own_told) end, watching.with_losses(kind_file_File(watcher)), watcher.began, function(result)
				local call = { does = "saving.FilmSaver.save", on = on(), given = given_noted, result = result } --: is(call, FilmSaver_save)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.FilmSaver)
		kept[1] = wrapped
		FilmSaver_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { saving.FilmSaver }, { saving.FilmSaver })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.FilmSaver, { Watcher }, { watching.Kind(saving.FilmSaver, saving.FilmSaver) })
function texts.FilmSaver(value)
	--: is(value, saving.FilmSaver)
	return watching.fields("FilmSaver", watching.field("name", watching.quoted(value.name)) .. watching.field("formats", watching.list_text(texts.FilmFormat)(value.formats)))
end
function walks.FilmSaver(value, visitor)
	--: is(value, saving.FilmSaver)
	--: is(visitor, Visitor)
	local take = visitor.FilmSaver
	if take then take(value) end
end

function kinds.FileToCut(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, saving.FileToCut)
		return { file = kind_file_File(watcher).unwrap(value.file), to = kinds.NewFile(watcher).unwrap(value.to), from_seconds = value.from_seconds, to_seconds = value.to_seconds }
	end
	--: is_function(unwrap, { saving.FileToCut }, { saving.FileToCut })
	local function wrap(value)
		--: is(value, saving.FileToCut)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			to = kinds.NewFile(watcher).wrap(value.to),
			from_seconds = value.from_seconds,
			to_seconds = value.to_seconds,
		}
	end
	--: is_function(wrap, { saving.FileToCut }, { saving.FileToCut })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.FileToCut, { Watcher }, { watching.Kind(saving.FileToCut, saving.FileToCut) })
function texts.FileToCut(value)
	--: is(value, saving.FileToCut)
	return watching.fields("FileToCut", watching.field("file", file_watched.texts.File(value.file)) .. watching.field("to", texts.NewFile(value.to)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("to_seconds", watching.number_text(value.to_seconds)))
end
function walks.FileToCut(value, visitor)
	--: is(value, saving.FileToCut)
	--: is(visitor, Visitor)
	walk_file_File(value.file, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.Cut(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, saving.Cut)
		return { file = kind_file_File(watcher).unwrap(value.file), from_seconds = value.from_seconds, to_seconds = value.to_seconds }
	end
	--: is_function(unwrap, { saving.Cut }, { saving.Cut })
	local function wrap(value)
		--: is(value, saving.Cut)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			from_seconds = value.from_seconds,
			to_seconds = value.to_seconds,
		}
	end
	--: is_function(wrap, { saving.Cut }, { saving.Cut })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Cut, { Watcher }, { watching.Kind(saving.Cut, saving.Cut) })
function texts.Cut(value)
	--: is(value, saving.Cut)
	return watching.fields("Cut", watching.field("file", file_watched.texts.File(value.file)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("to_seconds", watching.number_text(value.to_seconds)))
end
function walks.Cut(value, visitor)
	--: is(value, saving.Cut)
	--: is(visitor, Visitor)
	walk_file_File(value.file, visitor)
end

function kinds.FilesToJoin(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, saving.FilesToJoin)
		return { files = watching.list(kind_file_File(watcher)).unwrap(value.files), to = kinds.NewFile(watcher).unwrap(value.to) }
	end
	--: is_function(unwrap, { saving.FilesToJoin }, { saving.FilesToJoin })
	local function wrap(value)
		--: is(value, saving.FilesToJoin)
		return {
			files = watching.list(kind_file_File(watcher)).wrap(value.files),
			to = kinds.NewFile(watcher).wrap(value.to),
		}
	end
	--: is_function(wrap, { saving.FilesToJoin }, { saving.FilesToJoin })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.FilesToJoin, { Watcher }, { watching.Kind(saving.FilesToJoin, saving.FilesToJoin) })
function texts.FilesToJoin(value)
	--: is(value, saving.FilesToJoin)
	return watching.fields("FilesToJoin", watching.field("files", watching.list_text(file_watched.texts.File)(value.files)) .. watching.field("to", texts.NewFile(value.to)))
end
function walks.FilesToJoin(value, visitor)
	--: is(value, saving.FilesToJoin)
	--: is(visitor, Visitor)
	watching.walk_list(walk_file_File)(value.files, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.FilmCutter(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, saving.FilmCutter)
		return FilmCutter_originals[value] or value
	end
	--: is_function(unwrap, { saving.FilmCutter }, { saving.FilmCutter })
	local function wrap(value)
		--: is(value, saving.FilmCutter)
		local own_cut = value.cut
		local own_join = value.join
		local kept = {} --: is(kept, List(saving.FilmCutter))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			cut = function(given, told)
			local given_noted = kinds.FileToCut(watcher).note(given)
			return watching.called(function(own_told) return own_cut(kinds.FileToCut(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.Cut(watcher)), watcher.began, function(result)
				local call = { does = "saving.FilmCutter.cut", on = on(), given = given_noted, result = result } --: is(call, FilmCutter_cut)
				return call
			end)(told)
		end,
			join = function(given, told)
			local given_noted = kinds.FilesToJoin(watcher).note(given)
			return watching.called(function(own_told) return own_join(kinds.FilesToJoin(watcher).unwrap(given), own_told) end, watching.with_losses(kind_file_File(watcher)), watcher.began, function(result)
				local call = { does = "saving.FilmCutter.join", on = on(), given = given_noted, result = result } --: is(call, FilmCutter_join)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.FilmCutter)
		kept[1] = wrapped
		FilmCutter_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { saving.FilmCutter }, { saving.FilmCutter })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.FilmCutter, { Watcher }, { watching.Kind(saving.FilmCutter, saving.FilmCutter) })
function texts.FilmCutter(value)
	--: is(value, saving.FilmCutter)
	return watching.fields("FilmCutter", watching.field("name", watching.quoted(value.name)) .. watching.field("formats", watching.list_text(watching.quoted)(value.formats)))
end
function walks.FilmCutter(value, visitor)
	--: is(value, saving.FilmCutter)
	--: is(visitor, Visitor)
	local take = visitor.FilmCutter
	if take then take(value) end
end

function M.PictureSaver(value, watcher)
	--: is(value, saving.PictureSaver)
	--: is(watcher, Watcher)
	return kinds.PictureSaver(watcher).wrap(value)
end
--: is_function(M.PictureSaver, { saving.PictureSaver, Watcher }, { saving.PictureSaver })

function M.NewFile(value, watcher)
	--: is(value, saving.NewFile)
	--: is(watcher, Watcher)
	return kinds.NewFile(watcher).wrap(value)
end
--: is_function(M.NewFile, { saving.NewFile, Watcher }, { saving.NewFile })

function M.FilmSaver(value, watcher)
	--: is(value, saving.FilmSaver)
	--: is(watcher, Watcher)
	return kinds.FilmSaver(watcher).wrap(value)
end
--: is_function(M.FilmSaver, { saving.FilmSaver, Watcher }, { saving.FilmSaver })

function M.FilmCutter(value, watcher)
	--: is(value, saving.FilmCutter)
	--: is(watcher, Watcher)
	return kinds.FilmCutter(watcher).wrap(value)
end
--: is_function(M.FilmCutter, { saving.FilmCutter, Watcher }, { saving.FilmCutter })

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
	elseif call.does == "pictures.PictureSource.read" then
		pictures_watched.visit(call, pictures_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	elseif call.does == "films.GivenTexts.read" then
		films_watched.visit(call, films_visitor(visitor))
	elseif call.does == "saving.PictureSaver.save" then
		walks.PictureSaver(call.on, visitor)
	elseif call.does == "saving.NewFile.begin_writing" then
		walks.NewFile(call.on, visitor)
		watching.walk_result(walk_file_Writing)(call.result, visitor)
	elseif call.does == "saving.FilmSaver.save" then
		walks.FilmSaver(call.on, visitor)
		walks.FilmToSave(call.given, visitor)
		watching.walk_result(watching.walk_losses(walk_file_File))(call.result, visitor)
	elseif call.does == "saving.FilmCutter.cut" then
		walks.FilmCutter(call.on, visitor)
		walks.FileToCut(call.given, visitor)
		watching.walk_result(watching.walk_losses(walks.Cut))(call.result, visitor)
	else
		walks.FilmCutter(call.on, visitor)
		walks.FilesToJoin(call.given, visitor)
		watching.walk_result(watching.walk_losses(walk_file_File))(call.result, visitor)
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
	elseif call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	elseif call.does == "films.GivenTexts.read" then
		return films_watched.to_text(call)
	elseif call.does == "saving.PictureSaver.save" then
		return texts.PictureSaver(call.on) .. ": save(" .. texts.PictureToSave(call.given) .. ")" .. watching.result_text(watching.losses_text(watching.content_text))(call.result)
	elseif call.does == "saving.NewFile.begin_writing" then
		return texts.NewFile(call.on) .. ": begin_writing(" .. file_watched.texts.Coming(call.given) .. ")" .. watching.result_text(file_watched.texts.Writing)(call.result)
	elseif call.does == "saving.FilmSaver.save" then
		return texts.FilmSaver(call.on) .. ": save(" .. texts.FilmToSave(call.given) .. ")" .. watching.result_text(watching.losses_text(file_watched.texts.File))(call.result)
	elseif call.does == "saving.FilmCutter.cut" then
		return texts.FilmCutter(call.on) .. ": cut(" .. texts.FileToCut(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.Cut))(call.result)
	else
		return texts.FilmCutter(call.on) .. ": join(" .. texts.FilesToJoin(call.given) .. ")" .. watching.result_text(watching.losses_text(file_watched.texts.File))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
