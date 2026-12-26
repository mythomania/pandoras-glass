-- Saving pictures and films as files, and cutting files without encoding them again. docs/making.md
--
--   PictureSaver: formats: those that it can write, to choose from. Another one fails
--     save(image, how, told): the content of the file, and what is lost. Below 16 bits or without opacity in the format, that's a loss
--       quality: "exact": every pixel as it is; only if the format can. "at most": the best that has no more bytes; fails if there's none. "alike": the smallest whose
--         similarity (media.finding) is at least this. Encoders call something quality, too, but a number means something else in each
--       about: by names such as "title". What isn't kept is a loss
--   FilmSaver: formats: likewise
--     save(film, how, place, told): the File there. Its Running has progress in pictures, or seconds if there is no picture. Everything is painted and mixed with what the saver was given
--       quality: "exact": pictures with 16 bits and samples as floats; "at most": the best that has no more bytes; "bits per second": for the pictures, as many as that on average, and for each sound
--       pictures_per_second: nil: the film's own
--       samples_per_second: nil for 48000. channels: nil: those that each sound has
--   FilmCutter: works on files, as nothing is encoded again and so nothing is lost
--     formats: the endings of the names that it knows
--     cut(file, from_seconds, to_seconds, place, told): what is in it from then to then. That's only possible at some pictures: from_seconds is told as it really became, at or before the
--       wanted one, and to_seconds as well
--     join(files, place, told): one after the other. Fails if they aren't encoded in the same way, as they would have to be encoded again
--   Losses: as everywhere. An empty list: all that was asked for is there
local films = require("media.films")
local folders = require("folders.folder")
local images = require("media.images")
local results = require("results")

local M = {}

-- ending: of the names of such files. bits: for each color; exact is only as exact as that
--: PictureFormat = { name = String, ending = String, bits = Number, has_opacity = Boolean, can_be_exact = Boolean, can_be_smaller = Boolean }
--: Exact = { is = "exact" }
--: AtMost = { is = "at most", bytes = Number }
--: Alike = { is = "alike", similarity = Number }
--: Quality = OneOf(Exact, AtMost, Alike)
--: HowPicture = { format = PictureFormat, quality = Quality, about = films.About }
--: PictureSaver = { name = String, formats = List(PictureFormat), save = Function({ images.Image, HowPicture, results.Told(results.WithLosses(String)) }, { results.Running }) }

-- most_sounds, has_...: what a file of this format can have
--: FilmFormat = { name = String, ending = String, has_picture = Boolean, has_opacity = Boolean, most_sounds = Number, has_subtitles = Boolean, has_chapters = Boolean, has_cover = Boolean, can_be_exact = Boolean, can_be_smaller = Boolean }
--: BitsPerSecond = { is = "bits per second", pictures = Number, each_sound = Number }
--: FilmQuality = OneOf(Exact, AtMost, BitsPerSecond)
--: HowFilm = { format = FilmFormat, quality = FilmQuality, pictures_per_second = Optional(Number), samples_per_second = Optional(Number), channels = Optional(Number) }
--: FilmSaver = { name = String, formats = List(FilmFormat), save = Function({ films.Film, HowFilm, folders.NewPlace, results.Told(results.WithLosses(folders.File)) }, { results.Running }) }
--: Cut = { file = folders.File, from_seconds = Number, to_seconds = Number }
--: FilmCutter = { name = String, endings = List(String), cut = Function({ folders.File, Number, Number, folders.NewPlace, results.Told(results.WithLosses(Cut)) }, { results.Running }), join = Function({ List(folders.File), folders.NewPlace, results.Told(results.WithLosses(folders.File)) }, { results.Running }) }

-- For impls: what the format can't keep of an image.
function M.losses_of(image, how, kept)
	--: is(image, images.Image)
	--: is(how, HowPicture)
	--: is(kept, Set(String))
	local losses, count, values = {}, image.frame.width_px * image.frame.height_px, image.values
	--: is(losses, List(results.Loss))
	local is_clear, is_fine = false, false
	for i = 0, count - 1 do
		if values:get(i * 4 + 3) < 65535 then is_clear = true end
		for channel = 0, 3 do if values:get(i * 4 + channel) % 257 ~= 0 then is_fine = true end end
	end
	if is_clear and not how.format.has_opacity then losses[#losses + 1] = { what = "what could be seen through it", why = how.format.name .. " has no opacity. There's black behind it now" } end
	if is_fine and how.quality.is == "exact" and how.format.bits < 16 then losses[#losses + 1] = { what = "steps of its colors that are finer than " .. how.format.bits .. " bits", why = how.format.name .. " has no more" } end
	for name in pairs(how.about) do if not kept[name] then losses[#losses + 1] = { what = name, why = "it can't be written into " .. how.format.name } end end
	return losses
end
--: is_function(M.losses_of, { images.Image, HowPicture, Set(String) }, { List(results.Loss) })

--: Encode = Function({ Number, results.Told(String) }, { results.Running })
--: Judge = Function({ String, results.Told(Number) }, { results.Running })

-- For impls: of what encode(percent) makes, for whole percents from 1 to 100, the one with the largest percent that has at most so many bytes, or with the smallest that is alike enough, by
-- halving. judge(content): how alike it is.
function M.search(quality, encode, judge, told)
	--: is(quality, OneOf(AtMost, Alike))
	--: is(encode, Encode)
	--: is(judge, Judge)
	--: is(told, results.Told(String))
	local steps, low, high, best = results.steps(), 1, 100, nil
	--: is(best, Optional(String))
	local function go_on()
		if steps.is_stopped() then return told({ is = "stopped" }) end
		if low > high then
			return told(best and results.done(best) or results.failed(quality.is == "at most" and "it can't be made as small as this" or "this format can't be as alike as this"))
		end
		local percent = math.floor((low + high) / 2)
		steps.now(encode(percent, function(encoded)
			if encoded.is ~= "done" then return told(encoded) end
			local content = encoded.value
			if quality.is == "at most" then
				if #content <= quality.bytes then best, low = content, percent + 1 else high = percent - 1 end
				return go_on()
			end
			if steps.is_stopped() then return told({ is = "stopped" }) end
			local least = quality.similarity
			steps.now(judge(content, function(judged)
				if judged.is ~= "done" then return told(judged) end
				if judged.value >= least then best, high = content, percent - 1 else low = percent + 1 end
				go_on()
			end))
		end))
	end
	--: is_function(go_on, {}, {})
	go_on()
	return steps.running
end
--: is_function(M.search, { OneOf(AtMost, Alike), Encode, Judge, results.Told(String) }, { results.Running })

return M
