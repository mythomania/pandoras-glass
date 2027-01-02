-- Plays a file's sound for pdog.inline_playback with the app's own decoder and sound output, as pdog.viewers.video does in a window.
--
--   sound_voices({ open, play, path_of, facts, first_volume, after }) -> playing_here.Voices
--     open, play: linux.system's open_film and play_film. path_of(at): pdog.disk's; a file that isn't on a disk isn't played here
--     facts(at, told): told(video.container_metadata' Facts), for the length where the decoder knows none
--     first_volume(), after(): the settings sound.default_volume_percent, from 0 to 1, and sound.after_playing
--     peaks: pdog.sound_peaks' wave
--     display(), show(kind): the settings of what moves with the sound (pdog.audio_level_animation' Display), and writes sound.visualization
local film_facts = require("video.container_metadata")
local films = require("video.video_reader")
local media_source = require("video.media_source")
local players = require("video.video_player")
local playing_here = require("pdog.inline_playback")
local moving_levels = require("pdog.audio_level_animation")
local player_look = require("pdog.player_spectrum")
local toolbars = require("ui.toolbar")

--: Options = {
--:   open = Function({ media_source.MediaSource, films.VideoOpenedCallback }, {}),
--:   play = Function({ films.OpenVideo, Optional(players.PlayerOptions) }, { players.Player }),
--:   path_of = Function({ String }, { Optional(String) }),
--:   facts = Function({ String, Function({ Optional(film_facts.ContainerMetadata) }, {}) }, {}),
--:   first_volume = Function({}, { Number }),
--:   after = Function({}, { String }),
--:   display = Function({}, { moving_levels.Display }),
--:   show = Function({ String }, {}),
--:   peaks = Function({ String, Number, Optional(Function({}, {})) }, { Optional(toolbars.Waveform) }),
--: }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local own = { first_volume = o.first_volume, get_end_action = o.after, display = o.display, set_visualization_type = o.show, open = function(one, wanted, hear, told)
		local path = o.path_of(one.address)
		if not path then return told(nil, "not a file on this computer") end
		o.open({ path = path, bytes = nil }, function(film, why)
			if not film then return told(nil, why or "the file can't be read") end
			if not film.sound_tracks[1] then
				film:close()
				return told(nil, "no audio track")
			end
			local player = o.play(film, { start_seconds = wanted.start_seconds, volume = wanted.volume, speed = wanted.speed, sound_track_number = 1, frame_size = nil, subtitle_track_number = nil, can_accept_planes = nil })
				local is_closed, read_length = false, nil --: is(read_length, Optional(Number))
			player.on_display_changed = hear
			o.peaks(path, 0, function()
				if not is_closed then hear() end
			end)
			if not film.duration_seconds then
				o.facts(one.address, function(found)
					read_length = found and found.duration_seconds
					if not is_closed then hear() end
				end)
			end
			local voice = { play = function() player:play() end, pause = function() player:pause() end, seek = function(at, is_dragged) if is_dragged then player:scrub_to(at) else player:seek(at) end end, set_volume = function(volume) player:set_volume(volume) end,
				close = function()
					if is_closed then return end
					is_closed = true
					player:close()
					film:close()
				end, is_playing = function() return player.is_playing end, has_playback_ended = function() return player.has_playback_ended end, get_position_seconds = function()
					local _, at = player:get_current_frame(0)
					return at
				end, length = function() return film.duration_seconds or read_length or 0 end, problem = function() return player.error_message end, read_audio_analysis = player_look(player), about = function() return film.metadata_tags end,
				peaks = function() return o.peaks(path, film.duration_seconds or read_length or 0, nil) end } --: is(voice, playing_here.Voice)
			told(voice, "")
		end)
	end } --: is(own, playing_here.Voices)
	return own
end
