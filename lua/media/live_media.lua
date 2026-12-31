-- What is there only now, such as a camera, a microphone, a screen or a stream. docs/making.md
--
--   Live: pictures, sound: what comes, or nil if it doesn't have that. Pictures are opaque or not, and all of one size
--     follow(on, told): from now on, calls on.picture and on.sound, of which one can be nil, with the seconds since its beginning, which is the same for both. Samples come without gaps, but
--       where on.missed says so, because the program was too slow or the source had none. told: done once the source has ended by itself; stopped
--   What came isn't changed any more, so it can be kept.
--
--   live.newest(tools, live, told) -> { source, running }: source: a PictureSource whose picture is always the newest, whatever time is asked for; until there is one, whoever reads waits. So a
--     "given" picture of it can be blurred and laid over others as all are. nil if there are no pictures
--   live.keep({ tools, memory }, live, { seconds, bytes }, told): for a few seconds, as all of it stays in memory; media.recording writes files, for hours. -> a Running with finish(): the Film of what came until then; told gets it WithLosses. It's also done once there are so many seconds
--     or bytes. stop() throws it away. A picture has 8 bytes for each pixel, so this is for seconds, not for hours
local films = require("media.videos")
local images = require("media.pixel_buffer")
local memories = require("bind.memory")
local mixing = require("media.audio_mixing")
local pictures = require("media.images")
local results = require("results")
local sounds = require("media.sounds")

local floor, max, min = math.floor, math.max, math.min

local M = {}

--: LivePictures = { width_px = Number, height_px = Number, pictures_per_second = Optional(Number) }
--: LiveSound = { channels = Number, samples_per_second = Number }
--: Kind = OneOf("pictures", "sound")
--: PictureNow = { image = images.Image, at_seconds = Number }
--: SoundNow = { samples = sounds.Samples, at_seconds = Number }
--: Missed = { what = Kind, seconds = Number }
--: On = { picture = Optional(Function({ PictureNow }, {})), sound = Optional(Function({ SoundNow }, {})), missed = Function({ Missed }, {}) }
--: Live = { pictures = Optional(LivePictures), sound = Optional(LiveSound), follow = Function({ On, results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: local Newest = { source = pictures.PictureSource, running = results.Operation }
--: local Most = { seconds = Number, bytes = Number }
--: local Options = { tools = results.EventLoop, memory = memories.Memory }
--: local Keeping = { stop = Function({}, {}), subscribe_to_progress = Optional(Function({ Function({ results.Progress }, {}) }, {})), finish = Function({}, {}) }
--: local Seen = { at = Number, image = images.Image }
--: local Heard = { first = Number, samples = sounds.Samples }

function M.newest(tools, live, told)
	--: is(tools, results.EventLoop)
	--: is(live, Live)
	--: is(told, results.ResultCallback(results.NoValue))
	--: returns(Optional(Newest))
	local shown = live.pictures
	if not shown then return nil end
	local newest, ended, waiting = nil, nil, {}
	--: is(newest, Optional(images.Image))
	--: is(ended, Optional(results.ErrorResult))
	--: is(waiting, Map(Number, results.ResultCallback(images.Image)))
	local count = 0
	local function tell_all(result)
		--: is(result, results.Result(images.Image))
		--: returns()
		local all = waiting
		waiting = {}
		for _, one in pairs(all) do one(result) end
	end
	local running = live.follow({ picture = function(now)
		local image = now.image
		newest = image
		tell_all(results.success(image))
	end, sound = nil, missed = function() end }, function(result)
		local why = result
		if why.discriminator == "done" then ended = results.failed("it ended before there was a picture") else ended = why end
		local trouble = ended
		if trouble then tell_all(trouble) end
		told(result)
	end)
	return { running = running, source = { width_px = shown.width_px, height_px = shown.height_px, seconds = nil, read = function(_, hear)
		local there, over = newest, ended
		if there then return results.deliver_later(tools, hear, results.success(there)) end
		if over then return results.deliver_later(tools, hear, over) end
		count = count + 1
		local own = count
		waiting[own] = hear
		return { cancel = function()
			if not waiting[own] then return end
			waiting[own] = nil
			tools.schedule(function() hear({ discriminator = "stopped" }) end, tools.now_ms())
		end }
	end } }
end

function M.record_to_memory(options, live, most, told)
	--: is(options, Options)
	--: is(live, Live)
	--: is(most, Most)
	--: is(told, results.ResultCallback(results.WithDataLosses(films.Film)))
	--: returns(Keeping)
	local tools, memory = options.tools, options.memory
	local seen, heard, bytes, ends_at, losses, missed = {}, {}, 0, 0, {}, {}
	--: is(seen, List(Seen))
	--: is(heard, List(Heard))
	--: is(losses, List(results.DataLoss))
	--: is(missed, Map(String, Number))
	local steps, is_over = results.create_operation_sequence_with_progress(), false
	local shown, sounding = live.pictures, live.sound

	local function finish()
		--: returns()
		if is_over then return end
		is_over = true
		steps.operation.cancel()
		for what, seconds in pairs(missed) do losses[#losses + 1] = { lost_item_description = ("%.2f s of %s"):format(seconds, what), reason = "they didn't come in time" } end
		if #seen == 0 and #heard == 0 then return told(results.failed("nothing came")) end
		local film = { seconds = ends_at, picture = nil, pictures_per_second = shown and shown.pictures_per_second, sounds = {}, subtitles = {}, chapters = {}, about = {}, cover = nil } --: is(film, films.Film)
		local first = seen[1]
		if shown and first then
			film.picture = { discriminator = "given", source = { width_px = shown.width_px, height_px = shown.height_px, seconds = ends_at, read = function(at, hear)
				-- The last one that was there by then.
				local low, high, found = 1, #seen, first
				while low <= high do
					local middle = floor((low + high) / 2)
					local one = seen[middle]
					if one and one.at <= at + 1e-6 then found, low = one, middle + 1 else high = middle - 1 end
				end
				return results.deliver_later(tools, hear, results.success(found.image))
			end } }
		end
		if sounding and #heard > 0 then
			local rate, channels = sounding.samples_per_second, sounding.channels
			local sound = { discriminator = "given", source = { channels = channels, samples_per_second = rate, seconds = ends_at, read = function(stretch, hear)
				local from, count = stretch.first, stretch.count
				local out = mixing.new(memory, rate, channels, count)
				for _, one in ipairs(heard) do
					local begin, last = max(from, one.first), min(from + count, one.first + one.samples.count)
					if last > begin then out.values:copy((begin - from) * channels, one.samples.values, (begin - one.first) * channels, (last - begin) * channels) end
				end
				return results.deliver_later(tools, hear, results.success(out))
			end } } --: is(sound, sounds.Sound)
			film.sounds[1] = { sound = sound, language = nil, title = nil }
		end
		told(results.success_with_data_losses(film, losses))
	end

	local function took(size, until_seconds)
		--: is(size, Number)
		--: is(until_seconds, Number)
		--: returns()
		bytes, ends_at = bytes + size, max(ends_at, until_seconds)
		steps.report_progress({ completed_count = min(ends_at, most.seconds), total_count = most.seconds, unit = "seconds" })
		if ends_at >= most.seconds or bytes >= most.bytes then
			if ends_at < most.seconds then losses[#losses + 1] = { lost_item_description = ("what came after %.2f s"):format(ends_at), reason = "there's no more room for it" } end
			-- Not while the source is in the middle of calling.
			ends_at = min(ends_at, most.seconds)
			tools.schedule(finish, tools.now_ms())
		end
	end
	local on = { picture = nil, sound = nil, missed = function(one) missed[one.what] = (missed[one.what] or 0) + one.seconds end } --: is(on, On)
	if shown then
		on.picture = function(now)
			local image, at = now.image, now.at_seconds
			if is_over or at >= most.seconds or bytes >= most.bytes then return end
			seen[#seen + 1] = { at = at, image = image }
			took(image.frame.width_px * image.frame.height_px * 8, at + (shown.pictures_per_second and 1 / shown.pictures_per_second or 0))
		end
	end
	if sounding then
		on.sound = function(now)
			local samples, at = now.samples, now.at_seconds
			if is_over or at >= most.seconds or bytes >= most.bytes then return end
			heard[#heard + 1] = { first = floor(at * samples.samples_per_second + 0.5), samples = samples }
			took(samples.count * samples.channels * 4, at + samples.count / samples.samples_per_second)
		end
	end
	steps.set_current_operation(live.follow(on, function(result)
		if is_over then return end
		if result.discriminator == "done" then return finish() end
		if result.discriminator == "stopped" or #seen == 0 and #heard == 0 then
			is_over = true
			return told(result)
		end
		losses[#losses + 1] = { lost_item_description = ("what came after %.2f s"):format(ends_at), reason = results.error_message_from_result(result) }
		finish()
	end))
	return { stop = steps.operation.cancel, subscribe_to_progress = steps.operation.subscribe_to_progress, finish = function() tools.schedule(finish, tools.now_ms()) end }
end

return M
