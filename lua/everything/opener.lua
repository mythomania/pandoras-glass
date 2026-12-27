-- How the program gets access to things: only to those that the user names.
--
--   Opener: each function takes what is needed to find something. They only read, so calling one again, also after a restart, returns the same thing
--     open_folder(where, told): path: absolute, or beginning with "~/" for the home folder. Fails if there is no folder
--     open_inside(inside, told): what a file contains, as a folder: an archive (docs/archives.md). path: of the file, as for open_folder. within: for an archive in an archive, the path of each
--       in the one before it, such as { "old/2019.tar" }. Fails if the file isn't an archive that can be read. The folder can't be changed
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: Where = { path = String }
--: Inside = { path = String, within = List(String) }
--: Opener = { open_folder = results.ReadOnly(Function({ Where, results.Told(folders.Folder) }, { results.Running })), open_inside = results.ReadOnly(Function({ Inside, results.Told(folders.Folder) }, { results.Running })) }

return M
