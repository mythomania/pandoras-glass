-- From lua/media/live.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local live = require("media.live")
local results = require("results")
local watching = require("watching")
local images = require("media.images")
local images_watched = require("media.images_watched")
local values = require("media.values")
local values_watched = require("media.values_watched")
local sounds = require("media.sounds")
local sounds_watched = require("media.sounds_watched")

--: Place = OneOf("Image.values", "Samples.values")
--: PictureNow = { image = images_watched.Image, at_seconds = Number }
--: SoundNow = { samples = sounds_watched.Samples, at_seconds = Number }
--: On_picture = { does = "live.On.picture", on = live.On, given = PictureNow }
--: On_sound = { does = "live.On.sound", on = live.On, given = SoundNow }
--: On_missed = { does = "live.On.missed", on = live.On, given = live.Missed }
--: Live_follow = { does = "live.Live.follow", on = live.Live, given = live.On, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(On_picture, On_sound, On_missed, Live_follow, sounds_watched.Call)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { On = Optional(Function({ live.On }, {})), Live = Optional(Function({ live.Live }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local On_originals = weak_map() --: is(On_originals, Map(live.On, live.On))
local Live_originals = weak_map() --: is(Live_originals, Map(live.Live, live.Live))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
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

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(values_watched.Watcher)
	return {  }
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
local function kind_sounds_Samples(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(sounds.Samples, sounds_watched.Samples))
	return sounds_watched.kinds.Samples(sounds_watcher(watcher))
end

function kinds.LivePictures(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(live.LivePictures, live.LivePictures))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LivePictures(value)
	--: is(value, live.LivePictures)
	--: returns(String)
	return watching.fields("LivePictures", watching.field("width_px", watching.number_text(value.width_px)) .. watching.field("height_px", watching.number_text(value.height_px)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)))
end

function kinds.LiveSound(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(live.LiveSound, live.LiveSound))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LiveSound(value)
	--: is(value, live.LiveSound)
	--: returns(String)
	return watching.fields("LiveSound", watching.field("channels", watching.number_text(value.channels)) .. watching.field("samples_per_second", watching.number_text(value.samples_per_second)))
end

function kinds.Kind(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(live.Kind, live.Kind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kind(value)
	--: is(value, live.Kind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.PictureNow(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(live.PictureNow, PictureNow))
	local function create_observed_value(value)
		--: is(value, live.PictureNow)
		--: returns(PictureNow)
		local own = { image = kind_images_Image(watcher).create_observed_value(value.image), at_seconds = value.at_seconds } --: is(own, PictureNow)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PictureNow(value)
	--: is(value, PictureNow)
	--: returns(String)
	return watching.fields("PictureNow", watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("at_seconds", watching.number_text(value.at_seconds)))
end

function kinds.SoundNow(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(live.SoundNow, SoundNow))
	local function create_observed_value(value)
		--: is(value, live.SoundNow)
		--: returns(SoundNow)
		local own = { samples = kind_sounds_Samples(watcher).create_observed_value(value.samples), at_seconds = value.at_seconds } --: is(own, SoundNow)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SoundNow(value)
	--: is(value, SoundNow)
	--: returns(String)
	return watching.fields("SoundNow", watching.field("samples", sounds_watched.texts.Samples(value.samples)) .. watching.field("at_seconds", watching.number_text(value.at_seconds)))
end

function kinds.Missed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(live.Missed, live.Missed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Missed(value)
	--: is(value, live.Missed)
	--: returns(String)
	return watching.fields("Missed", watching.field("what", texts.Kind(value.what)) .. watching.field("seconds", watching.number_text(value.seconds)))
end

function kinds.On(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(live.On, live.On))
	local function wrap(value)
		--: is(value, live.On)
		--: returns(live.On)
		local own_picture = value.picture
		local own_sound = value.sound
		local own_missed = value.missed
		local kept = {} --: is(kept, List(live.On))
		local function on() return kept[1] or value end
		local wrapped = {
			picture = own_picture and function(given)
			local given_noted = kinds.PictureNow(watcher).create_observed_value(given)
			local call = { does = "live.On.picture", on = on(), given = given_noted } --: is(call, On_picture)
			watcher.began(call)
			own_picture(kinds.PictureNow(watcher).unwrap(given))
		end or nil,
			sound = own_sound and function(given)
			local given_noted = kinds.SoundNow(watcher).create_observed_value(given)
			local call = { does = "live.On.sound", on = on(), given = given_noted } --: is(call, On_sound)
			watcher.began(call)
			own_sound(kinds.SoundNow(watcher).unwrap(given))
		end or nil,
			missed = function(given)
			local given_noted = kinds.Missed(watcher).create_observed_value(given)
			local call = { does = "live.On.missed", on = on(), given = given_noted } --: is(call, On_missed)
			watcher.began(call)
			own_missed(kinds.Missed(watcher).unwrap(given))
		end,
		} --: is(wrapped, live.On)
		kept[1] = wrapped
		On_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = wrap, create_observed_value = function(value) return value end }
end
function texts.On(_)
	--: is(_, live.On)
	--: returns(String)
	return "On"
end
function walks.On(value, visitor)
	--: is(value, live.On)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.On
	if take then take(value) end
end

function kinds.Live(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(live.Live, live.Live))
	local function unwrap(value)
		--: is(value, live.Live)
		--: returns(live.Live)
		return Live_originals[value] or value
	end
	local function wrap(value)
		--: is(value, live.Live)
		--: returns(live.Live)
		local own_follow = value.follow
		local kept = {} --: is(kept, List(live.Live))
		local function on() return kept[1] or value end
		local wrapped = {
			pictures = value.pictures,
			sound = value.sound,
			follow = function(given, told)
			local given_noted = kinds.On(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_follow(kinds.On(watcher).unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "live.Live.follow", on = on(), given = given_noted, result = result } --: is(call, Live_follow)
				return call
			end)(told)
		end,
		} --: is(wrapped, live.Live)
		kept[1] = wrapped
		Live_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Live(value)
	--: is(value, live.Live)
	--: returns(String)
	return watching.fields("Live", watching.field("pictures", watching.optional_text(texts.LivePictures)(value.pictures)) .. watching.field("sound", watching.optional_text(texts.LiveSound)(value.sound)))
end
function walks.Live(value, visitor)
	--: is(value, live.Live)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Live
	if take then take(value) end
end

function M.On(value, watcher)
	--: is(value, live.On)
	--: is(watcher, Watcher)
	--: returns(live.On)
	return kinds.On(watcher).wrap(value)
end

function M.Live(value, watcher)
	--: is(value, live.Live)
	--: is(watcher, Watcher)
	--: returns(live.Live)
	return kinds.Live(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	elseif call.does == "live.On.picture" then
		walks.On(call.on, visitor)
	elseif call.does == "live.On.sound" then
		walks.On(call.on, visitor)
	elseif call.does == "live.On.missed" then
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
		return sounds_watched.to_text(call)
	elseif call.does == "live.On.picture" then
		return texts.On(call.on) .. ": picture" .. "(" .. texts.PictureNow(call.given) .. ")"
	elseif call.does == "live.On.sound" then
		return texts.On(call.on) .. ": sound" .. "(" .. texts.SoundNow(call.given) .. ")"
	elseif call.does == "live.On.missed" then
		return texts.On(call.on) .. ": missed" .. "(" .. texts.Missed(call.given) .. ")"
	else
		return texts.Live(call.on) .. ": follow(" .. texts.On(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
