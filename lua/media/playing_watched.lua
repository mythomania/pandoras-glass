-- From lua/media/playing.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local playing = require("media.playing")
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
local films = require("media.films")
local films_watched = require("media.films_watched")

--: Place = OneOf("About", "Font.content", "Image.values", "Line.text", "Samples.values", "Svg.content", "Text.text")
--: Seen = { image = Optional(images_watched.Image), lines = List(films_watched.Line), at_seconds = Number, is_playing = Boolean, is_over = Boolean, problem = Optional(String) }
--: Player_look = { does = "playing.Player.look", on = playing.Player, answer = Optional(watching.ReturnValue(Seen)) }
--: Player_play = { does = "playing.Player.play", on = playing.Player }
--: Player_pause = { does = "playing.Player.pause", on = playing.Player }
--: Player_go_to = { does = "playing.Player.go_to", on = playing.Player, given = Number }
--: Player_drag_to = { does = "playing.Player.drag_to", on = playing.Player, given = Number }
--: Player_step = { does = "playing.Player.step", on = playing.Player, given = Number }
--: Player_set_speed = { does = "playing.Player.set_speed", on = playing.Player, given = Number }
--: Player_set_volume = { does = "playing.Player.set_volume", on = playing.Player, given = Number }
--: Player_choose_sound = { does = "playing.Player.choose_sound", on = playing.Player, given = Optional(Number) }
--: Player_choose_subtitles = { does = "playing.Player.choose_subtitles", on = playing.Player, given = Optional(Number) }
--: Player_close = { does = "playing.Player.close", on = playing.Player }
--: Call = OneOf(Player_look, Player_play, Player_pause, Player_go_to, Player_drag_to, Player_step, Player_set_speed, Player_set_volume, Player_choose_sound, Player_choose_subtitles, Player_close, pictures_watched.Call, sounds_watched.Call, films_watched.GivenTexts_read)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Player = Optional(Function({ playing.Player }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), GivenTexts = Optional(Function({ films.GivenTexts }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Player_originals = weak_map() --: is(Player_originals, Map(playing.Player, playing.Player))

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
local function kind_images_Image(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(images.Image, images_watched.Image))
	return images_watched.kinds.Image(images_watcher(watcher))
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

local function films_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(films_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function films_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(films_watched.Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts }
end
local function kind_films_Line(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Line, films_watched.Line))
	return films_watched.kinds.Line(films_watcher(watcher))
end
local function kind_films_Chapter(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Chapter, films.Chapter))
	return films_watched.kinds.Chapter(films_watcher(watcher))
end

function kinds.Choice(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(playing.Choice, playing.Choice))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Choice(value)
	--: is(value, playing.Choice)
	--: returns(String)
	return watching.fields("Choice", watching.field("language", watching.optional_text(watching.quoted)(value.language)) .. watching.field("title", watching.optional_text(watching.quoted)(value.title)))
end

function kinds.Seen(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(playing.Seen, Seen))
	local function create_observed_value(value)
		--: is(value, playing.Seen)
		--: returns(Seen)
		local own = { image = watching.optional(kind_images_Image(watcher)).create_observed_value(value.image), lines = watching.list(kind_films_Line(watcher)).create_observed_value(value.lines), at_seconds = value.at_seconds, is_playing = value.is_playing, is_over = value.is_over, problem = value.problem } --: is(own, Seen)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Seen(value)
	--: is(value, Seen)
	--: returns(String)
	return watching.fields("Seen", watching.field("image", watching.optional_text(images_watched.texts.Image)(value.image)) .. watching.field("lines", watching.list_text(films_watched.texts.Line)(value.lines)) .. watching.field("at_seconds", watching.number_text(value.at_seconds)) .. watching.field("is_playing", watching.boolean_text(value.is_playing)) .. watching.field("is_over", watching.boolean_text(value.is_over)) .. watching.field("problem", watching.optional_text(watching.quoted)(value.problem)))
end

function kinds.Player(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(playing.Player, playing.Player))
	local function unwrap(value)
		--: is(value, playing.Player)
		--: returns(playing.Player)
		return Player_originals[value] or value
	end
	local function wrap(value)
		--: is(value, playing.Player)
		--: returns(playing.Player)
		local own_look = value.look
		local own_play = value.play
		local own_pause = value.pause
		local own_go_to = value.go_to
		local own_drag_to = value.drag_to
		local own_step = value.step
		local own_set_speed = value.set_speed
		local own_set_volume = value.set_volume
		local own_choose_sound = value.choose_sound
		local own_choose_subtitles = value.choose_subtitles
		local own_close = value.close
		local kept = {} --: is(kept, List(playing.Player))
		local function on() return kept[1] or value end
		local wrapped = {
			seconds = value.seconds,
			sounds = value.sounds,
			subtitles = value.subtitles,
			chapters = value.chapters,
			look = function()
			return watching.wrap_sync_function(function() return own_look() end, kinds.Seen(watcher), watcher.began, function(answer)
				local call = { does = "playing.Player.look", on = on(), answer = answer } --: is(call, Player_look)
				return call
			end)()
		end,
			play = function()
			local call = { does = "playing.Player.play", on = on() } --: is(call, Player_play)
			watcher.began(call)
			own_play()
		end,
			pause = function()
			local call = { does = "playing.Player.pause", on = on() } --: is(call, Player_pause)
			watcher.began(call)
			own_pause()
		end,
			go_to = function(given)
			local given_noted = watching.number.create_observed_value(given)
			local call = { does = "playing.Player.go_to", on = on(), given = given_noted } --: is(call, Player_go_to)
			watcher.began(call)
			own_go_to(watching.number.unwrap(given))
		end,
			drag_to = function(given)
			local given_noted = watching.number.create_observed_value(given)
			local call = { does = "playing.Player.drag_to", on = on(), given = given_noted } --: is(call, Player_drag_to)
			watcher.began(call)
			own_drag_to(watching.number.unwrap(given))
		end,
			step = own_step and function(given)
			local given_noted = watching.number.create_observed_value(given)
			local call = { does = "playing.Player.step", on = on(), given = given_noted } --: is(call, Player_step)
			watcher.began(call)
			own_step(watching.number.unwrap(given))
		end or nil,
			set_speed = function(given)
			local given_noted = watching.number.create_observed_value(given)
			local call = { does = "playing.Player.set_speed", on = on(), given = given_noted } --: is(call, Player_set_speed)
			watcher.began(call)
			own_set_speed(watching.number.unwrap(given))
		end,
			set_volume = function(given)
			local given_noted = watching.number.create_observed_value(given)
			local call = { does = "playing.Player.set_volume", on = on(), given = given_noted } --: is(call, Player_set_volume)
			watcher.began(call)
			own_set_volume(watching.number.unwrap(given))
		end,
			choose_sound = function(given)
			local given_noted = watching.optional(watching.number).create_observed_value(given)
			local call = { does = "playing.Player.choose_sound", on = on(), given = given_noted } --: is(call, Player_choose_sound)
			watcher.began(call)
			own_choose_sound(watching.optional(watching.number).unwrap(given))
		end,
			choose_subtitles = function(given)
			local given_noted = watching.optional(watching.number).create_observed_value(given)
			local call = { does = "playing.Player.choose_subtitles", on = on(), given = given_noted } --: is(call, Player_choose_subtitles)
			watcher.began(call)
			own_choose_subtitles(watching.optional(watching.number).unwrap(given))
		end,
			close = function()
			local call = { does = "playing.Player.close", on = on() } --: is(call, Player_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, playing.Player)
		kept[1] = wrapped
		Player_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Player(value)
	--: is(value, playing.Player)
	--: returns(String)
	return watching.fields("Player", watching.field("seconds", watching.number_text(value.seconds)) .. watching.field("sounds", watching.list_text(texts.Choice)(value.sounds)) .. watching.field("subtitles", watching.list_text(texts.Choice)(value.subtitles)) .. watching.field("chapters", watching.list_text(films_watched.texts.Chapter)(value.chapters)))
end
function walks.Player(value, visitor)
	--: is(value, playing.Player)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Player
	if take then take(value) end
end

function M.Player(value, watcher)
	--: is(value, playing.Player)
	--: is(watcher, Watcher)
	--: returns(playing.Player)
	return kinds.Player(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "pictures.PictureSource.read" then
		pictures_watched.visit(call, pictures_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	elseif call.does == "films.GivenTexts.read" then
		films_watched.visit(call, films_visitor(visitor))
	elseif call.does == "playing.Player.look" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.play" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.pause" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.go_to" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.drag_to" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.step" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.set_speed" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.set_volume" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.choose_sound" then
		walks.Player(call.on, visitor)
	elseif call.does == "playing.Player.choose_subtitles" then
		walks.Player(call.on, visitor)
	else
		walks.Player(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	elseif call.does == "films.GivenTexts.read" then
		return films_watched.to_text(call)
	elseif call.does == "playing.Player.look" then
		return texts.Player(call.on) .. ": look" .. "()" .. watching.answer_text(texts.Seen)(call.answer)
	elseif call.does == "playing.Player.play" then
		return texts.Player(call.on) .. ": play" .. "()"
	elseif call.does == "playing.Player.pause" then
		return texts.Player(call.on) .. ": pause" .. "()"
	elseif call.does == "playing.Player.go_to" then
		return texts.Player(call.on) .. ": go_to" .. "(" .. watching.number_text(call.given) .. ")"
	elseif call.does == "playing.Player.drag_to" then
		return texts.Player(call.on) .. ": drag_to" .. "(" .. watching.number_text(call.given) .. ")"
	elseif call.does == "playing.Player.step" then
		return texts.Player(call.on) .. ": step" .. "(" .. watching.number_text(call.given) .. ")"
	elseif call.does == "playing.Player.set_speed" then
		return texts.Player(call.on) .. ": set_speed" .. "(" .. watching.number_text(call.given) .. ")"
	elseif call.does == "playing.Player.set_volume" then
		return texts.Player(call.on) .. ": set_volume" .. "(" .. watching.number_text(call.given) .. ")"
	elseif call.does == "playing.Player.choose_sound" then
		return texts.Player(call.on) .. ": choose_sound" .. "(" .. watching.optional_text(watching.number_text)(call.given) .. ")"
	elseif call.does == "playing.Player.choose_subtitles" then
		return texts.Player(call.on) .. ": choose_subtitles" .. "(" .. watching.optional_text(watching.number_text)(call.given) .. ")"
	else
		return texts.Player(call.on) .. ": close" .. "()"
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
