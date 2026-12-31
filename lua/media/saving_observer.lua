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

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "PictureSaver.save", "PictureToSave.exif", "PictureToSave.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read", "Writing.write")
--: PictureToSave = { image = pixel_buffer_observer.Image, format = saving.PictureFormat, quality = saving.Quality, about = videos_observer.About, exif = Optional(call_observer.ObservedContent), icc_profile = Optional(call_observer.ObservedContent) }
--: FilmToSave = { film = videos_observer.Film, to = saving.NewFile, format = saving.FilmFormat, quality = saving.FilmQuality, pictures_per_second = Optional(Number), samples_per_second = Optional(Number), channels = Optional(Number) }
--: PictureSaver_save = { does = "saving.PictureSaver.save", on = saving.PictureSaver, given = PictureToSave, result = Optional(results.Result(call_observer.ObservedWithDataLosses(call_observer.ObservedContent))) }
--: NewFile_begin_writing = { does = "saving.NewFile.begin_writing", on = saving.NewFile, given = file.ExpectedContentSize, result = Optional(results.Result(file.Writing)) }
--: FilmSaver_save = { does = "saving.FilmSaver.save", on = saving.FilmSaver, given = FilmToSave, result = Optional(results.Result(call_observer.ObservedWithDataLosses(file.File))) }
--: FilmCutter_cut = { does = "saving.FilmCutter.cut", on = saving.FilmCutter, given = saving.FileToCut, result = Optional(results.Result(call_observer.ObservedWithDataLosses(saving.Cut))) }
--: FilmCutter_join = { does = "saving.FilmCutter.join", on = saving.FilmCutter, given = saving.FilesToJoin, result = Optional(results.Result(call_observer.ObservedWithDataLosses(file.File))) }
--: Call = OneOf(PictureSaver_save, NewFile_begin_writing, FilmSaver_save, FilmCutter_cut, FilmCutter_join, property_observer.Call, file_observer.Writing_write, file_observer.Writing_finish, file_observer.Writing_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_pieces, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, images_observer.Call, sounds_observer.Call, videos_observer.GivenTexts_read)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { PictureSaver = Optional(Function({ saving.PictureSaver }, {})), NewFile = Optional(Function({ saving.NewFile }, {})), FilmSaver = Optional(Function({ saving.FilmSaver }, {})), FilmCutter = Optional(Function({ saving.FilmCutter }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), PictureSource = Optional(Function({ images.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), GivenTexts = Optional(Function({ videos.GivenTexts }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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
local function kind_file_ExpectedContentSize(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.ExpectedContentSize, file.ExpectedContentSize))
	return file_observer.kinds.ExpectedContentSize(file_watcher(watcher))
end
local function walk_file_Writing(value, visitor)
	--: is(value, file.Writing)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.Writing(value, file_visitor(visitor))
end
local function kind_file_Writing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.Writing, file.Writing))
	return file_observer.kinds.Writing(file_watcher(watcher))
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
local function kind_pixel_buffer_Image(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.Image, pixel_buffer_observer.Image))
	return pixel_buffer_observer.kinds.Image(pixel_buffer_watcher(watcher))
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
	return { PictureSource = visitor.PictureSource }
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
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts }
end
local function kind_videos_About(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.About, videos_observer.About))
	return videos_observer.kinds.About(videos_watcher(watcher))
end
local function walk_videos_Film(value, visitor)
	--: is(value, videos_observer.Film)
	--: is(visitor, Visitor)
	--: returns()
	videos_observer.walks.Film(value, videos_visitor(visitor))
end
local function kind_videos_Film(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Film, videos_observer.Film))
	return videos_observer.kinds.Film(videos_watcher(watcher))
end

function kinds.PictureFormat(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.PictureFormat, saving.PictureFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PictureFormat(value)
	--: is(value, saving.PictureFormat)
	--: returns(String)
	return call_observer.format_record("PictureFormat", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("ending", call_observer.quote_text(value.ending)) .. call_observer.format_field("bits", call_observer.text_from_number(value.bits)) .. call_observer.format_field("has_opacity", call_observer.text_from_boolean(value.has_opacity)) .. call_observer.format_field("can_be_exact", call_observer.text_from_boolean(value.can_be_exact)) .. call_observer.format_field("can_be_smaller", call_observer.text_from_boolean(value.can_be_smaller)))
end

function kinds.Exact(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.Exact, saving.Exact))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Exact(_)
	--: is(_, saving.Exact)
	--: returns(String)
	return "Exact"
end

function kinds.AtMost(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.AtMost, saving.AtMost))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AtMost(value)
	--: is(value, saving.AtMost)
	--: returns(String)
	return call_observer.format_record("AtMost", call_observer.format_field("bytes", call_observer.text_from_number(value.bytes)))
end

function kinds.Alike(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.Alike, saving.Alike))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Alike(value)
	--: is(value, saving.Alike)
	--: returns(String)
	return call_observer.format_record("Alike", call_observer.format_field("similarity", call_observer.text_from_number(value.similarity)))
end

function kinds.Quality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.Quality, saving.Quality))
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
	--: returns(call_observer.ValueWrapper(saving.PictureToSave, PictureToSave))
	local function create_observed_value(value)
		--: is(value, saving.PictureToSave)
		--: returns(PictureToSave)
		local own = { image = kind_pixel_buffer_Image(watcher).create_observed_value(value.image), format = value.format, quality = value.quality, about = kind_videos_About(watcher).create_observed_value(value.about), exif = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "PictureToSave.exif"))).create_observed_value(value.exif), icc_profile = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "PictureToSave.icc_profile"))).create_observed_value(value.icc_profile) } --: is(own, PictureToSave)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PictureToSave(value)
	--: is(value, PictureToSave)
	--: returns(String)
	return call_observer.format_record("PictureToSave", call_observer.format_field("image", pixel_buffer_observer.texts.Image(value.image)) .. call_observer.format_field("format", texts.PictureFormat(value.format)) .. call_observer.format_field("quality", texts.Quality(value.quality)) .. call_observer.format_field("about", videos_observer.texts.About(value.about)) .. call_observer.format_field("exif", call_observer.create_optional_formatter(call_observer.text_from_content)(value.exif)) .. call_observer.format_field("icc_profile", call_observer.create_optional_formatter(call_observer.text_from_content)(value.icc_profile)))
end

function kinds.PictureSaver(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.PictureSaver, saving.PictureSaver))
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
			return call_observer.wrap_async_function(function(own_told) return own_save(kinds.PictureToSave(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(call_observer.create_content_wrapper(keeps(watcher, "PictureSaver.save"))), watcher.began, function(result)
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
	return call_observer.format_record("PictureSaver", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("formats", call_observer.create_list_formatter(texts.PictureFormat)(value.formats)))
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
	--: returns(call_observer.ValueWrapper(saving.NewFile, saving.NewFile))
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
			return call_observer.wrap_async_function(function(own_told) return own_begin_writing(kind_file_ExpectedContentSize(watcher).unwrap(given), own_told) end, kind_file_Writing(watcher), watcher.began, function(result)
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
	--: returns(call_observer.ValueWrapper(saving.FilmFormat, saving.FilmFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FilmFormat(value)
	--: is(value, saving.FilmFormat)
	--: returns(String)
	return call_observer.format_record("FilmFormat", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("ending", call_observer.quote_text(value.ending)) .. call_observer.format_field("has_picture", call_observer.text_from_boolean(value.has_picture)) .. call_observer.format_field("has_opacity", call_observer.text_from_boolean(value.has_opacity)) .. call_observer.format_field("most_sounds", call_observer.text_from_number(value.most_sounds)) .. call_observer.format_field("has_subtitles", call_observer.text_from_boolean(value.has_subtitles)) .. call_observer.format_field("has_chapters", call_observer.text_from_boolean(value.has_chapters)) .. call_observer.format_field("has_cover", call_observer.text_from_boolean(value.has_cover)) .. call_observer.format_field("can_be_exact", call_observer.text_from_boolean(value.can_be_exact)) .. call_observer.format_field("can_be_smaller", call_observer.text_from_boolean(value.can_be_smaller)) .. call_observer.format_field("picture_bits", call_observer.text_from_number(value.picture_bits)) .. call_observer.format_field("sample_bits", call_observer.text_from_number(value.sample_bits)))
end

function kinds.BitsPerSecond(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.BitsPerSecond, saving.BitsPerSecond))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.BitsPerSecond(value)
	--: is(value, saving.BitsPerSecond)
	--: returns(String)
	return call_observer.format_record("BitsPerSecond", call_observer.format_field("pictures", call_observer.text_from_number(value.pictures)) .. call_observer.format_field("each_sound", call_observer.text_from_number(value.each_sound)))
end

function kinds.FilmQuality(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(saving.FilmQuality, saving.FilmQuality))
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
	--: returns(call_observer.ValueWrapper(saving.FilmToSave, FilmToSave))
	local function create_observed_value(value)
		--: is(value, saving.FilmToSave)
		--: returns(FilmToSave)
		local own = { film = kind_videos_Film(watcher).create_observed_value(value.film), to = value.to, format = value.format, quality = value.quality, pictures_per_second = value.pictures_per_second, samples_per_second = value.samples_per_second, channels = value.channels } --: is(own, FilmToSave)
		return own
	end
	local function unwrap(value)
		--: is(value, saving.FilmToSave)
		--: returns(saving.FilmToSave)
		return { film = kind_videos_Film(watcher).unwrap(value.film), to = kinds.NewFile(watcher).unwrap(value.to), format = value.format, quality = value.quality, pictures_per_second = value.pictures_per_second, samples_per_second = value.samples_per_second, channels = value.channels }
	end
	local function wrap(value)
		--: is(value, saving.FilmToSave)
		--: returns(saving.FilmToSave)
		return {
			film = kind_videos_Film(watcher).wrap(value.film),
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
	return call_observer.format_record("FilmToSave", call_observer.format_field("film", videos_observer.texts.Film(value.film)) .. call_observer.format_field("to", texts.NewFile(value.to)) .. call_observer.format_field("format", texts.FilmFormat(value.format)) .. call_observer.format_field("quality", texts.FilmQuality(value.quality)) .. call_observer.format_field("pictures_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.pictures_per_second)) .. call_observer.format_field("samples_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.samples_per_second)) .. call_observer.format_field("channels", call_observer.create_optional_formatter(call_observer.text_from_number)(value.channels)))
end
function walks.FilmToSave(value, visitor)
	--: is(value, FilmToSave)
	--: is(visitor, Visitor)
	--: returns()
	walk_videos_Film(value.film, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.FilmSaver(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.FilmSaver, saving.FilmSaver))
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
			return call_observer.wrap_async_function(function(own_told) return own_save(kinds.FilmToSave(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kind_file_File(watcher)), watcher.began, function(result)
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
	return call_observer.format_record("FilmSaver", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("formats", call_observer.create_list_formatter(texts.FilmFormat)(value.formats)))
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
	--: returns(call_observer.ValueWrapper(saving.FileToCut, saving.FileToCut))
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
	return call_observer.format_record("FileToCut", call_observer.format_field("file", file_observer.texts.File(value.file)) .. call_observer.format_field("to", texts.NewFile(value.to)) .. call_observer.format_field("from_seconds", call_observer.text_from_number(value.from_seconds)) .. call_observer.format_field("to_seconds", call_observer.text_from_number(value.to_seconds)))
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
	--: returns(call_observer.ValueWrapper(saving.Cut, saving.Cut))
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
	return call_observer.format_record("Cut", call_observer.format_field("file", file_observer.texts.File(value.file)) .. call_observer.format_field("from_seconds", call_observer.text_from_number(value.from_seconds)) .. call_observer.format_field("to_seconds", call_observer.text_from_number(value.to_seconds)))
end
function walks.Cut(value, visitor)
	--: is(value, saving.Cut)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
end

function kinds.FilesToJoin(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.FilesToJoin, saving.FilesToJoin))
	local function unwrap(value)
		--: is(value, saving.FilesToJoin)
		--: returns(saving.FilesToJoin)
		return { files = call_observer.create_list_wrapper(kind_file_File(watcher)).unwrap(value.files), to = kinds.NewFile(watcher).unwrap(value.to) }
	end
	local function wrap(value)
		--: is(value, saving.FilesToJoin)
		--: returns(saving.FilesToJoin)
		return {
			files = call_observer.create_list_wrapper(kind_file_File(watcher)).wrap(value.files),
			to = kinds.NewFile(watcher).wrap(value.to),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FilesToJoin(value)
	--: is(value, saving.FilesToJoin)
	--: returns(String)
	return call_observer.format_record("FilesToJoin", call_observer.format_field("files", call_observer.create_list_formatter(file_observer.texts.File)(value.files)) .. call_observer.format_field("to", texts.NewFile(value.to)))
end
function walks.FilesToJoin(value, visitor)
	--: is(value, saving.FilesToJoin)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walk_file_File)(value.files, visitor)
	walks.NewFile(value.to, visitor)
end

function kinds.FilmCutter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(saving.FilmCutter, saving.FilmCutter))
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
			return call_observer.wrap_async_function(function(own_told) return own_cut(kinds.FileToCut(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Cut(watcher)), watcher.began, function(result)
				local call = { does = "saving.FilmCutter.cut", on = on(), given = given_noted, result = result } --: is(call, FilmCutter_cut)
				return call
			end)(told)
		end,
			join = function(given, told)
			local given_noted = kinds.FilesToJoin(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_join(kinds.FilesToJoin(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kind_file_File(watcher)), watcher.began, function(result)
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
	return call_observer.format_record("FilmCutter", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("formats", call_observer.create_list_formatter(call_observer.quote_text)(value.formats)))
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
	elseif call.does == "images.PictureSource.read" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "videos.GivenTexts.read" then
		videos_observer.visit(call, videos_visitor(visitor))
	elseif call.does == "saving.PictureSaver.save" then
		walks.PictureSaver(call.on, visitor)
	elseif call.does == "saving.NewFile.begin_writing" then
		walks.NewFile(call.on, visitor)
		call_observer.walk_result(walk_file_Writing)(call.result, visitor)
	elseif call.does == "saving.FilmSaver.save" then
		walks.FilmSaver(call.on, visitor)
		walks.FilmToSave(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walk_file_File))(call.result, visitor)
	elseif call.does == "saving.FilmCutter.cut" then
		walks.FilmCutter(call.on, visitor)
		walks.FileToCut(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Cut))(call.result, visitor)
	else
		walks.FilmCutter(call.on, visitor)
		walks.FilesToJoin(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walk_file_File))(call.result, visitor)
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
	elseif call.does == "images.PictureSource.read" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	elseif call.does == "videos.GivenTexts.read" then
		return videos_observer.to_text(call)
	elseif call.does == "saving.PictureSaver.save" then
		return texts.PictureSaver(call.on) .. ": save(" .. texts.PictureToSave(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.text_from_content))(call.result)
	elseif call.does == "saving.NewFile.begin_writing" then
		return texts.NewFile(call.on) .. ": begin_writing(" .. file_observer.texts.ExpectedContentSize(call.given) .. ")" .. call_observer.create_result_formatter(file_observer.texts.Writing)(call.result)
	elseif call.does == "saving.FilmSaver.save" then
		return texts.FilmSaver(call.on) .. ": save(" .. texts.FilmToSave(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(file_observer.texts.File))(call.result)
	elseif call.does == "saving.FilmCutter.cut" then
		return texts.FilmCutter(call.on) .. ": cut(" .. texts.FileToCut(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Cut))(call.result)
	else
		return texts.FilmCutter(call.on) .. ": join(" .. texts.FilesToJoin(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(file_observer.texts.File))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
