-- What the songs hand out, to a window of this program as to a page on another device: plain functions, of the three kinds
-- that docs/javascript.md, "The line", has. example.song_handing makes them; page/build makes a page's from the type Handed.
--
-- They belong to one place: a device, or all windows of the program. Each place is handed its own, and nothing here can say
-- another. It has a history of its own, so undo takes back what was done there and nowhere else. `text` is what is searched for, "" for
-- nothing: a song is in the list if its title contains it. Songs are in the order of their titles, numbered from 1.
--
-- Reading:
--   songs.count(text); songs.part(text, n): the songs from (n - 1) * PART + 1 to n * PART, fewer at the end
--   songs.where(text, id) -> index, there: if it isn't there, the index of the one that took its place
--   songs.get(id)
--   songs.says(): what undo would take back and redo do again
--   songs.which(name, text, n) -> out: those of that part, by their number in it, that aren't in the set of this name
--   songs.storing() -> why: what the person has to know about how changes are stored right now, if there is something. done: how far a large
--     one is, from 0 to 1, which is under way; until it's done, everything stays as it was. mine: it was made at this place
--   kept.saved(window): what was open in it. saved: ui.kept's
-- Asking:
--   songs.step, between, all, next, among: ui.asking's, with the text and the function that hears the answer. If one of the keys is
--     gone, the song that took its place counts. all: more than AMOUNTS.many are a set (ui.choice): what is in the list now, and nothing that comes later
--   songs.took(text): which songs the last undo or redo there changed, and what it was, or nothing if it changed none; if one is under way, that one.
--     first: one of them, if there are any. index, there: of that; gone: it's no song any more. left: what it left as it is, and why, for the person
-- Changing: the last argument hears how it ended
--   songs.delete(text, some): what of that is in the list
--   kept.save(window, form, saved): it is told nobody, so that only the newest has to get there
local choices = require("ui.choice")
local keeping = require("ui.kept")

local M = {}

-- So many songs come at once.
M.PART = 100
-- Up to so many are named one by one. A test makes it small.
M.AMOUNTS = { many = 1000 }

--: Song = { id = String, title = String, artist = String, seconds = Number }
--: Waiting = { is = "waiting" }
--: Count = OneOf(Number, { is = "waiting" })
--: Part = OneOf({ is = "here", songs = List(Song) }, { is = "waiting" })
--: Where = OneOf({ is = "here", index = Number, there = Boolean }, { is = "waiting" })
--: Got = OneOf({ is = "here", song = Song }, { is = "gone" }, { is = "waiting" })
--: Says = OneOf({ is = "here", back = Optional(String), forth = Optional(String) }, { is = "waiting" })
--: Which = OneOf({ is = "here", out = List(Number) }, { is = "waiting" })
--: Storing = OneOf({ is = "here", why = Optional(String), done = Optional(Number), mine = Boolean }, { is = "waiting" })
--: Found = { id = String, index = Number }
--: Took = { says = String, some = choices.Some, first = Optional(String), index = Number, there = Boolean, gone = Boolean, left = Optional(String) }
--: Ended = OneOf({ is = "done" }, { is = "refused", why = String }, { is = "unknown" })
--: End = Function({ Ended }, {})
--: Songs = { count = Function({ String }, { Count }), part = Function({ String, Number }, { Part }), where = Function({ String, String }, { Where }), get = Function({ String }, { Got }), says = Function({}, { Says }), which = Function({ String, String, Number }, { Which }), storing = Function({}, { Storing }), step = Function({ String, Optional(String), Number, Function({ Optional(Found) }, {}) }, {}), between = Function({ String, String, String, Function({ List(String) }, {}) }, {}), all = Function({ String, Function({ choices.Some }, {}) }, {}), next = Function({ String, String, Optional(String), Boolean, Function({ Optional(Found) }, {}) }, {}), among = Function({ String, List(String), Function({ List(String) }, {}) }, {}), took = Function({ String, Function({ Optional(Took) }, {}) }, {}), rename = Function({ String, String, Function({ Ended }, {}) }, {}), delete = Function({ String, choices.Some, Function({ Ended }, {}) }, {}), undo = Function({ Boolean, Function({ Ended }, {}) }, {}) }

--: Saved = OneOf({ is = "here", form = String, open = Optional(keeping.Saved) }, { is = "waiting" })
--: Kept = { saved = Function({ String }, { Saved }), save = Function({ String, String, keeping.Saved }, {}) }
--: Handed = { songs = Songs, kept = Kept }

return M
