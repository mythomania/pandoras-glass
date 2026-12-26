-- A real web engine, in a process of its own, that draws a page of HTML into a place of ours. For pages that need more than lua/pages does itself.
--
--   Engine: open(source, hearing, told): the View, once there is something to be seen. name: for people, with its version
--   Source: html: the page. text_px: how large the person wants text that says nothing of it, CSS pixels
--     load: everything that the page asks for goes through this, and nothing else leaves the engine, whatever is in the page. nil: nothing is loaded.
--       What tells "failed" isn't there for the page. Pictures and styles that are in the page itself (data:) don't ask
--     runs_scripts: whether those in the page run. They ask through `load`, too
--   Hearing: what comes by itself
--     drew(Picture): it looks like this now. w, h: device pixels; pixels: premultiplied, 4 bytes each: blue, green, red, alpha
--     asked_for(address): something was wanted that wasn't loaded, or somebody pressed a link: is_link. The page stays where it is
--     changed(): what read() would tell is another now
--     ended(why): it's gone, by itself. Nothing comes after that
--   View: whoever has it closes it. Places are in logical pixels from its upper left corner
--     resize(Size). point(Pointed): the pointer. key(Pressed). type(text): what an input method made
--     find(wanted, told): how many there are; it goes to the next one after the last. "" ends it
--     copy(told): what is selected, "" if nothing. select_all()
--     read(told): what somebody who can't see it is told, as a tree. press(Spoken): as if they had pressed there. show(Spoken): it's scrolled there
--     place(): how far it is scrolled, 0 to 1. go(place)
--     close()
local results = require("results")

local M = {}

--: Loaded = { content = results.Content(String), media_type = String }
--: Load = Function({ String, results.Told(Loaded) }, { results.Running })
--: Size = { w = Number, h = Number, scale = Number, is_dark = Boolean }
--: Source = { html = results.Content(String), size = Size, text_px = Number, load = Optional(Load), runs_scripts = Boolean }
--: Picture = { w = Number, h = Number, pixels = String }
--: Wish = { address = String, is_link = Boolean }
--: Hearing = { drew = Function({ Picture }, {}), asked_for = Function({ Wish }, {}), changed = Function({}, {}), ended = Function({ String }, {}) }
-- does: "down", "up", "move", "wheel" or "leave". by_x, by_y: of a wheel, how far it scrolls. count: 2 for the second press of a double one
--: Pointed = { does = OneOf("down", "up", "move", "wheel", "leave"), x = Number, y = Number, button = OneOf("left", "middle", "right", "none"), count = Number, by_x = Number, by_y = Number, shift = Boolean, ctrl = Boolean, alt = Boolean }
-- key, text: as in ui.control's Key
--: Pressed = { key = String, text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean }
-- role: ARIA's names. x, y, w, h: nil if it isn't seen
--: Box = { x = Number, y = Number, w = Number, h = Number }
--: Spoken = { role = String, name = String, value = Optional(String), level = Optional(Number), is_focused = Boolean, box = Optional(Box), nodes = List(Spoken) }
--: View = { resize = Function({ Size }, {}), point = Function({ Pointed }, {}), key = Function({ Pressed }, {}), type = Function({ String }, {}), find = Function({ String, results.Told(Number) }, { results.Running }), copy = Function({ results.Told(String) }, { results.Running }), select_all = Function({}, {}), read = Function({ results.Told(Spoken) }, { results.Running }), press = Function({ Spoken }, {}), show = Function({ Spoken }, {}), place = Function({}, { Number }), go = Function({ Number }, {}), close = Function({}, {}) }
--: Engine = { name = String, open = Function({ Source, Hearing, results.Told(View) }, { results.Running }) }

return M
