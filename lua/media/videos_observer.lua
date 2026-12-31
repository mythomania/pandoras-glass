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

--: Place = OneOf("FontContent.content", "MetadataTags", "RgbaImage.rgba_values", "SoundSamples.interleaved_samples", "SubtitleLine.text", "SvgImage.content", "TextImage.text")
--: SubtitleLine = { start_seconds = Number, duration_seconds = Optional(Number), text = call_observer.ObservedContent }
--: SubtitleLineList = { discriminator = "lines", lines = List(SubtitleLine) }
--: RetimedSubtitles = { discriminator = "retimed", input = SubtitleComposition, start_seconds = Number }
--: SubtitleSequencePart = { input = SubtitleComposition, duration_seconds = Number }
--: SubtitleSequence = { discriminator = "sequence", parts = List(SubtitleSequencePart) }
--: SubtitleComposition = OneOf(SubtitleLineList, videos.SubtitleSource, RetimedSubtitles, SubtitleSequence)
--: SubtitleTrack = { subtitles = SubtitleComposition, language = Optional(String), title = Optional(String) }
--: MetadataTags = Map(String, call_observer.ObservedContent)
--: VideoComposition = { duration_seconds = Number, image = Optional(images_observer.ImageComposition), frames_per_second = Optional(Number), sound_tracks = List(videos.SoundTrack), subtitle_tracks = List(SubtitleTrack), chapters = List(videos.VideoChapter), metadata_tags = MetadataTags, cover_image = Optional(images_observer.ImageComposition) }
--: SubtitleSource_read_lines = { does = "videos.SubtitleSource.read_lines", on = videos.SubtitleSource, given = videos.SubtitleTimeRange, result = Optional(results.Result(List(SubtitleLine))) }
--: Call = OneOf(SubtitleSource_read_lines, images_observer.Call, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SubtitleSource = Optional(Function({ videos.SubtitleSource }, {})), MediaImageSource = Optional(Function({ images.MediaImageSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local SubtitleSource_originals = weak_map() --: is(SubtitleSource_originals, Map(videos.SubtitleSource, videos.SubtitleSource))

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
	return { MediaImageSource = visitor.MediaImageSource }
end
local function walk_images_ImageComposition(value, visitor)
	--: is(value, images_observer.ImageComposition)
	--: is(visitor, Visitor)
	--: returns()
	images_observer.walks.ImageComposition(value, images_visitor(visitor))
end
local function kind_images_ImageComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(images.ImageComposition, images_observer.ImageComposition))
	return images_observer.kinds.ImageComposition(images_watcher(watcher))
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
local function walk_sounds_SoundComposition(value, visitor)
	--: is(value, sounds.SoundComposition)
	--: is(visitor, Visitor)
	--: returns()
	sounds_observer.walks.SoundComposition(value, sounds_visitor(visitor))
end
local function kind_sounds_SoundComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundComposition, sounds.SoundComposition))
	return sounds_observer.kinds.SoundComposition(sounds_watcher(watcher))
end

function kinds.SubtitleLine(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleLine, SubtitleLine))
	local function create_observed_value(value)
		--: is(value, videos.SubtitleLine)
		--: returns(SubtitleLine)
		local own = { start_seconds = value.start_seconds, duration_seconds = value.duration_seconds, text = call_observer.create_content_wrapper(keeps(watcher, "SubtitleLine.text")).create_observed_value(value.text) } --: is(own, SubtitleLine)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SubtitleLine(value)
	--: is(value, SubtitleLine)
	--: returns(String)
	return call_observer.format_record("SubtitleLine", call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("duration_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.duration_seconds)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.SubtitleLineList(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleLineList, SubtitleLineList))
	local function create_observed_value(value)
		--: is(value, videos.SubtitleLineList)
		--: returns(SubtitleLineList)
		local own = { discriminator = "lines", lines = call_observer.create_list_wrapper(kinds.SubtitleLine(watcher)).create_observed_value(value.lines) } --: is(own, SubtitleLineList)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SubtitleLineList(value)
	--: is(value, SubtitleLineList)
	--: returns(String)
	return call_observer.format_record("SubtitleLineList", call_observer.format_field("lines", call_observer.create_list_formatter(texts.SubtitleLine)(value.lines)))
end

function kinds.SubtitleTimeRange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleTimeRange, videos.SubtitleTimeRange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SubtitleTimeRange(value)
	--: is(value, videos.SubtitleTimeRange)
	--: returns(String)
	return call_observer.format_record("SubtitleTimeRange", call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("end_seconds", call_observer.text_from_number(value.end_seconds)))
end

function kinds.SubtitleSource(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleSource, videos.SubtitleSource))
	local function unwrap(value)
		--: is(value, videos.SubtitleSource)
		--: returns(videos.SubtitleSource)
		return SubtitleSource_originals[value] or value
	end
	local function wrap(value)
		--: is(value, videos.SubtitleSource)
		--: returns(videos.SubtitleSource)
		local own_read_lines = value.read_lines
		local kept = {} --: is(kept, List(videos.SubtitleSource))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "source",
			read_lines = function(given, told)
			local given_noted = kinds.SubtitleTimeRange(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_lines(kinds.SubtitleTimeRange(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.SubtitleLine(watcher)), watcher.began, function(result)
				local call = { does = "videos.SubtitleSource.read_lines", on = on(), given = given_noted, result = result } --: is(call, SubtitleSource_read_lines)
				return call
			end)(told)
		end,
		} --: is(wrapped, videos.SubtitleSource)
		kept[1] = wrapped
		SubtitleSource_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SubtitleSource(_)
	--: is(_, videos.SubtitleSource)
	--: returns(String)
	return "SubtitleSource"
end
function walks.SubtitleSource(value, visitor)
	--: is(value, videos.SubtitleSource)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SubtitleSource
	if take then take(value) end
end

function kinds.RetimedSubtitles(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.RetimedSubtitles, RetimedSubtitles))
	local function create_observed_value(value)
		--: is(value, videos.RetimedSubtitles)
		--: returns(RetimedSubtitles)
		local own = { discriminator = "retimed", input = kinds.SubtitleComposition(watcher).create_observed_value(value.input), start_seconds = value.start_seconds } --: is(own, RetimedSubtitles)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.RetimedSubtitles)
		--: returns(videos.RetimedSubtitles)
		return { discriminator = "retimed", input = kinds.SubtitleComposition(watcher).unwrap(value.input), start_seconds = value.start_seconds }
	end
	local function wrap(value)
		--: is(value, videos.RetimedSubtitles)
		--: returns(videos.RetimedSubtitles)
		return {
			discriminator = "retimed",
			input = kinds.SubtitleComposition(watcher).wrap(value.input),
			start_seconds = value.start_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.RetimedSubtitles(value)
	--: is(value, RetimedSubtitles)
	--: returns(String)
	return call_observer.format_record("RetimedSubtitles", call_observer.format_field("input", texts.SubtitleComposition(value.input)) .. call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)))
end
function walks.RetimedSubtitles(value, visitor)
	--: is(value, RetimedSubtitles)
	--: is(visitor, Visitor)
	--: returns()
	walks.SubtitleComposition(value.input, visitor)
end

function kinds.SubtitleSequencePart(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleSequencePart, SubtitleSequencePart))
	local function create_observed_value(value)
		--: is(value, videos.SubtitleSequencePart)
		--: returns(SubtitleSequencePart)
		local own = { input = kinds.SubtitleComposition(watcher).create_observed_value(value.input), duration_seconds = value.duration_seconds } --: is(own, SubtitleSequencePart)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.SubtitleSequencePart)
		--: returns(videos.SubtitleSequencePart)
		return { input = kinds.SubtitleComposition(watcher).unwrap(value.input), duration_seconds = value.duration_seconds }
	end
	local function wrap(value)
		--: is(value, videos.SubtitleSequencePart)
		--: returns(videos.SubtitleSequencePart)
		return {
			input = kinds.SubtitleComposition(watcher).wrap(value.input),
			duration_seconds = value.duration_seconds,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.SubtitleSequencePart(value)
	--: is(value, SubtitleSequencePart)
	--: returns(String)
	return call_observer.format_record("SubtitleSequencePart", call_observer.format_field("input", texts.SubtitleComposition(value.input)) .. call_observer.format_field("duration_seconds", call_observer.text_from_number(value.duration_seconds)))
end
function walks.SubtitleSequencePart(value, visitor)
	--: is(value, SubtitleSequencePart)
	--: is(visitor, Visitor)
	--: returns()
	walks.SubtitleComposition(value.input, visitor)
end

function kinds.SubtitleSequence(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleSequence, SubtitleSequence))
	local function create_observed_value(value)
		--: is(value, videos.SubtitleSequence)
		--: returns(SubtitleSequence)
		local own = { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.SubtitleSequencePart(watcher)).create_observed_value(value.parts) } --: is(own, SubtitleSequence)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.SubtitleSequence)
		--: returns(videos.SubtitleSequence)
		return { discriminator = "sequence", parts = call_observer.create_list_wrapper(kinds.SubtitleSequencePart(watcher)).unwrap(value.parts) }
	end
	local function wrap(value)
		--: is(value, videos.SubtitleSequence)
		--: returns(videos.SubtitleSequence)
		return {
			discriminator = "sequence",
			parts = call_observer.create_list_wrapper(kinds.SubtitleSequencePart(watcher)).wrap(value.parts),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.SubtitleSequence(value)
	--: is(value, SubtitleSequence)
	--: returns(String)
	return call_observer.format_record("SubtitleSequence", call_observer.format_field("parts", call_observer.create_list_formatter(texts.SubtitleSequencePart)(value.parts)))
end
function walks.SubtitleSequence(value, visitor)
	--: is(value, SubtitleSequence)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.SubtitleSequencePart)(value.parts, visitor)
end

function kinds.SubtitleComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleComposition, SubtitleComposition))
	local function create_observed_value(value)
		--: is(value, videos.SubtitleComposition)
		--: returns(SubtitleComposition)
		if value.discriminator == "lines" then return kinds.SubtitleLineList(watcher).create_observed_value(value)
		elseif value.discriminator == "source" then return kinds.SubtitleSource(watcher).create_observed_value(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedSubtitles(watcher).create_observed_value(value)
		else return kinds.SubtitleSequence(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, videos.SubtitleComposition)
		--: returns(videos.SubtitleComposition)
		if value.discriminator == "lines" then return kinds.SubtitleLineList(watcher).unwrap(value)
		elseif value.discriminator == "source" then return kinds.SubtitleSource(watcher).unwrap(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedSubtitles(watcher).unwrap(value)
		else return kinds.SubtitleSequence(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, videos.SubtitleComposition)
		--: returns(videos.SubtitleComposition)
		if value.discriminator == "lines" then return kinds.SubtitleLineList(watcher).wrap(value)
		elseif value.discriminator == "source" then return kinds.SubtitleSource(watcher).wrap(value)
		elseif value.discriminator == "retimed" then return kinds.RetimedSubtitles(watcher).wrap(value)
		else return kinds.SubtitleSequence(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.SubtitleComposition(value)
	--: is(value, SubtitleComposition)
	--: returns(String)
		if value.discriminator == "lines" then return texts.SubtitleLineList(value)
		elseif value.discriminator == "source" then return texts.SubtitleSource(value)
		elseif value.discriminator == "retimed" then return texts.RetimedSubtitles(value)
		else return texts.SubtitleSequence(value) end
end
function walks.SubtitleComposition(value, visitor)
	--: is(value, SubtitleComposition)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "lines" then return
		elseif value.discriminator == "source" then walks.SubtitleSource(value, visitor)
		elseif value.discriminator == "retimed" then walks.RetimedSubtitles(value, visitor)
		else walks.SubtitleSequence(value, visitor) end
end

function kinds.SoundTrack(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SoundTrack, videos.SoundTrack))
	local function unwrap(value)
		--: is(value, videos.SoundTrack)
		--: returns(videos.SoundTrack)
		return { sound = kind_sounds_SoundComposition(watcher).unwrap(value.sound), language = value.language, title = value.title }
	end
	local function wrap(value)
		--: is(value, videos.SoundTrack)
		--: returns(videos.SoundTrack)
		return {
			sound = kind_sounds_SoundComposition(watcher).wrap(value.sound),
			language = value.language,
			title = value.title,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundTrack(value)
	--: is(value, videos.SoundTrack)
	--: returns(String)
	return call_observer.format_record("SoundTrack", call_observer.format_field("sound", sounds_observer.texts.SoundComposition(value.sound)) .. call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)))
end
function walks.SoundTrack(value, visitor)
	--: is(value, videos.SoundTrack)
	--: is(visitor, Visitor)
	--: returns()
	walk_sounds_SoundComposition(value.sound, visitor)
end

function kinds.SubtitleTrack(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleTrack, SubtitleTrack))
	local function create_observed_value(value)
		--: is(value, videos.SubtitleTrack)
		--: returns(SubtitleTrack)
		local own = { subtitles = kinds.SubtitleComposition(watcher).create_observed_value(value.subtitles), language = value.language, title = value.title } --: is(own, SubtitleTrack)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.SubtitleTrack)
		--: returns(videos.SubtitleTrack)
		return { subtitles = kinds.SubtitleComposition(watcher).unwrap(value.subtitles), language = value.language, title = value.title }
	end
	local function wrap(value)
		--: is(value, videos.SubtitleTrack)
		--: returns(videos.SubtitleTrack)
		return {
			subtitles = kinds.SubtitleComposition(watcher).wrap(value.subtitles),
			language = value.language,
			title = value.title,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.SubtitleTrack(value)
	--: is(value, SubtitleTrack)
	--: returns(String)
	return call_observer.format_record("SubtitleTrack", call_observer.format_field("subtitles", texts.SubtitleComposition(value.subtitles)) .. call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)))
end
function walks.SubtitleTrack(value, visitor)
	--: is(value, SubtitleTrack)
	--: is(visitor, Visitor)
	--: returns()
	walks.SubtitleComposition(value.subtitles, visitor)
end

function kinds.VideoChapter(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(videos.VideoChapter, videos.VideoChapter))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.VideoChapter(value)
	--: is(value, videos.VideoChapter)
	--: returns(String)
	return call_observer.format_record("VideoChapter", call_observer.format_field("start_seconds", call_observer.text_from_number(value.start_seconds)) .. call_observer.format_field("title", call_observer.quote_text(value.title)))
end

function kinds.MetadataTags(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.MetadataTags, MetadataTags))
	return call_observer.create_map_wrapper(call_observer.create_content_wrapper(keeps(watcher, "MetadataTags")))
end
function texts.MetadataTags(value)
	--: is(value, MetadataTags)
	--: returns(String)
	return call_observer.create_map_formatter(call_observer.text_from_content)(value)
end

function kinds.VideoComposition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.VideoComposition, VideoComposition))
	local function create_observed_value(value)
		--: is(value, videos.VideoComposition)
		--: returns(VideoComposition)
		local own = { duration_seconds = value.duration_seconds, image = call_observer.create_optional_wrapper(kind_images_ImageComposition(watcher)).create_observed_value(value.image), frames_per_second = value.frames_per_second, sound_tracks = value.sound_tracks, subtitle_tracks = call_observer.create_list_wrapper(kinds.SubtitleTrack(watcher)).create_observed_value(value.subtitle_tracks), chapters = value.chapters, metadata_tags = kinds.MetadataTags(watcher).create_observed_value(value.metadata_tags), cover_image = call_observer.create_optional_wrapper(kind_images_ImageComposition(watcher)).create_observed_value(value.cover_image) } --: is(own, VideoComposition)
		return own
	end
	local function unwrap(value)
		--: is(value, videos.VideoComposition)
		--: returns(videos.VideoComposition)
		return { duration_seconds = value.duration_seconds, image = call_observer.create_optional_wrapper(kind_images_ImageComposition(watcher)).unwrap(value.image), frames_per_second = value.frames_per_second, sound_tracks = call_observer.create_list_wrapper(kinds.SoundTrack(watcher)).unwrap(value.sound_tracks), subtitle_tracks = call_observer.create_list_wrapper(kinds.SubtitleTrack(watcher)).unwrap(value.subtitle_tracks), chapters = value.chapters, metadata_tags = value.metadata_tags, cover_image = call_observer.create_optional_wrapper(kind_images_ImageComposition(watcher)).unwrap(value.cover_image) }
	end
	local function wrap(value)
		--: is(value, videos.VideoComposition)
		--: returns(videos.VideoComposition)
		return {
			duration_seconds = value.duration_seconds,
			image = call_observer.create_optional_wrapper(kind_images_ImageComposition(watcher)).wrap(value.image),
			frames_per_second = value.frames_per_second,
			sound_tracks = call_observer.create_list_wrapper(kinds.SoundTrack(watcher)).wrap(value.sound_tracks),
			subtitle_tracks = call_observer.create_list_wrapper(kinds.SubtitleTrack(watcher)).wrap(value.subtitle_tracks),
			chapters = value.chapters,
			metadata_tags = value.metadata_tags,
			cover_image = call_observer.create_optional_wrapper(kind_images_ImageComposition(watcher)).wrap(value.cover_image),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.VideoComposition(value)
	--: is(value, VideoComposition)
	--: returns(String)
	return call_observer.format_record("VideoComposition", call_observer.format_field("duration_seconds", call_observer.text_from_number(value.duration_seconds)) .. call_observer.format_field("image", call_observer.create_optional_formatter(images_observer.texts.ImageComposition)(value.image)) .. call_observer.format_field("frames_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.frames_per_second)) .. call_observer.format_field("sound_tracks", call_observer.create_list_formatter(texts.SoundTrack)(value.sound_tracks)) .. call_observer.format_field("subtitle_tracks", call_observer.create_list_formatter(texts.SubtitleTrack)(value.subtitle_tracks)) .. call_observer.format_field("chapters", call_observer.create_list_formatter(texts.VideoChapter)(value.chapters)) .. call_observer.format_field("metadata_tags", texts.MetadataTags(value.metadata_tags)) .. call_observer.format_field("cover_image", call_observer.create_optional_formatter(images_observer.texts.ImageComposition)(value.cover_image)))
end
function walks.VideoComposition(value, visitor)
	--: is(value, VideoComposition)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_optional(walk_images_ImageComposition)(value.image, visitor)
	call_observer.walk_list(walks.SoundTrack)(value.sound_tracks, visitor)
	call_observer.walk_list(walks.SubtitleTrack)(value.subtitle_tracks, visitor)
	call_observer.walk_optional(walk_images_ImageComposition)(value.cover_image, visitor)
end

function M.SubtitleSource(value, watcher)
	--: is(value, videos.SubtitleSource)
	--: is(watcher, Watcher)
	--: returns(videos.SubtitleSource)
	return kinds.SubtitleSource(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.MediaImageSource.read_image" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	else
		walks.SubtitleSource(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.MediaImageSource.read_image" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	else
		return texts.SubtitleSource(call.on) .. ": read_lines(" .. texts.SubtitleTimeRange(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SubtitleLine))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
