-- Boards (boards.board) for who can't read their files itself, such as a web page.
--
--   BoardViews: read(what, told). file: which one. text: what to read instead of what is in the file, as it may not be saved yet. format: of boards.reader
--     change: the content of the file with these edits, and those that don't fit it (any more), as opening_boards has it
--     It tells the Board as boards.board_carried writes it. As text, so that a large one can be written in pieces, while others are answered
-- pdog.reading_boards has it.
local boards = require("boards.board")
local files = require("files.file")
local results = require("results")

--: What = { file = files.File, text = Optional(results.Content(String)), format = String }
--: ToChange = { file = files.File, format = String, edits = List(boards.Edit) }
--: Changed = { content = results.Content(String), unfit = List(boards.Edit) }
--: BoardViews = { change = results.ReadOnly(Function({ ToChange, results.ResultCallback(Changed) }, { results.Operation })), read = results.ReadOnly(Function({ What, results.ResultCallback(results.Content(String)) }, { results.Operation })) }

return {}
