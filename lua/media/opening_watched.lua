-- From lua/media/opening.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local opening = require("media.opening")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")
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
local playing = require("media.playing")
local playing_watched = require("media.playing_watched")

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "OpenedPicture.exif", "OpenedPicture.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read", "Writing.write")
--: OpenedPicture = { picture = pictures_watched.Picture, icc_profile = Optional(watching.Content), exif = Optional(watching.Content), about = Optional(films_watched.About), close = Function({  }, {  }) }
--: OpenedFilm = { film = films_watched.Film, list_problems = Function({ results.ResultCallback(results.ListPage(opening.Problem)) }, { results.Operation }), start_player = Optional(Function({  }, { playing.Player })), close = Function({  }, {  }) }
--: OpenedPicture_close = { does = "opening.OpenedPicture.close", on = OpenedPicture }
--: PictureOpener_open = { does = "opening.PictureOpener.open", on = opening.PictureOpener, given = file.File, result = Optional(results.Result(watching.ObservedWithDataLosses(OpenedPicture))) }
--: OpenedFilm_list_problems = { does = "opening.OpenedFilm.list_problems", on = OpenedFilm, part = Number, result = Optional(results.Result(watching.ObservedListPage(opening.Problem))) }
--: OpenedFilm_start_player = { does = "opening.OpenedFilm.start_player", on = OpenedFilm, answer = Optional(watching.ReturnValue(playing.Player)) }
--: OpenedFilm_close = { does = "opening.OpenedFilm.close", on = OpenedFilm }
--: FilmOpener_open = { does = "opening.FilmOpener.open", on = opening.FilmOpener, given = file.File, result = Optional(results.Result(watching.ObservedWithDataLosses(OpenedFilm))) }
--: Call = OneOf(OpenedPicture_close, PictureOpener_open, OpenedFilm_list_problems, OpenedFilm_start_player, OpenedFilm_close, FilmOpener_open, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_cancel, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, pictures_watched.Call, sounds_watched.Call, films_watched.GivenTexts_read, playing_watched.Player_look, playing_watched.Player_play, playing_watched.Player_pause, playing_watched.Player_go_to, playing_watched.Player_drag_to, playing_watched.Player_step, playing_watched.Player_set_speed, playing_watched.Player_set_volume, playing_watched.Player_choose_sound, playing_watched.Player_choose_subtitles, playing_watched.Player_close)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { OpenedPicture = Optional(Function({ OpenedPicture }, {})), PictureOpener = Optional(Function({ opening.PictureOpener }, {})), OpenedFilm = Optional(Function({ OpenedFilm }, {})), FilmOpener = Optional(Function({ opening.FilmOpener }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), PictureSource = Optional(Function({ pictures.PictureSource }, {})), SoundSource = Optional(Function({ sounds.SoundSource }, {})), GivenTexts = Optional(Function({ films.GivenTexts }, {})), Player = Optional(Function({ playing.Player }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local OpenedPicture_originals = weak_map() --: is(OpenedPicture_originals, Map(opening.OpenedPicture, opening.OpenedPicture))
local PictureOpener_originals = weak_map() --: is(PictureOpener_originals, Map(opening.PictureOpener, opening.PictureOpener))
local OpenedFilm_originals = weak_map() --: is(OpenedFilm_originals, Map(opening.OpenedFilm, opening.OpenedFilm))
local FilmOpener_originals = weak_map() --: is(FilmOpener_originals, Map(opening.FilmOpener, opening.FilmOpener))
local OpenedPicture_whole = weak_map() --: is(OpenedPicture_whole, Map(OpenedPicture, opening.OpenedPicture))
local OpenedFilm_whole = weak_map() --: is(OpenedFilm_whole, Map(OpenedFilm, opening.OpenedFilm))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_watched.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	file_watched.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(file.File, file.File))
	return file_watched.kinds.File(file_watcher(watcher))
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
local function walk_pictures_Picture(value, visitor)
	--: is(value, pictures_watched.Picture)
	--: is(visitor, Visitor)
	--: returns()
	pictures_watched.walks.Picture(value, pictures_visitor(visitor))
end
local function kind_pictures_Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(pictures.Picture, pictures_watched.Picture))
	return pictures_watched.kinds.Picture(pictures_watcher(watcher))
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
local function kind_films_About(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.About, films_watched.About))
	return films_watched.kinds.About(films_watcher(watcher))
end
local function walk_films_Film(value, visitor)
	--: is(value, films_watched.Film)
	--: is(visitor, Visitor)
	--: returns()
	films_watched.walks.Film(value, films_visitor(visitor))
end
local function kind_films_Film(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(films.Film, films_watched.Film))
	return films_watched.kinds.Film(films_watcher(watcher))
end

local function playing_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(playing_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function playing_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(playing_watched.Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts, Player = visitor.Player }
end
local function walk_playing_Player(value, visitor)
	--: is(value, playing.Player)
	--: is(visitor, Visitor)
	--: returns()
	playing_watched.walks.Player(value, playing_visitor(visitor))
end
local function kind_playing_Player(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(playing.Player, playing.Player))
	return playing_watched.kinds.Player(playing_watcher(watcher))
end

function kinds.OpenedPicture(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(opening.OpenedPicture, OpenedPicture))
	local function create_observed_value(value)
		--: is(value, opening.OpenedPicture)
		--: returns(OpenedPicture)
		local own = { picture = kind_pictures_Picture(watcher).create_observed_value(value.picture), icc_profile = watching.optional(watching.content(keeps(watcher, "OpenedPicture.icc_profile"))).create_observed_value(value.icc_profile), exif = watching.optional(watching.content(keeps(watcher, "OpenedPicture.exif"))).create_observed_value(value.exif), about = watching.optional(kind_films_About(watcher)).create_observed_value(value.about), close = value.close } --: is(own, OpenedPicture)
		if keeps(watcher, "About") and keeps(watcher, "Font.content") and keeps(watcher, "OpenedPicture.exif") and keeps(watcher, "OpenedPicture.icc_profile") and keeps(watcher, "Svg.content") and keeps(watcher, "Text.text") then OpenedPicture_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, opening.OpenedPicture)
		--: returns(opening.OpenedPicture)
		return OpenedPicture_originals[value] or value
	end
	local function wrap(value)
		--: is(value, opening.OpenedPicture)
		--: returns(opening.OpenedPicture)
		local own_close = value.close
		local kept = {} --: is(kept, List(opening.OpenedPicture))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			picture = kind_pictures_Picture(watcher).wrap(value.picture),
			icc_profile = value.icc_profile,
			exif = value.exif,
			about = value.about,
			close = function()
			local call = { does = "opening.OpenedPicture.close", on = on() } --: is(call, OpenedPicture_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, opening.OpenedPicture)
		kept[1] = wrapped
		OpenedPicture_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OpenedPicture(value)
	--: is(value, OpenedPicture)
	--: returns(String)
	return watching.fields("OpenedPicture", watching.field("picture", pictures_watched.texts.Picture(value.picture)) .. watching.field("icc_profile", watching.optional_text(watching.content_text)(value.icc_profile)) .. watching.field("exif", watching.optional_text(watching.content_text)(value.exif)) .. watching.field("about", watching.optional_text(films_watched.texts.About)(value.about)))
end
function walks.OpenedPicture(value, visitor)
	--: is(value, OpenedPicture)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenedPicture
	if take then take(value) end
	walk_pictures_Picture(value.picture, visitor)
end

function kinds.PictureOpener(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(opening.PictureOpener, opening.PictureOpener))
	local function unwrap(value)
		--: is(value, opening.PictureOpener)
		--: returns(opening.PictureOpener)
		return PictureOpener_originals[value] or value
	end
	local function wrap(value)
		--: is(value, opening.PictureOpener)
		--: returns(opening.PictureOpener)
		local own_open = value.open
		local kept = {} --: is(kept, List(opening.PictureOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_open(kind_file_File(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.OpenedPicture(watcher)), watcher.began, function(result)
				local call = { does = "opening.PictureOpener.open", on = on(), given = given_noted, result = result } --: is(call, PictureOpener_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, opening.PictureOpener)
		kept[1] = wrapped
		PictureOpener_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PictureOpener(_)
	--: is(_, opening.PictureOpener)
	--: returns(String)
	return "PictureOpener"
end
function walks.PictureOpener(value, visitor)
	--: is(value, opening.PictureOpener)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PictureOpener
	if take then take(value) end
end

function kinds.Problem(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(opening.Problem, opening.Problem))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Problem(value)
	--: is(value, opening.Problem)
	--: returns(String)
	return watching.fields("Problem", watching.field("at_seconds", watching.optional_text(watching.number_text)(value.at_seconds)) .. watching.field("why", watching.quoted(value.why)))
end

function kinds.OpenedFilm(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(opening.OpenedFilm, OpenedFilm))
	local function create_observed_value(value)
		--: is(value, opening.OpenedFilm)
		--: returns(OpenedFilm)
		local own = { film = kind_films_Film(watcher).create_observed_value(value.film), list_problems = value.list_problems, start_player = value.start_player, close = value.close } --: is(own, OpenedFilm)
		if keeps(watcher, "About") and keeps(watcher, "Font.content") and keeps(watcher, "Line.text") and keeps(watcher, "Svg.content") and keeps(watcher, "Text.text") then OpenedFilm_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, opening.OpenedFilm)
		--: returns(opening.OpenedFilm)
		return OpenedFilm_originals[value] or value
	end
	local function wrap(value)
		--: is(value, opening.OpenedFilm)
		--: returns(opening.OpenedFilm)
		local own_list_problems = value.list_problems
		local own_start_player = value.start_player
		local own_close = value.close
		local kept = {} --: is(kept, List(opening.OpenedFilm))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			film = kind_films_Film(watcher).wrap(value.film),
			list_problems = watching.wrap_list_function(own_list_problems, kinds.Problem(watcher), watcher.began, function(part, result)
				local call = { does = "opening.OpenedFilm.list_problems", on = on(), part = part, result = result } --: is(call, OpenedFilm_list_problems)
				return call
			end, 1),
			start_player = own_start_player and function()
			return watching.wrap_sync_function(function() return own_start_player() end, kind_playing_Player(watcher), watcher.began, function(answer)
				local call = { does = "opening.OpenedFilm.start_player", on = on(), answer = answer } --: is(call, OpenedFilm_start_player)
				return call
			end)()
		end or nil,
			close = function()
			local call = { does = "opening.OpenedFilm.close", on = on() } --: is(call, OpenedFilm_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, opening.OpenedFilm)
		kept[1] = wrapped
		OpenedFilm_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OpenedFilm(value)
	--: is(value, OpenedFilm)
	--: returns(String)
	return watching.fields("OpenedFilm", watching.field("film", films_watched.texts.Film(value.film)))
end
function walks.OpenedFilm(value, visitor)
	--: is(value, OpenedFilm)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenedFilm
	if take then take(value) end
	walk_films_Film(value.film, visitor)
end

function kinds.FilmOpener(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(opening.FilmOpener, opening.FilmOpener))
	local function unwrap(value)
		--: is(value, opening.FilmOpener)
		--: returns(opening.FilmOpener)
		return FilmOpener_originals[value] or value
	end
	local function wrap(value)
		--: is(value, opening.FilmOpener)
		--: returns(opening.FilmOpener)
		local own_open = value.open
		local kept = {} --: is(kept, List(opening.FilmOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_open(kind_file_File(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.OpenedFilm(watcher)), watcher.began, function(result)
				local call = { does = "opening.FilmOpener.open", on = on(), given = given_noted, result = result } --: is(call, FilmOpener_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, opening.FilmOpener)
		kept[1] = wrapped
		FilmOpener_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FilmOpener(_)
	--: is(_, opening.FilmOpener)
	--: returns(String)
	return "FilmOpener"
end
function walks.FilmOpener(value, visitor)
	--: is(value, opening.FilmOpener)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.FilmOpener
	if take then take(value) end
end

function M.OpenedPicture(value, watcher)
	--: is(value, opening.OpenedPicture)
	--: is(watcher, Watcher)
	--: returns(opening.OpenedPicture)
	return kinds.OpenedPicture(watcher).wrap(value)
end

function M.PictureOpener(value, watcher)
	--: is(value, opening.PictureOpener)
	--: is(watcher, Watcher)
	--: returns(opening.PictureOpener)
	return kinds.PictureOpener(watcher).wrap(value)
end

function M.OpenedFilm(value, watcher)
	--: is(value, opening.OpenedFilm)
	--: is(watcher, Watcher)
	--: returns(opening.OpenedFilm)
	return kinds.OpenedFilm(watcher).wrap(value)
end

function M.FilmOpener(value, watcher)
	--: is(value, opening.FilmOpener)
	--: is(watcher, Watcher)
	--: returns(opening.FilmOpener)
	return kinds.FilmOpener(watcher).wrap(value)
end

function M.whole_OpenedPicture(value)
	--: is(value, OpenedPicture)
	--: returns(Optional(opening.OpenedPicture))
	return OpenedPicture_whole[value]
end

function M.whole_OpenedFilm(value)
	--: is(value, OpenedFilm)
	--: returns(Optional(opening.OpenedFilm))
	return OpenedFilm_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "pictures.PictureSource.read" then
		pictures_watched.visit(call, pictures_visitor(visitor))
	elseif call.does == "sounds.SoundSource.read" then
		sounds_watched.visit(call, sounds_visitor(visitor))
	elseif call.does == "films.GivenTexts.read" then
		films_watched.visit(call, films_visitor(visitor))
	elseif call.does == "playing.Player.look" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.play" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.pause" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.go_to" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.drag_to" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.step" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.set_speed" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.set_volume" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.choose_sound" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.choose_subtitles" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "playing.Player.close" then
		playing_watched.visit(call, playing_visitor(visitor))
	elseif call.does == "opening.OpenedPicture.close" then
		walks.OpenedPicture(call.on, visitor)
	elseif call.does == "opening.PictureOpener.open" then
		walks.PictureOpener(call.on, visitor)
		walk_file_File(call.given, visitor)
		watching.walk_result(watching.walk_losses(walks.OpenedPicture))(call.result, visitor)
	elseif call.does == "opening.OpenedFilm.list_problems" then
		walks.OpenedFilm(call.on, visitor)
	elseif call.does == "opening.OpenedFilm.start_player" then
		walks.OpenedFilm(call.on, visitor)
		watching.walk_answer(walk_playing_Player)(call.answer, visitor)
	elseif call.does == "opening.OpenedFilm.close" then
		walks.OpenedFilm(call.on, visitor)
	else
		walks.FilmOpener(call.on, visitor)
		walk_file_File(call.given, visitor)
		watching.walk_result(watching.walk_losses(walks.OpenedFilm))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.cancel" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_watched.to_text(call)
	elseif call.does == "pictures.PictureSource.read" then
		return pictures_watched.to_text(call)
	elseif call.does == "sounds.SoundSource.read" then
		return sounds_watched.to_text(call)
	elseif call.does == "films.GivenTexts.read" then
		return films_watched.to_text(call)
	elseif call.does == "playing.Player.look" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.play" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.pause" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.go_to" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.drag_to" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.step" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.set_speed" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.set_volume" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.choose_sound" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.choose_subtitles" then
		return playing_watched.to_text(call)
	elseif call.does == "playing.Player.close" then
		return playing_watched.to_text(call)
	elseif call.does == "opening.OpenedPicture.close" then
		return texts.OpenedPicture(call.on) .. ": close" .. "()"
	elseif call.does == "opening.PictureOpener.open" then
		return texts.PictureOpener(call.on) .. ": open(" .. file_watched.texts.File(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.OpenedPicture))(call.result)
	elseif call.does == "opening.OpenedFilm.list_problems" then
		return texts.OpenedFilm(call.on) .. ": list_problems(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Problem))(call.result)
	elseif call.does == "opening.OpenedFilm.start_player" then
		return texts.OpenedFilm(call.on) .. ": start_player" .. "()" .. watching.answer_text(playing_watched.texts.Player)(call.answer)
	elseif call.does == "opening.OpenedFilm.close" then
		return texts.OpenedFilm(call.on) .. ": close" .. "()"
	else
		return texts.FilmOpener(call.on) .. ": open(" .. file_watched.texts.File(call.given) .. ")" .. watching.result_text(watching.losses_text(texts.OpenedFilm))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
