-- Implements is_same_as and has_same_path for the files and folders of storages that only identify them by path, such as servers and
-- archives. Paths have no "/" at the end; a folder contains everything whose path begins with its own path and "/".
local files = require("files.file")
local folders = require("folders.folder")
local identities = require("files.path_identities")

local M = {}

--: PathLocation = { path = String, identity = String }
-- register_file, register_file_entry, register_folder, register_subfolder: Set is_same_as and has_same_path, as far as the object has them,
--   and return the object. never_same can be passed in these fields before.
-- find_folder_path, find_file_path: Return nil for objects that weren't registered here.
-- record_rename(from, to), record_removal(path), record_hard_link(path, other_path): Must be called after each such change
--   (files.path_identities). record_hard_link: path is a new hard link to the file at other_path.
--: PathLocations = { register_file = Function({ String, files.File }, { files.File }), register_file_entry = Function({ String, folders.FileEntry }, { folders.FileEntry }), register_folder = Function({ String, folders.Folder }, { folders.Folder }), register_subfolder = Function({ String, folders.Subfolder }, { folders.Subfolder }), find_folder_path = Function({ folders.Folder }, { Optional(String) }), find_file_path = Function({ files.File }, { Optional(String) }), record_rename = Function({ String, String }, {}), record_removal = Function({ String }, {}), record_hard_link = Function({ String, String }, {}) }

-- A placeholder for is_same_as and has_same_path until the object is registered.
function M.never_same()
	--: returns(Boolean)
	return false
end

function M.create_path_locations()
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
	end, register_file_entry = function(path, file_entry)
		file_entry.has_same_path = function(other_file_entry) return paths_by_file_entry[other_file_entry] == path end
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
	end, record_rename = path_identities.record_rename, record_removal = path_identities.record_removal, record_hard_link = path_identities.record_hard_link }
end

return M
