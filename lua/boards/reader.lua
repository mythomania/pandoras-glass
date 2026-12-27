-- Makes a boards.board of what a file has, and writes it. Each kind of board has one.
--
--   Reader: read(content, pause) -> the File, or nil and why. pause: nil, or called often meanwhile, as in_pieces has it: 20,000 things take a second. new(): an empty one
--     write(content, board, pause) -> the File with exactly this board, or nil and why it can't be kept so. content: what the board was read from, before it was changed. What isn't understood in it stays where it is, byte by byte
local boards = require("boards.board")
local results = require("results")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Reader = { format = String, read = Function({ results.Content(String), Optional(Function({}, {})) }, { Optional(boards.File), Optional(String) }), write = Function({ results.Content(String), boards.Board, Optional(Function({}, {})) }, { Optional(boards.File), Optional(String) }), new = Function({}, { boards.File }) }

return M
