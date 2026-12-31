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

--: Place = OneOf("Image.values", "Samples.values")
--: PictureNow = { image = pixel_buffer_observer.Image, at_seconds = Number }
--: SoundNow = { samples = sounds_observer.Samples, at_seconds = Number }
--: On_picture = { does = "live_media.On.picture", on = live_media.On, given = PictureNow }
--: On_sound = { does = "live_media.On.sound", on = live_media.On, given = SoundNow }
--: On_missed = { does = "live_media.On.missed", on = live_media.On, given = live_media.Missed }
--: Live_follow = { does = "live_media.Live.follow", on = live_media.Live, given = live_media.On, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(On_picture, On_sound, On_missed, Live_follow, sounds_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { On = Optional(Function({ live_media.On }, {})), Live = Optional(Function({ live_media.Live }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local On_originals = weak_map() --: is(On_originals, Map(live_media.On, live_media.On))
local Live_originals = weak_map() --: is(Live_originals, Map(live_media.Live, live_media.Live))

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
local function kind_sounds_Samples(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sounds.Samples, sounds_observer.Samples))
	return sounds_observer.kinds.Samples(sounds_watcher(watcher))
end

function kinds.LivePictures(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LivePictures, live_media.LivePictures))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LivePictures(value)
	--: is(value, live_media.LivePictures)
	--: returns(String)
	return call_observer.format_record("LivePictures", call_observer.format_field("width_px", call_observer.text_from_number(value.width_px)) .. call_observer.format_field("height_px", call_observer.text_from_number(value.height_px)) .. call_observer.format_field("pictures_per_second", call_observer.create_optional_formatter(call_observer.text_from_number)(value.pictures_per_second)))
end

function kinds.LiveSound(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.LiveSound, live_media.LiveSound))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LiveSound(value)
	--: is(value, live_media.LiveSound)
	--: returns(String)
	return call_observer.format_record("LiveSound", call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)))
end

function kinds.Kind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.Kind, live_media.Kind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kind(value)
	--: is(value, live_media.Kind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.PictureNow(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.PictureNow, PictureNow))
	local function create_observed_value(value)
		--: is(value, live_media.PictureNow)
		--: returns(PictureNow)
		local own = { image = kind_pixel_buffer_Image(watcher).create_observed_value(value.image), at_seconds = value.at_seconds } --: is(own, PictureNow)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PictureNow(value)
	--: is(value, PictureNow)
	--: returns(String)
	return call_observer.format_record("PictureNow", call_observer.format_field("image", pixel_buffer_observer.texts.Image(value.image)) .. call_observer.format_field("at_seconds", call_observer.text_from_number(value.at_seconds)))
end

function kinds.SoundNow(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.SoundNow, SoundNow))
	local function create_observed_value(value)
		--: is(value, live_media.SoundNow)
		--: returns(SoundNow)
		local own = { samples = kind_sounds_Samples(watcher).create_observed_value(value.samples), at_seconds = value.at_seconds } --: is(own, SoundNow)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SoundNow(value)
	--: is(value, SoundNow)
	--: returns(String)
	return call_observer.format_record("SoundNow", call_observer.format_field("samples", sounds_observer.texts.Samples(value.samples)) .. call_observer.format_field("at_seconds", call_observer.text_from_number(value.at_seconds)))
end

function kinds.Missed(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.Missed, live_media.Missed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Missed(value)
	--: is(value, live_media.Missed)
	--: returns(String)
	return call_observer.format_record("Missed", call_observer.format_field("what", texts.Kind(value.what)) .. call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)))
end

function kinds.On(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.On, live_media.On))
	local function wrap(value)
		--: is(value, live_media.On)
		--: returns(live_media.On)
		local own_picture = value.picture
		local own_sound = value.sound
		local own_missed = value.missed
		local kept = {} --: is(kept, List(live_media.On))
		local function on() return kept[1] or value end
		local wrapped = {
			picture = own_picture and function(given)
			local given_noted = kinds.PictureNow(watcher).create_observed_value(given)
			local call = { does = "live_media.On.picture", on = on(), given = given_noted } --: is(call, On_picture)
			watcher.began(call)
			own_picture(kinds.PictureNow(watcher).unwrap(given))
		end or nil,
			sound = own_sound and function(given)
			local given_noted = kinds.SoundNow(watcher).create_observed_value(given)
			local call = { does = "live_media.On.sound", on = on(), given = given_noted } --: is(call, On_sound)
			watcher.began(call)
			own_sound(kinds.SoundNow(watcher).unwrap(given))
		end or nil,
			missed = function(given)
			local given_noted = kinds.Missed(watcher).create_observed_value(given)
			local call = { does = "live_media.On.missed", on = on(), given = given_noted } --: is(call, On_missed)
			watcher.began(call)
			own_missed(kinds.Missed(watcher).unwrap(given))
		end,
		} --: is(wrapped, live_media.On)
		kept[1] = wrapped
		On_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = wrap, create_observed_value = function(value) return value end }
end
function texts.On(_)
	--: is(_, live_media.On)
	--: returns(String)
	return "On"
end
function walks.On(value, visitor)
	--: is(value, live_media.On)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.On
	if take then take(value) end
end

function kinds.Live(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(live_media.Live, live_media.Live))
	local function unwrap(value)
		--: is(value, live_media.Live)
		--: returns(live_media.Live)
		return Live_originals[value] or value
	end
	local function wrap(value)
		--: is(value, live_media.Live)
		--: returns(live_media.Live)
		local own_follow = value.follow
		local kept = {} --: is(kept, List(live_media.Live))
		local function on() return kept[1] or value end
		local wrapped = {
			pictures = value.pictures,
			sound = value.sound,
			follow = function(given, told)
			local given_noted = kinds.On(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_follow(kinds.On(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "live_media.Live.follow", on = on(), given = given_noted, result = result } --: is(call, Live_follow)
				return call
			end)(told)
		end,
		} --: is(wrapped, live_media.Live)
		kept[1] = wrapped
		Live_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Live(value)
	--: is(value, live_media.Live)
	--: returns(String)
	return call_observer.format_record("Live", call_observer.format_field("pictures", call_observer.create_optional_formatter(texts.LivePictures)(value.pictures)) .. call_observer.format_field("sound", call_observer.create_optional_formatter(texts.LiveSound)(value.sound)))
end
function walks.Live(value, visitor)
	--: is(value, live_media.Live)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Live
	if take then take(value) end
end

function M.On(value, watcher)
	--: is(value, live_media.On)
	--: is(watcher, Watcher)
	--: returns(live_media.On)
	return kinds.On(watcher).wrap(value)
end

function M.Live(value, watcher)
	--: is(value, live_media.Live)
	--: is(watcher, Watcher)
	--: returns(live_media.Live)
	return kinds.Live(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "live_media.On.picture" then
		walks.On(call.on, visitor)
	elseif call.does == "live_media.On.sound" then
		walks.On(call.on, visitor)
	elseif call.does == "live_media.On.missed" then
		walks.On(call.on, visitor)
	else
		walks.Live(call.on, visitor)
		walks.On(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	elseif call.does == "live_media.On.picture" then
		return texts.On(call.on) .. ": picture" .. "(" .. texts.PictureNow(call.given) .. ")"
	elseif call.does == "live_media.On.sound" then
		return texts.On(call.on) .. ": sound" .. "(" .. texts.SoundNow(call.given) .. ")"
	elseif call.does == "live_media.On.missed" then
		return texts.On(call.on) .. ": missed" .. "(" .. texts.Missed(call.given) .. ")"
	else
		return texts.Live(call.on) .. ": follow(" .. texts.On(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
