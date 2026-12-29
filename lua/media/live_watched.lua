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
--: Live_follow = { does = "live.Live.follow", on = live.Live, given = live.On, result = Optional(results.Result(results.Nothing)) }
--: Call = OneOf(On_picture, On_sound, On_missed, Live_follow, sounds_watched.Call)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { On = Optional(Function({ live.On }, {})), Live = Optional(Function({ live.Live }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local On_originals = weak_map() --: is(On_originals, Map(live.On, live.On))
local Live_originals = weak_map() --: is(Live_originals, Map(live.Live, live.Live))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	return { keeps_content = watcher.keeps_content }
end
--: is_function(images_watcher, { Watcher }, { images_watched.Watcher })
local function kind_images_Image(watcher)
	--: is(watcher, Watcher)
	return images_watched.kinds.Image(images_watcher(watcher))
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(values_watcher, { Watcher }, { values_watched.Watcher })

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
local function kind_sounds_Samples(watcher)
	--: is(watcher, Watcher)
	return sounds_watched.kinds.Samples(sounds_watcher(watcher))
end

function kinds.LivePictures(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.LivePictures, { Watcher }, { watching.Kind(live.LivePictures, live.LivePictures) })
function texts.LivePictures(value)
	--: is(value, live.LivePictures)
	return watching.fields("LivePictures", watching.field("width_px", watching.number_text(value.width_px)) .. watching.field("height_px", watching.number_text(value.height_px)) .. watching.field("pictures_per_second", watching.optional_text(watching.number_text)(value.pictures_per_second)))
end

function kinds.LiveSound(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.LiveSound, { Watcher }, { watching.Kind(live.LiveSound, live.LiveSound) })
function texts.LiveSound(value)
	--: is(value, live.LiveSound)
	return watching.fields("LiveSound", watching.field("channels", watching.number_text(value.channels)) .. watching.field("samples_per_second", watching.number_text(value.samples_per_second)))
end

function kinds.Kind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Kind, { Watcher }, { watching.Kind(live.Kind, live.Kind) })
function texts.Kind(value)
	--: is(value, live.Kind)
	return watching.quoted(value)
end

function kinds.PictureNow(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, live.PictureNow)
		local own = { image = kind_images_Image(watcher).note(value.image), at_seconds = value.at_seconds } --: is(own, PictureNow)
		return own
	end
	--: is_function(note, { live.PictureNow }, { PictureNow })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.PictureNow, { Watcher }, { watching.Kind(live.PictureNow, PictureNow) })
function texts.PictureNow(value)
	--: is(value, PictureNow)
	return watching.fields("PictureNow", watching.field("image", images_watched.texts.Image(value.image)) .. watching.field("at_seconds", watching.number_text(value.at_seconds)))
end

function kinds.SoundNow(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, live.SoundNow)
		local own = { samples = kind_sounds_Samples(watcher).note(value.samples), at_seconds = value.at_seconds } --: is(own, SoundNow)
		return own
	end
	--: is_function(note, { live.SoundNow }, { SoundNow })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.SoundNow, { Watcher }, { watching.Kind(live.SoundNow, SoundNow) })
function texts.SoundNow(value)
	--: is(value, SoundNow)
	return watching.fields("SoundNow", watching.field("samples", sounds_watched.texts.Samples(value.samples)) .. watching.field("at_seconds", watching.number_text(value.at_seconds)))
end

function kinds.Missed(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Missed, { Watcher }, { watching.Kind(live.Missed, live.Missed) })
function texts.Missed(value)
	--: is(value, live.Missed)
	return watching.fields("Missed", watching.field("what", texts.Kind(value.what)) .. watching.field("seconds", watching.number_text(value.seconds)))
end

function kinds.On(watcher)
	--: is(watcher, Watcher)
	local function wrap(value)
		--: is(value, live.On)
		local own_picture = value.picture
		local own_sound = value.sound
		local own_missed = value.missed
		local kept = {} --: is(kept, List(live.On))
		local function on() return kept[1] or value end
		local wrapped = {
			picture = own_picture and function(given)
			local given_noted = kinds.PictureNow(watcher).note(given)
			local call = { does = "live.On.picture", on = on(), given = given_noted } --: is(call, On_picture)
			watcher.began(call)
			own_picture(kinds.PictureNow(watcher).unwrap(given))
		end or nil,
			sound = own_sound and function(given)
			local given_noted = kinds.SoundNow(watcher).note(given)
			local call = { does = "live.On.sound", on = on(), given = given_noted } --: is(call, On_sound)
			watcher.began(call)
			own_sound(kinds.SoundNow(watcher).unwrap(given))
		end or nil,
			missed = function(given)
			local given_noted = kinds.Missed(watcher).note(given)
			local call = { does = "live.On.missed", on = on(), given = given_noted } --: is(call, On_missed)
			watcher.began(call)
			own_missed(kinds.Missed(watcher).unwrap(given))
		end,
		} --: is(wrapped, live.On)
		kept[1] = wrapped
		On_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { live.On }, { live.On })
	return { wrap = wrap, unwrap = wrap, note = function(value) return value end }
end
--: is_function(kinds.On, { Watcher }, { watching.Kind(live.On, live.On) })
function texts.On(_)
	--: is(_, live.On)
	return "On"
end
function walks.On(value, visitor)
	--: is(value, live.On)
	--: is(visitor, Visitor)
	local take = visitor.On
	if take then take(value) end
end

function kinds.Live(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, live.Live)
		return Live_originals[value] or value
	end
	--: is_function(unwrap, { live.Live }, { live.Live })
	local function wrap(value)
		--: is(value, live.Live)
		local own_follow = value.follow
		local kept = {} --: is(kept, List(live.Live))
		local function on() return kept[1] or value end
		local wrapped = {
			pictures = value.pictures,
			sound = value.sound,
			follow = function(given, told)
			local given_noted = kinds.On(watcher).note(given)
			return watching.called(function(own_told) return own_follow(kinds.On(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "live.Live.follow", on = on(), given = given_noted, result = result } --: is(call, Live_follow)
				return call
			end)(told)
		end,
		} --: is(wrapped, live.Live)
		kept[1] = wrapped
		Live_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { live.Live }, { live.Live })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Live, { Watcher }, { watching.Kind(live.Live, live.Live) })
function texts.Live(value)
	--: is(value, live.Live)
	return watching.fields("Live", watching.field("pictures", watching.optional_text(texts.LivePictures)(value.pictures)) .. watching.field("sound", watching.optional_text(texts.LiveSound)(value.sound)))
end
function walks.Live(value, visitor)
	--: is(value, live.Live)
	--: is(visitor, Visitor)
	local take = visitor.Live
	if take then take(value) end
end

function M.On(value, watcher)
	--: is(value, live.On)
	--: is(watcher, Watcher)
	return kinds.On(watcher).wrap(value)
end
--: is_function(M.On, { live.On, Watcher }, { live.On })

function M.Live(value, watcher)
	--: is(value, live.Live)
	--: is(watcher, Watcher)
	return kinds.Live(watcher).wrap(value)
end
--: is_function(M.Live, { live.Live, Watcher }, { live.Live })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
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
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
