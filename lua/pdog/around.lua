-- The layout around a thing. It presents the same actions as the marking menu and the command palette, independently of the thing and its Way. To add a toolbar, menu bar or tabs, add a function here and set its
-- name in shipped.around.
--
--   Layout(page, commands) -> the page with the layout around it. commands: the available actions, as for the command palette
local palettes = require("ui.palette")
local things = require("ui.things")

local M = {}

--: Layout = Function({ things.Page, Function({}, { List(palettes.Item) }) }, { things.Page })

function M.nothing(page, _) return page end
--: is(M.nothing, Layout)

M.all = { nothing = M.nothing } --: is(M.all, Map(String, Layout))

return M
