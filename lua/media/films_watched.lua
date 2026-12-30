-- From lua/media/films.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local films = require("media.films")
local results = require("results")
local watching = require("watching")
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

--: Place = OneOf("About", "Font.content", "Image.values", "Line.text", "Samples.values", "Svg.content", "Text.text")
--: Line = { at_seconds = Number, seconds = Optional(Number), text = watching.Content }
--: TextLines = { discriminator = "lines", lines = List(Line) }
--: TextsInTime = { discriminator = "in time", texts = Texts, from_seconds = Number }
--: TextsPart = { texts = Texts, seconds = Number }
--: TextSequence = { discriminator = "sequence", parts = List(TextsPart) }
--: Texts = OneOf(TextLines, films.GivenTexts, TextsInTime, TextSequence)
--: Subtitles = { texts = Texts, language = Optional(String), title = Optional(String) }
--: About = Map(String, watching.Content)
--: Film = { seconds = Number, picture = Optional(pictures_watched.Picture), pictures_per_second = Optional(Number), sounds = List(films.Track), subtitles = List(Subtitles), chapters = List(films.Chapter), about = About, cover = Optional(pictures_watched.Picture) }
--: GivenTexts_read = { does = "films.GivenTexts.read", on = films.GivenTexts, given = films.Between, result = Optional(results.Result(List(Line))) }
--: Call = OneOf(GivenTexts_read, pictures_watched.Call, sounds_watched.Call)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { GivenTexts = Optional(Function({ films.GivenTexts }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local GivenTexts_originals = weak_map() --: is(GivenTexts_originals, Map(films.GivenTexts, films.GivenTexts))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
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
local function walk_pictures_Picture(value, visitor)
	--: is(value, pictures_watched.Picture)
	--: is(visitor, Visitor)
	--: returns()
	pictures_watched.walks.Picture(value, pictures_visitor(visitor))
end
local function kind_pictures_Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Picture, pictures_watched.Picture))
	return pictures_watched.kinds.Picture(pictures_watcher(watcher))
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
local function walk_sounds_Sound(value, visitor)
	--: is(value, sounds.Sound)
	--: is(visitor, Visitor)
	--: returns()
	sounds_watched.walks.Sound(value, sounds_visitor(visitor))
end
local function kind_sounds_Sound(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(sounds.Sound, sounds.Sound))
	return sounds_watched.kinds.Sound(sounds_watcher(watcher))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Line, Line))
	local function create_observed_value(value)
		--: is(value, films.Line)
		--: returns(Line)
		local own = { at_seconds = value.at_seconds, seconds = value.seconds, text = watching.content(keeps(watcher, "Line.text")).create_observed_value(value.text) } --: is(own, Line)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Line(value)
	--: is(value, Line)
	--: returns(String)
	return watching.fields("Line", watching.field("at_seconds", watching.number_text(value.at_seconds)) .. watching.field("seconds", watching.optional_text(watching.number_text)(value.seconds)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.TextLines(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.TextLines, TextLines))
	local function create_observed_value(value)
		--: is(value, films.TextLines)
		--: returns(TextLines)
		local own = { discriminator = "lines", lines = watching.list(kinds.Line(watcher)).create_observed_value(value.lines) } --: is(own, TextLines)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextLines(value)
	--: is(value, TextLines)
	--: returns(String)
	return watching.fields("TextLines", watching.field("lines", watching.list_text(texts.Line)(value.lines)))
end

function kinds.Between(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(films.Between, films.Between))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Between(value)
	--: is(value, films.Between)
	--: returns(String)
	return watching.fields("Between", watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("to_seconds", watching.number_text(value.to_seconds)))
end

function kinds.GivenTexts(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.GivenTexts, films.GivenTexts))
	local function unwrap(value)
		--: is(value, films.GivenTexts)
		--: returns(films.GivenTexts)
		return GivenTexts_originals[value] or value
	end
	local function wrap(value)
		--: is(value, films.GivenTexts)
		--: returns(films.GivenTexts)
		local own_read = value.read
		local kept = {} --: is(kept, List(films.GivenTexts))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "given",
			read = function(given, told)
			local given_noted = kinds.Between(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_read(kinds.Between(watcher).unwrap(given), own_told) end, watching.list(kinds.Line(watcher)), watcher.began, function(result)
				local call = { does = "films.GivenTexts.read", on = on(), given = given_noted, result = result } --: is(call, GivenTexts_read)
				return call
			end)(told)
		end,
		} --: is(wrapped, films.GivenTexts)
		kept[1] = wrapped
		GivenTexts_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.GivenTexts(_)
	--: is(_, films.GivenTexts)
	--: returns(String)
	return "GivenTexts"
end
function walks.GivenTexts(value, visitor)
	--: is(value, films.GivenTexts)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.GivenTexts
	if take then take(value) end
end

function kinds.TextsInTime(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.TextsInTime, TextsInTime))
	local function create_observed_value(value)
		--: is(value, films.TextsInTime)
		--: returns(TextsInTime)
		local own = { discriminator = "in time", texts = kinds.Texts(watcher).create_observed_value(value.texts), from_seconds = value.from_seconds } --: is(own, TextsInTime)
		return own
	end
	local function unwrap(value)
		--: is(value, films.TextsInTime)
		--: returns(films.TextsInTime)
		return { discriminator = "in time", texts = kinds.Texts(watcher).unwrap(value.texts), from_seconds = value.from_seconds }
	end
	local function wrap(value)
		--: is(value, films.TextsInTime)
		--: returns(films.TextsInTime)
		return {
			discriminator = "in time",
			texts = kinds.Texts(watcher).wrap(value.texts),
			from_seconds = value.from_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TextsInTime(value)
	--: is(value, TextsInTime)
	--: returns(String)
	return watching.fields("TextsInTime", watching.field("texts", texts.Texts(value.texts)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)))
end
function walks.TextsInTime(value, visitor)
	--: is(value, TextsInTime)
	--: is(visitor, Visitor)
	--: returns()
	walks.Texts(value.texts, visitor)
end

function kinds.TextsPart(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.TextsPart, TextsPart))
	local function create_observed_value(value)
		--: is(value, films.TextsPart)
		--: returns(TextsPart)
		local own = { texts = kinds.Texts(watcher).create_observed_value(value.texts), seconds = value.seconds } --: is(own, TextsPart)
		return own
	end
	local function unwrap(value)
		--: is(value, films.TextsPart)
		--: returns(films.TextsPart)
		return { texts = kinds.Texts(watcher).unwrap(value.texts), seconds = value.seconds }
	end
	local function wrap(value)
		--: is(value, films.TextsPart)
		--: returns(films.TextsPart)
		return {
			texts = kinds.Texts(watcher).wrap(value.texts),
			seconds = value.seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TextsPart(value)
	--: is(value, TextsPart)
	--: returns(String)
	return watching.fields("TextsPart", watching.field("texts", texts.Texts(value.texts)) .. watching.field("seconds", watching.number_text(value.seconds)))
end
function walks.TextsPart(value, visitor)
	--: is(value, TextsPart)
	--: is(visitor, Visitor)
	--: returns()
	walks.Texts(value.texts, visitor)
end

function kinds.TextSequence(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.TextSequence, TextSequence))
	local function create_observed_value(value)
		--: is(value, films.TextSequence)
		--: returns(TextSequence)
		local own = { discriminator = "sequence", parts = watching.list(kinds.TextsPart(watcher)).create_observed_value(value.parts) } --: is(own, TextSequence)
		return own
	end
	local function unwrap(value)
		--: is(value, films.TextSequence)
		--: returns(films.TextSequence)
		return { discriminator = "sequence", parts = watching.list(kinds.TextsPart(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, films.TextSequence)
		--: returns(films.TextSequence)
		return {
			discriminator = "sequence",
			parts = watching.list(kinds.TextsPart(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TextSequence(value)
	--: is(value, TextSequence)
	--: returns(String)
	return watching.fields("TextSequence", watching.field("parts", watching.list_text(texts.TextsPart)(value.parts)))
end
function walks.TextSequence(value, visitor)
	--: is(value, TextSequence)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_list(walks.TextsPart)(value.parts, visitor)
end

function kinds.Texts(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Texts, Texts))
	local function create_observed_value(value)
		--: is(value, films.Texts)
		--: returns(Texts)
		if value.discriminator == "lines" then return kinds.TextLines(watcher).create_observed_value(value)
		elseif value.discriminator == "given" then return kinds.GivenTexts(watcher).create_observed_value(value)
		elseif value.discriminator == "in time" then return kinds.TextsInTime(watcher).create_observed_value(value)
		else return kinds.TextSequence(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, films.Texts)
		--: returns(films.Texts)
		if value.discriminator == "lines" then return kinds.TextLines(watcher).unwrap(value)
		elseif value.discriminator == "given" then return kinds.GivenTexts(watcher).unwrap(value)
		elseif value.discriminator == "in time" then return kinds.TextsInTime(watcher).unwrap(value)
		else return kinds.TextSequence(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, films.Texts)
		--: returns(films.Texts)
		if value.discriminator == "lines" then return kinds.TextLines(watcher).wrap(value)
		elseif value.discriminator == "given" then return kinds.GivenTexts(watcher).wrap(value)
		elseif value.discriminator == "in time" then return kinds.TextsInTime(watcher).wrap(value)
		else return kinds.TextSequence(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Texts(value)
	--: is(value, Texts)
	--: returns(String)
		if value.discriminator == "lines" then return texts.TextLines(value)
		elseif value.discriminator == "given" then return texts.GivenTexts(value)
		elseif value.discriminator == "in time" then return texts.TextsInTime(value)
		else return texts.TextSequence(value) end
end
function walks.Texts(value, visitor)
	--: is(value, Texts)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "lines" then return
		elseif value.discriminator == "given" then walks.GivenTexts(value, visitor)
		elseif value.discriminator == "in time" then walks.TextsInTime(value, visitor)
		else walks.TextSequence(value, visitor) end
end

function kinds.Track(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Track, films.Track))
	local function unwrap(value)
		--: is(value, films.Track)
		--: returns(films.Track)
		return { sound = kind_sounds_Sound(watcher).unwrap(value.sound), language = value.language, title = value.title }
	end
	local function wrap(value)
		--: is(value, films.Track)
		--: returns(films.Track)
		return {
			sound = kind_sounds_Sound(watcher).wrap(value.sound),
			language = value.language,
			title = value.title,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Track(value)
	--: is(value, films.Track)
	--: returns(String)
	return watching.fields("Track", watching.field("sound", sounds_watched.texts.Sound(value.sound)) .. watching.field("language", watching.optional_text(watching.quoted)(value.language)) .. watching.field("title", watching.optional_text(watching.quoted)(value.title)))
end
function walks.Track(value, visitor)
	--: is(value, films.Track)
	--: is(visitor, Visitor)
	--: returns()
	walk_sounds_Sound(value.sound, visitor)
end

function kinds.Subtitles(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Subtitles, Subtitles))
	local function create_observed_value(value)
		--: is(value, films.Subtitles)
		--: returns(Subtitles)
		local own = { texts = kinds.Texts(watcher).create_observed_value(value.texts), language = value.language, title = value.title } --: is(own, Subtitles)
		return own
	end
	local function unwrap(value)
		--: is(value, films.Subtitles)
		--: returns(films.Subtitles)
		return { texts = kinds.Texts(watcher).unwrap(value.texts), language = value.language, title = value.title }
	end
	local function wrap(value)
		--: is(value, films.Subtitles)
		--: returns(films.Subtitles)
		return {
			texts = kinds.Texts(watcher).wrap(value.texts),
			language = value.language,
			title = value.title,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Subtitles(value)
	--: is(value, Subtitles)
	--: returns(String)
	return watching.fields("Subtitles", watching.field("texts", texts.Texts(value.texts)) .. watching.field("language", watching.optional_text(watching.quoted)(value.language)) .. watching.field("title", watching.optional_text(watching.quoted)(value.title)))
end
function walks.Subtitles(value, visitor)
	--: is(value, Subtitles)
	--: is(visitor, Visitor)
	--: returns()
	walks.Texts(value.texts, visitor)
end

function kinds.Chapter(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(films.Chapter, films.Chapter))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Chapter(value)
	--: is(value, films.Chapter)
	--: returns(String)
	return watching.fields("Chapter", watching.field("at_seconds", watching.number_text(value.at_seconds)) .. watching.field("title", watching.quoted(value.title)))
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.About, About))
	return watching.map(watching.content(keeps(watcher, "About")))
end
function texts.About(value)
	--: is(value, About)
	--: returns(String)
	return watching.map_text(watching.content_text)(value)
end

function kinds.Film(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Film, Film))
	local function create_observed_value(value)
		--: is(value, films.Film)
		--: returns(Film)
		local own = { seconds = value.seconds, picture = watching.optional(kind_pictures_Picture(watcher)).create_observed_value(value.picture), pictures_per_second = value.pictures_per_second, sounds = value.sounds, subtitles = watching.list(kinds.Subtitles(watcher)).create_observed_value(value.subtitles), chapters = value.chapters, about = kinds.About(watcher).create_observed_value(value.about), cover = watching.optional(kind_pictures_Picture(watcher)).create_observed_value(value.cover) } --: is(own, Film)
		return own
	end
	local function unwrap(value)
		--: is(value, films.Film)
		--: returns(films.Film)
		return { seconds = value.seconds, picture = watching.optional(kind_pictures_Picture(watcher)).unwrap(value.picture), pictures_per_second = value.pictures_per_second, sounds = watching.list(kinds.Track(watcher)).unwrap(value.sounds), subtitles = watching.list(kinds.Subtitles(watcher)).unwrap(value.subtitles), chapters = value.chapters, about = value.about, cover = watching.optional(kind_pictures_Picture(watcher)).unwrap(value.cover) }
	end
	local function wrap(value)
		--: is(value, films.Film)
		--: returns(films.Film)
		return {
			seconds = value.seconds,
			picture = watching.optional(kind_pictures_Picture(watcher)).wrap(value.picture),
			pictures_per_second = value.pictures_per_second,
			sounds = watching.list(kinds.Track(watcher)).wrap(value.sounds),
			subtitles = watching.list(kinds.Subtitles(watcher)).wrap(value.subtitles),
			chapters = value.chapters,
			about = value.about,
			cover = watching.optional(kind_pictures_Picture(watcher)).wrap(value.cover),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Film(value)
	--: is(value, Film)
	--: returns(String)
	return watching.fields("Film", watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("picture", watching.optional_text(pictures_watched.texts.Picture)(value.picture)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)) .. watching.field("sounds", watching.list_text(texts.Track)(value.sounds)) .. watching.field("subtitles", watching.list_text(texts.Subtitles)(value.subtitles)) .. watching.field("chapters", watching.list_text(texts.Chapter)(value.chapters)) .. watching.field("about", texts.About(value.about)) .. watching.field("cover", watching.optional_text(pictures_watched.texts.Picture)(value.cover)))
end
function walks.Film(value, visitor)
	--: is(value, Film)
	--: is(visitor, Visitor)
	--: returns()
	watching.walk_optional(walk_pictures_Picture)(value.picture, visitor)
	watching.walk_list(walks.Track)(value.sounds, visitor)
	watching.walk_list(walks.Subtitles)(value.subtitles, visitor)
	watching.walk_optional(walk_pictures_Picture)(value.cover, visitor)
end

function M.GivenTexts(value, watcher)
	--: is(value, films.GivenTexts)
	--: is(watcher, Watcher)
	--: returns(films.GivenTexts)
	return kinds.GivenTexts(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "pictures.PictureSource.read" then
		pictures_watched.visit(call, pictures_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	else
		walks.GivenTexts(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	else
		return texts.GivenTexts(call.on) .. ": read(" .. texts.Between(call.given) .. ")" .. watching.result_text(watching.list_text(texts.Line))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
