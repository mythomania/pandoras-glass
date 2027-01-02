-- Creates a read-only folder from a list of files and their paths. The files can be from different places, or converted when they are read
-- (files.converted_file), so converting many files and writing them somewhere is copying such a folder (folders.folder).
--: local files = require("files.file")
--: local folders = require("folders.folder")
local results = require("results")

local M = {}

-- path_in_folder: Relative to the folder, such as "a/b.html". Its folders don't have to be listed.
--: FileWithPath = { path_in_folder = String, listed_file = files.File }
-- entries_by_name: Of the direct entries.
--: FolderTreeNode = { entries_by_name = Map(String, folders.Entry), child_nodes_by_name = Map(String, FolderTreeNode), child_names = List(String) }

-- Returns nil and the error message if a path isn't valid, is listed twice, or is that of a file and of a folder.
-- find_entry_name_error: folders.folder's find_name_error.
function M.create_folder_from_files(event_loop, find_entry_name_error, files_with_paths)
	--: is(event_loop, results.EventLoop); is(find_entry_name_error, Function({ String }, { Optional(String) })); is(files_with_paths, List(FileWithPath))
	--: returns(Optional(folders.Folder), Optional(String))
	local paths_by_entry = weak_map() --: is(paths_by_entry, Map(folders.Entry, String))
	local function has_same_path(entry, other_entry)
		--: is(entry, folders.Entry); is(other_entry, folders.Entry)
		--: returns(Boolean)
		return paths_by_entry[entry] ~= nil and paths_by_entry[entry] == paths_by_entry[other_entry]
	end
	local function create_node()
		--: returns(FolderTreeNode)
		return { entries_by_name = {}, child_nodes_by_name = {}, child_names = {} }
	end
	local function create_folder(node)
		--: is(node, FolderTreeNode)
		--: returns(folders.Folder)
		return { list = function(callback)
			local entries = {} --: is(entries, List(folders.Entry))
			for _, name in ipairs(node.child_names) do entries[#entries + 1] = node.entries_by_name[name] end
			return results.deliver_later(event_loop, callback, results.success_with_list_page(entries))
		end, find_entry_by_name = function(name, callback) return results.deliver_later(event_loop, callback, results.success(node.entries_by_name[name])) end }
	end
	local function add_entry(node, entry, path)
		--: is(node, FolderTreeNode); is(entry, folders.Entry); is(path, String)
		--: returns()
		node.entries_by_name[entry.name], paths_by_entry[entry] = entry, path
		node.child_names[#node.child_names + 1] = entry.name
	end
	local root_node = create_node()
	for _, file_with_path in ipairs(files_with_paths) do
		local path, node, parent_path = file_with_path.path_in_folder, root_node, ""
		local names = {} --: is(names, List(String))
		for name in (path .. "/"):gmatch("([^/]*)/") do names[#names + 1] = name end
		for i, name in ipairs(names) do
			local name_error = find_entry_name_error(name)
			if name_error then return nil, path .. ": " .. name_error end
			local entry_path = parent_path .. name
			if i == #names then
				if node.entries_by_name[name] then return nil, path .. (node.child_nodes_by_name[name] and " is the path of a file and of a folder" or " is the path of two files") end
				local file_entry = { discriminator = "file", entity_tag = "", name = name, file = file_with_path.listed_file, has_same_path = function(_) return false end } --: is(file_entry, folders.FileEntry)
				file_entry.has_same_path = function(other_entry) return has_same_path(file_entry, other_entry) end
				add_entry(node, file_entry, entry_path)
			else
				local child_node = node.child_nodes_by_name[name]
				if not child_node then
					if node.entries_by_name[name] then return nil, entry_path .. " is the path of a file and of a folder" end
					child_node = create_node()
					node.child_nodes_by_name[name] = child_node
					local child_folder = create_folder(child_node)
					local function never(_) return false end
					local subfolder = { discriminator = "folder", entity_tag = "", name = name, is_same_as = never, has_same_path = never, list = child_folder.list, find_entry_by_name = child_folder.find_entry_by_name } --: is(subfolder, folders.Subfolder)
					subfolder.is_same_as = function(other_subfolder) return has_same_path(subfolder, other_subfolder) end
					subfolder.has_same_path = subfolder.is_same_as
					add_entry(node, subfolder, entry_path)
				end
				node, parent_path = child_node, entry_path .. "/"
			end
		end
	end
	return create_folder(root_node), nil
end

return M
