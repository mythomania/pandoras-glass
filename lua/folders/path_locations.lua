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

--: PathLocation = { path = String, identity = String }
--: PathLocations = { register_file = Function({ String, files.File }, { files.File }), register_placed_file = Function({ String, folders.FileEntry }, { folders.FileEntry }), register_folder = Function({ String, folders.Folder }, { folders.Folder }), register_subfolder = Function({ String, folders.Subfolder }, { folders.Subfolder }), find_folder_path = Function({ folders.Folder }, { Optional(String) }), find_file_path = Function({ files.File }, { Optional(String) }), record_rename = Function({ String, String }, {}), record_removal = Function({ String }, {}), record_hard_link = Function({ String, String }, {}) }

function M.never_same() return false end

function M.new()
	--: returns(PathLocations)
	local path_identities = identities.new()
	local locations_by_file = weak_map() --: is(locations_by_file, Map(files.File, PathLocation))
	local paths_by_file_entry = weak_map() --: is(paths_by_file_entry, Map(folders.FileEntry, String))
	local locations_by_folder = weak_map() --: is(locations_by_folder, Map(folders.Folder, PathLocation))
	return { register_file = function(path, file)
		local location = { path = path, identity = path_identities.get_identity(path) } --: is(location, PathLocation)
		file.is_same_as = function(other_file)
			local other_location = locations_by_file[other_file]
			return other_location ~= nil and other_location.identity == location.identity
		end
		locations_by_file[file] = location
		return file
	end, register_placed_file = function(path, file_entry)
		file_entry.has_same_path = function(other_placed_file) return paths_by_file_entry[other_placed_file] == path end
		paths_by_file_entry[file_entry] = path
		return file_entry
	end, register_folder = function(path, folder)
		locations_by_folder[folder] = { path = path, identity = path_identities.get_identity(path) }
		return folder
	end, register_subfolder = function(path, subfolder)
		local location = { path = path, identity = path_identities.get_identity(path) } --: is(location, PathLocation)
		subfolder.is_same_as = function(other_subfolder)
			local other_location = locations_by_folder[other_subfolder]
			return other_location ~= nil and other_location.identity == location.identity
		end
		subfolder.has_same_path = function(other_subfolder)
			local other_location = locations_by_folder[other_subfolder]
			return other_location ~= nil and other_location.path == path
		end
		locations_by_folder[subfolder] = location
		return subfolder
	end, find_folder_path = function(folder)
		local location = locations_by_folder[folder]
		return location and location.path
	end, find_file_path = function(file)
		local location = locations_by_file[file]
		return location and location.path
	end, record_rename = path_identities.renamed, record_removal = path_identities.removed, record_hard_link = path_identities.record_hard_link }
end

return M
