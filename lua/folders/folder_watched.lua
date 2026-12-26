-- From lua/folders/folder.lua. Made by tools/watched/write.lua: don't change it here.
local folder = require("folders.folder")
local watching = require("watching")

--: local Watcher = watching.Watcher
local kinds, M = {}, {}

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.NewFile)
		return "NewFile { " .. "name = " .. watching.text.describe(value.name) .. ", content = " .. watching.text.describe(value.content) .. " }"
	end
	return { describe = describe, wrap = function(value)
		return value
	end }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(folder.NewFile) })

function kinds.File(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.File)
		return "File { " .. "name = " .. watching.text.describe(value.name) .. ", size_bytes = " .. watching.number.describe(value.size_bytes) .. ", changed_at_unix_seconds = " .. watching.optional(watching.number).describe(value.changed_at_unix_seconds) .. " }"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, folder.File)
		local function on() return describe(value) end
		return {
			is = "file",
			name = value.name,
			size_bytes = value.size_bytes,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			read = watching.called(watcher, on, "read", value.read, watching.text),
			replace = watching.called_with(watcher, on, "replace", value.replace, watching.text, kinds.File(watcher)),
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		}
	end }
end
--: is_function(kinds.File, { Watcher }, { watching.Kind(folder.File) })

function kinds.Folder(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Folder"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, folder.Folder)
		local function on() return describe() end
		return {
			list = watching.called(watcher, on, "list", value.list, watching.part(watcher, on, "list's list_more", kinds.Entry(watcher))),
			add_file = watching.called_with(watcher, on, "add_file", value.add_file, kinds.NewFile(watcher), kinds.File(watcher)),
			add_folder = watching.called_with(watcher, on, "add_folder", value.add_folder, watching.text, kinds.Subfolder(watcher)),
		}
	end }
end
--: is_function(kinds.Folder, { Watcher }, { watching.Kind(folder.Folder) })

function kinds.Subfolder(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.Subfolder)
		return "Subfolder { " .. "name = " .. watching.text.describe(value.name) .. " }"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, folder.Subfolder)
		local function on() return describe(value) end
		return {
			is = "folder",
			name = value.name,
			list = watching.called(watcher, on, "list", value.list, watching.part(watcher, on, "list's list_more", kinds.Entry(watcher))),
			add_file = watching.called_with(watcher, on, "add_file", value.add_file, kinds.NewFile(watcher), kinds.File(watcher)),
			add_folder = watching.called_with(watcher, on, "add_folder", value.add_folder, watching.text, kinds.Subfolder(watcher)),
			remove_if_empty = watching.called(watcher, on, "remove_if_empty", value.remove_if_empty, watching.nothing),
		}
	end }
end
--: is_function(kinds.Subfolder, { Watcher }, { watching.Kind(folder.Subfolder) })

function kinds.Other(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.Other)
		return "Other { " .. "name = " .. watching.text.describe(value.name) .. " }"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, folder.Other)
		local function on() return describe(value) end
		return {
			is = "other",
			name = value.name,
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		}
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
