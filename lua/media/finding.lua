-- Finding something out about pictures and sounds. What comes out isn't media, but numbers, times and places. docs/making.md
--
--   SoundFinder: of a SoundSource (media.sounds); mixing.source makes one of any Sound
--     most_off_seconds, most_off_decibels: how far it can be from what is meant
--     find_silence({ source, quieter_than, at_least_seconds }, told): the longest pieces in which no sample of any channel is more than quieter_than, which last at_least_seconds, in their order
--     measure_loudness(source, told): as ITU-R BS.1770-5 says, for 1 or 2 channels at 48000 Hz; others fail. Its Running has progress
--       integrated_lufs: of the whole, without what is quiet; nil if all is quieter than -70 LUFS or it's shorter than 0.4 s. largest: the largest sample, from 0 on
--   PictureFinder: of Images (media.images)
--     most_off: how far a similarity can be from what is meant
--     find_inside({ image, color, tolerance }, told): the Frame of what is inside of the border: the smallest that has all pixels which aren't as `color`, or nil if there's none. Two colors are the same if
--       no number of them, times its opacity, and no opacity is more than `tolerance` apart. color: nil: that of the upper left pixel
--     measure_similarity({ one, other }, told): how alike two of the same size look, which images.difference doesn't tell: 1 if they're the same. Others fail. For each of red, green and blue
--       in numbers of sRGB times opacity, and for the opacity: the mean over all pixels of the index of Wang and others, "Image Quality Assessment: From Error Visibility to Structural
--       Similarity", 2004, with a Gaussian of 1.5 px within 5 px each way; beyond the edges the color goes on. The least of the four counts, so other colors aren't alike either
--   SceneFinder: of a PictureSource (media.pictures)
--     find_scene_changes({ source, least, pictures_per_second }, told): when another scene begins: where a picture differs from the one before by more than `least`, and by that much more or less than that one did from
--       its own, so that a film in which much moves isn't cut everywhere. A difference is the mean one of all pixels' brightness, as above, from 0 to 1. 0.1 finds most cuts. pictures_per_second: how
--       often it looks. A small picture is enough. Its Running has progress
local images = require("media.images")
local pictures = require("media.pictures")
local results = require("results")
local sounds = require("media.sounds")

local M = {}

--: Silence = { from_seconds = Number, seconds = Number }
--: SilenceSearch = { source = sounds.SoundSource, quieter_than = Number, at_least_seconds = Number }
--: Loudness = { integrated_lufs = Optional(Number), largest = Number }
--: SoundFinder = { name = String, most_off_seconds = Number, most_off_decibels = Number, find_silence = results.ReadOnly(Function({ SilenceSearch, results.Told(List(Silence)) }, { results.Running })), measure_loudness = results.ReadOnly(Function({ sounds.SoundSource, results.Told(Loudness) }, { results.Running })) }
--: BorderSearch = { image = images.Image, color = Optional(images.Color), tolerance = Number }
--: Inside = { frame = Optional(images.Frame) }
--: Pair = { one = images.Image, other = images.Image }
--: PictureFinder = { name = String, most_off = Number, find_inside = results.ReadOnly(Function({ BorderSearch, results.Told(Inside) }, { results.Running })), measure_similarity = results.ReadOnly(Function({ Pair, results.Told(Number) }, { results.Running })) }
--: SceneChange = { at_seconds = Number, difference = Number }
--: SceneSearch = { source = pictures.PictureSource, least = Number, pictures_per_second = Number }
--: SceneFinder = { name = String, most_off = Number, find_scene_changes = results.ReadOnly(Function({ SceneSearch, results.Told(List(SceneChange)) }, { results.Running })) }

M.LOUDNESS_RATE = 48000

-- Reads a source from its beginning to its end, a few seconds at a time, and tells how far it is. For finders.
function M.read_all(source, seconds_at_once, take, told)
	--: is(source, sounds.SoundSource)
	--: is(seconds_at_once, Number)
	--: is(take, Function({ sounds.Samples, Number }, {}))
	--: is(told, results.Told(results.Nothing))
	local steps, at = results.steps_with_progress(), 0
	local seconds, rate = source.seconds or 0, source.samples_per_second
	local total = math.floor(seconds * rate + 0.5)
	local function go_on()
		if steps.is_stopped() then return told({ is = "stopped" }) end
		local count = math.min(total - at, math.max(1, math.floor(seconds_at_once * rate)))
		steps.now(source.read({ first = at, count = count }, function(result)
			if result.is ~= "done" then return told(result) end
			take(result.value, at)
			at = at + count
			steps.tell_progress({ done = at / rate, total = seconds, unit = "seconds" })
			if at >= total then return told(results.nothing) end
			go_on()
		end))
	end
	--: is_function(go_on, {}, {})
	go_on()
	return steps.running
end
--: is_function(M.read_all, { sounds.SoundSource, Number, Function({ sounds.Samples, Number }, {}), results.Told(results.Nothing) }, { results.Running })

-- Why the loudness of this can't be measured, or nil. For finders.
function M.problem_of_loudness(source)
	--: is(source, sounds.SoundSource)
	if source.samples_per_second ~= M.LOUDNESS_RATE then return "loudness is defined for 48000 samples a second: mix it to that first" end
	if source.channels > 2 then return "for more than 2 channels nobody says here where each is heard: mix it to 2 first" end
	if not source.seconds then return "nobody says how long it is" end
	return nil
end
--: is_function(M.problem_of_loudness, { sounds.SoundSource }, { Optional(String) })

return M
