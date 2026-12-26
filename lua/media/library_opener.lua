-- Opens pictures and films with this repository's own libraries (picture.picture, film.film): FFmpeg in locked processes, whatever is in the file.
--
--   library_opener({ tools, memory, copies, open_picture, open_film, play_film }) -> { pictures, films }: a PictureOpener and a FilmOpener (media.opening)
--     open_picture, open_film: as picture.picture and film.film give them. copies: media.copies, where a film is while it's open
--     play_film: as film.player gives it, or nil: opened films then have no player of their own
--   It gives pictures with 8 bits. It doesn't tell EXIF, and can't open SVG
local copies_of = require("media.copies")
local film_library = require("film.film")
local films = require("media.films")
local files = require("files.file")
local images = require("media.images")
local library_player = require("media.library_player")
local memories = require("bind.memory")
local mixing = require("media.mixing")
local opening = require("media.opening")
local picture_library = require("picture.picture")
local pictures = require("media.pictures")
local players = require("film.player")
local playing = require("media.playing")
local results = require("results")
local sounds = require("media.sounds")
local source = require("film.source")

local max, min = math.max, math.min

--: Request = { cancel = Method({}, {}) }
--: OpenPicture = Function({ source.From, Function({ Optional(picture_library.Picture), Optional(String) }, {}) }, { picture_library.Request })
--: OpenFilm = Function({ film_library.From, Function({ Optional(film_library.Film), Optional(String) }, {}) }, {})
--: PlayFilm = Function({ film_library.Film }, { players.Player })
--: Options = { tools = results.Tools, memory = memories.Memory, copies = copies_of.Copies, open_picture = OpenPicture, open_film = OpenFilm, play_film = Optional(PlayFilm) }

-- As much as one answer of the library holds.
local MOST_SAMPLES = 2 ^ 26 / 8
local GONE = "it's closed"

return function(options)
	--: is(options, Options)
	local tools, memory = options.tools, options.memory

	-- What the library calls back is told as a Result. After stop it never calls back.
	local function asked(told, ask)
		--: is(told, results.Told(T))
		--: is(ask, Function({ Function({ Optional(T), Optional(String) }, {}) }, { Function({}, {}) }))
		local is_over = false
		local cancel = ask(function(value, why)
			if is_over then return end
			is_over = true
			if value then told(results.done(value)) else told(results.failed(why or "there is nothing")) end
		end)
		return { stop = function()
			if is_over then return end
			is_over = true
			cancel()
			tools.wake(function() told({ is = "stopped" }) end, tools.now_ms())
		end }
	end
	--: is_function(asked, { results.Told(T), Function({ Function({ Optional(T), Optional(String) }, {}) }, { Function({}, {}) }) }, { results.Running })

	local function given_picture(own)
		--: is(own, picture_library.Picture)
		local seconds, starts, lengths = nil, { 0 }, own.lengths
		--: is(seconds, Optional(Number))
		--: is(starts, List(Number))
		if lengths and own.count > 1 then
			local sum = 0
			for i, length in ipairs(lengths) do
				sum = sum + length
				starts[i + 1] = sum
			end
			seconds = sum
		end
		return { is = "given", source = { width_px = own.width, height_px = own.height, seconds = seconds, read = function(at, told)
			local number = 0
			for i = 2, own.count do if at >= (starts[i] or math.huge) then number = i - 1 end end
			return asked(told, function(answer)
				if own.is_closed then
					tools.wake(function() answer(nil, GONE) end, tools.now_ms())
					return function() end
				end
				local request = own:read({ number = number }, function(image, why) answer(image and images.of_screen(memory, image, 0, 0) or nil, why) end)
				return function() request:cancel() end
			end)
		end } }
	end
	--: is_function(given_picture, { picture_library.Picture }, { pictures.Picture })

	local function open_picture(file, told)
		--: is(file, files.File)
		--: is(told, results.Told(results.WithLosses(opening.OpenedPicture)))
		local steps = results.steps()
		steps.now(file.read(function(read)
			if read.is ~= "done" then return told(read) end
			steps.now(asked(function(result)
				if result.is ~= "done" then return told(result) end
				local own, losses = result.value, {}
				--: is(losses, List(results.Loss))
				if own.problem then losses[#losses + 1] = { what = "a part of the picture, or of its colors", why = own.problem } end
				local opened = { picture = given_picture(own), icc_profile = own.profile, exif = nil, about = nil, close = function() own:close() end } --: is(opened, opening.OpenedPicture)
				told(results.with_losses(opened, losses))
			end, function(answer)
				local is_stopped = false
				options.open_picture({ bytes = read.value }, function(own, why)
					if is_stopped then
						if own then own:close() end
						return
					end
					answer(own, why)
				end)
				return function() is_stopped = true end
			end))
		end))
		return steps.running
	end
	--: is_function(open_picture, { files.File, results.Told(results.WithLosses(opening.OpenedPicture)) }, { results.Running })

	local function given_sound(own, number, sound)
		--: is(own, film_library.Film)
		--: is(number, Number)
		--: is(sound, film_library.Sound)
		return { is = "given", source = { channels = sound.channels, samples_per_second = sound.rate, seconds = sound.length, read = function(stretch, told)
			local from, count = stretch.first, stretch.count
			local out, steps, at = mixing.new(memory, sound.rate, sound.channels, count), results.steps(), 0
			local function next_piece()
				if at >= count then return told(results.done(out)) end
				if steps.is_stopped() then return told({ is = "stopped" }) end
				local many = min(count - at, math.floor(MOST_SAMPLES / sound.channels))
				steps.now(asked(function(result)
					--: is(result, results.Result(memories.Floats))
					if result.is ~= "done" then return told(result) end
					out.values:copy(at * sound.channels, result.value, 0, many * sound.channels)
					at = at + many
					next_piece()
				end, function(answer)
					local request = own:sound(number, from + at, many, function(samples, why) answer(samples, why) end)
					return function() request:cancel() end
				end))
			end
			--: is_function(next_piece, {}, {})
			if count == 0 then return results.later(tools, told, results.done(out)) end
			next_piece()
			return steps.running
		end } }
	end
	--: is_function(given_sound, { film_library.Film, Number, film_library.Sound }, { sounds.Sound })

	local function given_texts(own, number)
		--: is(own, film_library.Film)
		--: is(number, Number)
		return { is = "given", read = function(between, told)
			local from, to = between.from_seconds, between.to_seconds
			return asked(function(result)
				--: is(result, results.Result(List(film_library.Line)))
				if result.is ~= "done" then return told(result) end
				local out = {} --: is(out, List(films.Line))
				for i, line in ipairs(result.value) do out[i] = { at_seconds = line.at, seconds = line.length, text = line.text } end
				told(results.done(out))
			end, function(answer)
				local request = own:lines(number, from, to, function(lines, why) answer(lines, why) end)
				return function() request:cancel() end
			end)
		end }
	end
	--: is_function(given_texts, { film_library.Film, Number }, { films.Texts })

	local function named(text) return text ~= "" and text or nil end
	--: is_function(named, { String }, { Optional(String) })

	-- seconds: how long it is, once that's known. cover: with its size
	local function film_of(own, seconds, cover, losses)
		--: is(own, film_library.Film)
		--: is(seconds, Number)
		--: is(cover, Optional(images.Image))
		--: is(losses, List(results.Loss))
		local shown, picture, rate = own.pictures, nil, nil
		--: is(picture, Optional(pictures.Picture))
		--: is(rate, Optional(Number))
		if shown then
			picture, rate = { is = "given", source = { width_px = shown.width, height_px = shown.height, seconds = seconds, read = function(at, told)
				return asked(told, function(answer)
					local request = own:picture(at, function(image, why) answer(image and images.of_screen(memory, image, 0, 0) or nil, why) end, nil)
					return function() request:cancel() end
				end)
			end } }, shown.rate
			if shown.turned ~= 0 then picture = { is = "turned", picture = picture, degrees_clockwise = shown.turned, mixing = nil } end
		end
		local tracks, subtitles, chapters = {}, {}, {}
		--: is(tracks, List(films.Track))
		--: is(subtitles, List(films.Subtitles))
		--: is(chapters, List(films.Chapter))
		for i, sound in ipairs(own.sounds) do tracks[i] = { sound = given_sound(own, i, sound), language = named(sound.language), title = named(sound.title) } end
		for i, text in ipairs(own.texts) do
			if text.is_text then subtitles[#subtitles + 1] = { texts = given_texts(own, i), language = named(text.language), title = named(text.title) }
			else losses[#losses + 1] = { what = "the subtitles" .. (text.language ~= "" and " in " .. text.language or ""), why = "they are pictures, and not text" } end
		end
		for i, chapter in ipairs(own.chapters) do chapters[i] = { at_seconds = chapter.at, title = chapter.title } end
		local belonging = nil
		--: is(belonging, Optional(pictures.Picture))
		if cover then
			local image = cover
			belonging = { is = "given", source = { width_px = image.frame.width_px, height_px = image.frame.height_px, seconds = nil, read = function(_, told) return results.later(tools, told, results.done(image)) end } }
		end
		return { seconds = seconds, picture = picture, pictures_per_second = rate, sounds = tracks, subtitles = subtitles, chapters = chapters, about = own.about, cover = belonging }
	end
	--: is_function(film_of, { film_library.Film, Number, Optional(images.Image), List(results.Loss) }, { films.Film })

	local function open_film(file, told)
		--: is(file, files.File)
		--: is(told, results.Told(results.WithLosses(opening.OpenedFilm)))
		local steps = results.steps()
		steps.now(copies_of.copy(options.copies, file, function(copied)
			if copied.is ~= "done" then return told(copied) end
			local copy = copied.value
			local function failed(trouble)
				--: is(trouble, results.Trouble)
				copy.remove()
				told(trouble)
			end
			--: is_function(failed, { results.Trouble }, {})
			steps.now(asked(function(result)
				--: is(result, results.Result(film_library.Film))
				if result.is ~= "done" then return failed(result) end
				local own, losses = result.value, {}
				--: is(losses, List(results.Loss))
				local function ended(trouble)
					--: is(trouble, results.Trouble)
					own:close()
					failed(trouble)
				end
				--: is_function(ended, { results.Trouble }, {})
				local function finish(seconds, cover)
					--: is(seconds, Number)
					--: is(cover, Optional(images.Image))
					local is_closed = false
					local film, play, start_player = film_of(own, seconds, cover, losses), options.play_film, nil
					--: is(start_player, Optional(Function({}, { playing.Player })))
					if play then
						local numbers = {} --: is(numbers, List(Number))
						for i, text in ipairs(own.texts) do if text.is_text then numbers[#numbers + 1] = i end end
						start_player = function() return library_player(memory, play(own), film, own.pictures and own.pictures.turned or 0, numbers) end
					end
					local opened = { film = film, start_player = start_player, list_problems = function(hear)
						local all = {} --: is(all, List(opening.Problem))
						for i, one in ipairs(own.problems) do all[i] = { at_seconds = one.at, why = one.why } end
						return results.later(tools, hear, results.part(all, nil))
					end, close = function()
						if is_closed then return end
						is_closed = true
						own:close()
						copy.remove()
					end } --: is(opened, opening.OpenedFilm)
					told(results.with_losses(opened, losses))
				end
				--: is_function(finish, { Number, Optional(images.Image) }, {})
				local function look_for_cover(seconds)
					--: is(seconds, Number)
					if not own.has_cover then return finish(seconds, nil) end
					steps.now(asked(function(cover)
						--: is(cover, results.Result(images.Image))
						if cover.is == "stopped" then return ended(cover) end
						if cover.is ~= "done" then
							losses[#losses + 1] = { what = "its cover", why = results.why(cover) }
							return finish(seconds, nil)
						end
						finish(seconds, cover.value)
					end, function(answer)
						local request = own:cover(function(image, why) answer(image and images.of_screen(memory, image, 0, 0) or nil, why) end, nil)
						return function() request:cancel() end
					end))
				end
				--: is_function(look_for_cover, { Number }, {})
				local seconds, shown = own.length, own.pictures
				for _, sound in ipairs(own.sounds) do if not own.length and sound.length then seconds = max(seconds or 0, sound.length) end end
				if seconds then return look_for_cover(seconds) end
				local rate = shown and shown.rate or nil
				if not rate then return ended(results.failed("nobody can say how long this is")) end
				steps.now(asked(function(count)
					--: is(count, results.Result(Number))
					if count.is ~= "done" then return ended(count) end
					look_for_cover(count.value / rate)
				end, function(answer)
					local request = own:count_pictures(function(count, why) answer(count, why) end)
					return function() request:cancel() end
				end))
			end, function(answer)
				local is_stopped = false
				options.open_film({ path = copy.path }, function(own, why)
					if is_stopped then
						if own then own:close() end
						return
					end
					answer(own, why)
				end)
				return function() is_stopped = true end
			end))
		end))
		return steps.running
	end
	--: is_function(open_film, { files.File, results.Told(results.WithLosses(opening.OpenedFilm)) }, { results.Running })

	return { pictures = { open = open_picture }, films = { open = open_film } }
end
