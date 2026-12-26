-- From lua/folders/folder.lua. Made by tools/watched/write.lua: don't change it here.
local folder = require("folders.folder")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Writing_originals = weak_map() --: is(Writing_originals, Map(folder.Writing, folder.Writing))
local File_originals = weak_map() --: is(File_originals, Map(folder.File, folder.File))
local Folder_originals = weak_map() --: is(Folder_originals, Map(folder.Folder, folder.Folder))
local Subfolder_originals = weak_map() --: is(Subfolder_originals, Map(folder.Subfolder, folder.Subfolder))
local Link_originals = weak_map() --: is(Link_originals, Map(folder.Link, folder.Link))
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

function kinds.NewLink(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.NewLink)
		return "NewLink { name = " .. watching.text(watcher, "NewLink.name").describe(value.name) .. ", leads_to = " .. watching.text(watcher, "NewLink.leads_to").describe(value.leads_to) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.NewLink, { Watcher }, { watching.Kind(folder.NewLink) })

function kinds.Range(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.Range)
		return "Range { from_byte = " .. watching.number.describe(value.from_byte) .. ", count_bytes = " .. watching.number.describe(value.count_bytes) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Range, { Watcher }, { watching.Kind(folder.Range) })

function kinds.NewPlace(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.NewPlace)
		return "NewPlace { folder = " .. kinds.Folder(watcher).describe(value.folder) .. ", name = " .. watching.text(watcher, "NewPlace.name").describe(value.name) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, folder.NewPlace)
		return { folder = kinds.Folder(watcher).unwrap(value.folder), name = value.name }
	end, wrap = function(value)
		--: is(value, folder.NewPlace)
		return {
			folder = kinds.Folder(watcher).wrap(value.folder),
			name = value.name,
		}
	end }
end
--: is_function(kinds.NewPlace, { Watcher }, { watching.Kind(folder.NewPlace) })

function kinds.Writing(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Writing"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, folder.Writing)
		return Writing_originals[value] or value
	end, wrap = function(value)
		--: is(value, folder.Writing)
		local function on() return describe() end
		local wrapped = {
			write = watching.called_with(watcher, on, "write", value.write, watching.text(watcher, "Writing.write"), watching.nothing),
			finish = watching.called(watcher, on, "finish", value.finish, kinds.File(watcher)),
			give_up = watching.called(watcher, on, "give_up", value.give_up, watching.nothing),
		} --: is(wrapped, folder.Writing)
		Writing_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Writing, { Watcher }, { watching.Kind(folder.Writing) })

function kinds.File(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.File)
		return "File { name = " .. watching.text(watcher, "File.name").describe(value.name) .. ", size_bytes = " .. watching.number.describe(value.size_bytes) .. ", changed_at_unix_seconds = " .. watching.optional(watching.number).describe(value.changed_at_unix_seconds) .. ", is_program = " .. watching.optional(watching.boolean).describe(value.is_program) .. " }"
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
			is_program = value.is_program,
			read = watching.called(watcher, on, "read", value.read, watching.text(watcher, "File.read")),
			read_part = watching.called_with(watcher, on, "read_part", value.read_part, kinds.Range(watcher), watching.text(watcher, "File.read_part")),
			replace = watching.called_with(watcher, on, "replace", value.replace, watching.text(watcher, "File.replace"), kinds.File(watcher)),
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
			replace_in_pieces = value.replace_in_pieces and watching.called(watcher, on, "replace_in_pieces", value.replace_in_pieces, kinds.Writing(watcher)) or nil,
			rename = value.rename and watching.called_with(watcher, on, "rename", value.rename, watching.text(watcher, "File.rename"), kinds.File(watcher)) or nil,
			move_to = value.move_to and watching.called_with(watcher, on, "move_to", value.move_to, kinds.NewPlace(watcher), kinds.File(watcher)) or nil,
			set_is_program = value.set_is_program and watching.called_with(watcher, on, "set_is_program", value.set_is_program, watching.boolean, kinds.File(watcher)) or nil,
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
			add_file_in_pieces = value.add_file_in_pieces and watching.called_with(watcher, on, "add_file_in_pieces", value.add_file_in_pieces, watching.text(watcher, "Folder.add_file_in_pieces"), kinds.Writing(watcher)) or nil,
			add_link = value.add_link and watching.called_with(watcher, on, "add_link", value.add_link, kinds.NewLink(watcher), kinds.Link(watcher)) or nil,
			follow_changes = value.follow_changes and watching.following(watcher, on, "follow_changes", value.follow_changes, watching.text(watcher, "Folder.follow_changes")) or nil,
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
			add_file_in_pieces = value.add_file_in_pieces and watching.called_with(watcher, on, "add_file_in_pieces", value.add_file_in_pieces, watching.text(watcher, "Subfolder.add_file_in_pieces"), kinds.Writing(watcher)) or nil,
			add_link = value.add_link and watching.called_with(watcher, on, "add_link", value.add_link, kinds.NewLink(watcher), kinds.Link(watcher)) or nil,
			follow_changes = value.follow_changes and watching.following(watcher, on, "follow_changes", value.follow_changes, watching.text(watcher, "Subfolder.follow_changes")) or nil,
			remove_if_empty = watching.called(watcher, on, "remove_if_empty", value.remove_if_empty, watching.nothing),
			rename = value.rename and watching.called_with(watcher, on, "rename", value.rename, watching.text(watcher, "Subfolder.rename"), kinds.Subfolder(watcher)) or nil,
			move_to = value.move_to and watching.called_with(watcher, on, "move_to", value.move_to, kinds.NewPlace(watcher), kinds.Subfolder(watcher)) or nil,
		} --: is(wrapped, folder.Subfolder)
		Subfolder_originals[wrapped] = value
		Folder_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Subfolder, { Watcher }, { watching.Kind(folder.Subfolder) })

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, folder.Link)
		return "Link { name = " .. watching.text(watcher, "Link.name").describe(value.name) .. ", leads_to = " .. watching.text(watcher, "Link.leads_to").describe(value.leads_to) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, folder.Link)
		return Link_originals[value] or value
	end, wrap = function(value)
		--: is(value, folder.Link)
		local function on() return describe(value) end
		local wrapped = {
			is = "link",
			name = value.name,
			leads_to = value.leads_to,
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		} --: is(wrapped, folder.Link)
		Link_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Link, { Watcher }, { watching.Kind(folder.Link) })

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
		elseif value.is == "link" then return kinds.Link(watcher).describe(value)
		else return kinds.Other(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.File(watcher).wrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).wrap(value)
		elseif value.is == "link" then return kinds.Link(watcher).wrap(value)
		else return kinds.Other(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.File(watcher).unwrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).unwrap(value)
		elseif value.is == "link" then return kinds.Link(watcher).unwrap(value)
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

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
