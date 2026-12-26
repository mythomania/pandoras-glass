-- A Way of showing a thing: a text as its text, a picture as the picture. It knows one kind of thing, and neither what is around it, nor how anything that can be done is called by hand.
--
--   Way: id. shows: the type of what it's for (web.described); of a file at a place, that is the file
--     open(around, told): told(view), or told(nil) if it isn't one that it can show, such as a file that isn't a picture; then the next Way is asked
--     small(begins, read, side, told): how it looks in a list, no larger than side (device pixels): told(small), or told(nil). begins: the first BEGINS bytes. nil: it has no such look
--   View: page(): what there is to see. size(): how large that would like to be, in logical pixels. close(). out(): what it wants to have again, as around.saved, after a new start
--     actions(): what only this kind of thing can do, as it is now. ask: gets what an action needs where the thing itself is the place to say it, such as an area of a picture
--     parts(): what can be had with the hand
--     things: for one that has others in it: at(paths): which of them is there, and chosen(), choose(thing); over(paths or nil): something is held over it; renamed(from, to): one is called otherwise now
--     history: for one that remembers what was done in it by itself, as a text does
--     zoom(by): how large it's shown: more than 1 is larger; nil if what is in the page does that by itself
--     is_paper: it's something on a plain ground, which needs a line to be told from another behind it; a picture ends where it ends
--     looked(): somebody else has changed something: it looks again
--   Part: what can be grabbed, and at which side of the thing that is. What that means: `action`, with an argument called `param`. value(dx, dy): which one, once it was moved so far (logical
--     pixels). moved(dx, dy): it's on the way there; moved(nil): it was let go. Where it is shown and with what it's grabbed is up to whoever shows it
local described = require("web.described")
local elements = require("ui.elements")
local invoking = require("actions.invoking")
local json = require("web.json")
local keeping = require("ui.kept")
local paints = require("draw.paint")
local reaching = require("everything.reach")
local results = require("results")
local shown = require("ui.shown")
local thing = require("everything.thing")
local things = require("ui.things")

local M = {}

--: local Json = json.Json
-- Something that was done. text: such as "rename “sea”". back, forth: take it back and do it again; told(nil), or told(why) if it couldn't be done.
--: Change = { text = String, back = Function({ Function({ Optional(String) }, {}) }, {}), forth = Function({ Function({ Optional(String) }, {}) }, {}) }
--: Small = { picture = Optional(paints.Image), text = Optional(String) }
-- read: the content of the file, which is read once for all that want it. small: nil until it's there; who asked while being drawn is told. did(change): something was done, and can be taken
-- back. keep(): out() is something else now. sized(): size() is
--: Around = { thing = thing.Thing, part = thing.Thing, saved = Optional(Json), reach = reaching.Reach, types = described.Types, person = elements.Person, kept = keeping.Kept, now_ms = Function({}, { Number }), log = Function({ String }, {}), say = Function({ String }, {}), read = Function({ results.Told(String) }, {}), small = Function({ thing.Thing }, { Optional(Small) }), did = Function({ Change }, {}), keep = Function({}, {}), run = Function({ String, List(thing.Thing) }, {}) }
--: Part = { key = String, name = String, side = String, cursor = String, action = String, param = String, value = Function({ Number, Number }, { Json }), moved = Function({ Optional(Number), Number }, {}) }
--: Things = { at = Function({ List(String) }, { Optional(thing.Thing) }), chosen = Function({}, { List(thing.Thing) }), choose = Function({ thing.Thing }, {}), renamed = Function({ String, String }, {}), over = Function({ Optional(List(String)) }, {}) }
--: History = { can = Function({ Boolean }, { Boolean }), step = Function({ Boolean }, {}), text = String }
--: View = { page = Function({}, { things.Page }), size = Function({}, { Number, Number }), close = Function({}, {}), out = Function({}, { Optional(Json) }), large = Optional(Function({ String }, { Optional(shown.Large) })), pictures = Optional(Function({ String }, { Optional(paints.Image) })), actions = Function({}, { List(invoking.Action) }), ask = Optional(invoking.Ask), parts = Function({}, { List(Part) }), things = Optional(Things), history = Optional(History), zoom = Optional(Function({ Number }, {})), looked = Function({}, {}), is_paper = Optional(Boolean) }
--: Way = { id = String, shows = String, open = Function({ Around, Function({ Optional(View) }, {}) }, {}), small = Optional(Function({ String, Function({ results.Told(String) }, {}), Number, Function({ Optional(Small) }, {}) }, {})) }

-- So much is read of a file to find out what it is.
M.BEGINS = 4096

function M.nothing() end
function M.no_parts() return {} end
--: is_function(M.no_parts, {}, { List(Part) })

function M.no_actions() return {} end
--: is_function(M.no_actions, {}, { List(invoking.Action) })

return M
