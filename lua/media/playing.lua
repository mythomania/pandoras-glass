-- Playing films. What is heard is the clock, and the pictures follow it. docs/making.md
--
--   Player: stands at the beginning until play().
--     seconds, sounds, subtitles, chapters: of what it plays
--     look() -> what is there now: a Seen. It never waits. image: nil if there's none yet or none at all; a picture that isn't ready yet is missing, and the one before stays. lines: the
--       subtitles that are seen now. problem: why something is missing though the film has it. Whoever waits (sys.wait, a window's poll) wakes up when there's something else to see
--     play(): from the beginning if it was at the end. pause(): stands where what was heard ended
--     go_to(seconds): exactly there; nothing of before is seen or heard any more
--     drag_to(seconds): while somebody drags: what is there as soon as possible, so it can be a picture a little before it, and once nothing else is wanted for a moment, the right one. Nothing is
--       heard. The last one before stays until then. go_to(seconds) is how it ends, and then it plays on if it did before
--     step(count): so many pictures on, or back if it's below 0, and stands there: at_seconds is when this one begins. Not beyond the first and the last. nil: it has no pictures
--     set_speed(times): from 0.25 to 4; the pitch stays. set_volume(share): of the samples, from 0 to 1
--     choose_sound(number), choose_subtitles(number): of `sounds` and `subtitles`; nil: none. At first it's the first sound, and no subtitles
--     close(): nothing goes on after that
local films = require("media.films")
local images = require("media.images")

local M = {}

--: Choice = { language = Optional(String), title = Optional(String) }
--: Seen = { image = Optional(images.Image), lines = List(films.Line), at_seconds = Number, is_playing = Boolean, is_over = Boolean, problem = Optional(String) }
--: Player = { seconds = Number, sounds = List(Choice), subtitles = List(Choice), chapters = List(films.Chapter), look = Function({}, { Seen }), play = Function({}, {}), pause = Function({}, {}), go_to = Function({ Number }, {}), drag_to = Function({ Number }, {}), step = Optional(Function({ Number }, {})), set_speed = Function({ Number }, {}),
--:   set_volume = Function({ Number }, {}), choose_sound = Function({ Optional(Number) }, {}), choose_subtitles = Function({ Optional(Number) }, {}), close = Function({}, {}) }

M.SLOWEST, M.FASTEST = 0.25, 4

function M.choices(film)
	--: is(film, films.Film)
	local tracks, subtitles = {}, {}
	--: is(tracks, List(Choice))
	--: is(subtitles, List(Choice))
	for i, one in ipairs(film.sounds) do tracks[i] = { language = one.language, title = one.title } end
	for i, one in ipairs(film.subtitles) do subtitles[i] = { language = one.language, title = one.title } end
	return tracks, subtitles
end
--: is_function(M.choices, { films.Film }, { List(Choice), List(Choice) })

return M
