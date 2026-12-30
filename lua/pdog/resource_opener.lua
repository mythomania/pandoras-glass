-- How the program gets access to things: only to those that the user names.
--
--   Opener: each function takes what is needed to find something. They only read, so calling one again, also after a restart, returns the same thing
--     open_folder(where, told): path: absolute, or beginning with "~/" for the home folder. Fails if there is no folder
--     open_inside(inside, told): what a file contains, as a folder: an archive (docs/archives.md). path: of the file, as for open_folder. within: for an archive in an archive, the path of each
--       in the one before it, such as { "old/2019.tar" }. Fails if the file isn't an archive that can be read. The folder can't be changed
--     open_place(place, told): a folder on another machine. address: as folders.remote_address writes it. Fails if the machine can't be reached, doesn't let the person in, or has no such folder. It can ask the person, for a password for example
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: Where = { path = String }
--: Inside = { path = String, within = List(String) }
--: Place = { address = String }
--: Opener = { open_folder = results.ReadOnly(Function({ Where, results.ResultCallback(folders.Folder) }, { results.Operation })), open_inside = results.ReadOnly(Function({ Inside, results.ResultCallback(folders.Folder) }, { results.Operation })), open_place = results.ReadOnly(Function({ Place, results.ResultCallback(folders.Folder) }, { results.Operation })) }

return M
