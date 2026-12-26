-- How a file with data in it is written, whichever language that is: what is in it is read from its text, and what is done with that becomes an edit of the text. All that isn't meant stays byte by byte.
-- A value is its source, never a Number: 1.0, 1e3 and 12345678901234567890 are what is written there.
--
-- Places are in bytes from 0, up to and without `to`.
--   Language: read(text) -> Doc. pieces(text, needs_names) -> what was pasted, as New, or nil and why not. copied(text, entries) -> what `pieces` reads again. source_of(typed, kind) -> what is written for something that a person has typed as that kind ("" for any), and what it is then; or nil and why not. typed_of(entry) -> what they see and
--     type instead of its source, and whether that is a source, as no line of text could say it; then also the text that it means, if it has several lines. glimpse(text, entry) -> how a list or record looks in one line, or how that begins
--   Doc: inside(at, key) -> what is in the list or record whose value begins there; WHOLE: of the file itself. around(byte) -> the entries that this byte is in, from the outside in
--     mistakes() -> all that can't be read as it should, in the order of the text
--   These give an Edit, or nil and why not. An Edit says what it does only if the text, read again, has just what was meant:
--     set(entry, source), rename(entry, name), move(entry, by) with by 1 or -1
--     remove(entries), also of several lists and records
--     add(at, key, after, new): into what begins at `at` and is called `key`, behind that many entries
local edits = require("text.edit")

local M = {}

-- For Doc.inside: the file.
M.WHOLE = -1

-- kind: "record", "list", "text", "number", "yes or no", "nothing", "comment", or "mistake" if nothing can be read there.
-- key: what tells it from all others in the file: the names and numbers on the way to it, as in JSON Pointer (RFC 6901), and more where a name is there twice.
-- from, to: with its name. first, last: with the comments that belong to it, and what parts it from the next. count: how many are in it. index: which one it is of those beside it, 0 for a comment.
-- above, behind: comments. why: what is wrong with it. note: what one should know of it, though nothing is wrong.
--: Entry = { key = String, kind = String, name = Optional(String), name_from = Number, name_to = Number, value_from = Number, value_to = Number, from = Number, to = Number, first = Number, last = Number, index = Number, count = Number, comma = Optional(Number), has_above = Boolean, behind = Optional(String), why = Optional(String), note = Optional(String) }
-- items: entries and the comments that have lines of their own. ends: where it's closed, or the end of the text.
--: Inside = { at = Number, key = String, kind = String, items = List(Entry), entries = List(Entry), ends = Number, is_closed = Boolean }
-- key: of the entry that it was about, as it is then, or nil if there is none. after: where that is. lost: how many comments go with it.
--: Edit = { parts = List(edits.Part), key = Optional(String), after = Number, lost = Number }
--: New = { name = Optional(String), source = String }
--: Mistake = { at = Number, why = String }
--: Doc = { text = String, inside = Function({ Number, String }, { Inside }), around = Function({ Number }, { List(Entry) }), mistakes = Function({}, { List(Mistake) }), set = Function({ Entry, String }, { Optional(Edit), Optional(String) }), rename = Function({ Entry, String }, { Optional(Edit), Optional(String) }), move = Function({ Entry, Number }, { Optional(Edit), Optional(String) }), remove = Function({ List(Entry) }, { Optional(Edit), Optional(String) }), add = Function({ Number, String, Number, List(New) }, { Optional(Edit), Optional(String) }) }
--: Language = { read = Function({ String }, { Doc }), source_of = Function({ String, String }, { Optional(String), Optional(String) }), typed_of = Function({ String, Entry }, { String, Boolean, Optional(String) }), glimpse = Function({ String, Entry }, { String }), copied = Function({ String, List(Entry) }, { String }), pieces = Function({ String, Boolean }, { Optional(List(New)), Optional(String) }) }

return M
