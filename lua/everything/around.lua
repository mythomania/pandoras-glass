-- What a window shows around a thing: a presentation of the same actions as the marking menu and the palette, which the thing, its Way and the actions know nothing of. Another one, with a
-- toolbar, a menu bar, tabs or a way back, is one more function here, and its name in shipped.around.
--
--   Layout(page, commands) -> the page with what is around it. commands: what can be done with the thing now, as the palette has it
local palettes = require("ui.palette")
local things = require("ui.things")

local M = {}

--: Layout = Function({ things.Page, Function({}, { List(palettes.Item) }) }, { things.Page })

function M.nothing(page, _) return page end
--: is(M.nothing, Layout)

M.all = { nothing = M.nothing } --: is(M.all, Map(String, Layout))

return M
