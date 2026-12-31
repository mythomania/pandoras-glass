-- From lua/media/open_media.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local open_media = require("media.open_media")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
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
local videos = require("media.videos")
local videos_observer = require("media.videos_observer")
local playing = require("media.playing")
local playing_observer = require("media.playing_observer")

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "OpenedPicture.exif", "OpenedPicture.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read", "Writing.write")
--: OpenedPicture = { picture = images_observer.Picture, icc_profile = Optional(call_observer.ObservedContent), exif = Optional(call_observer.ObservedContent), about = Optional(videos_observer.About), close = Function({  }, {  }) }
--: OpenedFilm = { film = videos_observer.Film, list_problems = Function({ results.ResultCallback(results.ListPage(open_media.Problem)) }, { results.Operation }), start_player = Optional(Function({  }, { playing.Player })), close = Function({  }, {  }) }
--: OpenedPicture_close = { does = "open_media.OpenedPicture.close", on = OpenedPicture }
--: PictureOpener_open = { does = "open_media.PictureOpener.open", on = open_media.PictureOpener, given = file.File, result = Optional(results.Result(call_observer.ObservedWithDataLosses(OpenedPicture))) }
--: OpenedFilm_list_problems = { does = "open_media.OpenedFilm.list_problems", on = OpenedFilm, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(open_media.Problem))) }
--: OpenedFilm_start_player = { does = "open_media.OpenedFilm.start_player", on = OpenedFilm, answer = Optional(call_observer.ReturnValue(playing.Player)) }
--: OpenedFilm_close = { does = "open_media.OpenedFilm.close", on = OpenedFilm }
--: FilmOpener_open = { does = "open_media.FilmOpener.open", on = open_media.FilmOpener, given = file.File, result = Optional(results.Result(call_observer.ObservedWithDataLosses(OpenedFilm))) }
--: Call = OneOf(OpenedPicture_close, PictureOpener_open, OpenedFilm_list_problems, OpenedFilm_start_player, OpenedFilm_close, FilmOpener_open, property_observer.Call, file_observer.Writing_write, file_observer.Writing_finish, file_observer.Writing_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_pieces, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, images_observer.Call, sounds_observer.Call, videos_observer.GivenTexts_read, playing_observer.Player_look, playing_observer.Player_play, playing_observer.Player_pause, playing_observer.Player_go_to, playing_observer.Player_drag_to, playing_observer.Player_step, playing_observer.Player_set_speed, playing_observer.Player_set_volume, playing_observer.Player_choose_sound, playing_observer.Player_choose_subtitles, playing_observer.Player_close)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { OpenedPicture = Optional(Function({ OpenedPicture }, {})), PictureOpener = Optional(Function({ open_media.PictureOpener }, {})), OpenedFilm = Optional(Function({ OpenedFilm }, {})), FilmOpener = Optional(Function({ open_media.FilmOpener }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), PictureSource = Optional(Function({ images.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), GivenTexts = Optional(Function({ videos.GivenTexts }, {})), Player = Optional(Function({ playing.Player }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local OpenedPicture_originals = weak_map() --: is(OpenedPicture_originals, Map(open_media.OpenedPicture, open_media.OpenedPicture))
local PictureOpener_originals = weak_map() --: is(PictureOpener_originals, Map(open_media.PictureOpener, open_media.PictureOpener))
local OpenedFilm_originals = weak_map() --: is(OpenedFilm_originals, Map(open_media.OpenedFilm, open_media.OpenedFilm))
local FilmOpener_originals = weak_map() --: is(FilmOpener_originals, Map(open_media.FilmOpener, open_media.FilmOpener))
local OpenedPicture_whole = weak_map() --: is(OpenedPicture_whole, Map(OpenedPicture, open_media.OpenedPicture))
local OpenedFilm_whole = weak_map() --: is(OpenedFilm_whole, Map(OpenedFilm, open_media.OpenedFilm))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.File, file.File))
	return file_observer.kinds.File(file_watcher(watcher))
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
local function kind_videos_About(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.About, videos_observer.About))
	return videos_observer.kinds.About(videos_watcher(watcher))
end
local function walk_videos_Film(value, visitor)
	--: is(value, videos_observer.Film)
	--: is(visitor, Visitor)
	--: returns()
	videos_observer.walks.Film(value, videos_visitor(visitor))
end
local function kind_videos_Film(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(videos.Film, videos_observer.Film))
	return videos_observer.kinds.Film(videos_watcher(watcher))
end

local function playing_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(playing_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function playing_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(playing_observer.Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts, Player = visitor.Player }
end
local function walk_playing_Player(value, visitor)
	--: is(value, playing.Player)
	--: is(visitor, Visitor)
	--: returns()
	playing_observer.walks.Player(value, playing_visitor(visitor))
end
local function kind_playing_Player(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(playing.Player, playing.Player))
	return playing_observer.kinds.Player(playing_watcher(watcher))
end

function kinds.OpenedPicture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.OpenedPicture, OpenedPicture))
	local function create_observed_value(value)
		--: is(value, open_media.OpenedPicture)
		--: returns(OpenedPicture)
		local own = { picture = kind_images_Picture(watcher).create_observed_value(value.picture), icc_profile = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "OpenedPicture.icc_profile"))).create_observed_value(value.icc_profile), exif = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "OpenedPicture.exif"))).create_observed_value(value.exif), about = call_observer.create_optional_wrapper(kind_videos_About(watcher)).create_observed_value(value.about), close = value.close } --: is(own, OpenedPicture)
		if keeps(watcher, "About") and keeps(watcher, "Font.content") and keeps(watcher, "OpenedPicture.exif") and keeps(watcher, "OpenedPicture.icc_profile") and keeps(watcher, "Svg.content") and keeps(watcher, "Text.text") then OpenedPicture_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, open_media.OpenedPicture)
		--: returns(open_media.OpenedPicture)
		return OpenedPicture_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.OpenedPicture)
		--: returns(open_media.OpenedPicture)
		local own_close = value.close
		local kept = {} --: is(kept, List(open_media.OpenedPicture))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			picture = kind_images_Picture(watcher).wrap(value.picture),
			icc_profile = value.icc_profile,
			exif = value.exif,
			about = value.about,
			close = function()
			local call = { does = "open_media.OpenedPicture.close", on = on() } --: is(call, OpenedPicture_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, open_media.OpenedPicture)
		kept[1] = wrapped
		OpenedPicture_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OpenedPicture(value)
	--: is(value, OpenedPicture)
	--: returns(String)
	return call_observer.format_record("OpenedPicture", call_observer.format_field("picture", images_observer.texts.Picture(value.picture)) .. call_observer.format_field("icc_profile", call_observer.create_optional_formatter(call_observer.text_from_content)(value.icc_profile)) .. call_observer.format_field("exif", call_observer.create_optional_formatter(call_observer.text_from_content)(value.exif)) .. call_observer.format_field("about", call_observer.create_optional_formatter(videos_observer.texts.About)(value.about)))
end
function walks.OpenedPicture(value, visitor)
	--: is(value, OpenedPicture)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenedPicture
	if take then take(value) end
	walk_images_Picture(value.picture, visitor)
end

function kinds.PictureOpener(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.PictureOpener, open_media.PictureOpener))
	local function unwrap(value)
		--: is(value, open_media.PictureOpener)
		--: returns(open_media.PictureOpener)
		return PictureOpener_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.PictureOpener)
		--: returns(open_media.PictureOpener)
		local own_open = value.open
		local kept = {} --: is(kept, List(open_media.PictureOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open(kind_file_File(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.OpenedPicture(watcher)), watcher.began, function(result)
				local call = { does = "open_media.PictureOpener.open", on = on(), given = given_noted, result = result } --: is(call, PictureOpener_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, open_media.PictureOpener)
		kept[1] = wrapped
		PictureOpener_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PictureOpener(_)
	--: is(_, open_media.PictureOpener)
	--: returns(String)
	return "PictureOpener"
end
function walks.PictureOpener(value, visitor)
	--: is(value, open_media.PictureOpener)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PictureOpener
	if take then take(value) end
end

function kinds.Problem(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.Problem, open_media.Problem))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Problem(value)
	--: is(value, open_media.Problem)
	--: returns(String)
	return call_observer.format_record("Problem", call_observer.format_field("at_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.at_seconds)) .. call_observer.format_field("why", call_observer.quote_text(value.why)))
end

function kinds.OpenedFilm(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.OpenedFilm, OpenedFilm))
	local function create_observed_value(value)
		--: is(value, open_media.OpenedFilm)
		--: returns(OpenedFilm)
		local own = { film = kind_videos_Film(watcher).create_observed_value(value.film), list_problems = value.list_problems, start_player = value.start_player, close = value.close } --: is(own, OpenedFilm)
		if keeps(watcher, "About") and keeps(watcher, "Font.content") and keeps(watcher, "Line.text") and keeps(watcher, "Svg.content") and keeps(watcher, "Text.text") then OpenedFilm_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, open_media.OpenedFilm)
		--: returns(open_media.OpenedFilm)
		return OpenedFilm_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.OpenedFilm)
		--: returns(open_media.OpenedFilm)
		local own_list_problems = value.list_problems
		local own_start_player = value.start_player
		local own_close = value.close
		local kept = {} --: is(kept, List(open_media.OpenedFilm))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			film = kind_videos_Film(watcher).wrap(value.film),
			list_problems = call_observer.wrap_list_function(own_list_problems, kinds.Problem(watcher), watcher.began, function(part, result)
				local call = { does = "open_media.OpenedFilm.list_problems", on = on(), part = part, result = result } --: is(call, OpenedFilm_list_problems)
				return call
			end, 1),
			start_player = own_start_player and function()
			return call_observer.wrap_sync_function(function() return own_start_player() end, kind_playing_Player(watcher), watcher.began, function(answer)
				local call = { does = "open_media.OpenedFilm.start_player", on = on(), answer = answer } --: is(call, OpenedFilm_start_player)
				return call
			end)()
		end or nil,
			close = function()
			local call = { does = "open_media.OpenedFilm.close", on = on() } --: is(call, OpenedFilm_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, open_media.OpenedFilm)
		kept[1] = wrapped
		OpenedFilm_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OpenedFilm(value)
	--: is(value, OpenedFilm)
	--: returns(String)
	return call_observer.format_record("OpenedFilm", call_observer.format_field("film", videos_observer.texts.Film(value.film)))
end
function walks.OpenedFilm(value, visitor)
	--: is(value, OpenedFilm)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenedFilm
	if take then take(value) end
	walk_videos_Film(value.film, visitor)
end

function kinds.FilmOpener(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(open_media.FilmOpener, open_media.FilmOpener))
	local function unwrap(value)
		--: is(value, open_media.FilmOpener)
		--: returns(open_media.FilmOpener)
		return FilmOpener_originals[value] or value
	end
	local function wrap(value)
		--: is(value, open_media.FilmOpener)
		--: returns(open_media.FilmOpener)
		local own_open = value.open
		local kept = {} --: is(kept, List(open_media.FilmOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open(kind_file_File(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.OpenedFilm(watcher)), watcher.began, function(result)
				local call = { does = "open_media.FilmOpener.open", on = on(), given = given_noted, result = result } --: is(call, FilmOpener_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, open_media.FilmOpener)
		kept[1] = wrapped
		FilmOpener_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FilmOpener(_)
	--: is(_, open_media.FilmOpener)
	--: returns(String)
	return "FilmOpener"
end
function walks.FilmOpener(value, visitor)
	--: is(value, open_media.FilmOpener)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.FilmOpener
	if take then take(value) end
end

function M.OpenedPicture(value, watcher)
	--: is(value, open_media.OpenedPicture)
	--: is(watcher, Watcher)
	--: returns(open_media.OpenedPicture)
	return kinds.OpenedPicture(watcher).wrap(value)
end

function M.PictureOpener(value, watcher)
	--: is(value, open_media.PictureOpener)
	--: is(watcher, Watcher)
	--: returns(open_media.PictureOpener)
	return kinds.PictureOpener(watcher).wrap(value)
end

function M.OpenedFilm(value, watcher)
	--: is(value, open_media.OpenedFilm)
	--: is(watcher, Watcher)
	--: returns(open_media.OpenedFilm)
	return kinds.OpenedFilm(watcher).wrap(value)
end

function M.FilmOpener(value, watcher)
	--: is(value, open_media.FilmOpener)
	--: is(watcher, Watcher)
	--: returns(open_media.FilmOpener)
	return kinds.FilmOpener(watcher).wrap(value)
end

function M.whole_OpenedPicture(value)
	--: is(value, OpenedPicture)
	--: returns(Optional(open_media.OpenedPicture))
	return OpenedPicture_whole[value]
end

function M.whole_OpenedFilm(value)
	--: is(value, OpenedFilm)
	--: returns(Optional(open_media.OpenedFilm))
	return OpenedFilm_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "images.PictureSource.read" then
		images_observer.visit(call, images_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_observer.visit(call, sounds_visitor(visitor))
	elseif call.does == "videos.GivenTexts.read" then
		videos_observer.visit(call, videos_visitor(visitor))
	elseif call.does == "playing.Player.look" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.play" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.pause" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.go_to" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.drag_to" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.step" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.set_speed" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.set_volume" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.choose_sound" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.choose_subtitles" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.close" then
		playing_observer.visit(call, playing_visitor(visitor))
	elseif call.does == "open_media.OpenedPicture.close" then
		walks.OpenedPicture(call.on, visitor)
	elseif call.does == "open_media.PictureOpener.open" then
		walks.PictureOpener(call.on, visitor)
		walk_file_File(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.OpenedPicture))(call.result, visitor)
	elseif call.does == "open_media.OpenedFilm.list_problems" then
		walks.OpenedFilm(call.on, visitor)
	elseif call.does == "open_media.OpenedFilm.start_player" then
		walks.OpenedFilm(call.on, visitor)
		call_observer.walk_return_value(walk_playing_Player)(call.answer, visitor)
	elseif call.does == "open_media.OpenedFilm.close" then
		walks.OpenedFilm(call.on, visitor)
	else
		walks.FilmOpener(call.on, visitor)
		walk_file_File(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.OpenedFilm))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_observer.to_text(call)
	elseif call.does == "images.PictureSource.read" then
		return images_observer.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_observer.to_text(call)
	elseif call.does == "videos.GivenTexts.read" then
		return videos_observer.to_text(call)
	elseif call.does == "playing.Player.look" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.play" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.pause" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.go_to" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.drag_to" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.step" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.set_speed" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.set_volume" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.choose_sound" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.choose_subtitles" then
		return playing_observer.to_text(call)
	elseif call.does == "playing.Player.close" then
		return playing_observer.to_text(call)
	elseif call.does == "open_media.OpenedPicture.close" then
		return texts.OpenedPicture(call.on) .. ": close" .. "()"
	elseif call.does == "open_media.PictureOpener.open" then
		return texts.PictureOpener(call.on) .. ": open(" .. file_observer.texts.File(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.OpenedPicture))(call.result)
	elseif call.does == "open_media.OpenedFilm.list_problems" then
		return texts.OpenedFilm(call.on) .. ": list_problems(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Problem))(call.result)
	elseif call.does == "open_media.OpenedFilm.start_player" then
		return texts.OpenedFilm(call.on) .. ": start_player" .. "()" .. call_observer.create_return_value_formatter(playing_observer.texts.Player)(call.answer)
	elseif call.does == "open_media.OpenedFilm.close" then
		return texts.OpenedFilm(call.on) .. ": close" .. "()"
	else
		return texts.FilmOpener(call.on) .. ": open(" .. file_observer.texts.File(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.OpenedFilm))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
