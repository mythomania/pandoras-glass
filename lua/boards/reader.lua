-- Makes a boards.board of what a file has. Each kind of board has one.
--
--   Reader: read(content) -> the Board, or nil and why. new(): an empty one
local boards = require("boards.board")
local results = require("results")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Reader = { format = String, read = Function({ results.Content(String) }, { Optional(boards.Board), Optional(String) }), new = Function({}, { boards.Board }) }

return M
