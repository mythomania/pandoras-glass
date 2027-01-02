-- Interface for playing videos and sounds. The sound is the clock that the images follow. docs/making.md
local videos = require("media.videos")
local pixel_buffer = require("media.pixel_buffer")

local M = {}

--: TrackDescription = { language = Optional(String), title = Optional(String) }
-- image: nil if there is none yet or if the video has no image. While the next one isn't ready, it is the previous one.
-- subtitle_lines: those that are visible now.
-- error_message: why something is missing, or nil.
--: PlaybackSnapshot = { image = Optional(pixel_buffer.RgbaImage), subtitle_lines = List(videos.SubtitleLine), position_seconds = Number, is_playing = Boolean, has_ended = Boolean, error_message = Optional(String) }
-- A new player is paused at the beginning, with the first sound track and without subtitles.
-- get_snapshot(): returns the current state without waiting. The event loop wakes up when there is something new.
-- play(): starts from the beginning if the video has ended.
-- seek_to(position_seconds): stops showing and playing what was before, and shows this exact position.
-- scrub_to(position_seconds): for dragging a slider. Shows an image near the position as soon as possible, and the exact one when no other
-- position follows. The previous image stays until then. Pauses the sound. seek_to() ends scrubbing, and playback continues if it did
-- before.
-- step_frames(frame_count): moves by this many frames, backward if negative, and pauses. Stops at the first and the last one. nil if the
-- video has no image.
-- set_speed(speed): from MIN_SPEED to MAX_SPEED. The pitch stays the same.
-- set_volume(volume): a gain from 0 to 1.
-- select_sound_track(track_number), select_subtitle_track(track_number): from 1, nil for none.
-- close(): stops everything.
local CompositionPlayer = {} --: is_interface(CompositionPlayer)
CompositionPlayer.duration_seconds = {} --: is_interface_field(CompositionPlayer.duration_seconds, Number)
CompositionPlayer.sound_tracks = {} --: is_interface_field(CompositionPlayer.sound_tracks, List(TrackDescription))
CompositionPlayer.subtitle_tracks = {} --: is_interface_field(CompositionPlayer.subtitle_tracks, List(TrackDescription))
CompositionPlayer.chapters = {} --: is_interface_field(CompositionPlayer.chapters, List(videos.VideoChapter))
function CompositionPlayer.get_snapshot()
	--: returns(PlaybackSnapshot)
end
function CompositionPlayer.play()
	--: returns()
end
function CompositionPlayer.pause()
	--: returns()
end
function CompositionPlayer.seek_to(playback_position_seconds)
	--: is(playback_position_seconds, Number)
	--: returns()
end
function CompositionPlayer.scrub_to(playback_position_seconds)
	--: is(playback_position_seconds, Number)
	--: returns()
end
CompositionPlayer.step_frames = {} --: is_interface_field(CompositionPlayer.step_frames, Optional(Function({ Number }, {})))
function CompositionPlayer.set_speed(playback_speed)
	--: is(playback_speed, Number)
	--: returns()
end
function CompositionPlayer.set_volume(playback_volume)
	--: is(playback_volume, Number)
	--: returns()
end
function CompositionPlayer.select_sound_track(sound_track_index)
	--: is(sound_track_index, Optional(Number))
	--: returns()
end
function CompositionPlayer.select_subtitle_track(subtitle_track_index)
	--: is(subtitle_track_index, Optional(Number))
	--: returns()
end
function CompositionPlayer.close()
	--: returns()
end

M.MIN_SPEED, M.MAX_SPEED = 0.25, 4

-- Returns the sound tracks and the subtitle tracks.
function M.describe_tracks(film)
	--: is(film, videos.VideoComposition)
	--: returns(List(TrackDescription), List(TrackDescription))
	local tracks, subtitles = {}, {}
	--: is(tracks, List(TrackDescription))
	--: is(subtitles, List(TrackDescription))
	for i, sound_track in ipairs(film.sound_tracks) do tracks[i] = { language = sound_track.language, title = sound_track.title } end
	for i, subtitle_track in ipairs(film.subtitle_tracks) do subtitles[i] = { language = subtitle_track.language, title = subtitle_track.title } end
	return tracks, subtitles
end

M.CompositionPlayer = CompositionPlayer

return M
