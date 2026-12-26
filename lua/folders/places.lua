-- Identity of places and files, for folders whose server or archive only has paths.
--
--   places.new() -> Places. path: without "/" at the end; a folder contains everything whose path begins with its own and "/"
--     file(path, file), placed(path, placed), folder(path, folder), subfolder(path, subfolder): return the object with is_same_as and is_same_place set. The functions passed in these
--       fields are never called
--     path_of(folder), path_of_file(file): nil if they aren't from this Places
--     renamed(from, to), removed(path), joined(path, other): must be called after each change (files.identities)
local files = require("files.file")
local folders = require("folders.folder")
local identities = require("files.identities")

local M = {}

--: Place = { path = String, identity = String }
--: Places = { file = Function({ String, files.File }, { files.File }), placed = Function({ String, folders.PlacedFile }, { folders.PlacedFile }), folder = Function({ String, folders.Folder }, { folders.Folder }), subfolder = Function({ String, folders.Subfolder }, { folders.Subfolder }), path_of = Function({ folders.Folder }, { Optional(String) }), path_of_file = Function({ files.File }, { Optional(String) }), renamed = Function({ String, String }, {}), removed = Function({ String }, {}), joined = Function({ String, String }, {}) }

function M.never() return false end

function M.new()
	local of = identities.new()
	local known_files = weak_map() --: is(known_files, Map(files.File, Place))
	local known_placed = weak_map() --: is(known_placed, Map(folders.PlacedFile, String))
	local known_folders = weak_map() --: is(known_folders, Map(folders.Folder, Place))
	return { file = function(path, file)
		local place = { path = path, identity = of.of(path) } --: is(place, Place)
		file.is_same_as = function(other)
			local known = known_files[other]
			return known ~= nil and known.identity == place.identity
		end
		known_files[file] = place
		return file
	end, placed = function(path, placed)
		placed.is_same_place = function(other) return known_placed[other] == path end
		known_placed[placed] = path
		return placed
	end, folder = function(path, folder)
		known_folders[folder] = { path = path, identity = of.of(path) }
		return folder
	end, subfolder = function(path, subfolder)
		local place = { path = path, identity = of.of(path) } --: is(place, Place)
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
	end, path_of = function(folder)
		local known = known_folders[folder]
		return known and known.path
	end, path_of_file = function(file)
		local known = known_files[file]
		return known and known.path
	end, renamed = of.renamed, removed = of.removed, joined = of.joined }
end
--: is_function(M.new, {}, { Places })

return M
