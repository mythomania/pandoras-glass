-- A Film (media.videos) as something that is there only now, such as a test picture: it's painted and mixed while its time goes by, whether anybody keeps up or not.
--
--   film_live({ tools, memory, painter, mixer }, film, { pictures_per_second, samples_per_second, channels }) -> a Live (media.live_media), or nil and why. It begins anew each time that somebody
--     follows it. What isn't painted in time is missed
local films = require("media.videos")
local live = require("media.live_media")
local memories = require("bind.memory")
local mixing = require("media.audio_mixing")
local painting = require("media.rendering")
local results = require("results")

local floor, min = math.floor, math.min

--: Options = { tools = results.EventLoop, memory = memories.Memory, painter = painting.Painter, mixer = mixing.Mixer }
--: Wanted = { pictures_per_second = Number, samples_per_second = Number, channels = Number }
-- How much sound comes at once (seconds).
local PIECE = 0.05

return function(options, film, wanted)
	--: is(options, Options)
	--: is(film, films.Film)
	--: is(wanted, Wanted)
	local tools, rate, channels, track = options.tools, wanted.samples_per_second, wanted.channels, film.sounds[1]
	local source, sound, shown = nil, track and track.sound, nil
	--: is(shown, Optional(live.LivePictures))
	if film.picture then source = painting.source({ tools = tools, memory = options.memory, painter = options.painter }, film.picture, 1, film.seconds) end
	if film.picture and not source then return nil, "its picture has no edges" end
	if source then shown = { width_px = source.width_px, height_px = source.height_px, pictures_per_second = wanted.pictures_per_second } end
	return { pictures = shown, sound = sound and { channels = channels, samples_per_second = rate } or nil, follow = function(on, told)
		--: is(on, live.On)
		--: is(told, results.ResultCallback(results.NoValue))
		local begun_ms, is_over, painting_now, mixing_now = tools.now_ms(), false, nil, nil
		--: is(painting_now, Optional(results.Operation))
		--: is(mixing_now, Optional(results.Operation))
		local left = (source and on.picture and 1 or 0) + (sound and on.sound and 1 or 0)
		local function tell(result)
			--: is(result, results.Result(results.NoValue))
			--: returns()
			if is_over then return end
			is_over = true
			if painting_now then painting_now.cancel() end
			if mixing_now then mixing_now.cancel() end
			told(result)
		end
		local function one_ended()
			--: returns()
			left = left - 1
			if left <= 0 then tell(results.success_without_value) end
		end
		local function now()
			--: returns(Number)
			return (tools.now_ms() - begun_ms) / 1000
		end

		local function paint(number)
			--: is(number, Number)
			--: returns()
			local hear = on.picture
			if is_over or not source or not hear then return end
			local at = number / wanted.pictures_per_second
			if at >= film.seconds - 1e-9 then return one_ended() end
			painting_now = source.read(at, function(result)
				if is_over then return end
				if result.discriminator ~= "done" then return tell(result) end
				hear({ image = result.value, at_seconds = at })
				local following = number + 1
				local due = floor(min(now(), film.seconds) * wanted.pictures_per_second)
				if due > following then
					on.missed({ what = "pictures", seconds = (due - following) / wanted.pictures_per_second })
					following = due
				end
				tools.schedule(function() paint(following) end, begun_ms + following / wanted.pictures_per_second * 1000)
			end)
		end
		-- A piece of sound is there once its time is over, as with a microphone.
		local function mix(first)
			--: is(first, Number)
			--: returns()
			local hear = on.sound
			if is_over or not sound or not hear then return end
			local count = min(floor(PIECE * rate + 0.5), floor(film.seconds * rate + 0.5) - first)
			if count <= 0 then return one_ended() end
			mixing_now = mixing.mix({ tools = tools, memory = options.memory, mixer = options.mixer }, { sound = sound, samples_per_second = rate, channels = channels, first = first, count = count }, function(result)
				if is_over then return end
				if result.discriminator ~= "done" then return tell(result) end
				tools.schedule(function()
					if is_over then return end
					hear({ samples = result.value, at_seconds = first / rate })
					mix(first + count)
				end, begun_ms + (first + count) / rate * 1000)
			end)
		end
		tools.schedule(function()
			if left == 0 then return tell(results.success_without_value) end
			paint(0)
			mix(0)
		end, tools.now_ms())
		return { cancel = function() tools.schedule(function() tell({ discriminator = "stopped" }) end, tools.now_ms()) end }
	end }, nil
end
