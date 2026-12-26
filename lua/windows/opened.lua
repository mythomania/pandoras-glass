-- What windows.files has of a file that it opened, for what starts processes with it. Whoever has the file elsewhere can only read it.
local on_disk = require("files.on_disk")
local win = require("c.win")

-- Calls the given function with it, also if the file is only in memory. It's only there until that returns. Returns why it can't, or nil.
--: Lend = Function({ Function({ win.win_file }, {}) }, { Optional(String) })
local lends = weak_map() --: is(lends, Map(on_disk.File, Lend))
local M = {}

function M.note(file, lend)
	--: is(file, on_disk.File); is(lend, Lend)
	lends[file] = lend
end

-- nil if it wasn't opened here
function M.lend_of(file)
	--: is(file, on_disk.File)
	return lends[file]
end
--: is_function(M.lend_of, { on_disk.File }, { Optional(Lend) })

return M
