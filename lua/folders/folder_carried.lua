-- From lua/folders/folder.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local folder = require("folders.folder")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "d357721a"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local NewFileWriting_of = weak.create() --: is(NewFileWriting_of, weak.Weak(carried.Entry, folder.NewFileWriting))
local NewFileWriting_at = weak.create() --: is(NewFileWriting_at, weak.Weak(folder.NewFileWriting, String))
local PlacedFile_of = weak.create() --: is(PlacedFile_of, weak.Weak(carried.Entry, folder.PlacedFile))
local PlacedFile_at = weak.create() --: is(PlacedFile_at, weak.Weak(folder.PlacedFile, String))
local Folder_of = weak.create() --: is(Folder_of, weak.Weak(carried.Entry, folder.Folder))
local Folder_at = weak.create() --: is(Folder_at, weak.Weak(folder.Folder, String))
local Subfolder_of = weak.create() --: is(Subfolder_of, weak.Weak(carried.Entry, folder.Subfolder))
local Subfolder_at = weak.create() --: is(Subfolder_at, weak.Weak(folder.Subfolder, String))
local Link_of = weak.create() --: is(Link_of, weak.Weak(carried.Entry, folder.Link))
local Link_at = weak.create() --: is(Link_at, weak.Weak(folder.Link, String))
local Other_of = weak.create() --: is(Other_of, weak.Weak(carried.Entry, folder.Other))
local Other_at = weak.create() --: is(Other_at, weak.Weak(folder.Other, String))
local InAnother_of = weak.create() --: is(InAnother_of, weak.Weak(carried.Entry, folder.InAnother))
local InAnother_at = weak.create() --: is(InAnother_at, weak.Weak(folder.InAnother, String))

function M.NewFile(_)
	local function write(value, way)
		--: is(value, folder.NewFile)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("content", carried.content.write(value.content, way .. "/content")) }) .. "}"
	end
	--: is_function(write, { folder.NewFile, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), content = carried.content.read(f.content) }
	end
	--: is_function(read, { Optional(json.Json) }, { folder.NewFile })
	local function key() return nil end
	--: is_function(key, { folder.NewFile }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewFile, { carried.Side }, { carried.Carried(folder.NewFile) })

function M.ComingFile(_)
	local function write(value, way)
		--: is(value, folder.ComingFile)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")) }) .. "}"
	end
	--: is_function(write, { folder.ComingFile, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), size_bytes = carried.optional(carried.number).read(f.size_bytes) }
	end
	--: is_function(read, { Optional(json.Json) }, { folder.ComingFile })
	local function key() return nil end
	--: is_function(key, { folder.ComingFile }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ComingFile, { carried.Side }, { carried.Carried(folder.ComingFile) })

function M.NewLink(_)
	local function write(value, way)
		--: is(value, folder.NewLink)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("leads_to", carried.text.write(value.leads_to, way .. "/leads_to")) }) .. "}"
	end
	--: is_function(write, { folder.NewLink, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), leads_to = carried.text.read(f.leads_to) }
	end
	--: is_function(read, { Optional(json.Json) }, { folder.NewLink })
	local function key() return nil end
	--: is_function(key, { folder.NewLink }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewLink, { carried.Side }, { carried.Carried(folder.NewLink) })

function M.NewPlace(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.NewPlace)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("folder", M.Folder(side).write(value.folder, way .. "/folder")), carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	--: is_function(write, { folder.NewPlace, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { folder = M.Folder(side).read(f.folder), name = carried.text.read(f.name) }
	end
	--: is_function(read, { Optional(json.Json) }, { folder.NewPlace })
	local function key() return nil end
	--: is_function(key, { folder.NewPlace }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewPlace, { carried.Side }, { carried.Carried(folder.NewPlace) })

function M.NewPlaceOfFile(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.NewPlaceOfFile)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	--: is_function(write, { folder.NewPlaceOfFile, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), name = carried.text.read(f.name) }
	end
	--: is_function(read, { Optional(json.Json) }, { folder.NewPlaceOfFile })
	local function key() return nil end
	--: is_function(key, { folder.NewPlaceOfFile }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewPlaceOfFile, { carried.Side }, { carried.Carried(folder.NewPlaceOfFile) })

function M.NewFileWriting(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.NewFileWriting)
		--: is(way, String)
		local at = NewFileWriting_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_write = value.write
		calls["write"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_write(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_finish = value.finish
		calls["finish"] = { does = "changes", call = function(_, own_way, hear)
			return carried.give(own_finish, M.PlacedFile(side), own_way, hear)
		end }
		local own_give_up = value.give_up
		calls["give_up"] = { does = "changes", call = function(_, own_way, hear)
			return carried.give(own_give_up, carried.nothing, own_way, hear)
		end }
		local entry = side.add(way, "folders.folder.NewFileWriting", carried.join({  }), calls)
		NewFileWriting_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { folder.NewFileWriting, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and NewFileWriting_of.get(entry) or values.wrong("NewFileWriting")
		end
		local own = {
			write = function(given, told) return carried.ask(side, at, "write", "changes", carried.content.write(given, ""), carried.nothing, told) end,
			finish = function(told) return carried.ask(side, at, "finish", "changes", nil, M.PlacedFile(side), told) end,
			give_up = function(told) return carried.ask(side, at, "give_up", "changes", nil, carried.nothing, told) end,
		} --: is(own, folder.NewFileWriting)
		NewFileWriting_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { folder.NewFileWriting })
	local function key() return nil end
	--: is_function(key, { folder.NewFileWriting }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewFileWriting, { carried.Side }, { carried.Carried(folder.NewFileWriting) })

function M.PlacedFile(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.PlacedFile)
		--: is(way, String)
		local at = PlacedFile_at.get(value)
		if at then return carried.reference(at, { carried.field("is", "\"file\"") }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { does = "can repeat", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_remove, carried.nothing, own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_rename(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewPlace(side).read(given)
				return carried.give(function(told) return own_move_to(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_make_separate = value.make_separate
		if own_make_separate then
			calls["make_separate"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_make_separate, M.PlacedFile(side), own_way, hear)
			end }
		end
		local entry = side.add(way, "folders.folder.PlacedFile", carried.join({ carried.field("is", "\"file\""), carried.field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("count_places", carried.optional(carried.number).write(value.count_places, way .. "/count_places")) }), calls)
		PlacedFile_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { folder.PlacedFile, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and PlacedFile_of.get(entry) or values.wrong("PlacedFile")
		end
		local can = carried.names(f.can)
		local own = {
			is = "file",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			told_by = carried.text.read(f.told_by),
			name = carried.text.read(f.name),
			file = file_carried.File(side).read(f.file),
			is_same_place = function(other) return carried.is_same(at, PlacedFile_at.get(other)) end,
			count_places = carried.optional(carried.number).read(f.count_places),
			remove = can["remove"] and function(told) return carried.ask(side, at, "remove", "can repeat", nil, carried.nothing, told) end or nil,
			rename = can["rename"] and function(given, told) return carried.ask(side, at, "rename", "changes", carried.text.write(given, ""), M.PlacedFile(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.ask(side, at, "move_to", "changes", M.NewPlace(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			make_separate = can["make_separate"] and function(told) return carried.ask(side, at, "make_separate", "can repeat", nil, M.PlacedFile(side), told) end or nil,
		} --: is(own, folder.PlacedFile)
		PlacedFile_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { folder.PlacedFile })
	local function key(value)
		--: is(value, folder.PlacedFile)
		return value.name
	end
	--: is_function(key, { folder.PlacedFile }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.PlacedFile, { carried.Side }, { carried.Carried(folder.PlacedFile) })

function M.Folder(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.Folder)
		--: is(way, String)
		local at = Folder_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list = value.list
		calls["list"] = { does = "reads", one = "find_one", call = function(_, own_way, hear)
			return carried.give(own_list, carried.part(M.Entry(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_find_one(own_given, told) end, carried.optional(M.Entry(side)), own_way, hear)
		end }
		local own_add_file = value.add_file
		if own_add_file then
			calls["add_file"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewFile(side).read(given)
				return carried.give(function(told) return own_add_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_file_in_pieces = value.add_file_in_pieces
		if own_add_file_in_pieces then
			calls["add_file_in_pieces"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.ComingFile(side).read(given)
				return carried.give(function(told) return own_add_file_in_pieces(own_given, told) end, M.NewFileWriting(side), own_way, hear)
			end }
		end
		local own_add_same_file = value.add_same_file
		if own_add_same_file then
			calls["add_same_file"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewPlaceOfFile(side).read(given)
				return carried.give(function(told) return own_add_same_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_folder = value.add_folder
		if own_add_folder then
			calls["add_folder"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_add_folder(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_add_link = value.add_link
		if own_add_link then
			calls["add_link"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewLink(side).read(given)
				return carried.give(function(told) return own_add_link(own_given, told) end, M.Link(side), own_way, hear)
			end }
		end
		local own_follow_changes = value.follow_changes
		if own_follow_changes then
			calls["follow_changes"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow_changes, carried.text, own_way, hear) end }
		end
		local entry = side.add(way, "folders.folder.Folder", carried.join({  }), calls)
		Folder_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { folder.Folder, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Folder_of.get(entry) or values.wrong("Folder")
		end
		local can = carried.names(f.can)
		local own = {
			list = function(told) return carried.ask(side, at, "list", "reads", nil, carried.part(M.Entry(side), side), told) end,
			find_one = function(given, told) return carried.ask(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Entry(side)), told) end,
			add_file = can["add_file"] and function(given, told) return carried.ask(side, at, "add_file", "changes", M.NewFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_file_in_pieces = can["add_file_in_pieces"] and function(given, told) return carried.ask(side, at, "add_file_in_pieces", "changes", M.ComingFile(side).write(given, ""), M.NewFileWriting(side), told) end or nil,
			add_same_file = can["add_same_file"] and function(given, told) return carried.ask(side, at, "add_same_file", "changes", M.NewPlaceOfFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_folder = can["add_folder"] and function(given, told) return carried.ask(side, at, "add_folder", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			add_link = can["add_link"] and function(given, told) return carried.ask(side, at, "add_link", "changes", M.NewLink(side).write(given, ""), M.Link(side), told) end or nil,
			follow_changes = can["follow_changes"] and side.follow and function(follower) return carried.follow(side, at, "follow_changes", carried.text, follower) end or nil,
		} --: is(own, folder.Folder)
		Folder_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { folder.Folder })
	local function key() return nil end
	--: is_function(key, { folder.Folder }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Folder, { carried.Side }, { carried.Carried(folder.Folder) })

function M.Subfolder(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.Subfolder)
		--: is(way, String)
		local at = Subfolder_at.get(value)
		if at then return carried.reference(at, { carried.field("is", "\"folder\"") }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_remove_if_empty = value.remove_if_empty
		if own_remove_if_empty then
			calls["remove_if_empty"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_remove_if_empty, carried.nothing, own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_rename(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewPlace(side).read(given)
				return carried.give(function(told) return own_move_to(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_list = value.list
		calls["list"] = { does = "reads", one = "find_one", call = function(_, own_way, hear)
			return carried.give(own_list, carried.part(M.Entry(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_find_one(own_given, told) end, carried.optional(M.Entry(side)), own_way, hear)
		end }
		local own_add_file = value.add_file
		if own_add_file then
			calls["add_file"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewFile(side).read(given)
				return carried.give(function(told) return own_add_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_file_in_pieces = value.add_file_in_pieces
		if own_add_file_in_pieces then
			calls["add_file_in_pieces"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.ComingFile(side).read(given)
				return carried.give(function(told) return own_add_file_in_pieces(own_given, told) end, M.NewFileWriting(side), own_way, hear)
			end }
		end
		local own_add_same_file = value.add_same_file
		if own_add_same_file then
			calls["add_same_file"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewPlaceOfFile(side).read(given)
				return carried.give(function(told) return own_add_same_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_folder = value.add_folder
		if own_add_folder then
			calls["add_folder"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_add_folder(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_add_link = value.add_link
		if own_add_link then
			calls["add_link"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewLink(side).read(given)
				return carried.give(function(told) return own_add_link(own_given, told) end, M.Link(side), own_way, hear)
			end }
		end
		local own_follow_changes = value.follow_changes
		if own_follow_changes then
			calls["follow_changes"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow_changes, carried.text, own_way, hear) end }
		end
		local entry = side.add(way, "folders.folder.Subfolder", carried.join({ carried.field("is", "\"folder\""), carried.field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.field("changed_at_unix_seconds", carried.optional(carried.number).write(value.changed_at_unix_seconds, way .. "/changed_at_unix_seconds")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")), carried.field("name", carried.text.write(value.name, way .. "/name")) }), calls)
		Subfolder_of.set(entry, value)
		Folder_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { folder.Subfolder, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Subfolder_of.get(entry) or values.wrong("Subfolder")
		end
		local can = carried.names(f.can)
		local own = {
			is = "folder",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			changed_at_unix_seconds = carried.optional(carried.number).read(f.changed_at_unix_seconds),
			told_by = carried.text.read(f.told_by),
			name = carried.text.read(f.name),
			is_same_as = function(other) return carried.is_same(at, Subfolder_at.get(other)) end,
			is_same_place = function(other) return carried.is_same(at, Subfolder_at.get(other)) end,
			remove_if_empty = can["remove_if_empty"] and function(told) return carried.ask(side, at, "remove_if_empty", "can repeat", nil, carried.nothing, told) end or nil,
			rename = can["rename"] and function(given, told) return carried.ask(side, at, "rename", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.ask(side, at, "move_to", "changes", M.NewPlace(side).write(given, ""), M.Subfolder(side), told) end or nil,
			list = function(told) return carried.ask(side, at, "list", "reads", nil, carried.part(M.Entry(side), side), told) end,
			find_one = function(given, told) return carried.ask(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Entry(side)), told) end,
			add_file = can["add_file"] and function(given, told) return carried.ask(side, at, "add_file", "changes", M.NewFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_file_in_pieces = can["add_file_in_pieces"] and function(given, told) return carried.ask(side, at, "add_file_in_pieces", "changes", M.ComingFile(side).write(given, ""), M.NewFileWriting(side), told) end or nil,
			add_same_file = can["add_same_file"] and function(given, told) return carried.ask(side, at, "add_same_file", "changes", M.NewPlaceOfFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_folder = can["add_folder"] and function(given, told) return carried.ask(side, at, "add_folder", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			add_link = can["add_link"] and function(given, told) return carried.ask(side, at, "add_link", "changes", M.NewLink(side).write(given, ""), M.Link(side), told) end or nil,
			follow_changes = can["follow_changes"] and side.follow and function(follower) return carried.follow(side, at, "follow_changes", carried.text, follower) end or nil,
		} --: is(own, folder.Subfolder)
		Subfolder_at.set(own, at)
		Folder_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { folder.Subfolder })
	local function key(value)
		--: is(value, folder.Subfolder)
		return value.name
	end
	--: is_function(key, { folder.Subfolder }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Subfolder, { carried.Side }, { carried.Carried(folder.Subfolder) })

function M.Link(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.Link)
		--: is(way, String)
		local at = Link_at.get(value)
		if at then return carried.reference(at, { carried.field("is", "\"link\"") }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_remove, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "folders.folder.Link", carried.join({ carried.field("is", "\"link\""), carried.field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("leads_to", carried.text.write(value.leads_to, way .. "/leads_to")) }), calls)
		Link_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { folder.Link, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Link_of.get(entry) or values.wrong("Link")
		end
		local can = carried.names(f.can)
		local own = {
			is = "link",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			told_by = carried.text.read(f.told_by),
			name = carried.text.read(f.name),
			leads_to = carried.text.read(f.leads_to),
			remove = can["remove"] and function(told) return carried.ask(side, at, "remove", "can repeat", nil, carried.nothing, told) end or nil,
		} --: is(own, folder.Link)
		Link_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { folder.Link })
	local function key(value)
		--: is(value, folder.Link)
		return value.name
	end
	--: is_function(key, { folder.Link }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Link, { carried.Side }, { carried.Carried(folder.Link) })

function M.Other(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.Other)
		--: is(way, String)
		local at = Other_at.get(value)
		if at then return carried.reference(at, { carried.field("is", "\"other\"") }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { does = "can repeat", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_remove, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "folders.folder.Other", carried.join({ carried.field("is", "\"other\""), carried.field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")), carried.field("name", carried.text.write(value.name, way .. "/name")) }), calls)
		Other_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { folder.Other, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Other_of.get(entry) or values.wrong("Other")
		end
		local can = carried.names(f.can)
		local own = {
			is = "other",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			told_by = carried.text.read(f.told_by),
			name = carried.text.read(f.name),
			remove = can["remove"] and function(told) return carried.ask(side, at, "remove", "can repeat", nil, carried.nothing, told) end or nil,
		} --: is(own, folder.Other)
		Other_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { folder.Other })
	local function key(value)
		--: is(value, folder.Other)
		return value.name
	end
	--: is_function(key, { folder.Other }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Other, { carried.Side }, { carried.Carried(folder.Other) })

function M.Entry(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.Entry)
		--: is(way, String)
		if value.is == "file" then return M.PlacedFile(side).write(value, way) end
		if value.is == "folder" then return M.Subfolder(side).write(value, way) end
		if value.is == "link" then return M.Link(side).write(value, way) end
		return M.Other(side).write(value, way)
	end
	--: is_function(write, { folder.Entry, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local which = values.text(values.fields(value).is)
		if which == "file" then return M.PlacedFile(side).read(value) end
		if which == "folder" then return M.Subfolder(side).read(value) end
		if which == "link" then return M.Link(side).read(value) end
		if which == "other" then return M.Other(side).read(value) end
		return values.wrong("Entry")
	end
	--: is_function(read, { Optional(json.Json) }, { folder.Entry })
	local function key(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return M.PlacedFile(side).key(value) end
		if value.is == "folder" then return M.Subfolder(side).key(value) end
		if value.is == "link" then return M.Link(side).key(value) end
		return M.Other(side).key(value)
	end
	--: is_function(key, { folder.Entry }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Entry, { carried.Side }, { carried.Carried(folder.Entry) })

function M.InAnother(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, folder.InAnother)
		--: is(way, String)
		local at = InAnother_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_remove_if_empty = value.remove_if_empty
		if own_remove_if_empty then
			calls["remove_if_empty"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_remove_if_empty, carried.nothing, own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_rename(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewPlace(side).read(given)
				return carried.give(function(told) return own_move_to(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local entry = side.add(way, "folders.folder.InAnother", carried.join({ carried.field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.field("changed_at_unix_seconds", carried.optional(carried.number).write(value.changed_at_unix_seconds, way .. "/changed_at_unix_seconds")), carried.field("told_by", carried.text.write(value.told_by, way .. "/told_by")) }), calls)
		InAnother_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { folder.InAnother, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and InAnother_of.get(entry) or values.wrong("InAnother")
		end
		local can = carried.names(f.can)
		local own = {
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			changed_at_unix_seconds = carried.optional(carried.number).read(f.changed_at_unix_seconds),
			told_by = carried.text.read(f.told_by),
			is_same_as = function(other) return carried.is_same(at, Subfolder_at.get(other)) end,
			is_same_place = function(other) return carried.is_same(at, Subfolder_at.get(other)) end,
			remove_if_empty = can["remove_if_empty"] and function(told) return carried.ask(side, at, "remove_if_empty", "can repeat", nil, carried.nothing, told) end or nil,
			rename = can["rename"] and function(given, told) return carried.ask(side, at, "rename", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.ask(side, at, "move_to", "changes", M.NewPlace(side).write(given, ""), M.Subfolder(side), told) end or nil,
		} --: is(own, folder.InAnother)
		InAnother_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { folder.InAnother })
	local function key() return nil end
	--: is_function(key, { folder.InAnother }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.InAnother, { carried.Side }, { carried.Carried(folder.InAnother) })

return M
