-- From lua/media/playing.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local playing = require("media.playing")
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

--: Place = OneOf("About", "Font.content", "Image.values", "Line.text", "Samples.values", "Svg.content", "Text.text")
--: Seen = { image = Optional(pixel_buffer_observer.Image), lines = List(videos_observer.Line), at_seconds = Number, is_playing = Boolean, is_over = Boolean, problem = Optional(String) }
--: Player_look = { does = "playing.Player.look", on = playing.Player, answer = Optional(call_observer.ReturnValue(Seen)) }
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
--: Call = OneOf(Player_look, Player_play, Player_pause, Player_go_to, Player_drag_to, Player_step, Player_set_speed, Player_set_volume, Player_choose_sound, Player_choose_subtitles, Player_close, images_observer.Call, sounds_observer.Call, videos_observer.GivenTexts_read)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Player = Optional(Function({ playing.Player }, {})), PictureSource = Optional(Function({ images.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), GivenTexts = Optional(Function({ videos.GivenTexts }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Player_originals = weak_map() --: is(Player_originals, Map(playing.Player, playing.Player))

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
	return { PictureSource = visitor.PictureSource }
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
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts }
end
local function kind_videos_Line(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Line, videos_observer.Line))
	return videos_observer.kinds.Line(videos_watcher(watcher))
end
local function kind_videos_Chapter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Chapter, videos.Chapter))
	return videos_observer.kinds.Chapter(videos_watcher(watcher))
end

function kinds.Choice(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(playing.Choice, playing.Choice))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Choice(value)
	--: is(value, playing.Choice)
	--: returns(String)
	return call_observer.format_record("Choice", call_observer.format_field("language", call_observer.create_optional_formatter(call_observer.quote_text)(value.language)) .. call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.quote_text)(value.title)))
end

function kinds.Seen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(playing.Seen, Seen))
	local function create_observed_value(value)
		--: is(value, playing.Seen)
		--: returns(Seen)
		local own = { image = call_observer.create_optional_wrapper(kind_pixel_buffer_Image(watcher)).create_observed_value(value.image), lines = call_observer.create_list_wrapper(kind_videos_Line(watcher)).create_observed_value(value.lines), at_seconds = value.at_seconds, is_playing = value.is_playing, is_over = value.is_over, problem = value.problem } --: is(own, Seen)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Seen(value)
	--: is(value, Seen)
	--: returns(String)
	return call_observer.format_record("Seen", call_observer.format_field("image", call_observer.create_optional_formatter(pixel_buffer_observer.texts.Image)(value.image)) .. call_observer.format_field("lines", call_observer.create_list_formatter(videos_observer.texts.Line)(value.lines)) .. call_observer.format_field("at_seconds", call_observer.text_from_number(value.at_seconds)) .. call_observer.format_field("is_playing", call_observer.text_from_boolean(value.is_playing)) .. call_observer.format_field("is_over", call_observer.text_from_boolean(value.is_over)) .. call_observer.format_field("problem", call_observer.create_optional_formatter(call_observer.quote_text)(value.problem)))
end

function kinds.Player(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(playing.Player, playing.Player))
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
			return call_observer.wrap_sync_function(function() return own_look() end, kinds.Seen(watcher), watcher.began, function(answer)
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
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "playing.Player.go_to", on = on(), given = given_noted } --: is(call, Player_go_to)
			watcher.began(call)
			own_go_to(call_observer.number_wrapper.unwrap(given))
		end,
			drag_to = function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "playing.Player.drag_to", on = on(), given = given_noted } --: is(call, Player_drag_to)
			watcher.began(call)
			own_drag_to(call_observer.number_wrapper.unwrap(given))
		end,
			step = own_step and function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "playing.Player.step", on = on(), given = given_noted } --: is(call, Player_step)
			watcher.began(call)
			own_step(call_observer.number_wrapper.unwrap(given))
		end or nil,
			set_speed = function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "playing.Player.set_speed", on = on(), given = given_noted } --: is(call, Player_set_speed)
			watcher.began(call)
			own_set_speed(call_observer.number_wrapper.unwrap(given))
		end,
			set_volume = function(given)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			local call = { does = "playing.Player.set_volume", on = on(), given = given_noted } --: is(call, Player_set_volume)
			watcher.began(call)
			own_set_volume(call_observer.number_wrapper.unwrap(given))
		end,
			choose_sound = function(given)
			local given_noted = call_observer.create_optional_wrapper(call_observer.number_wrapper).create_observed_value(given)
			local call = { does = "playing.Player.choose_sound", on = on(), given = given_noted } --: is(call, Player_choose_sound)
			watcher.began(call)
			own_choose_sound(call_observer.create_optional_wrapper(call_observer.number_wrapper).unwrap(given))
		end,
			choose_subtitles = function(given)
			local given_noted = call_observer.create_optional_wrapper(call_observer.number_wrapper).create_observed_value(given)
			local call = { does = "playing.Player.choose_subtitles", on = on(), given = given_noted } --: is(call, Player_choose_subtitles)
			watcher.began(call)
			own_choose_subtitles(call_observer.create_optional_wrapper(call_observer.number_wrapper).unwrap(given))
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
	return call_observer.format_record("Player", call_observer.format_field("seconds", call_observer.text_from_number(value.seconds)) .. call_observer.format_field("sounds", call_observer.create_list_formatter(texts.Choice)(value.sounds)) .. call_observer.format_field("subtitles", call_observer.create_list_formatter(texts.Choice)(value.subtitles)) .. call_observer.format_field("chapters", call_observer.create_list_formatter(videos_observer.texts.Chapter)(value.chapters)))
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
	if call.does == "images.PictureSource.read" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "videos.GivenTexts.read" then
		videos_observer.visit(call, videos_visitor(visitor))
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
	if call.does == "images.PictureSource.read" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	elseif call.does == "videos.GivenTexts.read" then
		return videos_observer.to_text(call)
	elseif call.does == "playing.Player.look" then
		return texts.Player(call.on) .. ": look" .. "()" .. call_observer.create_return_value_formatter(texts.Seen)(call.answer)
	elseif call.does == "playing.Player.play" then
		return texts.Player(call.on) .. ": play" .. "()"
	elseif call.does == "playing.Player.pause" then
		return texts.Player(call.on) .. ": pause" .. "()"
	elseif call.does == "playing.Player.go_to" then
		return texts.Player(call.on) .. ": go_to" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "playing.Player.drag_to" then
		return texts.Player(call.on) .. ": drag_to" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "playing.Player.step" then
		return texts.Player(call.on) .. ": step" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "playing.Player.set_speed" then
		return texts.Player(call.on) .. ": set_speed" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "playing.Player.set_volume" then
		return texts.Player(call.on) .. ": set_volume" .. "(" .. call_observer.text_from_number(call.given) .. ")"
	elseif call.does == "playing.Player.choose_sound" then
		return texts.Player(call.on) .. ": choose_sound" .. "(" .. call_observer.create_optional_formatter(call_observer.text_from_number)(call.given) .. ")"
	elseif call.does == "playing.Player.choose_subtitles" then
		return texts.Player(call.on) .. ": choose_subtitles" .. "(" .. call_observer.create_optional_formatter(call_observer.text_from_number)(call.given) .. ")"
	else
		return texts.Player(call.on) .. ": close" .. "()"
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
