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
local Opener = {} --: is_interface(Opener)
function Opener.open_folder(opened_folder_location, on_opener_open_folder_result)
	--: is(opened_folder_location, Where)
	--: is(on_opener_open_folder_result, results.ResultCallback(folders.Folder))
	--: returns(results.Operation)
end
function Opener.open_inside(opened_container_location, on_opener_open_inside_result)
	--: is(opened_container_location, Inside)
	--: is(on_opener_open_inside_result, results.ResultCallback(folders.Folder))
	--: returns(results.Operation)
end
function Opener.open_place(opened_place, on_opener_open_place_result)
	--: is(opened_place, Place)
	--: is(on_opener_open_place_result, results.ResultCallback(folders.Folder))
	--: returns(results.Operation)
end

M.Opener = Opener
M.resource_opener_interface_function_effects = {
	[Opener.open_folder] = { changes_nothing_observable = true },
	[Opener.open_inside] = { changes_nothing_observable = true },
	[Opener.open_place] = { changes_nothing_observable = true },
}
--: is(M.resource_opener_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
