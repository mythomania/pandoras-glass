-- Plays a file's sound for everything.playing_here with the app's own decoder and sound output, as everything.ways.film does in a window.
--
--   sound_voices({ open, play, path_of, facts, first_volume, after }) -> playing_here.Voices
--     open, play: linux.system's open_film and play_film. path_of(at): everything.disk's; a file that isn't on a disk isn't played here
--     facts(at, told): told(film.facts' Facts), for the length where the decoder knows none
--     first_volume(), after(): the settings sound.default_volume_percent, from 0 to 1, and sound.after_playing
--     peaks: everything.sound_peaks' wave
--     display(), show(kind): the settings of what moves with the sound (everything.moving_levels' Display), and writes sound.visualization
local film_facts = require("film.facts")
local films = require("film.film")
local players = require("film.player")
local playing_here = require("everything.playing_here")
local moving_levels = require("everything.moving_levels")
local player_look = require("everything.player_look")
local toolbars = require("ui.toolbar")

--: Options = {
--:   open = Function({ films.From, films.Opened }, {}),
--:   play = Function({ films.Film, Optional(players.Wanted) }, { players.Player }),
--:   path_of = Function({ String }, { Optional(String) }),
--:   facts = Function({ String, Function({ Optional(film_facts.Facts) }, {}) }, {}),
--:   first_volume = Function({}, { Number }),
--:   after = Function({}, { String }),
--:   display = Function({}, { moving_levels.Display }),
--:   show = Function({ String }, {}),
--:   peaks = Function({ String, Number, Optional(Function({}, {})) }, { Optional(toolbars.Wave) }),
--: }

return function(o)
	--: is(o, Options)
	local own = { first_volume = o.first_volume, after = o.after, display = o.display, show = o.show, open = function(one, wanted, hear, told)
		local path = o.path_of(one.at)
		if not path then return told(nil, "not a file on this computer") end
		o.open({ path = path, bytes = nil }, function(film, why)
			if not film then return told(nil, why or "the file can't be read") end
			if not film.sounds[1] then
				film:close()
				return told(nil, "no audio track")
			end
			local player = o.play(film, { at = wanted.at, volume = wanted.volume, speed = wanted.speed, sound = 1, size = nil, text = nil, takes_planes = nil })
				local is_closed, read_length = false, nil --: is(read_length, Optional(Number))
			player.changed = hear
			o.peaks(path, 0, function()
				if not is_closed then hear() end
			end)
			if not film.length then
				o.facts(one.at, function(found)
					read_length = found and found.length_seconds
					if not is_closed then hear() end
				end)
			end
			local voice = { play = function() player:play() end, pause = function() player:pause() end, go = function(at, is_dragged) player:go(at, is_dragged) end, set_volume = function(volume) player:set_volume(volume) end,
				close = function()
					if is_closed then return end
					is_closed = true
					player:close()
					film:close()
				end, is_playing = function() return player.is_playing end, is_over = function() return player.is_over end, position = function()
					local _, at = player:now(0)
					return at
				end, length = function() return film.length or read_length or 0 end, problem = function() return player.problem end, look = player_look(player), about = function() return film.about end,
				peaks = function() return o.peaks(path, film.length or read_length or 0, nil) end } --: is(voice, playing_here.Voice)
			told(voice, "")
		end)
	end } --: is(own, playing_here.Voices)
	return own
end
