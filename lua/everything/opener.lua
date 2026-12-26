-- What opens more: how things of this computer and of others get into the program. A person names something, and only that is there from then on.
--
--   Opener: each function takes what is needed to find something, and tells it. They only read, so going the same way again leads to the same thing, also after a new start
--     open_folder(where, told): path: from "/" on, or "~/" for one's own folder. Fails if no folder is there
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: Where = { path = String }
--: Opener = { open_folder = results.ReadOnly(Function({ Where, results.Told(folders.Folder) }, { results.Running })) }

return M
