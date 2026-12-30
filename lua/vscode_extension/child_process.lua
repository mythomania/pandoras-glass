-- The types of Node's module "node:child_process", under its names, and no code. web/browser.lua says how such calls are compiled; process.on.exit(hear) is process.on("exit", hear).
-- Only what is used is here: https://nodejs.org/api/child_process.html
local node = require("vscode_extension.node")

--: Failure = { message = String }
--: ReadableEvents = { data = Function({ Function({ node.Bytes }, {}) }, {}) }
--: Readable = { on = ReadableEvents }
--: WritableEvents = { error = Function({ Function({ Failure }, {}) }, {}) }
--: Writable = { on = WritableEvents, write = Function({ node.Bytes }, {}), ["end"] = Function({}, {}) }
-- error: it couldn't be started. close: it ended, and all that it wrote was read. Node also gives this the exit code, but as null after a signal, which only becomes nil in what a field or a call gives
--: ChildEvents = { error = Function({ Function({ Failure }, {}) }, {}), close = Function({ Function({}, {}) }, {}) }
-- exitCode: nil after a signal
--: Child = { stdin = Writable, stdout = Readable, stderr = Readable, on = ChildEvents, exitCode = Optional(Number) }
--: SpawnOptions = { cwd = String }
--: ChildProcess = { spawn = Function({ String, List(String), SpawnOptions }, { Child }) }
return {}
