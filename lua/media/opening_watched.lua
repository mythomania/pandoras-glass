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

--: Place = OneOf("About", "File.read", "File.read_part", "File.replace", "Font.content", "Image.values", "Line.text", "OpenedPicture.exif", "OpenedPicture.icc_profile", "Samples.values", "Svg.content", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read", "Writing.write")
--: OpenedPicture = { picture = pictures_watched.Picture, icc_profile = Optional(watching.Content), exif = Optional(watching.Content), about = Optional(films_watched.About), close = Function({  }, {  }) }
--: OpenedFilm = { film = films_watched.Film, list_problems = Function({ results.Told(results.Part(opening.Problem)) }, { results.Running }), start_player = Optional(Function({  }, { playing.Player })), close = Function({  }, {  }) }
--: OpenedPicture_close = { does = "opening.OpenedPicture.close", on = OpenedPicture }
--: PictureOpener_open = { does = "opening.PictureOpener.open", on = opening.PictureOpener, given = file.File, result = Optional(results.Result(watching.SeenWithLosses(OpenedPicture))) }
--: OpenedFilm_list_problems = { does = "opening.OpenedFilm.list_problems", on = OpenedFilm, part = Number, result = Optional(results.Result(watching.SomeOf(opening.Problem))) }
--: OpenedFilm_start_player = { does = "opening.OpenedFilm.start_player", on = OpenedFilm, answer = Optional(watching.Answer(playing.Player)) }
--: OpenedFilm_close = { does = "opening.OpenedFilm.close", on = OpenedFilm }
--: FilmOpener_open = { does = "opening.FilmOpener.open", on = opening.FilmOpener, given = file.File, result = Optional(results.Result(watching.SeenWithLosses(OpenedFilm))) }
--: Call = OneOf(OpenedPicture_close, PictureOpener_open, OpenedFilm_list_problems, OpenedFilm_start_player, OpenedFilm_close, FilmOpener_open, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_give_up, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, pictures_watched.Call, sounds_watched.Call, films_watched.GivenTexts_read, playing_watched.Player_look, playing_watched.Player_play, playing_watched.Player_pause, playing_watched.Player_go_to, playing_watched.Player_drag_to, playing_watched.Player_step, playing_watched.Player_set_speed, playing_watched.Player_set_volume, playing_watched.Player_choose_sound, playing_watched.Player_choose_subtitles, playing_watched.Player_close)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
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
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(property_watcher, { Watcher }, { property_watched.Watcher })
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText }
end
--: is_function(property_visitor, { Visitor }, { property_watched.Visitor })

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(file_watcher, { Watcher }, { file_watched.Watcher })
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
--: is_function(file_visitor, { Visitor }, { file_watched.Visitor })
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	file_watched.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	return file_watched.kinds.File(file_watcher(watcher))
end

local function values_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(values_watcher, { Watcher }, { values_watched.Watcher })

local function formulas_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(formulas_watcher, { Watcher }, { formulas_watched.Watcher })

local function images_watcher(watcher)
	--: is(watcher, Watcher)
	return { keeps_content = watcher.keeps_content }
end
--: is_function(images_watcher, { Watcher }, { images_watched.Watcher })

local function pictures_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(pictures_watcher, { Watcher }, { pictures_watched.Watcher })
local function pictures_visitor(visitor)
	--: is(visitor, Visitor)
	return { PictureSource = visitor.PictureSource }
end
--: is_function(pictures_visitor, { Visitor }, { pictures_watched.Visitor })
local function walk_pictures_Picture(value, visitor)
	--: is(value, pictures_watched.Picture)
	--: is(visitor, Visitor)
	pictures_watched.walks.Picture(value, pictures_visitor(visitor))
end
local function kind_pictures_Picture(watcher)
	--: is(watcher, Watcher)
	return pictures_watched.kinds.Picture(pictures_watcher(watcher))
end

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

local function films_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(films_watcher, { Watcher }, { films_watched.Watcher })
local function films_visitor(visitor)
	--: is(visitor, Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts }
end
--: is_function(films_visitor, { Visitor }, { films_watched.Visitor })
local function kind_films_About(watcher)
	--: is(watcher, Watcher)
	return films_watched.kinds.About(films_watcher(watcher))
end
local function walk_films_Film(value, visitor)
	--: is(value, films_watched.Film)
	--: is(visitor, Visitor)
	films_watched.walks.Film(value, films_visitor(visitor))
end
local function kind_films_Film(watcher)
	--: is(watcher, Watcher)
	return films_watched.kinds.Film(films_watcher(watcher))
end

local function playing_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(playing_watcher, { Watcher }, { playing_watched.Watcher })
local function playing_visitor(visitor)
	--: is(visitor, Visitor)
	return { PictureSource = visitor.PictureSource, SoundSource = visitor.SoundSource, GivenTexts = visitor.GivenTexts, Player = visitor.Player }
end
--: is_function(playing_visitor, { Visitor }, { playing_watched.Visitor })
local function walk_playing_Player(value, visitor)
	--: is(value, playing.Player)
	--: is(visitor, Visitor)
	playing_watched.walks.Player(value, playing_visitor(visitor))
end
local function kind_playing_Player(watcher)
	--: is(watcher, Watcher)
	return playing_watched.kinds.Player(playing_watcher(watcher))
end

function kinds.OpenedPicture(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, opening.OpenedPicture)
		local own = { picture = kind_pictures_Picture(watcher).note(value.picture), icc_profile = watching.optional(watching.content(keeps(watcher, "OpenedPicture.icc_profile"))).note(value.icc_profile), exif = watching.optional(watching.content(keeps(watcher, "OpenedPicture.exif"))).note(value.exif), about = watching.optional(kind_films_About(watcher)).note(value.about), close = value.close } --: is(own, OpenedPicture)
		if keeps(watcher, "About") and keeps(watcher, "Font.content") and keeps(watcher, "OpenedPicture.exif") and keeps(watcher, "OpenedPicture.icc_profile") and keeps(watcher, "Svg.content") and keeps(watcher, "Text.text") then OpenedPicture_whole[own] = value end
		return own
	end
	--: is_function(note, { opening.OpenedPicture }, { OpenedPicture })
	local function unwrap(value)
		--: is(value, opening.OpenedPicture)
		return OpenedPicture_originals[value] or value
	end
	--: is_function(unwrap, { opening.OpenedPicture }, { opening.OpenedPicture })
	local function wrap(value)
		--: is(value, opening.OpenedPicture)
		local own_close = value.close
		local kept = {} --: is(kept, List(opening.OpenedPicture))
		local function on() return note(kept[1] or value) end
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
	--: is_function(wrap, { opening.OpenedPicture }, { opening.OpenedPicture })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.OpenedPicture, { Watcher }, { watching.Kind(opening.OpenedPicture, OpenedPicture) })
function texts.OpenedPicture(value)
	--: is(value, OpenedPicture)
	return watching.fields("OpenedPicture", watching.field("picture", pictures_watched.texts.Picture(value.picture)) .. watching.field("icc_profile", watching.optional_text(watching.content_text)(value.icc_profile)) .. watching.field("exif", watching.optional_text(watching.content_text)(value.exif)) .. watching.field("about", watching.optional_text(films_watched.texts.About)(value.about)))
end
function walks.OpenedPicture(value, visitor)
	--: is(value, OpenedPicture)
	--: is(visitor, Visitor)
	local take = visitor.OpenedPicture
	if take then take(value) end
	walk_pictures_Picture(value.picture, visitor)
end

function kinds.PictureOpener(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, opening.PictureOpener)
		return PictureOpener_originals[value] or value
	end
	--: is_function(unwrap, { opening.PictureOpener }, { opening.PictureOpener })
	local function wrap(value)
		--: is(value, opening.PictureOpener)
		local own_open = value.open
		local kept = {} --: is(kept, List(opening.PictureOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kind_file_File(watcher).note(given)
			return watching.called(function(own_told) return own_open(kind_file_File(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.OpenedPicture(watcher)), watcher.began, function(result)
				local call = { does = "opening.PictureOpener.open", on = on(), given = given_noted, result = result } --: is(call, PictureOpener_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, opening.PictureOpener)
		kept[1] = wrapped
		PictureOpener_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { opening.PictureOpener }, { opening.PictureOpener })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.PictureOpener, { Watcher }, { watching.Kind(opening.PictureOpener, opening.PictureOpener) })
function texts.PictureOpener(_)
	--: is(_, opening.PictureOpener)
	return "PictureOpener"
end
function walks.PictureOpener(value, visitor)
	--: is(value, opening.PictureOpener)
	--: is(visitor, Visitor)
	local take = visitor.PictureOpener
	if take then take(value) end
end

function kinds.Problem(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Problem, { Watcher }, { watching.Kind(opening.Problem, opening.Problem) })
function texts.Problem(value)
	--: is(value, opening.Problem)
	return watching.fields("Problem", watching.field("at_seconds", watching.optional_text(watching.number_text)(value.at_seconds)) .. watching.field("why", watching.quoted(value.why)))
end

function kinds.OpenedFilm(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, opening.OpenedFilm)
		local own = { film = kind_films_Film(watcher).note(value.film), list_problems = value.list_problems, start_player = value.start_player, close = value.close } --: is(own, OpenedFilm)
		if keeps(watcher, "About") and keeps(watcher, "Font.content") and keeps(watcher, "Line.text") and keeps(watcher, "Svg.content") and keeps(watcher, "Text.text") then OpenedFilm_whole[own] = value end
		return own
	end
	--: is_function(note, { opening.OpenedFilm }, { OpenedFilm })
	local function unwrap(value)
		--: is(value, opening.OpenedFilm)
		return OpenedFilm_originals[value] or value
	end
	--: is_function(unwrap, { opening.OpenedFilm }, { opening.OpenedFilm })
	local function wrap(value)
		--: is(value, opening.OpenedFilm)
		local own_list_problems = value.list_problems
		local own_start_player = value.start_player
		local own_close = value.close
		local kept = {} --: is(kept, List(opening.OpenedFilm))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			film = kind_films_Film(watcher).wrap(value.film),
			list_problems = watching.listed(own_list_problems, kinds.Problem(watcher), watcher.began, function(part, result)
				local call = { does = "opening.OpenedFilm.list_problems", on = on(), part = part, result = result } --: is(call, OpenedFilm_list_problems)
				return call
			end, 1),
			start_player = own_start_player and function()
			return watching.answered(function() return own_start_player() end, kind_playing_Player(watcher), watcher.began, function(answer)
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
	--: is_function(wrap, { opening.OpenedFilm }, { opening.OpenedFilm })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.OpenedFilm, { Watcher }, { watching.Kind(opening.OpenedFilm, OpenedFilm) })
function texts.OpenedFilm(value)
	--: is(value, OpenedFilm)
	return watching.fields("OpenedFilm", watching.field("film", films_watched.texts.Film(value.film)))
end
function walks.OpenedFilm(value, visitor)
	--: is(value, OpenedFilm)
	--: is(visitor, Visitor)
	local take = visitor.OpenedFilm
	if take then take(value) end
	walk_films_Film(value.film, visitor)
end

function kinds.FilmOpener(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, opening.FilmOpener)
		return FilmOpener_originals[value] or value
	end
	--: is_function(unwrap, { opening.FilmOpener }, { opening.FilmOpener })
	local function wrap(value)
		--: is(value, opening.FilmOpener)
		local own_open = value.open
		local kept = {} --: is(kept, List(opening.FilmOpener))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kind_file_File(watcher).note(given)
			return watching.called(function(own_told) return own_open(kind_file_File(watcher).unwrap(given), own_told) end, watching.with_losses(kinds.OpenedFilm(watcher)), watcher.began, function(result)
				local call = { does = "opening.FilmOpener.open", on = on(), given = given_noted, result = result } --: is(call, FilmOpener_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, opening.FilmOpener)
		kept[1] = wrapped
		FilmOpener_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { opening.FilmOpener }, { opening.FilmOpener })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.FilmOpener, { Watcher }, { watching.Kind(opening.FilmOpener, opening.FilmOpener) })
function texts.FilmOpener(_)
	--: is(_, opening.FilmOpener)
	return "FilmOpener"
end
function walks.FilmOpener(value, visitor)
	--: is(value, opening.FilmOpener)
	--: is(visitor, Visitor)
	local take = visitor.FilmOpener
	if take then take(value) end
end

function M.OpenedPicture(value, watcher)
	--: is(value, opening.OpenedPicture)
	--: is(watcher, Watcher)
	return kinds.OpenedPicture(watcher).wrap(value)
end
--: is_function(M.OpenedPicture, { opening.OpenedPicture, Watcher }, { opening.OpenedPicture })

function M.PictureOpener(value, watcher)
	--: is(value, opening.PictureOpener)
	--: is(watcher, Watcher)
	return kinds.PictureOpener(watcher).wrap(value)
end
--: is_function(M.PictureOpener, { opening.PictureOpener, Watcher }, { opening.PictureOpener })

function M.OpenedFilm(value, watcher)
	--: is(value, opening.OpenedFilm)
	--: is(watcher, Watcher)
	return kinds.OpenedFilm(watcher).wrap(value)
end
--: is_function(M.OpenedFilm, { opening.OpenedFilm, Watcher }, { opening.OpenedFilm })

function M.FilmOpener(value, watcher)
	--: is(value, opening.FilmOpener)
	--: is(watcher, Watcher)
	return kinds.FilmOpener(watcher).wrap(value)
end
--: is_function(M.FilmOpener, { opening.FilmOpener, Watcher }, { opening.FilmOpener })

function M.whole_OpenedPicture(value)
	--: is(value, OpenedPicture)
	return OpenedPicture_whole[value]
end
--: is_function(M.whole_OpenedPicture, { OpenedPicture }, { Optional(opening.OpenedPicture) })

function M.whole_OpenedFilm(value)
	--: is(value, OpenedFilm)
	return OpenedFilm_whole[value]
end
--: is_function(M.whole_OpenedFilm, { OpenedFilm }, { Optional(opening.OpenedFilm) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.give_up" then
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
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.give_up" then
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
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
