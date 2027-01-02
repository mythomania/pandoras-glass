-- Boards (boards.board) for who can't read their files itself, such as a web page.
--
--   BoardViews: read(what, told). file: which one. text: what to read instead of what is in the file, as it may not be saved yet. format: of boards.reader
--     change: the content of the file with these edits, and those that don't fit it (any more), as opening_boards has it
--     It tells the Board as boards.board_codec writes it. As text, so that a large one can be written in pieces, while others are answered
-- pdog.reading_boards has it.
local boards = require("boards.board")
local files = require("files.file")
local results = require("results")

--: What = { file = files.File, text = Optional(results.Content(String)), format = String }
--: ToChange = { file = files.File, format = String, edits = List(boards.Edit) }
--: Changed = { content = results.Content(String), unfit = List(boards.Edit) }
local BoardViews = {} --: is_interface(BoardViews)
function BoardViews.change(board_change_request, on_board_views_change_result)
	--: is(board_change_request, ToChange)
	--: is(on_board_views_change_result, results.ResultCallback(Changed))
	--: returns(results.Operation)
end
function BoardViews.read(board_read_request, on_board_views_read_result)
	--: is(board_read_request, What)
	--: is(on_board_views_read_result, results.ResultCallback(results.Content(String)))
	--: returns(results.Operation)
end

local board_views_interface_function_effects = {
	[BoardViews.change] = { changes_nothing_observable = true },
	[BoardViews.read] = { changes_nothing_observable = true },
}
--: is(board_views_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { BoardViews = BoardViews, board_views_interface_function_effects = board_views_interface_function_effects }
