-- A Film (media.films) as something that is there only now, such as a test picture: it's painted and mixed while its time goes by, whether anybody keeps up or not.
--
--   film_live({ tools, memory, painter, mixer }, film, { pictures_per_second, samples_per_second, channels }) -> a Live (media.live), or nil and why. It begins anew each time that somebody
--     follows it. What isn't painted in time is missed
local films = require("media.films")
local live = require("media.live")
local memories = require("bind.memory")
local mixing = require("media.mixing")
local painting = require("media.painting")
local results = require("results")

local floor, min = math.floor, math.min

--: Options = { tools = results.Tools, memory = memories.Memory, painter = painting.Painter, mixer = mixing.Mixer }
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
		--: is(told, results.Told(results.Nothing))
		local begun_ms, is_over, painting_now, mixing_now = tools.now_ms(), false, nil, nil
		--: is(painting_now, Optional(results.Running))
		--: is(mixing_now, Optional(results.Running))
		local left = (source and on.picture and 1 or 0) + (sound and on.sound and 1 or 0)
		local function tell(result)
			--: is(result, results.Result(results.Nothing))
			if is_over then return end
			is_over = true
			if painting_now then painting_now.stop() end
			if mixing_now then mixing_now.stop() end
			told(result)
		end
		--: is_function(tell, { results.Result(results.Nothing) }, {})
		local function one_ended()
			left = left - 1
			if left <= 0 then tell(results.nothing) end
		end
		--: is_function(one_ended, {}, {})
		local function now() return (tools.now_ms() - begun_ms) / 1000 end
		--: is_function(now, {}, { Number })

		local function paint(number)
			--: is(number, Number)
			local hear = on.picture
			if is_over or not source or not hear then return end
			local at = number / wanted.pictures_per_second
			if at >= film.seconds - 1e-9 then return one_ended() end
			painting_now = source.read(at, function(result)
				if is_over then return end
				if result.is ~= "done" then return tell(result) end
				hear({ image = result.value, at_seconds = at })
				local following = number + 1
				local due = floor(min(now(), film.seconds) * wanted.pictures_per_second)
				if due > following then
					on.missed({ what = "pictures", seconds = (due - following) / wanted.pictures_per_second })
					following = due
				end
				tools.wake(function() paint(following) end, begun_ms + following / wanted.pictures_per_second * 1000)
			end)
		end
		--: is_function(paint, { Number }, {})
		-- A piece of sound is there once its time is over, as with a microphone.
		local function mix(first)
			--: is(first, Number)
			local hear = on.sound
			if is_over or not sound or not hear then return end
			local count = min(floor(PIECE * rate + 0.5), floor(film.seconds * rate + 0.5) - first)
			if count <= 0 then return one_ended() end
			mixing_now = mixing.mix({ tools = tools, memory = options.memory, mixer = options.mixer }, { sound = sound, samples_per_second = rate, channels = channels, first = first, count = count }, function(result)
				if is_over then return end
				if result.is ~= "done" then return tell(result) end
				tools.wake(function()
					if is_over then return end
					hear({ samples = result.value, at_seconds = first / rate })
					mix(first + count)
				end, begun_ms + (first + count) / rate * 1000)
			end)
		end
		--: is_function(mix, { Number }, {})
		tools.wake(function()
			if left == 0 then return tell(results.nothing) end
			paint(0)
			mix(0)
		end, tools.now_ms())
		return { stop = function() tools.wake(function() tell({ is = "stopped" }) end, tools.now_ms()) end }
	end }, nil
end
