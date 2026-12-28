-- Starting programs that need a terminal: linux.terminal_programs does it.
--
--   start(command, size, on) -> a Program, or nil and why
--     command: words: the first is the program: an absolute path, or a name that is looked for in the PATH of the environment. directory: absolute. environment:
--       "NAME=value", all that it gets
--     size: cell_width, cell_height: in pixels, or 0
--     on.output(bytes): what it writes; on.ended(ending): once, after all of its output
--: Size = { columns = Number, rows = Number, cell_width = Number, cell_height = Number }
--: Command = { words = List(String), directory = String, environment = List(String) }
-- code: what it returned, or nil if something else ended it. signal: which one that was, on systems that have them
--: Ending = { code = Optional(Number), signal = Optional(Number) }
--: On = { output = Function({ String }, {}), ended = Function({ Ending }, {}) }
--: Started = { write = Method({ String }, { Boolean }), resize = Method({ Size }, {}), is_typing_shown = Method({}, { Boolean }), hang_up = Method({}, {}), end_now = Method({}, {}) }
--: Start = Function({ Command, Size, On }, { Optional(Started), Optional(String) })

return {}
