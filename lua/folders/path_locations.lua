-- Identity of places and files, for folders whose server or archive only has paths.
--
--   places.new() -> Places. path: without "/" at the end; a folder contains everything whose path begins with its own and "/"
--     file(path, file), placed(path, placed), folder(path, folder), subfolder(path, subfolder): return the object with is_same_as and is_same_place set. The functions passed in these
--       fields are never called
--     path_of(folder), path_of_file(file): nil if they aren't from this Places
--     renamed(from, to), removed(path), joined(path, other): must be called after each change (files.path_identities)
local files = require("files.file")
local folders = require("folders.folder")
local identities = require("files.path_identities")

local M = {}

--: Place = { path = String, identity = String }
--: Places = { file = Function({ String, files.File }, { files.File }), register_placed_file = Function({ String, folders.PlacedFile }, { folders.PlacedFile }), folder = Function({ String, folders.Folder }, { folders.Folder }), subfolder = Function({ String, folders.Subfolder }, { folders.Subfolder }), find_folder_path = Function({ folders.Folder }, { Optional(String) }), path_of_file = Function({ files.File }, { Optional(String) }), renamed = Function({ String, String }, {}), removed = Function({ String }, {}), record_hard_link = Function({ String, String }, {}) }

function M.never() return false end

function M.new()
	--: returns(Places)
	local of = identities.new()
	local known_files = weak_map() --: is(known_files, Map(files.File, Place))
	local known_placed = weak_map() --: is(known_placed, Map(folders.PlacedFile, String))
	local known_folders = weak_map() --: is(known_folders, Map(folders.Folder, Place))
	return { file = function(path, file)
		local place = { path = path, identity = of.get_identity(path) } --: is(place, Place)
		file.is_same_as = function(other)
			local known = known_files[other]
			return known ~= nil and known.identity == place.identity
		end
		known_files[file] = place
		return file
	end, register_placed_file = function(path, placed)
		placed.is_same_place = function(other) return known_placed[other] == path end
		known_placed[placed] = path
		return placed
	end, folder = function(path, folder)
		known_folders[folder] = { path = path, identity = of.get_identity(path) }
		return folder
	end, subfolder = function(path, subfolder)
		local place = { path = path, identity = of.get_identity(path) } --: is(place, Place)
		subfolder.is_same_as = function(other)
			local known = known_folders[other]
			return known ~= nil and known.identity == place.identity
		end
		subfolder.is_same_place = function(other)
			local known = known_folders[other]
			return known ~= nil and known.path == path
		end
		known_folders[subfolder] = place
		return subfolder
	end, find_folder_path = function(folder)
		local known = known_folders[folder]
		return known and known.path
	end, path_of_file = function(file)
		local known = known_files[file]
		return known and known.path
	end, renamed = of.renamed, removed = of.removed, record_hard_link = of.record_hard_link }
end

return M
