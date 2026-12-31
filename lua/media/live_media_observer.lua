-- From lua/media/live_media.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local live_media = require("media.live_media")
local results = require("results")
local call_observer = require("call_observer")
local pixel_buffer = require("media.pixel_buffer")
local pixel_buffer_observer = require("media.pixel_buffer_observer")
local animated_values = require("media.animated_values")
local animated_values_observer = require("media.animated_values_observer")
local sounds = require("media.sounds")
local sounds_observer = require("media.sounds_observer")

--: Place = OneOf("RgbaImage.rgba_values", "SoundSamples.interleaved_samples")
--: LiveImage = { image = pixel_buffer_observer.RgbaImage, timestamp_seconds = Number }
--: LiveSound = { samples = sounds_observer.SoundSamples, timestamp_seconds = Number }
--: LiveMediaListener_on_image = { does = "live_media.LiveMediaListener.on_image", on = live_media.LiveMediaListener, given = LiveImage }
--: LiveMediaListener_on_sound = { does = "live_media.LiveMediaListener.on_sound", on = live_media.LiveMediaListener, given = LiveSound }
--: LiveMediaListener_on_samples_lost = { does = "live_media.LiveMediaListener.on_samples_lost", on = live_media.LiveMediaListener, given = live_media.LostSamples }
--: LiveMedia_receive = { does = "live_media.LiveMedia.receive", on = live_media.LiveMedia, given = live_media.LiveMediaListener, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(LiveMediaListener_on_image, LiveMediaListener_on_sound, LiveMediaListener_on_samples_lost, LiveMedia_receive, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { LiveMediaListener = Optional(Function({ live_media.LiveMediaListener }, {})), LiveMedia = Optional(Function({ live_media.LiveMedia }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local LiveMediaListener_originals = weak_map() --: is(LiveMediaListener_originals, Map(live_media.LiveMediaListener, live_media.LiveMediaListener))
local LiveMedia_originals = weak_map() --: is(LiveMedia_originals, Map(live_media.LiveMedia, live_media.LiveMedia))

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
local function kind_sounds_SoundSamples(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.SoundSamples, sounds_observer.SoundSamples))
	return sounds_observer.kinds.SoundSamples(sounds_watcher(watcher))
end

function kinds.LiveImageFormat(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveImageFormat, live_media.LiveImageFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LiveImageFormat(value)
	--: is(value, live_media.LiveImageFormat)
	--: returns(String)
	return call_observer.format_record("LiveImageFormat", call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)) .. call_observer.format_field("frames_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.frames_per_second)))
end

function kinds.LiveSoundFormat(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveSoundFormat, live_media.LiveSoundFormat))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LiveSoundFormat(value)
	--: is(value, live_media.LiveSoundFormat)
	--: returns(String)
	return call_observer.format_record("LiveSoundFormat", call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)))
end

function kinds.LiveMediaKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveMediaKind, live_media.LiveMediaKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LiveMediaKind(value)
	--: is(value, live_media.LiveMediaKind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.LiveImage(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveImage, LiveImage))
	local function create_observed_value(value)
		--: is(value, live_media.LiveImage)
		--: returns(LiveImage)
		local own = { image = kind_pixel_buffer_RgbaImage(watcher).create_observed_value(value.image), timestamp_seconds = value.timestamp_seconds } --: is(own, LiveImage)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.LiveImage(value)
	--: is(value, LiveImage)
	--: returns(String)
	return call_observer.format_record("LiveImage", call_observer.format_field("image", pixel_buffer_observer.texts.RgbaImage(value.image)) .. call_observer.format_field("timestamp_seconds", call_observer.text_from_number(value.timestamp_seconds)))
end

function kinds.LiveSound(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveSound, LiveSound))
	local function create_observed_value(value)
		--: is(value, live_media.LiveSound)
		--: returns(LiveSound)
		local own = { samples = kind_sounds_SoundSamples(watcher).create_observed_value(value.samples), timestamp_seconds = value.timestamp_seconds } --: is(own, LiveSound)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.LiveSound(value)
	--: is(value, LiveSound)
	--: returns(String)
	return call_observer.format_record("LiveSound", call_observer.format_field("samples", sounds_observer.texts.SoundSamples(value.samples)) .. call_observer.format_field("timestamp_seconds", call_observer.text_from_number(value.timestamp_seconds)))
end

function kinds.LostSamples(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LostSamples, live_media.LostSamples))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LostSamples(value)
	--: is(value, live_media.LostSamples)
	--: returns(String)
	return call_observer.format_record("LostSamples", call_observer.format_field("media_kind", texts.LiveMediaKind(value.media_kind)) .. call_observer.format_field("duration_seconds", call_observer.text_from_number(value.duration_seconds)))
end

function kinds.LiveMediaListener(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveMediaListener, live_media.LiveMediaListener))
	local function wrap(value)
		--: is(value, live_media.LiveMediaListener)
		--: returns(live_media.LiveMediaListener)
		local own_on_image = value.on_image
		local own_on_sound = value.on_sound
		local own_on_samples_lost = value.on_samples_lost
		local kept = {} --: is(kept, List(live_media.LiveMediaListener))
		local function on() return kept[1] or value end
		local wrapped = {
			on_image = own_on_image and function(given)
			local given_noted = kinds.LiveImage(watcher).create_observed_value(given)
			local call = { does = "live_media.LiveMediaListener.on_image", on = on(), given = given_noted } --: is(call, LiveMediaListener_on_image)
			watcher.began(call)
			own_on_image(kinds.LiveImage(watcher).unwrap(given))
		end or nil,
			on_sound = own_on_sound and function(given)
			local given_noted = kinds.LiveSound(watcher).create_observed_value(given)
			local call = { does = "live_media.LiveMediaListener.on_sound", on = on(), given = given_noted } --: is(call, LiveMediaListener_on_sound)
			watcher.began(call)
			own_on_sound(kinds.LiveSound(watcher).unwrap(given))
		end or nil,
			on_samples_lost = function(given)
			local given_noted = kinds.LostSamples(watcher).create_observed_value(given)
			local call = { does = "live_media.LiveMediaListener.on_samples_lost", on = on(), given = given_noted } --: is(call, LiveMediaListener_on_samples_lost)
			watcher.began(call)
			own_on_samples_lost(kinds.LostSamples(watcher).unwrap(given))
		end,
		} --: is(wrapped, live_media.LiveMediaListener)
		kept[1] = wrapped
		LiveMediaListener_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = wrap, create_observed_value = function(value) return value end }
end
function texts.LiveMediaListener(_)
	--: is(_, live_media.LiveMediaListener)
	--: returns(String)
	return "LiveMediaListener"
end
function walks.LiveMediaListener(value, visitor)
	--: is(value, live_media.LiveMediaListener)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.LiveMediaListener
	if take then take(value) end
end

function kinds.LiveMedia(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveMedia, live_media.LiveMedia))
	local function unwrap(value)
		--: is(value, live_media.LiveMedia)
		--: returns(live_media.LiveMedia)
		return LiveMedia_originals[value] or value
	end
	local function wrap(value)
		--: is(value, live_media.LiveMedia)
		--: returns(live_media.LiveMedia)
		local own_receive = value.receive
		local kept = {} --: is(kept, List(live_media.LiveMedia))
		local function on() return kept[1] or value end
		local wrapped = {
			image_format = value.image_format,
			sound_format = value.sound_format,
			receive = function(given, told)
			local given_noted = kinds.LiveMediaListener(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_receive(kinds.LiveMediaListener(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "live_media.LiveMedia.receive", on = on(), given = given_noted, result = result } --: is(call, LiveMedia_receive)
				return call
			end)(told)
		end,
		} --: is(wrapped, live_media.LiveMedia)
		kept[1] = wrapped
		LiveMedia_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.LiveMedia(value)
	--: is(value, live_media.LiveMedia)
	--: returns(String)
	return call_observer.format_record("LiveMedia", call_observer.format_field("image_format", call_observer.create_optional_formatter(texts.LiveImageFormat)(value.image_format)) .. call_observer.format_field("sound_format", call_observer.create_optional_formatter(texts.LiveSoundFormat)(value.sound_format)))
end
function walks.LiveMedia(value, visitor)
	--: is(value, live_media.LiveMedia)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.LiveMedia
	if take then take(value) end
end

function M.LiveMediaListener(value, watcher)
	--: is(value, live_media.LiveMediaListener)
	--: is(watcher, Watcher)
	--: returns(live_media.LiveMediaListener)
	return kinds.LiveMediaListener(watcher).wrap(value)
end

function M.LiveMedia(value, watcher)
	--: is(value, live_media.LiveMedia)
	--: is(watcher, Watcher)
	--: returns(live_media.LiveMedia)
	return kinds.LiveMedia(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sounds.SoundSource.read_samples" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "live_media.LiveMediaListener.on_image" then
		walks.LiveMediaListener(call.on, visitor)
	elseif call.does == "live_media.LiveMediaListener.on_sound" then
		walks.LiveMediaListener(call.on, visitor)
	elseif call.does == "live_media.LiveMediaListener.on_samples_lost" then
		walks.LiveMediaListener(call.on, visitor)
	else
		walks.LiveMedia(call.on, visitor)
		walks.LiveMediaListener(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "sounds.SoundSource.read_samples" then
		return sounds_observer.to_text(call)
	elseif call.does == "live_media.LiveMediaListener.on_image" then
		return texts.LiveMediaListener(call.on) .. ": on_image" .. "(" .. texts.LiveImage(call.given) .. ")"
	elseif call.does == "live_media.LiveMediaListener.on_sound" then
		return texts.LiveMediaListener(call.on) .. ": on_sound" .. "(" .. texts.LiveSound(call.given) .. ")"
	elseif call.does == "live_media.LiveMediaListener.on_samples_lost" then
		return texts.LiveMediaListener(call.on) .. ": on_samples_lost" .. "(" .. texts.LostSamples(call.given) .. ")"
	else
		return texts.LiveMedia(call.on) .. ": receive(" .. texts.LiveMediaListener(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
