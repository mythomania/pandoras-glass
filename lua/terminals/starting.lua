-- Starting programs that need a terminal: linux.terminal_programs does it.
--
--   start(command, size, on) -> a Program, or nil and why
--     command: words: the first is the program: an absolute path, or a name that is looked for in the PATH of the environment. directory: absolute. environment:
--       "NAME=value", all that it gets
--     size: cell_width, cell_height: in pixels, or 0
--     on.output(bytes): what it writes; on.ended(ending): once, after all of its output
--: Size = { columns = Number, rows = Number, cell_width = Number, cell_height = Number }
--: Command = { program_and_arguments = List(String), directory = String, environment = List(String) }
-- code: what it returned, or nil if something else ended it. signal: which one that was, on systems that have them
--: ExitStatus = { code = Optional(Number), signal = Optional(Number) }
--: TerminalProcessListener = { output = Function({ String }, {}), on_exit = Function({ ExitStatus }, {}) }
--: is_data_type(TerminalProcessListener)
--: TerminalProcess = { write = Method({ String }, { Boolean }), resize = Method({ Size }, {}), is_typing_shown = Method({}, { Boolean }), hang_up = Method({}, {}), end_now = Method({}, {}) }
--: StartTerminalProcess = Function({ Command, Size, TerminalProcessListener }, { Optional(TerminalProcess), Optional(String) })

return {}
