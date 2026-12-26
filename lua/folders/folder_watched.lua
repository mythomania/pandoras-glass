-- From lua/folders/folder.lua. Made by tools/watched/write.lua: don't change it here.
local folder = require("folders.folder")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local File_originals = weak_map() --: is(File_originals, Map(folder.File, folder.File))
local Folder_originals = weak_map() --: is(Folder_originals, Map(folder.Folder, folder.Folder))
local Subfolder_originals = weak_map() --: is(Subfolder_originals, Map(folder.Subfolder, folder.Subfolder))
local Other_originals = weak_map() --: is(Other_originals, Map(folder.Other, folder.Other))

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.NewFile)
		return "NewFile { name = " .. watching.text(watcher, "NewFile.name").describe(value.name) .. ", content = " .. watching.text(watcher, "NewFile.content").describe(value.content) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(folder.NewFile) })

function kinds.File(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.File)
		return "File { name = " .. watching.text(watcher, "File.name").describe(value.name) .. ", size_bytes = " .. watching.number.describe(value.size_bytes) .. ", changed_at_unix_seconds = " .. watching.optional(watching.number).describe(value.changed_at_unix_seconds) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, folder.File)
		return File_originals[value] or value
	end, wrap = function(value)
		--: is(value, folder.File)
		local function on() return describe(value) end
		local wrapped = {
			is = "file",
			name = value.name,
			size_bytes = value.size_bytes,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			read = watching.called(watcher, on, "read", value.read, watching.text(watcher, "File.read")),
			replace = watching.called_with(watcher, on, "replace", value.replace, watching.text(watcher, "File.replace"), kinds.File(watcher)),
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		} --: is(wrapped, folder.File)
		File_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.File, { Watcher }, { watching.Kind(folder.File) })

function kinds.Folder(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Folder"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, folder.Folder)
		return Folder_originals[value] or value
	end, wrap = function(value)
		--: is(value, folder.Folder)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.part(watcher, on, "list's list_more", kinds.Entry(watcher))),
			add_file = watching.called_with(watcher, on, "add_file", value.add_file, kinds.NewFile(watcher), kinds.File(watcher)),
			add_folder = watching.called_with(watcher, on, "add_folder", value.add_folder, watching.text(watcher, "Folder.add_folder"), kinds.Subfolder(watcher)),
		} --: is(wrapped, folder.Folder)
		Folder_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Folder, { Watcher }, { watching.Kind(folder.Folder) })

function kinds.Subfolder(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.Subfolder)
		return "Subfolder { name = " .. watching.text(watcher, "Subfolder.name").describe(value.name) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, folder.Subfolder)
		return Subfolder_originals[value] or value
	end, wrap = function(value)
		--: is(value, folder.Subfolder)
		local function on() return describe(value) end
		local wrapped = {
			is = "folder",
			name = value.name,
			list = watching.called(watcher, on, "list", value.list, watching.part(watcher, on, "list's list_more", kinds.Entry(watcher))),
			add_file = watching.called_with(watcher, on, "add_file", value.add_file, kinds.NewFile(watcher), kinds.File(watcher)),
			add_folder = watching.called_with(watcher, on, "add_folder", value.add_folder, watching.text(watcher, "Subfolder.add_folder"), kinds.Subfolder(watcher)),
			remove_if_empty = watching.called(watcher, on, "remove_if_empty", value.remove_if_empty, watching.nothing),
		} --: is(wrapped, folder.Subfolder)
		Subfolder_originals[wrapped] = value
		Folder_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Subfolder, { Watcher }, { watching.Kind(folder.Subfolder) })

function kinds.Other(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.Other)
		return "Other { name = " .. watching.text(watcher, "Other.name").describe(value.name) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, folder.Other)
		return Other_originals[value] or value
	end, wrap = function(value)
		--: is(value, folder.Other)
		local function on() return describe(value) end
		local wrapped = {
			is = "other",
			name = value.name,
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		} --: is(wrapped, folder.Other)
		Other_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Other, { Watcher }, { watching.Kind(folder.Other) })

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.File(watcher).describe(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).describe(value)
		else return kinds.Other(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.File(watcher).wrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).wrap(value)
		else return kinds.Other(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.File(watcher).unwrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).unwrap(value)
		else return kinds.Other(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(folder.Entry) })

function M.Folder(value, watcher)
	--: is(value, folder.Folder)
	--: is(watcher, Watcher)
	return kinds.Folder(watcher).wrap(value)
end
--: is_function(M.Folder, { folder.Folder, Watcher }, { folder.Folder })

return M
