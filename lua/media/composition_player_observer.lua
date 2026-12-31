-- From lua/media/composition_player.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local composition_player = require("media.composition_player")
local results = require("results")
local call_observer = require("call_observer")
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

--: Place = OneOf("FontContent.content", "MetadataTags", "RgbaImage.rgba_values", "SoundSamples.interleaved_samples", "SubtitleLine.text", "SvgImage.content", "TextImage.text")
--: PlaybackSnapshot = { image = Optional(pixel_buffer_observer.RgbaImage), subtitle_lines = List(videos_observer.SubtitleLine), position_seconds = Number, is_playing = Boolean, has_ended = Boolean, error_message = Optional(String) }
--: CompositionPlayer_get_snapshot = { does = "composition_player.CompositionPlayer.get_snapshot", on = composition_player.CompositionPlayer, answer = Optional(call_observer.ReturnValue(PlaybackSnapshot)) }
--: CompositionPlayer_play = { does = "composition_player.CompositionPlayer.play", on = composition_player.CompositionPlayer }
--: CompositionPlayer_pause = { does = "composition_player.CompositionPlayer.pause", on = composition_player.CompositionPlayer }
--: CompositionPlayer_seek_to = { does = "composition_player.CompositionPlayer.seek_to", on = composition_player.CompositionPlayer, given = Number }
--: CompositionPlayer_scrub_to = { does = "composition_player.CompositionPlayer.scrub_to", on = composition_player.CompositionPlayer, given = Number }
--: CompositionPlayer_step_frames = { does = "composition_player.CompositionPlayer.step_frames", on = composition_player.CompositionPlayer, given = Number }
--: CompositionPlayer_set_speed = { does = "composition_player.CompositionPlayer.set_speed", on = composition_player.CompositionPlayer, given = Number }
--: CompositionPlayer_set_volume = { does = "composition_player.CompositionPlayer.set_volume", on = composition_player.CompositionPlayer, given = Number }
--: CompositionPlayer_select_sound_track = { does = "composition_player.CompositionPlayer.select_sound_track", on = composition_player.CompositionPlayer, given = Optional(Number) }
--: CompositionPlayer_select_subtitle_track = { does = "composition_player.CompositionPlayer.select_subtitle_track", on = composition_player.CompositionPlayer, given = Optional(Number) }
--: CompositionPlayer_close = { does = "composition_player.CompositionPlayer.close", on = composition_player.CompositionPlayer }
--: Call = OneOf(CompositionPlayer_get_snapshot, CompositionPlayer_play, CompositionPlayer_pause, CompositionPlayer_seek_to, CompositionPlayer_scrub_to, CompositionPlayer_step_frames, CompositionPlayer_set_speed, CompositionPlayer_set_volume, CompositionPlayer_select_sound_track, CompositionPlayer_select_subtitle_track, CompositionPlayer_close, images_observer.Call, sounds_observer.Call, videos_observer.SubtitleSource_read_lines)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { CompositionPlayer = Optional(Function({ composition_player.CompositionPlayer }, {})), MediaImageSource = Optional(Function({ images.MediaImageSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), SubtitleSource = Optional(Function({ videos.SubtitleSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local CompositionPlayer_originals = weak_map() --: is(CompositionPlayer_originals, Map(composition_player.CompositionPlayer, composition_player.CompositionPlayer))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function pixel_buffer_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(pixel_buffer_observer.Watcher)
	return { keeps_content = watcher.keeps_content }
end
local function kind_pixel_buffer_RgbaImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pixel_buffer.RgbaImage, pixel_buffer_observer.RgbaImage))
	return pixel_buffer_observer.kinds.RgbaImage(pixel_buffer_watcher(watcher))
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
	return { MediaImageSource = visitor.MediaImageSource }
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
	return { MediaImageSource = visitor.MediaImageSource, SoundSource = visitor.SoundSource, SubtitleSource = visitor.SubtitleSource }
end
local function kind_videos_SubtitleLine(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.SubtitleLine, videos_observer.SubtitleLine))
	return videos_observer.kinds.SubtitleLine(videos_watcher(watcher))
end
local function kind_videos_VideoChapter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.VideoChapter, videos.VideoChapter))
	return videos_observer.kinds.VideoChapter(videos_watcher(watcher))
end

function kinds.TrackDescription(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(composition_player.TrackDescription, composition_player.TrackDescription))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.TrackDescription(value)
	--: is(value, composition_player.TrackDescription)
	--: returns(String)
	return call_observer.format_record("TrackDescription", call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)))
end

function kinds.PlaybackSnapshot(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(composition_player.PlaybackSnapshot, PlaybackSnapshot))
	local function create_observed_value(value)
		--: is(value, composition_player.PlaybackSnapshot)
		--: returns(PlaybackSnapshot)
		local own = { image = call_observer.create_optional_wrapper(kind_pixel_buffer_RgbaImage(watcher)).create_observed_value(value.image), subtitle_lines = call_observer.create_list_wrapper(kind_videos_SubtitleLine(watcher)).create_observed_value(value.subtitle_lines), position_seconds = value.position_seconds, is_playing = value.is_playing, has_ended = value.has_ended, error_message = value.error_message } --: is(own, PlaybackSnapshot)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PlaybackSnapshot(value)
	--: is(value, PlaybackSnapshot)
	--: returns(String)
	return call_observer.format_record("PlaybackSnapshot", call_observer.format_field("image", call_observer.create_optional_formatter(pixel_buffer_observer.texts.RgbaImage)(value.image)) .. call_observer.format_field("subtitle_lines", call_observer.create_list_formatter(videos_observer.texts.SubtitleLine)(value.subtitle_lines)) .. call_observer.format_field("position_seconds", call_observer.text_from_number(value.position_seconds)) .. call_observer.format_field("is_playing", call_observer.text_from_boolean(value.is_playing)) .. call_observer.format_field("has_ended", call_observer.text_from_boolean(value.has_ended)) .. call_observer.format_field("error_message", call_observer.create_optional_formatter(call_observer.quote_text)(value.error_message)))
end

function kinds.CompositionPlayer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(composition_player.CompositionPlayer, composition_player.CompositionPlayer))
	local function unwrap(value)
		--: is(value, composition_player.CompositionPlayer)
		--: returns(composition_player.CompositionPlayer)
		return CompositionPlayer_originals[value] or value
	end
	local function wrap(value)
		--: is(value, composition_player.CompositionPlayer)
		--: returns(composition_player.CompositionPlayer)
		local own_get_snapshot = value.get_snapshot
		local own_play = value.play
		local own_pause = value.pause
		local own_seek_to = value.seek_to
		local own_scrub_to = value.scrub_to
		local own_step_frames = value.step_frames
		local own_set_speed = value.set_speed
		local own_set_volume = value.set_volume
		local own_select_sound_track = value.select_sound_track
		local own_select_subtitle_track = value.select_subtitle_track
		local own_close = value.close
		local kept = {} --: is(kept, List(composition_player.CompositionPlayer))
		local function on() return kept[1] or value end
		local wrapped = {
			duration_seconds = value.duration_seconds,
			sound_tracks = value.sound_tracks,
			subtitle_tracks = value.subtitle_tracks,
			chapters = value.chapters,
			get_snapshot = function()
			return call_observer.wrap_sync_function(function() return own_get_snapshot() end, kinds.PlaybackSnapshot(watcher), watcher.began, function(answer)
				local call = { does = "composition_player.CompositionPlayer.get_snapshot", on = on(), answer = answer } --: is(call, CompositionPlayer_get_snapshot)
				return call
			end)()
		end,
			play = function()
			local call = { does = "composition_player.CompositionPlayer.play", on = on() } --: is(call, CompositionPlayer_play)
			watcher.began(call)
			own_play()
		end,
			pause = function()
			local call = { does = "composition_player.CompositionPlayer.pause", on = on() } --: is(call, CompositionPlayer_pause)
			watcher.began(call)
			own_pause()
		end,
			seek_to = function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "composition_player.CompositionPlayer.seek_to", on = on(), given = given_noted } --: is(call, CompositionPlayer_seek_to)
			watcher.began(call)
			own_seek_to(call_observer.number_wrapper.unwrap(given))
		end,
			scrub_to = function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "composition_player.CompositionPlayer.scrub_to", on = on(), given = given_noted } --: is(call, CompositionPlayer_scrub_to)
			watcher.began(call)
			own_scrub_to(call_observer.number_wrapper.unwrap(given))
		end,
			step_frames = own_step_frames and function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "composition_player.CompositionPlayer.step_frames", on = on(), given = given_noted } --: is(call, CompositionPlayer_step_frames)
			watcher.began(call)
			own_step_frames(call_observer.number_wrapper.unwrap(given))
		end or nil,
			set_speed = function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "composition_player.CompositionPlayer.set_speed", on = on(), given = given_noted } --: is(call, CompositionPlayer_set_speed)
			watcher.began(call)
			own_set_speed(call_observer.number_wrapper.unwrap(given))
		end,
			set_volume = function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "composition_player.CompositionPlayer.set_volume", on = on(), given = given_noted } --: is(call, CompositionPlayer_set_volume)
			watcher.began(call)
			own_set_volume(call_observer.number_wrapper.unwrap(given))
		end,
			select_sound_track = function(given)
			local given_noted = call_observer.create_optional_wrapper(call_observer.number_wrapper).create_observed_value(given)
			local call = { does = "composition_player.CompositionPlayer.select_sound_track", on = on(), given = given_noted } --: is(call, CompositionPlayer_select_sound_track)
			watcher.began(call)
			own_select_sound_track(call_observer.create_optional_wrapper(call_observer.number_wrapper).unwrap(given))
		end,
			select_subtitle_track = function(given)
			local given_noted = call_observer.create_optional_wrapper(call_observer.number_wrapper).create_observed_value(given)
			local call = { does = "composition_player.CompositionPlayer.select_subtitle_track", on = on(), given = given_noted } --: is(call, CompositionPlayer_select_subtitle_track)
			watcher.began(call)
			own_select_subtitle_track(call_observer.create_optional_wrapper(call_observer.number_wrapper).unwrap(given))
		end,
			close = function()
			local call = { does = "composition_player.CompositionPlayer.close", on = on() } --: is(call, CompositionPlayer_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, composition_player.CompositionPlayer)
		kept[1] = wrapped
		CompositionPlayer_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.CompositionPlayer(value)
	--: is(value, composition_player.CompositionPlayer)
	--: returns(String)
	return call_observer.format_record("CompositionPlayer", call_observer.format_field("duration_seconds", call_observer.text_from_number(value.duration_seconds)) .. call_observer.format_field("sound_tracks", call_observer.create_list_formatter(texts.TrackDescription)(value.sound_tracks)) .. call_observer.format_field("subtitle_tracks", call_observer.create_list_formatter(texts.TrackDescription)(value.subtitle_tracks)) .. call_observer.format_field("chapters", call_observer.create_list_formatter(videos_observer.texts.VideoChapter)(value.chapters)))
end
function walks.CompositionPlayer(value, visitor)
	--: is(value, composition_player.CompositionPlayer)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.CompositionPlayer
	if take then take(value) end
end

function M.CompositionPlayer(value, watcher)
	--: is(value, composition_player.CompositionPlayer)
	--: is(watcher, Watcher)
	--: returns(composition_player.CompositionPlayer)
	return kinds.CompositionPlayer(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "images.MediaImageSource.read_image" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "videos.SubtitleSource.read_lines" then
		videos_observer.visit(call, videos_visitor(visitor))
	elseif call.does == "composition_player.CompositionPlayer.get_snapshot" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.play" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.pause" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.seek_to" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.scrub_to" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.step_frames" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.set_speed" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.set_volume" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.select_sound_track" then
		walks.CompositionPlayer(call.on, visitor)
	elseif call.does == "composition_player.CompositionPlayer.select_subtitle_track" then
		walks.CompositionPlayer(call.on, visitor)
	else
		walks.CompositionPlayer(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "images.MediaImageSource.read_image" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	elseif call.does == "videos.SubtitleSource.read_lines" then
		return videos_observer.to_text(call)
	elseif call.does == "composition_player.CompositionPlayer.get_snapshot" then
		return texts.CompositionPlayer(call.on) .. ": get_snapshot" .. "()" .. call_observer.create_return_value_formatter(texts.PlaybackSnapshot)(call.answer)
	elseif call.does == "composition_player.CompositionPlayer.play" then
		return texts.CompositionPlayer(call.on) .. ": play" .. "()"
	elseif call.does == "composition_player.CompositionPlayer.pause" then
		return texts.CompositionPlayer(call.on) .. ": pause" .. "()"
	elseif call.does == "composition_player.CompositionPlayer.seek_to" then
		return texts.CompositionPlayer(call.on) .. ": seek_to" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "composition_player.CompositionPlayer.scrub_to" then
		return texts.CompositionPlayer(call.on) .. ": scrub_to" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "composition_player.CompositionPlayer.step_frames" then
		return texts.CompositionPlayer(call.on) .. ": step_frames" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "composition_player.CompositionPlayer.set_speed" then
		return texts.CompositionPlayer(call.on) .. ": set_speed" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "composition_player.CompositionPlayer.set_volume" then
		return texts.CompositionPlayer(call.on) .. ": set_volume" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "composition_player.CompositionPlayer.select_sound_track" then
		return texts.CompositionPlayer(call.on) .. ": select_sound_track" .. "(" .. call_observer.create_optional_formatter(call_observer.text_from_number)(call.given) .. ")"
	elseif call.does == "composition_player.CompositionPlayer.select_subtitle_track" then
		return texts.CompositionPlayer(call.on) .. ": select_subtitle_track" .. "(" .. call_observer.create_optional_formatter(call_observer.text_from_number)(call.given) .. ")"
	else
		return texts.CompositionPlayer(call.on) .. ": close" .. "()"
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
