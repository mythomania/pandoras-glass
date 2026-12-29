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
--: TextLines = { is = "lines", lines = List(Line) }
--: TextsInTime = { is = "in time", texts = Texts, from_seconds = Number }
--: TextsPart = { texts = Texts, seconds = Number }
--: TextSequence = { is = "sequence", parts = List(TextsPart) }
--: Texts = OneOf(TextLines, films.GivenTexts, TextsInTime, TextSequence)
--: Subtitles = { texts = Texts, language = Optional(String), title = Optional(String) }
--: About = Map(String, watching.Content)
--: Film = { seconds = Number, picture = Optional(pictures_watched.Picture), pictures_per_second = Optional(Number), sounds = List(films.Track), subtitles = List(Subtitles), chapters = List(films.Chapter), about = About, cover = Optional(pictures_watched.Picture) }
--: GivenTexts_read = { does = "films.GivenTexts.read", on = films.GivenTexts, given = films.Between, result = Optional(results.Result(List(Line))) }
--: Call = OneOf(GivenTexts_read, pictures_watched.Call, sounds_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { GivenTexts = Optional(Function({ films.GivenTexts }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local GivenTexts_originals = weak_map() --: is(GivenTexts_originals, Map(films.GivenTexts, films.GivenTexts))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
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
local function walk_pictures_Picture(value, visitor)
	--: is(value, pictures_watched.Picture)
	--: is(visitor, Visitor)
	pictures_watched.walks.Picture(value, pictures_visitor(visitor))
end
local function kind_pictures_Picture(watcher)
	--: is(watcher, Watcher)
	return pictures_watched.kinds.Picture(pictures_watcher(watcher))
end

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
local function walk_sounds_Sound(value, visitor)
	--: is(value, sounds.Sound)
	--: is(visitor, Visitor)
	sounds_watched.walks.Sound(value, sounds_visitor(visitor))
end
local function kind_sounds_Sound(watcher)
	--: is(watcher, Watcher)
	return sounds_watched.kinds.Sound(sounds_watcher(watcher))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.Line)
		local own = { at_seconds = value.at_seconds, seconds = value.seconds, text = watching.content(keeps(watcher, "Line.text")).note(value.text) } --: is(own, Line)
		return own
	end
	--: is_function(note, { films.Line }, { Line })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Line, { Watcher }, { watching.Kind(films.Line, Line) })
function texts.Line(value)
	--: is(value, Line)
	return watching.fields("Line", watching.field("at_seconds", watching.number_text(value.at_seconds)) .. watching.field("seconds", watching.optional_text(watching.number_text)(value.seconds)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.TextLines(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.TextLines)
		local own = { is = "lines", lines = watching.list(kinds.Line(watcher)).note(value.lines) } --: is(own, TextLines)
		return own
	end
	--: is_function(note, { films.TextLines }, { TextLines })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextLines, { Watcher }, { watching.Kind(films.TextLines, TextLines) })
function texts.TextLines(value)
	--: is(value, TextLines)
	return watching.fields("TextLines", watching.field("lines", watching.list_text(texts.Line)(value.lines)))
end

function kinds.Between(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Between, { Watcher }, { watching.Kind(films.Between, films.Between) })
function texts.Between(value)
	--: is(value, films.Between)
	return watching.fields("Between", watching.field("from_seconds", watching.number_text(value.from_seconds)) .. watching.field("to_seconds", watching.number_text(value.to_seconds)))
end

function kinds.GivenTexts(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, films.GivenTexts)
		return GivenTexts_originals[value] or value
	end
	--: is_function(unwrap, { films.GivenTexts }, { films.GivenTexts })
	local function wrap(value)
		--: is(value, films.GivenTexts)
		local own_read = value.read
		local kept = {} --: is(kept, List(films.GivenTexts))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "given",
			read = function(given, told)
			local given_noted = kinds.Between(watcher).note(given)
			return watching.called(function(own_told) return own_read(kinds.Between(watcher).unwrap(given), own_told) end, watching.list(kinds.Line(watcher)), watcher.began, function(result)
				local call = { does = "films.GivenTexts.read", on = on(), given = given_noted, result = result } --: is(call, GivenTexts_read)
				return call
			end)(told)
		end,
		} --: is(wrapped, films.GivenTexts)
		kept[1] = wrapped
		GivenTexts_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { films.GivenTexts }, { films.GivenTexts })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.GivenTexts, { Watcher }, { watching.Kind(films.GivenTexts, films.GivenTexts) })
function texts.GivenTexts(_)
	--: is(_, films.GivenTexts)
	return "GivenTexts"
end
function walks.GivenTexts(value, visitor)
	--: is(value, films.GivenTexts)
	--: is(visitor, Visitor)
	local take = visitor.GivenTexts
	if take then take(value) end
end

function kinds.TextsInTime(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.TextsInTime)
		local own = { is = "in time", texts = kinds.Texts(watcher).note(value.texts), from_seconds = value.from_seconds } --: is(own, TextsInTime)
		return own
	end
	--: is_function(note, { films.TextsInTime }, { TextsInTime })
	local function unwrap(value)
		--: is(value, films.TextsInTime)
		return { is = "in time", texts = kinds.Texts(watcher).unwrap(value.texts), from_seconds = value.from_seconds }
	end
	--: is_function(unwrap, { films.TextsInTime }, { films.TextsInTime })
	local function wrap(value)
		--: is(value, films.TextsInTime)
		return {
			is = "in time",
			texts = kinds.Texts(watcher).wrap(value.texts),
			from_seconds = value.from_seconds,
		}
	end
	--: is_function(wrap, { films.TextsInTime }, { films.TextsInTime })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TextsInTime, { Watcher }, { watching.Kind(films.TextsInTime, TextsInTime) })
function texts.TextsInTime(value)
	--: is(value, TextsInTime)
	return watching.fields("TextsInTime", watching.field("texts", texts.Texts(value.texts)) .. watching.field("from_seconds", watching.number_text(value.from_seconds)))
end
function walks.TextsInTime(value, visitor)
	--: is(value, TextsInTime)
	--: is(visitor, Visitor)
	walks.Texts(value.texts, visitor)
end

function kinds.TextsPart(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.TextsPart)
		local own = { texts = kinds.Texts(watcher).note(value.texts), seconds = value.seconds } --: is(own, TextsPart)
		return own
	end
	--: is_function(note, { films.TextsPart }, { TextsPart })
	local function unwrap(value)
		--: is(value, films.TextsPart)
		return { texts = kinds.Texts(watcher).unwrap(value.texts), seconds = value.seconds }
	end
	--: is_function(unwrap, { films.TextsPart }, { films.TextsPart })
	local function wrap(value)
		--: is(value, films.TextsPart)
		return {
			texts = kinds.Texts(watcher).wrap(value.texts),
			seconds = value.seconds,
		}
	end
	--: is_function(wrap, { films.TextsPart }, { films.TextsPart })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TextsPart, { Watcher }, { watching.Kind(films.TextsPart, TextsPart) })
function texts.TextsPart(value)
	--: is(value, TextsPart)
	return watching.fields("TextsPart", watching.field("texts", texts.Texts(value.texts)) .. watching.field("seconds", watching.number_text(value.seconds)))
end
function walks.TextsPart(value, visitor)
	--: is(value, TextsPart)
	--: is(visitor, Visitor)
	walks.Texts(value.texts, visitor)
end

function kinds.TextSequence(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.TextSequence)
		local own = { is = "sequence", parts = watching.list(kinds.TextsPart(watcher)).note(value.parts) } --: is(own, TextSequence)
		return own
	end
	--: is_function(note, { films.TextSequence }, { TextSequence })
	local function unwrap(value)
		--: is(value, films.TextSequence)
		return { is = "sequence", parts = watching.list(kinds.TextsPart(watcher)).unwrap(value.parts) }
	end
	--: is_function(unwrap, { films.TextSequence }, { films.TextSequence })
	local function wrap(value)
		--: is(value, films.TextSequence)
		return {
			is = "sequence",
			parts = watching.list(kinds.TextsPart(watcher)).wrap(value.parts),
		}
	end
	--: is_function(wrap, { films.TextSequence }, { films.TextSequence })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TextSequence, { Watcher }, { watching.Kind(films.TextSequence, TextSequence) })
function texts.TextSequence(value)
	--: is(value, TextSequence)
	return watching.fields("TextSequence", watching.field("parts", watching.list_text(texts.TextsPart)(value.parts)))
end
function walks.TextSequence(value, visitor)
	--: is(value, TextSequence)
	--: is(visitor, Visitor)
	watching.walk_list(walks.TextsPart)(value.parts, visitor)
end

function kinds.Texts(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.Texts)
		if value.is == "lines" then return kinds.TextLines(watcher).note(value)
		elseif value.is == "given" then return kinds.GivenTexts(watcher).note(value)
		elseif value.is == "in time" then return kinds.TextsInTime(watcher).note(value)
		else return kinds.TextSequence(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, films.Texts)
		if value.is == "lines" then return kinds.TextLines(watcher).unwrap(value)
		elseif value.is == "given" then return kinds.GivenTexts(watcher).unwrap(value)
		elseif value.is == "in time" then return kinds.TextsInTime(watcher).unwrap(value)
		else return kinds.TextSequence(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, films.Texts)
		if value.is == "lines" then return kinds.TextLines(watcher).wrap(value)
		elseif value.is == "given" then return kinds.GivenTexts(watcher).wrap(value)
		elseif value.is == "in time" then return kinds.TextsInTime(watcher).wrap(value)
		else return kinds.TextSequence(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Texts, { Watcher }, { watching.Kind(films.Texts, Texts) })
function texts.Texts(value)
	--: is(value, Texts)
		if value.is == "lines" then return texts.TextLines(value)
		elseif value.is == "given" then return texts.GivenTexts(value)
		elseif value.is == "in time" then return texts.TextsInTime(value)
		else return texts.TextSequence(value) end
end
function walks.Texts(value, visitor)
	--: is(value, Texts)
	--: is(visitor, Visitor)
		if value.is == "lines" then return
		elseif value.is == "given" then walks.GivenTexts(value, visitor)
		elseif value.is == "in time" then walks.TextsInTime(value, visitor)
		else walks.TextSequence(value, visitor) end
end

function kinds.Track(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, films.Track)
		return { sound = kind_sounds_Sound(watcher).unwrap(value.sound), language = value.language, title = value.title }
	end
	--: is_function(unwrap, { films.Track }, { films.Track })
	local function wrap(value)
		--: is(value, films.Track)
		return {
			sound = kind_sounds_Sound(watcher).wrap(value.sound),
			language = value.language,
			title = value.title,
		}
	end
	--: is_function(wrap, { films.Track }, { films.Track })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Track, { Watcher }, { watching.Kind(films.Track, films.Track) })
function texts.Track(value)
	--: is(value, films.Track)
	return watching.fields("Track", watching.field("sound", sounds_watched.texts.Sound(value.sound)) .. watching.field("language", watching.optional_text(watching.quoted)(value.language)) .. watching.field("title", watching.optional_text(watching.quoted)(value.title)))
end
function walks.Track(value, visitor)
	--: is(value, films.Track)
	--: is(visitor, Visitor)
	walk_sounds_Sound(value.sound, visitor)
end

function kinds.Subtitles(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.Subtitles)
		local own = { texts = kinds.Texts(watcher).note(value.texts), language = value.language, title = value.title } --: is(own, Subtitles)
		return own
	end
	--: is_function(note, { films.Subtitles }, { Subtitles })
	local function unwrap(value)
		--: is(value, films.Subtitles)
		return { texts = kinds.Texts(watcher).unwrap(value.texts), language = value.language, title = value.title }
	end
	--: is_function(unwrap, { films.Subtitles }, { films.Subtitles })
	local function wrap(value)
		--: is(value, films.Subtitles)
		return {
			texts = kinds.Texts(watcher).wrap(value.texts),
			language = value.language,
			title = value.title,
		}
	end
	--: is_function(wrap, { films.Subtitles }, { films.Subtitles })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Subtitles, { Watcher }, { watching.Kind(films.Subtitles, Subtitles) })
function texts.Subtitles(value)
	--: is(value, Subtitles)
	return watching.fields("Subtitles", watching.field("texts", texts.Texts(value.texts)) .. watching.field("language", watching.optional_text(watching.quoted)(value.language)) .. watching.field("title", watching.optional_text(watching.quoted)(value.title)))
end
function walks.Subtitles(value, visitor)
	--: is(value, Subtitles)
	--: is(visitor, Visitor)
	walks.Texts(value.texts, visitor)
end

function kinds.Chapter(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Chapter, { Watcher }, { watching.Kind(films.Chapter, films.Chapter) })
function texts.Chapter(value)
	--: is(value, films.Chapter)
	return watching.fields("Chapter", watching.field("at_seconds", watching.number_text(value.at_seconds)) .. watching.field("title", watching.quoted(value.title)))
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	return watching.map(watching.content(keeps(watcher, "About")))
end
--: is_function(kinds.About, { Watcher }, { watching.Kind(films.About, About) })
function texts.About(value)
	--: is(value, About)
	return watching.map_text(watching.content_text)(value)
end

function kinds.Film(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, films.Film)
		local own = { seconds = value.seconds, picture = watching.optional(kind_pictures_Picture(watcher)).note(value.picture), pictures_per_second = value.pictures_per_second, sounds = value.sounds, subtitles = watching.list(kinds.Subtitles(watcher)).note(value.subtitles), chapters = value.chapters, about = kinds.About(watcher).note(value.about), cover = watching.optional(kind_pictures_Picture(watcher)).note(value.cover) } --: is(own, Film)
		return own
	end
	--: is_function(note, { films.Film }, { Film })
	local function unwrap(value)
		--: is(value, films.Film)
		return { seconds = value.seconds, picture = watching.optional(kind_pictures_Picture(watcher)).unwrap(value.picture), pictures_per_second = value.pictures_per_second, sounds = watching.list(kinds.Track(watcher)).unwrap(value.sounds), subtitles = watching.list(kinds.Subtitles(watcher)).unwrap(value.subtitles), chapters = value.chapters, about = value.about, cover = watching.optional(kind_pictures_Picture(watcher)).unwrap(value.cover) }
	end
	--: is_function(unwrap, { films.Film }, { films.Film })
	local function wrap(value)
		--: is(value, films.Film)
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
	--: is_function(wrap, { films.Film }, { films.Film })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Film, { Watcher }, { watching.Kind(films.Film, Film) })
function texts.Film(value)
	--: is(value, Film)
	return watching.fields("Film", watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("picture", watching.optional_text(pictures_watched.texts.Picture)(value.picture)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)) .. watching.field("sounds", watching.list_text(texts.Track)(value.sounds)) .. watching.field("subtitles", watching.list_text(texts.Subtitles)(value.subtitles)) .. watching.field("chapters", watching.list_text(texts.Chapter)(value.chapters)) .. watching.field("about", texts.About(value.about)) .. watching.field("cover", watching.optional_text(pictures_watched.texts.Picture)(value.cover)))
end
function walks.Film(value, visitor)
	--: is(value, Film)
	--: is(visitor, Visitor)
	watching.walk_optional(walk_pictures_Picture)(value.picture, visitor)
	watching.walk_list(walks.Track)(value.sounds, visitor)
	watching.walk_list(walks.Subtitles)(value.subtitles, visitor)
	watching.walk_optional(walk_pictures_Picture)(value.cover, visitor)
end

function M.GivenTexts(value, watcher)
	--: is(value, films.GivenTexts)
	--: is(watcher, Watcher)
	return kinds.GivenTexts(watcher).wrap(value)
end
--: is_function(M.GivenTexts, { films.GivenTexts, Watcher }, { films.GivenTexts })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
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
	if call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	else
		return texts.GivenTexts(call.on) .. ": read(" .. texts.Between(call.given) .. ")" .. watching.result_text(watching.list_text(texts.Line))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
