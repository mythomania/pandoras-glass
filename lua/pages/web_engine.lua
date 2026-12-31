-- A real web engine, in a process of its own, that draws a page of HTML into a place of ours. For pages that need more than lua/pages does
-- itself.
--
--   Engine: open(source, hearing, told): the View, once there is something to be seen. name: for people, with its version
--   Source: html: the page. text_px: how large the person wants text that says nothing of it, CSS pixels
--     load: everything that the page asks for goes through this, and nothing else leaves the engine, whatever is in the page. nil: nothing
--       is loaded. What tells "failed" isn't there for the page. Pictures and styles that are in the page itself (data:) don't ask
--     runs_scripts: whether those in the page run. They ask through `load`, too, but only for what GET gets, and have no cookies and no
--     storage
--   Hearing: what comes by itself
--     drew(Image): it looks like this now, in device pixels, as draw.raster has it. After a resize, one or two of the old size may still
--     come
--     asked_for(Wish): something was wanted that wasn't loaded, told once, or somebody pressed a link: is_link. address: as it is written
--       in the page, so it can be "../x.png", or whole if the page has a <base>. The page stays where it is. Links within the page aren't
--       told, it scrolls there. What `load` is asked for is written in the same way. Frames, objects, sound and video that aren't in the
--       page itself are never loaded, only told
--     changed(): what read() would tell may be another now, also only where it is
--     ended(why): it's gone, by itself. Nothing comes after that
--   View: whoever has it closes it. Places are in logical pixels from its upper left corner
--     resize(Size). point(Pointed): the pointer. key(Pressed). type(text): what an input method made
--     find(wanted, by, told): marks all that has it, and goes so many further or back, round the end; to the first that is seen if by is 0
--     or it wasn't looked for before. "" ends it
--     copy(told): what is selected, "" if nothing. select_all()
--     read(told): what somebody who can't see it is told, as a tree. press(Spoken): as if they had pressed there. show(Spoken): it's
--     scrolled there
--     place(): how far it is scrolled, 0 to 1. go(place). The engine draws no scroll bar of the page, as whoever shows it can
--     close()
local pixel_images = require("draw.pixel_image")
local results = require("results")

local M = {}

--: Loaded = { content = results.Content(String), media_type = String }
--: Load = Function({ String, results.ResultCallback(Loaded) }, { results.Operation })
--: Size = { w = Number, h = Number, scale = Number, is_dark = Boolean }
--: Source = { html = results.Content(String), size = Size, text_px = Number, load = Optional(Load), runs_scripts = Boolean }
--: Wish = { address = String, is_link = Boolean }
--: Hearing = { drew = Function({ pixel_images.PixelImage }, {}), asked_for = Function({ Wish }, {}), changed = Function({}, {}), ended = Function({ String }, {}) }
-- does: "down", "up", "move", "wheel" or "leave". by_x, by_y: of a wheel, how far it scrolls. count: 2 for the second press of a double one
--: Pointed = { does = OneOf("down", "up", "move", "wheel", "leave"), x = Number, y = Number, button = OneOf("left", "middle", "right", "none"), count = Number, by_x = Number, by_y = Number, shift = Boolean, ctrl = Boolean, alt = Boolean }
-- key, text: as in ui.control's Key
--: Pressed = { key = String, text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean }
-- role: ARIA's names. x, y, w, h: nil if it isn't seen
--: Box = { x = Number, y = Number, w = Number, h = Number }
--: Spoken = { role = String, name = String, value = Optional(String), level = Optional(Number), is_focused = Boolean, box = Optional(Box), nodes = List(Spoken) }
-- said: what is written around the one that it went to; at: which one that is, 0 if there is none.
--: Found = { count = Number, at = Number, said = String }
--: View = { resize = Function({ Size }, {}), point = Function({ Pointed }, {}), key = Function({ Pressed }, {}), type = Function({ String }, {}), find = Function({ String, Number, results.ResultCallback(Found) }, { results.Operation }), copy = Function({ results.ResultCallback(String) }, { results.Operation }), select_all = Function({}, {}), read = Function({ results.ResultCallback(Spoken) }, { results.Operation }), press = Function({ Spoken }, {}), show = Function({ Spoken }, {}), place = Function({}, { Number }), go = Function({ Number }, {}), close = Function({}, {}) }
--: Engine = { name = String, open = Function({ Source, Hearing, results.ResultCallback(View) }, { results.Operation }) }

return M
