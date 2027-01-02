-- Makes a boards.board of what a file has, and writes it. Each kind of board has one.
--
--   Reader: read(content, pause) -> the File, or nil and why. pause: nil, or called often meanwhile, as create_step_function has it: 20,000 things take a second. new(): an empty one
--     write(content, board, pause) -> the File with exactly this board, or nil and why it can't be kept so. content: what the board was read from, before it was changed. What isn't understood in it stays where it is, byte by byte
--     change(content, edits, pause) -> the File with these edits made to the board in content, and those that don't fit; or nil, {} and why. The same as read, boards.change and write, but content is read once
local boards = require("boards.board")
local results = require("results")

local M = {}

--: BoardReaderDependencies = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), random_bytes = Function({ Number }, { String }) }
--: is_data_type(BoardReaderDependencies)
--: extends(BoardReaderDependencies, results.EventLoop)
local BoardCodec = {} --: is_interface(BoardCodec)
BoardCodec.format = {} --: is_interface_field(BoardCodec.format, String)
function BoardCodec.read(content, pause)
	--: is(content, results.Content(String)); is(pause, Optional(Function({}, {})))
	--: returns(Optional(boards.File), Optional(String))
end
function BoardCodec.write(content, board, pause)
	--: is(content, results.Content(String)); is(board, boards.Board); is(pause, Optional(Function({}, {})))
	--: returns(Optional(boards.File), Optional(String))
end
function BoardCodec.change(content, edits, pause)
	--: is(content, results.Content(String)); is(edits, List(boards.Edit)); is(pause, Optional(Function({}, {})))
	--: returns(Optional(boards.File), List(boards.Edit), Optional(String))
end
function BoardCodec.new()
	--: returns(boards.File)
end

M.BoardCodec = BoardCodec

return M
