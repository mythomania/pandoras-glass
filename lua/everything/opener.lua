-- How the program gets access to things: only to those that the user names.
--
--   Opener: each function takes what is needed to find something. They only read, so calling one again, also after a restart, returns the same thing
--     open_folder(where, told): path: absolute, or beginning with "~/" for the home folder. Fails if there is no folder
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: Where = { path = String }
--: Opener = { open_folder = results.ReadOnly(Function({ Where, results.Told(folders.Folder) }, { results.Running })) }

return M
