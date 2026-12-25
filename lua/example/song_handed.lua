-- What the songs hand out, to a window of this program as to a page on another device: plain functions, of the three kinds
-- that docs/javascript.md, "The line", has. example.song_handing makes them; page/build makes a page's from the type Handed.
--
-- `place` is who does something, or where: a word for each device, and one for all windows of the program. Each has a
-- history of its own, so undo takes back what was done there and nowhere else. `text` is what is searched for, "" for
-- nothing: a song is in the list if its title contains it. Songs are in the order of their titles, numbered from 1.
--
-- Reading:
--   songs.count(text); songs.part(text, n): the songs from (n - 1) * PART + 1 to n * PART, fewer at the end
--   songs.where(text, id) -> index, there: if it isn't there, the index of the one that took its place
--   songs.get(id)
--   songs.says(place): what undo would take back and redo do again
--   kept.saved(place, window): what was open there. saved: ui.kept's
-- Asking:
--   songs.step, between, all, next, among: ui.asking's, with the text and the function that hears the answer. If one of the keys is
--     gone, the song that took its place counts
--   songs.took(place, text): which songs the last undo or redo there changed, and what it was, or nothing if it changed none.
--     index, there: of the first of them; gone: it's no song any more. left: how many it left as they are, as somebody else has changed them since
-- Changing: the last argument hears how it ended
--   songs.delete(place, text, ids): those of ids that are in the list
--   kept.save(place, window, form, saved): it is told nobody, so that only the newest has to get there
local keeping = require("ui.kept")

local M = {}

-- So many songs come at once.
M.PART = 100

--: Song = { id = String, title = String, artist = String, seconds = Number }
--: Waiting = { is = "waiting" }
--: Count = OneOf(Number, { is = "waiting" })
--: Part = OneOf({ is = "here", songs = List(Song) }, { is = "waiting" })
--: Where = OneOf({ is = "here", index = Number, there = Boolean }, { is = "waiting" })
--: Got = OneOf({ is = "here", song = Song }, { is = "gone" }, { is = "waiting" })
--: Says = OneOf({ is = "here", back = Optional(String), forth = Optional(String) }, { is = "waiting" })
--: Found = { id = String, index = Number }
--: Took = { says = String, ids = List(String), index = Number, there = Boolean, gone = Boolean, left = Number }
--: Ended = OneOf({ is = "done" }, { is = "refused", why = String }, { is = "unknown" })
--: End = Function({ Ended }, {})
--: Songs = { count = Function({ String }, { Count }), part = Function({ String, Number }, { Part }), where = Function({ String, String }, { Where }), get = Function({ String }, { Got }), says = Function({ String }, { Says }), step = Function({ String, Optional(String), Number, Function({ Optional(Found) }, {}) }, {}), between = Function({ String, String, String, Function({ List(String) }, {}) }, {}), all = Function({ String, Function({ List(String) }, {}) }, {}), next = Function({ String, String, Optional(String), Boolean, Function({ Optional(Found) }, {}) }, {}), among = Function({ String, List(String), Function({ List(String) }, {}) }, {}), took = Function({ String, String, Function({ Optional(Took) }, {}) }, {}), rename = Function({ String, String, String, Function({ Ended }, {}) }, {}), delete = Function({ String, String, List(String), Function({ Ended }, {}) }, {}), undo = Function({ String, Boolean, Function({ Ended }, {}) }, {}) }

--: Saved = OneOf({ is = "here", form = String, open = Optional(keeping.Saved) }, { is = "waiting" })
--: Kept = { saved = Function({ String, String }, { Saved }), save = Function({ String, String, String, keeping.Saved }, {}) }
--: Handed = { songs = Songs, kept = Kept }

return M
