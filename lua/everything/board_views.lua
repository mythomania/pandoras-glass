-- Boards (boards.board) for who can't read their files itself, such as a web page.
--
--   BoardViews: read(what, told). file: which one. text: what to read instead of what is in the file, as it may not be saved yet. format: of boards.reader
--     It tells the Board as boards.board_carried writes it. As text, so that a large one can be written in pieces, while others are answered
-- everything.reading_boards has it.
local files = require("files.file")
local results = require("results")

--: What = { file = files.File, text = Optional(results.Content(String)), format = String }
--: BoardViews = { read = results.ReadOnly(Function({ What, results.Told(results.Content(String)) }, { results.Running })) }

return {}
