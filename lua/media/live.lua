-- What is there only now, such as a camera, a microphone, a screen or a stream. docs/making.md
--
--   Live: pictures, sound: what comes, or nil if it doesn't have that. Pictures are opaque or not, and all of one size
--     follow(on, told): from now on, calls on.picture(image, at_seconds) and on.sound(samples, at_seconds), of which one can be nil, with the seconds since its beginning, which is the same for
--       both. Samples come without gaps, but where on.missed(what, seconds) says so: "pictures" or "sound", because the program was too slow or the source had none. told: done once the
--       source has ended by itself; stopped
--   What came isn't changed any more, so it can be kept.
--
--   live.newest(tools, live, told) -> { source, running }: source: a PictureSource whose picture is always the newest, whatever time is asked for; until there is one, whoever reads waits. So a
--     "given" picture of it can be blurred and laid over others as all are. nil if there are no pictures
--   live.keep({ tools, memory }, live, { seconds, bytes }, told) -> a Running with finish(): the Film of what came until then; told gets it WithLosses. It's also done once there are so many seconds
--     or bytes. stop() throws it away. A picture has 8 bytes for each pixel, so this is for seconds, not for hours
local films = require("media.films")
local images = require("media.images")
local memories = require("bind.memory")
local mixing = require("media.mixing")
local pictures = require("media.pictures")
local results = require("results")
local sounds = require("media.sounds")

local floor, max, min = math.floor, math.max, math.min

local M = {}

--: LivePictures = { width_px = Number, height_px = Number, pictures_per_second = Optional(Number) }
--: LiveSound = { channels = Number, samples_per_second = Number }
--: Kind = OneOf("pictures", "sound")
--: On = { picture = Optional(Function({ images.Image, Number }, {})), sound = Optional(Function({ sounds.Samples, Number }, {})), missed = Function({ Kind, Number }, {}) }
--: Live = { pictures = Optional(LivePictures), sound = Optional(LiveSound), follow = Function({ On, results.Told(results.Nothing) }, { results.Running }) }
--: Newest = { source = pictures.PictureSource, running = results.Running }
--: Most = { seconds = Number, bytes = Number }
--: Options = { tools = results.Tools, memory = memories.Memory }
--: Keeping = { stop = Function({}, {}), follow_progress = Optional(Function({ Function({ results.Progress }, {}) }, {})), finish = Function({}, {}) }
--: ImageTold = results.Told(images.Image)
--: Seen = { at = Number, image = images.Image }
--: Heard = { first = Number, samples = sounds.Samples }

function M.newest(tools, live, told)
	--: is(tools, results.Tools)
	--: is(live, Live)
	--: is(told, results.Told(results.Nothing))
	local shown = live.pictures
	if not shown then return nil end
	local newest, ended, waiting = nil, nil, {}
	--: is(newest, Optional(images.Image))
	--: is(ended, Optional(results.Trouble))
	--: is(waiting, Map(Number, ImageTold))
	local count = 0
	local function tell_all(result)
		--: is(result, results.Result(images.Image))
		local all = waiting
		waiting = {}
		for _, one in pairs(all) do one(result) end
	end
	--: is_function(tell_all, { results.Result(images.Image) }, {})
	local running = live.follow({ picture = function(image)
		newest = image
		tell_all(results.done(image))
	end, sound = nil, missed = function() end }, function(result)
		local why = result
		if why.is == "done" then ended = results.failed("it ended before there was a picture") else ended = why end
		local trouble = ended
		if trouble then tell_all(trouble) end
		told(result)
	end)
	return { running = running, source = { width_px = shown.width_px, height_px = shown.height_px, seconds = nil, read = function(_, hear)
		local there, over = newest, ended
		if there then return results.later(tools, hear, results.done(there)) end
		if over then return results.later(tools, hear, over) end
		count = count + 1
		local own = count
		waiting[own] = hear
		return { stop = function()
			if not waiting[own] then return end
			waiting[own] = nil
			tools.wake(function() hear({ is = "stopped" }) end, tools.now_ms())
		end }
	end } }
end
--: is_function(M.newest, { results.Tools, Live, results.Told(results.Nothing) }, { Optional(Newest) })

function M.keep(options, live, most, told)
	--: is(options, Options)
	--: is(live, Live)
	--: is(most, Most)
	--: is(told, results.Told(results.WithLosses(films.Film)))
	local tools, memory = options.tools, options.memory
	local seen, heard, bytes, ends_at, losses, missed = {}, {}, 0, 0, {}, {}
	--: is(seen, List(Seen))
	--: is(heard, List(Heard))
	--: is(losses, List(results.Loss))
	--: is(missed, Map(String, Number))
	local steps, is_over = results.steps_with_progress(), false
	local shown, sounding = live.pictures, live.sound

	local function finish()
		if is_over then return end
		is_over = true
		steps.running.stop()
		for what, seconds in pairs(missed) do losses[#losses + 1] = { what = ("%.2f s of %s"):format(seconds, what), why = "they didn't come in time" } end
		if #seen == 0 and #heard == 0 then return told(results.failed("nothing came")) end
		local film = { seconds = ends_at, picture = nil, pictures_per_second = shown and shown.pictures_per_second, sounds = {}, subtitles = {}, chapters = {}, about = {}, cover = nil } --: is(film, films.Film)
		local first = seen[1]
		if shown and first then
			film.picture = { is = "given", source = { width_px = shown.width_px, height_px = shown.height_px, seconds = ends_at, read = function(at, hear)
				-- The last one that was there by then.
				local low, high, found = 1, #seen, first
				while low <= high do
					local middle = floor((low + high) / 2)
					local one = seen[middle]
					if one and one.at <= at + 1e-6 then found, low = one, middle + 1 else high = middle - 1 end
				end
				return results.later(tools, hear, results.done(found.image))
			end } }
		end
		if sounding and #heard > 0 then
			local rate, channels = sounding.samples_per_second, sounding.channels
			local sound = { is = "given", source = { channels = channels, samples_per_second = rate, seconds = ends_at, read = function(from, count, hear)
				local out = mixing.new(memory, rate, channels, count)
				for _, one in ipairs(heard) do
					local begin, last = max(from, one.first), min(from + count, one.first + one.samples.count)
					if last > begin then out.values:copy((begin - from) * channels, one.samples.values, (begin - one.first) * channels, (last - begin) * channels) end
				end
				return results.later(tools, hear, results.done(out))
			end } } --: is(sound, sounds.Sound)
			film.sounds[1] = { sound = sound, language = nil, title = nil }
		end
		told(results.with_losses(film, losses))
	end
	--: is_function(finish, {}, {})

	local function took(size, until_seconds)
		--: is(size, Number)
		--: is(until_seconds, Number)
		bytes, ends_at = bytes + size, max(ends_at, until_seconds)
		steps.tell_progress({ done = min(ends_at, most.seconds), total = most.seconds, unit = "seconds" })
		if ends_at >= most.seconds or bytes >= most.bytes then
			if ends_at < most.seconds then losses[#losses + 1] = { what = ("what came after %.2f s"):format(ends_at), why = "there's no more room for it" } end
			-- Not while the source is in the middle of calling.
			ends_at = min(ends_at, most.seconds)
			tools.wake(finish, tools.now_ms())
		end
	end
	--: is_function(took, { Number, Number }, {})
	local on = { picture = nil, sound = nil, missed = function(what, seconds) missed[what] = (missed[what] or 0) + seconds end } --: is(on, On)
	if shown then
		on.picture = function(image, at)
			if is_over or at >= most.seconds or bytes >= most.bytes then return end
			seen[#seen + 1] = { at = at, image = image }
			took(image.frame.width_px * image.frame.height_px * 8, at + (shown.pictures_per_second and 1 / shown.pictures_per_second or 0))
		end
	end
	if sounding then
		on.sound = function(samples, at)
			if is_over or at >= most.seconds or bytes >= most.bytes then return end
			heard[#heard + 1] = { first = floor(at * samples.samples_per_second + 0.5), samples = samples }
			took(samples.count * samples.channels * 4, at + samples.count / samples.samples_per_second)
		end
	end
	steps.now(live.follow(on, function(result)
		if is_over then return end
		if result.is == "done" then return finish() end
		if result.is == "stopped" or #seen == 0 and #heard == 0 then
			is_over = true
			return told(result)
		end
		losses[#losses + 1] = { what = ("what came after %.2f s"):format(ends_at), why = results.why(result) }
		finish()
	end))
	return { stop = steps.running.stop, follow_progress = steps.running.follow_progress, finish = function() tools.wake(finish, tools.now_ms()) end }
end
--: is_function(M.keep, { Options, Live, Most, results.Told(results.WithLosses(films.Film)) }, { Keeping })

return M
