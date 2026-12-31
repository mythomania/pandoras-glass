-- From lua/media/videos.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local videos = require("media.videos")
local results = require("results")
local call_observer = require("call_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local formulas = require("media.formulas")
local formulas_observer = require("media.formulas_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")
local images = require("media.images")
local images_observer = require("media.images_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")

--: Place = OneOf("About", "Font.content", "Image.values", "Line.text", "Samples.values", "Svg.content", "Text.text")
--: Line = { at_seconds = Number, seconds = Optional(Number), text = call_observer.ObservedContent }
--: TextLines = { discriminator = "lines", lines = List(Line) }
--: TextsInTime = { discriminator = "in time", texts = Texts, from_seconds = Number }
--: TextsPart = { texts = Texts, seconds = Number }
--: TextSequence = { discriminator = "sequence", parts = List(TextsPart) }
--: Texts = OneOf(TextLines, videos.GivenTexts, TextsInTime, TextSequence)
--: Subtitles = { texts = Texts, language = Optional(String), title = Optional(String) }
--: About = Map(String, call_observer.ObservedContent)
--: Film = { seconds = Number, picture = Optional(images_observer.Picture), pictures_per_second = Optional(Number), sounds = List(videos.Track), subtitles = List(Subtitles), chapters = List(videos.Chapter), about = About, cover = Optional(images_observer.Picture) }
--: GivenTexts_read = { does = "videos.GivenTexts.read", on = videos.GivenTexts, given = videos.Between, result = Optional(results.Result(List(Line))) }
--: Call = OneOf(GivenTexts_read, images_observer.Call, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { GivenTexts = Optional(Function({ videos.GivenTexts }, {})), PictureSource = Optional(Function({ images.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local GivenTexts_originals = weak_map() --: is(GivenTexts_originals, Map(videos.GivenTexts, videos.GivenTexts))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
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

local function pixel_buffer_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pixel_buffer_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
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
local function walk_images_Picture(value, visitor)
	--: is(value, images_observer.Picture)
	--: is(visitor, Visitor)
	--: returns()
	images_observer.walks.Picture(value, images_visitor(visitor))
end
local function kind_images_Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.Picture, images_observer.Picture))
	return images_observer.kinds.Picture(images_watcher(watcher))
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
local function walk_sounds_Sound(value, visitor)
	--: is(value, sounds.Sound)
	--: is(visitor, Visitor)
	--: returns()
	sounds_observer.walks.Sound(value, sounds_visitor(visitor))
end
local function kind_sounds_Sound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Sound, sounds.Sound))
	return sounds_observer.kinds.Sound(sounds_watcher(watcher))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Line, Line))
	local function create_observed_value(value)
		--: is(value, videos.Line)
		--: returns(Line)
		local own = { at_seconds = value.at_seconds, seconds = value.seconds, text = call_observer.create_content_wrapper(keeps(watcher, "Line.text")).create_observed_value(value.text) } --: is(own, Line)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Line(value)
	--: is(value, Line)
	--: returns(String)
	return call_observer.format_record("Line", call_observer.format_field("at_seconds", call_observer.text_from_number(value.at_seconds)) .. call_observer.format_field("seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.seconds)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.TextLines(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.TextLines, TextLines))
	local function create_observed_value(value)
		--: is(value, videos.TextLines)
		--: returns(TextLines)
		local own = { discriminator = "lines", lines = call_observer.create_list_wrapper(kinds.Line(watcher)).create_observed_value(value.lines) } --: is(own, TextLines)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextLines(value)
	--: is(value, TextLines)
	--: returns(String)
	return call_observer.format_record("TextLines", call_observer.format_field("lines", call_observer.create_list_formatter(texts.Line)(value.lines)))
end

function kinds.Between(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Between, videos.Between))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Between(value)
	--: is(value, videos.Between)
	--: returns(String)
	return call_observer.format_record("Between", call_observer.format_field("from_seconds", call_observer.text_from_number(value.from_seconds)) .. call_observer.format_field("to_seconds", call_observer.text_from_number(value.to_seconds)))
end

function kinds.GivenTexts(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.GivenTexts, videos.GivenTexts))
	local function unwrap(value)
		--: is(value, videos.GivenTexts)
		--: returns(videos.GivenTexts)
		return GivenTexts_originals[value] or value
	end
	local function wrap(value)
		--: is(value, videos.GivenTexts)
		--: returns(videos.GivenTexts)
		local own_read = value.read
		local kept = {} --: is(kept, List(videos.GivenTexts))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "given",
			read = function(given, told)
			local given_noted = kinds.Between(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read(kinds.Between(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.Line(watcher)), watcher.began, function(result)
				local call = { does = "videos.GivenTexts.read", on = on(), given = given_noted, result = result } --: is(call, GivenTexts_read)
				return call
			end)(told)
		end,
		} --: is(wrapped, videos.GivenTexts)
		kept[1] = wrapped
		GivenTexts_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.GivenTexts(_)
	--: is(_, videos.GivenTexts)
	--: returns(String)
	return "GivenTexts"
end
function walks.GivenTexts(value, visitor)
	--: is(value, videos.GivenTexts)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.GivenTexts
	if take then take(value) end
end

function kinds.TextsInTime(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.TextsInTime, TextsInTime))
	local function create_observed_value(value)
		--: is(value, videos.TextsInTime)
		--: returns(TextsInTime)
		local own = { discriminator = "in time", texts = kinds.Texts(watcher).create_observed_value(value.texts), from_seconds = value.from_seconds } --: is(own, TextsInTime)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.TextsInTime)
		--: returns(videos.TextsInTime)
		return { discriminator = "in time", texts = kinds.Texts(watcher).unwrap(value.texts), from_seconds = value.from_seconds }
	end
	local function wrap(value)
		--: is(value, videos.TextsInTime)
		--: returns(videos.TextsInTime)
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
	return call_observer.format_record("TextsInTime", call_observer.format_field("texts", texts.Texts(value.texts)) .. call_observer.format_field("from_seconds", call_observer.text_from_number(value.from_seconds)))
end
function walks.TextsInTime(value, visitor)
	--: is(value, TextsInTime)
	--: is(visitor, Visitor)
	--: returns()
	walks.Texts(value.texts, visitor)
end

function kinds.TextsPart(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.TextsPart, TextsPart))
	local function create_observed_value(value)
		--: is(value, videos.TextsPart)
		--: returns(TextsPart)
		local own = { texts = kinds.Texts(watcher).create_observed_value(value.texts), seconds = value.seconds } --: is(own, TextsPart)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.TextsPart)
		--: returns(videos.TextsPart)
		return { texts = kinds.Texts(watcher).unwrap(value.texts), seconds = value.seconds }
	end
	local function wrap(value)
		--: is(value, videos.TextsPart)
		--: returns(videos.TextsPart)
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
	return call_observer.format_record("TextsPart", call_observer.format_field("texts", texts.Texts(value.texts)) .. call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)))
end
function walks.TextsPart(value, visitor)
	--: is(value, TextsPart)
	--: is(visitor, Visitor)
	--: returns()
	walks.Texts(value.texts, visitor)
end

function kinds.TextSequence(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.TextSequence, TextSequence))
	local function create_observed_value(value)
		--: is(value, videos.TextSequence)
		--: returns(TextSequence)
		local own = { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.TextsPart(watcher)).create_observed_value(value.parts) } --: is(own, TextSequence)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.TextSequence)
		--: returns(videos.TextSequence)
		return { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.TextsPart(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, videos.TextSequence)
		--: returns(videos.TextSequence)
		return {
			discriminator = "sequence",
			parts = call_observer.create_list_wrapper(kinds.TextsPart(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TextSequence(value)
	--: is(value, TextSequence)
	--: returns(String)
	return call_observer.format_record("TextSequence", call_observer.format_field("parts", call_observer.create_list_formatter(texts.TextsPart)(value.parts)))
end
function walks.TextSequence(value, visitor)
	--: is(value, TextSequence)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.TextsPart)(value.parts, visitor)
end

function kinds.Texts(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Texts, Texts))
	local function create_observed_value(value)
		--: is(value, videos.Texts)
		--: returns(Texts)
		if value.discriminator == "lines" then return kinds.TextLines(watcher).create_observed_value(value)
		elseif value.discriminator == "given" then return kinds.GivenTexts(watcher).create_observed_value(value)
		elseif value.discriminator == "in time" then return kinds.TextsInTime(watcher).create_observed_value(value)
		else return kinds.TextSequence(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, videos.Texts)
		--: returns(videos.Texts)
		if value.discriminator == "lines" then return kinds.TextLines(watcher).unwrap(value)
		elseif value.discriminator == "given" then return kinds.GivenTexts(watcher).unwrap(value)
		elseif value.discriminator == "in time" then return kinds.TextsInTime(watcher).unwrap(value)
		else return kinds.TextSequence(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, videos.Texts)
		--: returns(videos.Texts)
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
	--: returns(call_observer.ValueWrapper(videos.Track, videos.Track))
	local function unwrap(value)
		--: is(value, videos.Track)
		--: returns(videos.Track)
		return { sound = kind_sounds_Sound(watcher).unwrap(value.sound), language = value.language, title = value.title }
	end
	local function wrap(value)
		--: is(value, videos.Track)
		--: returns(videos.Track)
		return {
			sound = kind_sounds_Sound(watcher).wrap(value.sound),
			language = value.language,
			title = value.title,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Track(value)
	--: is(value, videos.Track)
	--: returns(String)
	return call_observer.format_record("Track", call_observer.format_field("sound", sounds_observer.texts.Sound(value.sound)) .. call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)))
end
function walks.Track(value, visitor)
	--: is(value, videos.Track)
	--: is(visitor, Visitor)
	--: returns()
	walk_sounds_Sound(value.sound, visitor)
end

function kinds.Subtitles(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Subtitles, Subtitles))
	local function create_observed_value(value)
		--: is(value, videos.Subtitles)
		--: returns(Subtitles)
		local own = { texts = kinds.Texts(watcher).create_observed_value(value.texts), language = value.language, title = value.title } --: is(own, Subtitles)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.Subtitles)
		--: returns(videos.Subtitles)
		return { texts = kinds.Texts(watcher).unwrap(value.texts), language = value.language, title = value.title }
	end
	local function wrap(value)
		--: is(value, videos.Subtitles)
		--: returns(videos.Subtitles)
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
	return call_observer.format_record("Subtitles", call_observer.format_field("texts", texts.Texts(value.texts)) .. call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)))
end
function walks.Subtitles(value, visitor)
	--: is(value, Subtitles)
	--: is(visitor, Visitor)
	--: returns()
	walks.Texts(value.texts, visitor)
end

function kinds.Chapter(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Chapter, videos.Chapter))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Chapter(value)
	--: is(value, videos.Chapter)
	--: returns(String)
	return call_observer.format_record("Chapter", call_observer.format_field("at_seconds", call_observer.text_from_number(value.at_seconds)) .. call_observer.format_field("title", call_observer.quote_text(value.title)))
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.About, About))
	return call_observer.create_map_wrapper(call_observer.create_content_wrapper(keeps(watcher, "About")))
end
function texts.About(value)
	--: is(value, About)
	--: returns(String)
	return call_observer.create_map_formatter(call_observer.text_from_content)(value)
end

function kinds.Film(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Film, Film))
	local function create_observed_value(value)
		--: is(value, videos.Film)
		--: returns(Film)
		local own = { seconds = value.seconds, picture = call_observer.create_optional_wrapper(kind_images_Picture(watcher)).create_observed_value(value.picture), pictures_per_second = value.pictures_per_second, sounds = value.sounds, subtitles = call_observer.create_list_wrapper(kinds.Subtitles(watcher)).create_observed_value(value.subtitles), chapters = value.chapters, about = kinds.About(watcher).create_observed_value(value.about), cover = call_observer.create_optional_wrapper(kind_images_Picture(watcher)).create_observed_value(value.cover) } --: is(own, Film)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.Film)
		--: returns(videos.Film)
		return { seconds = value.seconds, picture = call_observer.create_optional_wrapper(kind_images_Picture(watcher)).unwrap(value.picture), pictures_per_second = value.pictures_per_second, sounds = call_observer.create_list_wrapper(kinds.Track(watcher)).unwrap(value.sounds), subtitles = call_observer.create_list_wrapper(kinds.Subtitles(watcher)).unwrap(value.subtitles), chapters = value.chapters, about = value.about, cover = call_observer.create_optional_wrapper(kind_images_Picture(watcher)).unwrap(value.cover) }
	end
	local function wrap(value)
		--: is(value, videos.Film)
		--: returns(videos.Film)
		return {
			seconds = value.seconds,
			picture = call_observer.create_optional_wrapper(kind_images_Picture(watcher)).wrap(value.picture),
			pictures_per_second = value.pictures_per_second,
			sounds = call_observer.create_list_wrapper(kinds.Track(watcher)).wrap(value.sounds),
			subtitles = call_observer.create_list_wrapper(kinds.Subtitles(watcher)).wrap(value.subtitles),
			chapters = value.chapters,
			about = value.about,
			cover = call_observer.create_optional_wrapper(kind_images_Picture(watcher)).wrap(value.cover),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Film(value)
	--: is(value, Film)
	--: returns(String)
	return call_observer.format_record("Film", call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)) .. call_observer.format_field("picture", call_observer.create_optional_formatter(images_observer.texts.Picture)(value.picture)) .. call_observer.format_field("pictures_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.pictures_per_second)) .. call_observer.format_field("sounds", call_observer.create_list_formatter(texts.Track)(value.sounds)) .. call_observer.format_field("subtitles", call_observer.create_list_formatter(texts.Subtitles)(value.subtitles)) .. call_observer.format_field("chapters", call_observer.create_list_formatter(texts.Chapter)(value.chapters)) .. call_observer.format_field("about", texts.About(value.about)) .. call_observer.format_field("cover", call_observer.create_optional_formatter(images_observer.texts.Picture)(value.cover)))
end
function walks.Film(value, visitor)
	--: is(value, Film)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_optional(walk_images_Picture)(value.picture, visitor)
	call_observer.walk_list(walks.Track)(value.sounds, visitor)
	call_observer.walk_list(walks.Subtitles)(value.subtitles, visitor)
	call_observer.walk_optional(walk_images_Picture)(value.cover, visitor)
end

function M.GivenTexts(value, watcher)
	--: is(value, videos.GivenTexts)
	--: is(watcher, Watcher)
	--: returns(videos.GivenTexts)
	return kinds.GivenTexts(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.PictureSource.read" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	else
		walks.GivenTexts(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.PictureSource.read" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	else
		return texts.GivenTexts(call.on) .. ": read(" .. texts.Between(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Line))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
