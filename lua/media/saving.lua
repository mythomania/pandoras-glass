-- Saving pictures and films as files, and cutting files without encoding them again. docs/making.md
--
--   PictureSaver: formats: those that it can write, to choose from. Another one fails
--     save({ image, format, quality, about }, told): the content of the file, and what is lost. Below 16 bits or without opacity in the format, that's a loss
--       quality: "exact": every pixel as it is; only if the format can. "at most": the best that has no more bytes; fails if there's none. "alike": the smallest whose
--         similarity (media.media_analysis) is at least this. Encoders call something quality, too, but a number means something else in each
--       about: by names such as "title". What isn't kept is a loss
--       exif: as media.open_media's OpenedPicture has it, to be kept. nil: none
--       icc_profile: what the numbers in the file are to mean, such as that of the file which the picture is from. The colors stay what they are, as far as it has them. nil: sRGB
--   FilmSaver: formats: likewise
--     save({ film, to, format, quality, … }, told): the File that `to` made of it. Its Running has progress in pictures, or seconds if there is no picture. Everything is painted and mixed with what the saver was given
--       quality: "exact": pictures with 16 bits and samples as floats; "at most": no more bytes than this, and as good as can be expected then; "bits per second": about as many as that on
--         average, for the pictures and for each sound; "alike": the smallest that was found where some pictures, spread over the film, have at least this similarity (media.media_analysis) to what
--         was painted. Only these are compared, as FFmpeg reads them, so others can be a little less alike, and so can they in a program that reads them otherwise. Sounds aren't compared: they get what is usually taken for good. Fails without pictures
--       pictures_per_second: nil: the film's own. Each picture is what is seen in the middle of its time
--       samples_per_second: nil for 48000. channels: nil: those that each sound has
--   FilmCutter: works on files, as nothing is encoded again and so nothing is lost
--     formats: what it knows, for people. It looks into a file to find out which one it is, and fails for others
--     cut({ file, to, from_seconds, to_seconds }, told): what is in it from then to then. That's only possible at some pictures: from_seconds is told as it really became, at or before the
--       wanted one, and to_seconds as well
--     join({ files, to }, told): one after the other. Fails if they aren't encoded in the same way, as they would have to be encoded again
--   NewFile: where what is made goes. begin_writing(coming, told): as files.File.replace_in_pieces has it, so { begin_writing = file.replace_in_pieces } is one. pieces.in_folder(place) is one in a
--     folder. size_bytes is said if it's known
--   Losses: as everywhere. An empty list: all that was asked for is there
local films = require("media.videos")
local files = require("files.file")
local images = require("media.pixel_buffer")
local results = require("results")

local M = {}

-- ending: of the names of such files. bits: for each color; exact is only as exact as that
--: PictureFormat = { name = String, ending = String, bits = Number, has_opacity = Boolean, can_be_exact = Boolean, can_be_smaller = Boolean }
--: Exact = { discriminator = "exact" }
--: AtMost = { discriminator = "at most", bytes = Number }
--: Alike = { discriminator = "alike", similarity = Number }
--: Quality = OneOf(Exact, AtMost, Alike)
--: PictureToSave = { image = images.Image, format = PictureFormat, quality = Quality, about = films.About, exif = Optional(results.Content(String)), icc_profile = Optional(results.Content(String)) }
--: PictureSaver = { name = String, formats = List(PictureFormat), save = results.ReadOnly(Function({ PictureToSave, results.ResultCallback(results.WithDataLosses(results.Content(String))) }, { results.Operation })) }
--: NewFile = { begin_writing = Function({ files.ExpectedContentSize, results.ResultCallback(files.Writing) }, { results.Operation }) }

-- most_sounds, has_...: what a file of this format can have. picture_bits, sample_bits: for each color and each sample; exact is only as exact as that. 0: it has none, or no whole number of them
--: FilmFormat = { name = String, ending = String, has_picture = Boolean, has_opacity = Boolean, most_sounds = Number, has_subtitles = Boolean, has_chapters = Boolean, has_cover = Boolean, can_be_exact = Boolean, can_be_smaller = Boolean, picture_bits = Number, sample_bits = Number }
--: BitsPerSecond = { discriminator = "bits per second", pictures = Number, each_sound = Number }
--: FilmQuality = OneOf(Exact, AtMost, BitsPerSecond, Alike)
--: FilmToSave = { film = films.Film, to = NewFile, format = FilmFormat, quality = FilmQuality, pictures_per_second = Optional(Number), samples_per_second = Optional(Number), channels = Optional(Number) }
--: FilmSaver = { name = String, formats = List(FilmFormat), save = Function({ FilmToSave, results.ResultCallback(results.WithDataLosses(files.File)) }, { results.Operation }) }
--: FileToCut = { file = files.File, to = NewFile, from_seconds = Number, to_seconds = Number }
--: Cut = { file = files.File, from_seconds = Number, to_seconds = Number }
--: FilesToJoin = { files = List(files.File), to = NewFile }
--: FilmCutter = { name = String, formats = List(String), cut = Function({ FileToCut, results.ResultCallback(results.WithDataLosses(Cut)) }, { results.Operation }), join = Function({ FilesToJoin, results.ResultCallback(results.WithDataLosses(files.File)) }, { results.Operation }) }

-- For impls: what the format can't keep of an image. kept: names in `about`, and "EXIF" and "ICC profile" for these.
function M.losses_of(how, kept)
	--: is(how, PictureToSave)
	--: is(kept, Set(String))
	--: returns(List(results.DataLoss))
	local image = how.image
	local losses, count, values = {}, image.frame.width_px * image.frame.height_px, image.values
	--: is(losses, List(results.DataLoss))
	local is_clear, is_fine = false, false
	for i = 0, count - 1 do
		if values:get(i * 4 + 3) < 65535 then is_clear = true end
		for channel = 0, 3 do if values:get(i * 4 + channel) % 257 ~= 0 then is_fine = true end end
	end
	if is_clear and not how.format.has_opacity then losses[#losses + 1] = { lost_item_description = "what could be seen through it", reason = how.format.name .. " has no opacity. There's black behind it now" } end
	if is_fine and how.quality.discriminator == "exact" and how.format.bits < 16 then losses[#losses + 1] = { lost_item_description = "steps of its colors that are finer than " .. how.format.bits .. " bits", reason = how.format.name .. " has no more" } end
	if how.exif and not kept["EXIF"] then losses[#losses + 1] = { lost_item_description = "its EXIF", reason = "it can't be written into " .. how.format.name .. " here" } end
	if how.icc_profile and not kept["ICC profile"] then losses[#losses + 1] = { lost_item_description = "its ICC profile", reason = "it can't be written into " .. how.format.name .. " here. The colors are what they were, as numbers of sRGB" } end
	for name in pairs(how.about) do if not kept[name] then losses[#losses + 1] = { lost_item_description = name, reason = "it can't be written into " .. how.format.name } end end
	return losses
end

-- For impls: what the format can't keep of a film. Whether something could be seen through its pictures is only known once they're painted.
function M.losses_of_film(how)
	--: is(how, FilmToSave)
	--: returns(List(results.DataLoss))
	local losses, format, film = {}, how.format, how.film
	--: is(losses, List(results.DataLoss))
	local function lose(what, why)
		--: is(what, String); is(why, Optional(String))
		--: returns()
		losses[#losses + 1] = { lost_item_description = what, reason = why or format.name .. " can't have that" }
	end
	if film.picture and not format.has_picture then lose("the pictures") end
	if #film.sounds > format.most_sounds then lose(format.most_sounds == 0 and "the sound" or "all sounds but the first", format.most_sounds == 1 and format.name .. " has only one" or nil) end
	if #film.subtitles > 0 and not format.has_subtitles then lose("the subtitles") end
	if #film.chapters > 0 and not format.has_chapters then lose("the chapters") end
	if film.cover and not format.has_cover then lose("the cover") end
	return losses
end

-- For impls: why this can't be saved so, or nil.
function M.problem_of_film(how, formats)
	--: is(how, FilmToSave)
	--: is(formats, List(FilmFormat))
	--: returns(Optional(String))
	local film = how.film
	local problem, is_known, format, quality = films.problem_of(film), false, how.format, how.quality
	if problem then return problem end
	for _, one in ipairs(formats) do if one.name == format.name then is_known = true end end
	if not is_known then return "this saver doesn't write " .. format.name end
	if quality.discriminator == "exact" and not format.can_be_exact then return format.name .. " can't be exact" end
	if quality.discriminator == "bits per second" and not format.can_be_smaller then return format.name .. " is always exact" end
	if quality.discriminator == "alike" and not (film.picture and format.has_picture) then return "how alike two sounds are can't be measured here" end
	if film.picture and format.has_picture and not (how.pictures_per_second or film.pictures_per_second) then return "its frame rate is missing" end
	if not (film.picture and format.has_picture) and #film.sounds == 0 then return "there's nothing to save" end
	return nil
end

-- For impls: of what encode(percent) makes, for whole percents from 1 to 100, the one with the largest percent that has at most so many bytes, or with the smallest that is alike enough, by
-- halving. judge(content): how alike it is.
function M.search(quality, encode, judge, told)
	--: is(quality, OneOf(AtMost, Alike))
	--: is(encode, Function({ Number, results.ResultCallback(String) }, { results.Operation }))
	--: is(judge, Function({ String, results.ResultCallback(Number) }, { results.Operation }))
	--: is(told, results.ResultCallback(String))
	--: returns(results.Operation)
	local steps, low, high, best = results.create_operation_sequence(), 1, 100, nil
	--: is(best, Optional(String))
	local function go_on()
		--: returns()
		if steps.is_canceled() then return told({ discriminator = "stopped" }) end
		if low > high then
			return told(best and results.success(best) or results.failed(quality.discriminator == "at most" and "it can't be made as small as this" or "this format can't be as alike as this"))
		end
		local percent = math.floor((low + high) / 2)
		steps.set_current_operation(encode(percent, function(encoded)
			if encoded.discriminator ~= "done" then return told(encoded) end
			local content = encoded.value
			if quality.discriminator == "at most" then
				if #content <= quality.bytes then best, low = content, percent + 1 else high = percent - 1 end
				return go_on()
			end
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			local least = quality.similarity
			steps.set_current_operation(judge(content, function(judged)
				if judged.discriminator ~= "done" then return told(judged) end
				if judged.value >= least then best, high = content, percent - 1 else low = percent + 1 end
				go_on()
			end))
		end))
	end
	go_on()
	return steps.operation
end

return M
