-- What everything that can be shown by itself is for whoever shows it, in a window, a page or beside others. The views don't know which it is, nor
-- where what they show is kept: they are handed what they show, and functions for what they can do to it.
local elements = require("ui.elements")
local keeping = require("ui.kept")
local paints = require("draw.paint")
local shown = require("ui.shown")
local things = require("ui.things")

-- What every view gets of who shows it. log: told what went wrong.
--: Around = { person = elements.Person, kept = keeping.Kept, now_ms = Function({}, { Number }), log = Function({ String }, {}) }
-- page(): what there is to see, as ui.shown and ui.page take it. size(): how large it would like to be, in logical pixels. items(): what can be done to it,
-- beside what can be done to everything. close(): nobody shows it any more. over(is_over): something that it takes is held over it.
--: View = { page = Function({}, { things.Page }), size = Function({}, { Number, Number }), items = Function({}, { List(things.Item) }), close = Function({}, {}), over = Function({ Boolean }, {}),
--:     large = Optional(Function({ String }, { Optional(shown.Large) })), pictures = Optional(Function({ String }, { Optional(paints.Image) })) }

local M = {}

function M.nothing() end

return M
