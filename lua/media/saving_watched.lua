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

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "PictureSaver.save", "PictureToSave.exif", "PictureToSave.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read", "Writing.write")
--: PictureToSave = { image = images_watched.Image, format = saving.PictureFormat, quality = saving.Quality, about = films_watched.About, exif = Optional(watching.Content), icc_profile = Optional(watching.Content) }
--: FilmToSave = { film = films_watched.Film, to = saving.NewFile, format = saving.FilmFormat, quality = saving.FilmQuality, pictures_per_second = Optional(Number), samples_per_second = Optional(Number), channels = Optional(Number) }
--: PictureSaver_save = { does = "saving.PictureSaver.save", on = saving.PictureSaver, given = PictureToSave, result = Optional(results.Result(watching.ObservedWithDataLosses(watching.Content))) }
--: NewFile_begin_writing = { does = "saving.NewFile.begin_writing", on = saving.NewFile, given = file.ExpectedContentSize, result = Optional(results.Result(file.Writing)) }
--: FilmSaver_save = { does = "saving.FilmSaver.save", on = saving.FilmSaver, given = FilmToSave, result = Optional(results.Result(watching.ObservedWithDataLosses(file.File))) }
--: FilmCutter_cut = { does = "saving.FilmCutter.cut", on = saving.FilmCutter, given = saving.FileToCut, result = Optional(results.Result(watching.ObservedWithDataLosses(saving.Cut))) }
--: FilmCutter_join = { does = "saving.FilmCutter.join", on = saving.FilmCutter, given = saving.FilesToJoin, result = Optional(results.Result(watching.ObservedWithDataLosses(file.File))) }
--: Call = OneOf(PictureSaver_save, NewFile_begin_writing, FilmSaver_save, FilmCutter_cut, FilmCutter_join, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_cancel, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, pictures_watched.Call, sounds_watched.Call, films_watched.GivenTexts_read)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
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
local function kind_file_ExpectedContentSize(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(file.ExpectedContentSize, file.ExpectedContentSize))
	return file_watched.kinds.ExpectedContentSize(file_watcher(watcher))
end
local function walk_file_Writing(value, visitor)
	--: is(value, file.Writing)
	--: is(visitor, Visitor)
	--: returns()
	file_watched.walks.Writing(value, file_visitor(visitor))
end
local function kind_file_Writing(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(file.Writing, file.Writing))
	return file_watched.kinds.Writing(file_watcher(watcher))
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	file_watched.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(file.File, file.File))
	return file_watched.kinds.File(file_watcher(watcher))
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(values_watched.Watcher)
	return {  }
end

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(formulas_watched.Watcher)
	return {  }
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(images_watched.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_images_Image(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Image, images_watched.Image))
	return images_watched.kinds.Image(images_watcher(watcher))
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
local function kind_films_About(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.About, films_watched.About))
	return films_watched.kinds.About(films_watcher(watcher))
end
local function walk_films_Film(value, visitor)
	--: is(value, films_watched.Film)
	--: is(visitor, Visitor)
	--: returns()
	films_watched.walks.Film(value, films_visitor(visitor))
end
local function kind_films_Film(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Film, films_watched.Film))
	return films_watched.kinds.Film(films_watcher(watcher))
end

function kinds.PictureFormat(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.PictureFormat, saving.PictureFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PictureFormat(value)
	--: is(value, saving.PictureFormat)
	--: returns(String)
	return watching.fields("PictureFormat", watching.field("name", watching.quoted(value.name)) .. watching.field("ending", watching.quoted(value.ending)) .. watching.field("bits", watching.number_text(value.bits)) .. watching.field("has_opacity", watching.boolean_text(value.has_opacity)) .. watching.field("can_be_exact", watching.boolean_text(value.can_be_exact)) .. watching.field("can_be_smaller", watching.boolean_text(value.can_be_smaller)))
end

function kinds.Exact(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.Exact, saving.Exact))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Exact(_)
	--: is(_, saving.Exact)
	--: returns(String)
	return "Exact"
end

function kinds.AtMost(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.AtMost, saving.AtMost))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AtMost(value)
	--: is(value, saving.AtMost)
	--: returns(String)
	return watching.fields("AtMost", watching.field("bytes", watching.number_text(value.bytes)))
end

function kinds.Alike(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.Alike, saving.Alike))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Alike(value)
	--: is(value, saving.Alike)
	--: returns(String)
	return watching.fields("Alike", watching.field("similarity", watching.number_text(value.similarity)))
end

function kinds.Quality(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.Quality, saving.Quality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Quality(value)
	--: is(value, saving.Quality)
	--: returns(String)
		if value.discriminator == "exact" then return texts.Exact(value)
		elseif value.discriminator == "at most" then return texts.AtMost(value)
		else return texts.Alike(value) end
end

function kinds.PictureToSave(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.PictureToSave, PictureToSave))
	local function create_observed_value(value)
		--: is(value, saving.PictureToSave)
		--: returns(PictureToSave)
		local own = { image = kind_images_Image(watcher).create_observed_value(value.image), format = value.format, quality = value.quality, about = kind_films_About(watcher).create_observed_value(value.about), exif = watching.optional(watching.content(keeps(watcher, "PictureToSave.exif"))).create_observed_value(value.exif), icc_profile = watching.optional(watching.content(keeps(watcher, "PictureToSave.icc_profile"))).create_observed_value(value.icc_profile) } --: is(own, PictureToSave)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PictureToSave(value)
	--: is(value, PictureToSave)
	--: returns(String)
	return watching.fields("PictureToSave", watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("format", texts.PictureFormat(value.format)) .. watching.field("quality", texts.Quality(value.quality)) .. watching.field("about", films_watched.texts.About(value.about)) .. watching.field("exif", watching.optional_text(watching.content_text)(value.exif)) .. watching.field("icc_profile", watching.optional_text(watching.content_text)(value.icc_profile)))
end

function kinds.PictureSaver(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.PictureSaver, saving.PictureSaver))
	local function unwrap(value)
		--: is(value, saving.PictureSaver)
		--: returns(saving.PictureSaver)
		return PictureSaver_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.PictureSaver)
		--: returns(saving.PictureSaver)
		local own_save = value.save
		local kept = {} --: is(kept, List(saving.PictureSaver))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			save = function(given, told)
			local given_noted = kinds.PictureToSave(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_save(kinds.PictureToSave(watcher).unwrap(given), own_told) end, watching.with_losses(watching.content(keeps(watcher, "PictureSaver.save"))), watcher.began, function(result)
				local call = { does = "saving.PictureSaver.save", on = on(), given = given_noted, result = result } --: is(call, PictureSaver_save)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.PictureSaver)
		kept[1] = wrapped
		PictureSaver_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PictureSaver(value)
	--: is(value, saving.PictureSaver)
	--: returns(String)
	return watching.fields("PictureSaver", watching.field("name", watching.quoted(value.name)) .. watching.field("formats", watching.list_text(texts.PictureFormat)(value.formats)))
end
function walks.PictureSaver(value, visitor)
	--: is(value, saving.PictureSaver)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PictureSaver
	if take then take(value) end
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.NewFile, saving.NewFile))
	local function unwrap(value)
		--: is(value, saving.NewFile)
		--: returns(saving.NewFile)
		return NewFile_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.NewFile)
		--: returns(saving.NewFile)
		local own_begin_writing = value.begin_writing
		local kept = {} --: is(kept, List(saving.NewFile))
		local function on() return kept[1] or value end
		local wrapped = {
			begin_writing = function(given, told)
			local given_noted = kind_file_ExpectedContentSize(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_begin_writing(kind_file_ExpectedContentSize(watcher).unwrap(given), own_told) end, kind_file_Writing(watcher), watcher.began, function(result)
				local call = { does = "saving.NewFile.begin_writing", on = on(), given = given_noted, result = result } --: is(call, NewFile_begin_writing)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.NewFile)
		kept[1] = wrapped
		NewFile_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NewFile(_)
	--: is(_, saving.NewFile)
	--: returns(String)
	return "NewFile"
end
function walks.NewFile(value, visitor)
	--: is(value, saving.NewFile)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NewFile
	if take then take(value) end
end

function kinds.FilmFormat(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.FilmFormat, saving.FilmFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FilmFormat(value)
	--: is(value, saving.FilmFormat)
	--: returns(String)
	return watching.fields("FilmFormat", watching.field("name", watching.quoted(value.name)) .. watching.field("ending", watching.quoted(value.ending)) .. watching.field("has_picture", watching.boolean_text(value.has_picture)) .. watching.field("has_opacity", watching.boolean_text(value.has_opacity)) .. watching.field("most_sounds", watching.number_text(value.most_sounds)) .. watching.field("has_subtitles", watching.boolean_text(value.has_subtitles)) .. watching.field("has_chapters", watching.boolean_text(value.has_chapters)) .. watching.field("has_cover", watching.boolean_text(value.has_cover)) .. watching.field("can_be_exact", watching.boolean_text(value.can_be_exact)) .. watching.field("can_be_smaller", watching.boolean_text(value.can_be_smaller)) .. watching.field("picture_bits", watching.number_text(value.picture_bits)) .. watching.field("sample_bits", watching.number_text(value.sample_bits)))
end

function kinds.BitsPerSecond(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.BitsPerSecond, saving.BitsPerSecond))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.BitsPerSecond(value)
	--: is(value, saving.BitsPerSecond)
	--: returns(String)
	return watching.fields("BitsPerSecond", watching.field("pictures", watching.number_text(value.pictures)) .. watching.field("each_sound", watching.number_text(value.each_sound)))
end

function kinds.FilmQuality(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(saving.FilmQuality, saving.FilmQuality))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FilmQuality(value)
	--: is(value, saving.FilmQuality)
	--: returns(String)
		if value.discriminator == "exact" then return texts.Exact(value)
		elseif value.discriminator == "at most" then return texts.AtMost(value)
		elseif value.discriminator == "bits per second" then return texts.BitsPerSecond(value)
		else return texts.Alike(value) end
end

function kinds.FilmToSave(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.FilmToSave, FilmToSave))
	local function create_observed_value(value)
		--: is(value, saving.FilmToSave)
		--: returns(FilmToSave)
		local own = { film = kind_films_Film(watcher).create_observed_value(value.film), to = value.to, format = value.format, quality = value.quality, pictures_per_second = value.pictures_per_second, samples_per_second = value.samples_per_second, channels = value.channels } --: is(own, FilmToSave)
		return own
	end
	local function unwrap(value)
		--: is(value, saving.FilmToSave)
		--: returns(saving.FilmToSave)
		return { film = kind_films_Film(watcher).unwrap(value.film), to = kinds.NewFile(watcher).unwrap(value.to), format = value.format, quality = value.quality, pictures_per_second = value.pictures_per_second, samples_per_second = value.samples_per_second, channels = value.channels }
	end
	local function wrap(value)
		--: is(value, saving.FilmToSave)
		--: returns(saving.FilmToSave)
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
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.FilmToSave(value)
	--: is(value, FilmToSave)
	--: returns(String)
	return watching.fields("FilmToSave", watching.field("film", films_watched.texts.Film(value.film)) .. watching.field("to", texts.NewFile(value.to)) .. watching.field("format", texts.FilmFormat(value.format)) .. watching.field("quality", texts.FilmQuality(value.quality)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)) .. watching.field("samples_per_second", watching.optional_text(watching.number_text)(value.samples_per_second)) .. watching.field("channels", watching.optional_text(watching.number_text)(value.channels)))
end
function walks.FilmToSave(value, visitor)
	--: is(value, FilmToSave)
	--: is(visitor, Visitor)
	--: returns()
	walk_films_Film(value.film, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.FilmSaver(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.FilmSaver, saving.FilmSaver))
	local function unwrap(value)
		--: is(value, saving.FilmSaver)
		--: returns(saving.FilmSaver)
		return FilmSaver_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.FilmSaver)
		--: returns(saving.FilmSaver)
		local own_save = value.save
		local kept = {} --: is(kept, List(saving.FilmSaver))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			save = function(given, told)
			local given_noted = kinds.FilmToSave(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_save(kinds.FilmToSave(watcher).unwrap(given), own_told) end, watching.with_losses(kind_file_File(watcher)), watcher.began, function(result)
				local call = { does = "saving.FilmSaver.save", on = on(), given = given_noted, result = result } --: is(call, FilmSaver_save)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.FilmSaver)
		kept[1] = wrapped
		FilmSaver_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FilmSaver(value)
	--: is(value, saving.FilmSaver)
	--: returns(String)
	return watching.fields("FilmSaver", watching.field("name", watching.quoted(value.name)) .. watching.field("formats", watching.list_text(texts.FilmFormat)(value.formats)))
end
function walks.FilmSaver(value, visitor)
	--: is(value, saving.FilmSaver)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.FilmSaver
	if take then take(value) end
end

function kinds.FileToCut(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.FileToCut, saving.FileToCut))
	local function unwrap(value)
		--: is(value, saving.FileToCut)
		--: returns(saving.FileToCut)
		return { file = kind_file_File(watcher).unwrap(value.file), to = kinds.NewFile(watcher).unwrap(value.to), from_seconds = value.from_seconds, to_seconds = value.to_seconds }
	end
	local function wrap(value)
		--: is(value, saving.FileToCut)
		--: returns(saving.FileToCut)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			to = kinds.NewFile(watcher).wrap(value.to),
			from_seconds = value.from_seconds,
			to_seconds = value.to_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FileToCut(value)
	--: is(value, saving.FileToCut)
	--: returns(String)
	return watching.fields("FileToCut", watching.field("file", file_watched.texts.File(value.file)) .. watching.field("to", texts.NewFile(value.to)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("to_seconds", watching.number_text(value.to_seconds)))
end
function walks.FileToCut(value, visitor)
	--: is(value, saving.FileToCut)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.Cut(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.Cut, saving.Cut))
	local function unwrap(value)
		--: is(value, saving.Cut)
		--: returns(saving.Cut)
		return { file = kind_file_File(watcher).unwrap(value.file), from_seconds = value.from_seconds, to_seconds = value.to_seconds }
	end
	local function wrap(value)
		--: is(value, saving.Cut)
		--: returns(saving.Cut)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			from_seconds = value.from_seconds,
			to_seconds = value.to_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Cut(value)
	--: is(value, saving.Cut)
	--: returns(String)
	return watching.fields("Cut", watching.field("file", file_watched.texts.File(value.file)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("to_seconds", watching.number_text(value.to_seconds)))
end
function walks.Cut(value, visitor)
	--: is(value, saving.Cut)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
end

function kinds.FilesToJoin(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.FilesToJoin, saving.FilesToJoin))
	local function unwrap(value)
		--: is(value, saving.FilesToJoin)
		--: returns(saving.FilesToJoin)
		return { files = watching.list(kind_file_File(watcher)).unwrap(value.files), to = kinds.NewFile(watcher).unwrap(value.to) }
	end
	local function wrap(value)
		--: is(value, saving.FilesToJoin)
		--: returns(saving.FilesToJoin)
		return {
			files = watching.list(kind_file_File(watcher)).wrap(value.files),
			to = kinds.NewFile(watcher).wrap(value.to),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FilesToJoin(value)
	--: is(value, saving.FilesToJoin)
	--: returns(String)
	return watching.fields("FilesToJoin", watching.field("files", watching.list_text(file_watched.texts.File)(value.files)) .. watching.field("to", texts.NewFile(value.to)))
end
function walks.FilesToJoin(value, visitor)
	--: is(value, saving.FilesToJoin)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_list(walk_file_File)(value.files, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.FilmCutter(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(saving.FilmCutter, saving.FilmCutter))
	local function unwrap(value)
		--: is(value, saving.FilmCutter)
		--: returns(saving.FilmCutter)
		return FilmCutter_originals[value] or value
	end
	local function wrap(value)
		--: is(value, saving.FilmCutter)
		--: returns(saving.FilmCutter)
		local own_cut = value.cut
		local own_join = value.join
		local kept = {} --: is(kept, List(saving.FilmCutter))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			formats = value.formats,
			cut = function(given, told)
			local given_noted = kinds.FileToCut(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_cut(kinds.FileToCut(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.Cut(watcher)), watcher.began, function(result)
				local call = { does = "saving.FilmCutter.cut", on = on(), given = given_noted, result = result } --: is(call, FilmCutter_cut)
				return call
			end)(told)
		end,
			join = function(given, told)
			local given_noted = kinds.FilesToJoin(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_join(kinds.FilesToJoin(watcher).unwrap(given), own_told) end, watching.with_losses(kind_file_File(watcher)), watcher.began, function(result)
				local call = { does = "saving.FilmCutter.join", on = on(), given = given_noted, result = result } --: is(call, FilmCutter_join)
				return call
			end)(told)
		end,
		} --: is(wrapped, saving.FilmCutter)
		kept[1] = wrapped
		FilmCutter_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FilmCutter(value)
	--: is(value, saving.FilmCutter)
	--: returns(String)
	return watching.fields("FilmCutter", watching.field("name", watching.quoted(value.name)) .. watching.field("formats", watching.list_text(watching.quoted)(value.formats)))
end
function walks.FilmCutter(value, visitor)
	--: is(value, saving.FilmCutter)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.FilmCutter
	if take then take(value) end
end

function M.PictureSaver(value, watcher)
	--: is(value, saving.PictureSaver)
	--: is(watcher, Watcher)
	--: returns(saving.PictureSaver)
	return kinds.PictureSaver(watcher).wrap(value)
end

function M.NewFile(value, watcher)
	--: is(value, saving.NewFile)
	--: is(watcher, Watcher)
	--: returns(saving.NewFile)
	return kinds.NewFile(watcher).wrap(value)
end

function M.FilmSaver(value, watcher)
	--: is(value, saving.FilmSaver)
	--: is(watcher, Watcher)
	--: returns(saving.FilmSaver)
	return kinds.FilmSaver(watcher).wrap(value)
end

function M.FilmCutter(value, watcher)
	--: is(value, saving.FilmCutter)
	--: is(watcher, Watcher)
	--: returns(saving.FilmCutter)
	return kinds.FilmCutter(watcher).wrap(value)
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
	elseif call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	elseif call.does == "films.GivenTexts.read" then
		return films_watched.to_text(call)
	elseif call.does == "saving.PictureSaver.save" then
		return texts.PictureSaver(call.on) .. ": save(" .. texts.PictureToSave(call.given) .. ")" .. watching.result_text(watching.losses_text(watching.content_text))(call.result)
	elseif call.does == "saving.NewFile.begin_writing" then
		return texts.NewFile(call.on) .. ": begin_writing(" .. file_watched.texts.ExpectedContentSize(call.given) .. ")" .. watching.result_text(file_watched.texts.Writing)(call.result)
	elseif call.does == "saving.FilmSaver.save" then
		return texts.FilmSaver(call.on) .. ": save(" .. texts.FilmToSave(call.given) .. ")" .. watching.result_text(watching.losses_text(file_watched.texts.File))(call.result)
	elseif call.does == "saving.FilmCutter.cut" then
		return texts.FilmCutter(call.on) .. ": cut(" .. texts.FileToCut(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.Cut))(call.result)
	else
		return texts.FilmCutter(call.on) .. ": join(" .. texts.FilesToJoin(call.given) .. ")" .. watching.result_text(watching.losses_text(file_watched.texts.File))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
