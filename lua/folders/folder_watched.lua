-- From lua/folders/folder.lua. Made by tools/watched/write.lua: don't change it here.
local folder = require("folders.folder")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "NewFile.content", "Writing.write")
--: NewFile = { name = String, content = watching.Content }
--: Writing_write = { does = "folder.Writing.write", on = folder.Writing, given = watching.Content, result = Optional(results.Result(results.Nothing)) }
--: Writing_finish = { does = "folder.Writing.finish", on = folder.Writing, result = Optional(results.Result(folder.File)) }
--: Writing_give_up = { does = "folder.Writing.give_up", on = folder.Writing, result = Optional(results.Result(results.Nothing)) }
--: File_read = { does = "folder.File.read", on = folder.File, result = Optional(results.Result(watching.Content)) }
--: File_read_part = { does = "folder.File.read_part", on = folder.File, given = folder.Range, result = Optional(results.Result(watching.Content)) }
--: File_replace = { does = "folder.File.replace", on = folder.File, given = watching.Content, result = Optional(results.Result(folder.File)) }
--: File_remove = { does = "folder.File.remove", on = folder.File, result = Optional(results.Result(results.Nothing)) }
--: File_replace_in_pieces = { does = "folder.File.replace_in_pieces", on = folder.File, result = Optional(results.Result(folder.Writing)) }
--: File_rename = { does = "folder.File.rename", on = folder.File, given = String, result = Optional(results.Result(folder.File)) }
--: File_move_to = { does = "folder.File.move_to", on = folder.File, given = folder.NewPlace, result = Optional(results.Result(folder.File)) }
--: File_set_is_program = { does = "folder.File.set_is_program", on = folder.File, given = Boolean, result = Optional(results.Result(folder.File)) }
--: Folder_list = { does = "folder.Folder.list", on = folder.Folder, part = Number, result = Optional(results.Result(watching.SomeOf(folder.Entry))) }
--: Folder_add_file = { does = "folder.Folder.add_file", on = folder.Folder, given = NewFile, result = Optional(results.Result(folder.File)) }
--: Folder_add_folder = { does = "folder.Folder.add_folder", on = folder.Folder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Folder_add_file_in_pieces = { does = "folder.Folder.add_file_in_pieces", on = folder.Folder, given = String, result = Optional(results.Result(folder.Writing)) }
--: Folder_add_link = { does = "folder.Folder.add_link", on = folder.Folder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Folder_follow_changes = { does = "folder.Folder.follow_changes", on = folder.Folder, heard = Optional(watching.Heard(String)) }
--: Subfolder_list = { does = "folder.Subfolder.list", on = folder.Subfolder, part = Number, result = Optional(results.Result(watching.SomeOf(folder.Entry))) }
--: Subfolder_add_file = { does = "folder.Subfolder.add_file", on = folder.Subfolder, given = NewFile, result = Optional(results.Result(folder.File)) }
--: Subfolder_add_folder = { does = "folder.Subfolder.add_folder", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_add_file_in_pieces = { does = "folder.Subfolder.add_file_in_pieces", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Writing)) }
--: Subfolder_add_link = { does = "folder.Subfolder.add_link", on = folder.Subfolder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Subfolder_follow_changes = { does = "folder.Subfolder.follow_changes", on = folder.Subfolder, heard = Optional(watching.Heard(String)) }
--: Subfolder_remove_if_empty = { does = "folder.Subfolder.remove_if_empty", on = folder.Subfolder, result = Optional(results.Result(results.Nothing)) }
--: Subfolder_rename = { does = "folder.Subfolder.rename", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_move_to = { does = "folder.Subfolder.move_to", on = folder.Subfolder, given = folder.NewPlace, result = Optional(results.Result(folder.Subfolder)) }
--: Link_remove = { does = "folder.Link.remove", on = folder.Link, result = Optional(results.Result(results.Nothing)) }
--: Other_remove = { does = "folder.Other.remove", on = folder.Other, result = Optional(results.Result(results.Nothing)) }
--: Call = OneOf(Writing_write, Writing_finish, Writing_give_up, File_read, File_read_part, File_replace, File_remove, File_replace_in_pieces, File_rename, File_move_to, File_set_is_program, Folder_list, Folder_add_file, Folder_add_folder, Folder_add_file_in_pieces, Folder_add_link, Folder_follow_changes, Subfolder_list, Subfolder_add_file, Subfolder_add_folder, Subfolder_add_file_in_pieces, Subfolder_add_link, Subfolder_follow_changes, Subfolder_remove_if_empty, Subfolder_rename, Subfolder_move_to, Link_remove, Other_remove)
--: Watcher = { began = Function({ Call }, { Function({ Call }, {}) }), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Writing = Optional(Function({ folder.Writing }, {})), File = Optional(Function({ folder.File }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), Other = Optional(Function({ folder.Other }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Writing_originals = weak_map() --: is(Writing_originals, Map(folder.Writing, folder.Writing))
local File_originals = weak_map() --: is(File_originals, Map(folder.File, folder.File))
local Folder_originals = weak_map() --: is(Folder_originals, Map(folder.Folder, folder.Folder))
local Subfolder_originals = weak_map() --: is(Subfolder_originals, Map(folder.Subfolder, folder.Subfolder))
local Link_originals = weak_map() --: is(Link_originals, Map(folder.Link, folder.Link))
local Other_originals = weak_map() --: is(Other_originals, Map(folder.Other, folder.Other))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, folder.NewFile)
		local own = { name = value.name, content = watching.content(keeps(watcher, "NewFile.content")).note(value.content) } --: is(own, NewFile)
		return own
	end
	--: is_function(note, { folder.NewFile }, { NewFile })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(folder.NewFile, NewFile) })
function texts.NewFile(value)
	--: is(value, NewFile)
	return "NewFile { name = " .. watching.quoted(value.name) .. ", content = " .. watching.content_text(value.content) .. " }"
end

function kinds.NewLink(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NewLink, { Watcher }, { watching.Kind(folder.NewLink, folder.NewLink) })
function texts.NewLink(value)
	--: is(value, folder.NewLink)
	return "NewLink { name = " .. watching.quoted(value.name) .. ", leads_to = " .. watching.quoted(value.leads_to) .. " }"
end

function kinds.Range(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Range, { Watcher }, { watching.Kind(folder.Range, folder.Range) })
function texts.Range(value)
	--: is(value, folder.Range)
	return "Range { from_byte = " .. watching.number_text(value.from_byte) .. ", count_bytes = " .. watching.number_text(value.count_bytes) .. " }"
end

function kinds.NewPlace(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.NewPlace)
		return { folder = kinds.Folder(watcher).unwrap(value.folder), name = value.name }
	end
	--: is_function(unwrap, { folder.NewPlace }, { folder.NewPlace })
	local function wrap(value)
		--: is(value, folder.NewPlace)
		return {
			folder = kinds.Folder(watcher).wrap(value.folder),
			name = value.name,
		}
	end
	--: is_function(wrap, { folder.NewPlace }, { folder.NewPlace })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NewPlace, { Watcher }, { watching.Kind(folder.NewPlace, folder.NewPlace) })
function texts.NewPlace(value)
	--: is(value, folder.NewPlace)
	return "NewPlace { folder = " .. texts.Folder(value.folder) .. ", name = " .. watching.quoted(value.name) .. " }"
end
function walks.NewPlace(value, visitor)
	--: is(value, folder.NewPlace)
	--: is(visitor, Visitor)
	walks.Folder(value.folder, visitor)
end

function kinds.Writing(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.Writing)
		return Writing_originals[value] or value
	end
	--: is_function(unwrap, { folder.Writing }, { folder.Writing })
	local function wrap(value)
		--: is(value, folder.Writing)
		local own_write = value.write
		local own_finish = value.finish
		local own_give_up = value.give_up
		local kept = {} --: is(kept, List(folder.Writing))
		local function on() return kept[1] or value end
		local wrapped = {
			write = function(given, told)
			local given_noted = watching.content(keeps(watcher, "Writing.write")).note(given)
			return watching.called(function(own_told) return own_write(watching.content(keeps(watcher, "Writing.write")).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Writing.write", on = on(), given = given_noted, result = result } --: is(call, Writing_write)
				return call
			end)(told)
		end,
			finish = watching.called(own_finish, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "folder.Writing.finish", on = on(), result = result } --: is(call, Writing_finish)
				return call
			end),
			give_up = watching.called(own_give_up, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Writing.give_up", on = on(), result = result } --: is(call, Writing_give_up)
				return call
			end),
		} --: is(wrapped, folder.Writing)
		kept[1] = wrapped
		Writing_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.Writing }, { folder.Writing })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Writing, { Watcher }, { watching.Kind(folder.Writing, folder.Writing) })
function texts.Writing(_)
	--: is(_, folder.Writing)
	return "Writing"
end
function walks.Writing(value, visitor)
	--: is(value, folder.Writing)
	--: is(visitor, Visitor)
	local take = visitor.Writing
	if take then take(value) end
end

function kinds.File(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.File)
		return File_originals[value] or value
	end
	--: is_function(unwrap, { folder.File }, { folder.File })
	local function wrap(value)
		--: is(value, folder.File)
		local own_read = value.read
		local own_read_part = value.read_part
		local own_replace = value.replace
		local own_remove = value.remove
		local own_replace_in_pieces = value.replace_in_pieces
		local own_rename = value.rename
		local own_move_to = value.move_to
		local own_set_is_program = value.set_is_program
		local kept = {} --: is(kept, List(folder.File))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "file",
			name = value.name,
			is_same_as = watching.compared(value.is_same_as, kinds.File(watcher)),
			size_bytes = value.size_bytes,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			is_program = value.is_program,
			read = watching.called(own_read, watching.content(keeps(watcher, "File.read")), watcher.began, function(result)
				local call = { does = "folder.File.read", on = on(), result = result } --: is(call, File_read)
				return call
			end),
			read_part = function(given, told)
			local given_noted = kinds.Range(watcher).note(given)
			return watching.called(function(own_told) return own_read_part(kinds.Range(watcher).unwrap(given), own_told) end, watching.content(keeps(watcher, "File.read_part")), watcher.began, function(result)
				local call = { does = "folder.File.read_part", on = on(), given = given_noted, result = result } --: is(call, File_read_part)
				return call
			end)(told)
		end,
			replace = function(given, told)
			local given_noted = watching.content(keeps(watcher, "File.replace")).note(given)
			return watching.called(function(own_told) return own_replace(watching.content(keeps(watcher, "File.replace")).unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "folder.File.replace", on = on(), given = given_noted, result = result } --: is(call, File_replace)
				return call
			end)(told)
		end,
			remove = watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.File.remove", on = on(), result = result } --: is(call, File_remove)
				return call
			end),
			replace_in_pieces = own_replace_in_pieces and watching.called(own_replace_in_pieces, kinds.Writing(watcher), watcher.began, function(result)
				local call = { does = "folder.File.replace_in_pieces", on = on(), result = result } --: is(call, File_replace_in_pieces)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_rename(watching.text.unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "folder.File.rename", on = on(), given = given_noted, result = result } --: is(call, File_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.NewPlace(watcher).note(given)
			return watching.called(function(own_told) return own_move_to(kinds.NewPlace(watcher).unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "folder.File.move_to", on = on(), given = given_noted, result = result } --: is(call, File_move_to)
				return call
			end)(told)
		end or nil,
			set_is_program = own_set_is_program and function(given, told)
			local given_noted = watching.boolean.note(given)
			return watching.called(function(own_told) return own_set_is_program(watching.boolean.unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "folder.File.set_is_program", on = on(), given = given_noted, result = result } --: is(call, File_set_is_program)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, folder.File)
		kept[1] = wrapped
		File_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.File }, { folder.File })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.File, { Watcher }, { watching.Kind(folder.File, folder.File) })
function texts.File(value)
	--: is(value, folder.File)
	return "File { name = " .. watching.quoted(value.name) .. ", size_bytes = " .. watching.number_text(value.size_bytes) .. ", changed_at_unix_seconds = " .. watching.optional_text(watching.number_text)(value.changed_at_unix_seconds) .. ", is_program = " .. watching.optional_text(watching.boolean_text)(value.is_program) .. " }"
end
function walks.File(value, visitor)
	--: is(value, folder.File)
	--: is(visitor, Visitor)
	local take = visitor.File
	if take then take(value) end
end

function kinds.Folder(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.Folder)
		return Folder_originals[value] or value
	end
	--: is_function(unwrap, { folder.Folder }, { folder.Folder })
	local function wrap(value)
		--: is(value, folder.Folder)
		local own_list = value.list
		local own_add_file = value.add_file
		local own_add_folder = value.add_folder
		local own_add_file_in_pieces = value.add_file_in_pieces
		local own_add_link = value.add_link
		local own_follow_changes = value.follow_changes
		local kept = {} --: is(kept, List(folder.Folder))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.listed(own_list, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "folder.Folder.list", on = on(), part = part, result = result } --: is(call, Folder_list)
				return call
			end, 1),
			add_file = function(given, told)
			local given_noted = kinds.NewFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file)
				return call
			end)(told)
		end,
			add_folder = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_folder(watching.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_folder", on = on(), given = given_noted, result = result } --: is(call, Folder_add_folder)
				return call
			end)(told)
		end,
			add_file_in_pieces = own_add_file_in_pieces and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_file_in_pieces(watching.text.unwrap(given), own_told) end, kinds.Writing(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file_in_pieces", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file_in_pieces)
				return call
			end)(told)
		end or nil,
			add_link = own_add_link and function(given, told)
			local given_noted = kinds.NewLink(watcher).note(given)
			return watching.called(function(own_told) return own_add_link(kinds.NewLink(watcher).unwrap(given), own_told) end, kinds.Link(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_link", on = on(), given = given_noted, result = result } --: is(call, Folder_add_link)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, watching.text, watcher.began, function(heard)
				local call = { does = "folder.Folder.follow_changes", on = on(), heard = heard } --: is(call, Folder_follow_changes)
				return call
			end) or nil,
		} --: is(wrapped, folder.Folder)
		kept[1] = wrapped
		Folder_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.Folder }, { folder.Folder })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Folder, { Watcher }, { watching.Kind(folder.Folder, folder.Folder) })
function texts.Folder(_)
	--: is(_, folder.Folder)
	return "Folder"
end
function walks.Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	local take = visitor.Folder
	if take then take(value) end
end

function kinds.Subfolder(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.Subfolder)
		return Subfolder_originals[value] or value
	end
	--: is_function(unwrap, { folder.Subfolder }, { folder.Subfolder })
	local function wrap(value)
		--: is(value, folder.Subfolder)
		local own_list = value.list
		local own_add_file = value.add_file
		local own_add_folder = value.add_folder
		local own_add_file_in_pieces = value.add_file_in_pieces
		local own_add_link = value.add_link
		local own_follow_changes = value.follow_changes
		local own_remove_if_empty = value.remove_if_empty
		local own_rename = value.rename
		local own_move_to = value.move_to
		local kept = {} --: is(kept, List(folder.Subfolder))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "folder",
			name = value.name,
			is_same_as = watching.compared(value.is_same_as, kinds.Subfolder(watcher)),
			list = watching.listed(own_list, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "folder.Subfolder.list", on = on(), part = part, result = result } --: is(call, Subfolder_list)
				return call
			end, 1),
			add_file = function(given, told)
			local given_noted = kinds.NewFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.File(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file)
				return call
			end)(told)
		end,
			add_folder = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_folder(watching.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_folder", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_folder)
				return call
			end)(told)
		end,
			add_file_in_pieces = own_add_file_in_pieces and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_file_in_pieces(watching.text.unwrap(given), own_told) end, kinds.Writing(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file_in_pieces", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file_in_pieces)
				return call
			end)(told)
		end or nil,
			add_link = own_add_link and function(given, told)
			local given_noted = kinds.NewLink(watcher).note(given)
			return watching.called(function(own_told) return own_add_link(kinds.NewLink(watcher).unwrap(given), own_told) end, kinds.Link(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_link", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_link)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, watching.text, watcher.began, function(heard)
				local call = { does = "folder.Subfolder.follow_changes", on = on(), heard = heard } --: is(call, Subfolder_follow_changes)
				return call
			end) or nil,
			remove_if_empty = watching.called(own_remove_if_empty, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Subfolder.remove_if_empty", on = on(), result = result } --: is(call, Subfolder_remove_if_empty)
				return call
			end),
			rename = own_rename and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_rename(watching.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.rename", on = on(), given = given_noted, result = result } --: is(call, Subfolder_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.NewPlace(watcher).note(given)
			return watching.called(function(own_told) return own_move_to(kinds.NewPlace(watcher).unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.move_to", on = on(), given = given_noted, result = result } --: is(call, Subfolder_move_to)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, folder.Subfolder)
		kept[1] = wrapped
		Subfolder_originals[wrapped] = value
		Folder_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.Subfolder }, { folder.Subfolder })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Subfolder, { Watcher }, { watching.Kind(folder.Subfolder, folder.Subfolder) })
function texts.Subfolder(value)
	--: is(value, folder.Subfolder)
	return "Subfolder { name = " .. watching.quoted(value.name) .. " }"
end
function walks.Subfolder(value, visitor)
	--: is(value, folder.Subfolder)
	--: is(visitor, Visitor)
	local take = visitor.Subfolder
	if take then take(value) end
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.Link)
		return Link_originals[value] or value
	end
	--: is_function(unwrap, { folder.Link }, { folder.Link })
	local function wrap(value)
		--: is(value, folder.Link)
		local own_remove = value.remove
		local kept = {} --: is(kept, List(folder.Link))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "link",
			name = value.name,
			leads_to = value.leads_to,
			remove = watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Link.remove", on = on(), result = result } --: is(call, Link_remove)
				return call
			end),
		} --: is(wrapped, folder.Link)
		kept[1] = wrapped
		Link_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.Link }, { folder.Link })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Link, { Watcher }, { watching.Kind(folder.Link, folder.Link) })
function texts.Link(value)
	--: is(value, folder.Link)
	return "Link { name = " .. watching.quoted(value.name) .. ", leads_to = " .. watching.quoted(value.leads_to) .. " }"
end
function walks.Link(value, visitor)
	--: is(value, folder.Link)
	--: is(visitor, Visitor)
	local take = visitor.Link
	if take then take(value) end
end

function kinds.Other(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.Other)
		return Other_originals[value] or value
	end
	--: is_function(unwrap, { folder.Other }, { folder.Other })
	local function wrap(value)
		--: is(value, folder.Other)
		local own_remove = value.remove
		local kept = {} --: is(kept, List(folder.Other))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "other",
			name = value.name,
			remove = watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Other.remove", on = on(), result = result } --: is(call, Other_remove)
				return call
			end),
		} --: is(wrapped, folder.Other)
		kept[1] = wrapped
		Other_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.Other }, { folder.Other })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Other, { Watcher }, { watching.Kind(folder.Other, folder.Other) })
function texts.Other(value)
	--: is(value, folder.Other)
	return "Other { name = " .. watching.quoted(value.name) .. " }"
end
function walks.Other(value, visitor)
	--: is(value, folder.Other)
	--: is(visitor, Visitor)
	local take = visitor.Other
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.File(watcher).unwrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).unwrap(value)
		elseif value.is == "link" then return kinds.Link(watcher).unwrap(value)
		else return kinds.Other(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.File(watcher).wrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).wrap(value)
		elseif value.is == "link" then return kinds.Link(watcher).wrap(value)
		else return kinds.Other(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(folder.Entry, folder.Entry) })
function texts.Entry(value)
	--: is(value, folder.Entry)
		if value.is == "file" then return texts.File(value)
		elseif value.is == "folder" then return texts.Subfolder(value)
		elseif value.is == "link" then return texts.Link(value)
		else return texts.Other(value) end
end
function walks.Entry(value, visitor)
	--: is(value, folder.Entry)
	--: is(visitor, Visitor)
		if value.is == "file" then walks.File(value, visitor)
		elseif value.is == "folder" then walks.Subfolder(value, visitor)
		elseif value.is == "link" then walks.Link(value, visitor)
		else walks.Other(value, visitor) end
end

function M.Folder(value, watcher)
	--: is(value, folder.Folder)
	--: is(watcher, Watcher)
	return kinds.Folder(watcher).wrap(value)
end
--: is_function(M.Folder, { folder.Folder, Watcher }, { folder.Folder })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "folder.Writing.write" then
		walks.Writing(call.on, visitor)
	elseif call.does == "folder.Writing.finish" then
		walks.Writing(call.on, visitor)
		watching.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "folder.Writing.give_up" then
		walks.Writing(call.on, visitor)
	elseif call.does == "folder.File.read" then
		walks.File(call.on, visitor)
	elseif call.does == "folder.File.read_part" then
		walks.File(call.on, visitor)
	elseif call.does == "folder.File.replace" then
		walks.File(call.on, visitor)
		watching.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "folder.File.remove" then
		walks.File(call.on, visitor)
	elseif call.does == "folder.File.replace_in_pieces" then
		walks.File(call.on, visitor)
		watching.walk_result(walks.Writing)(call.result, visitor)
	elseif call.does == "folder.File.rename" then
		walks.File(call.on, visitor)
		watching.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "folder.File.move_to" then
		walks.File(call.on, visitor)
		walks.NewPlace(call.given, visitor)
		watching.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "folder.File.set_is_program" then
		walks.File(call.on, visitor)
		watching.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "folder.Folder.list" then
		walks.Folder(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Folder.add_file" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "folder.Folder.add_folder" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.Writing)(call.result, visitor)
	elseif call.does == "folder.Folder.add_link" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Folder.follow_changes" then
		walks.Folder(call.on, visitor)
	elseif call.does == "folder.Subfolder.list" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.File)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_folder" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.Writing)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_link" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Subfolder.follow_changes" then
		walks.Subfolder(call.on, visitor)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		walks.Subfolder(call.on, visitor)
	elseif call.does == "folder.Subfolder.rename" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.move_to" then
		walks.Subfolder(call.on, visitor)
		walks.NewPlace(call.given, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Link.remove" then
		walks.Link(call.on, visitor)
	else
		walks.Other(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "folder.Writing.write" then
		return texts.Writing(call.on) .. ": write(" .. watching.content_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.Writing.finish" then
		return texts.Writing(call.on) .. ": finish()" .. watching.result_text(texts.File)(call.result)
	elseif call.does == "folder.Writing.give_up" then
		return texts.Writing(call.on) .. ": give_up()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.File.read" then
		return texts.File(call.on) .. ": read()" .. watching.result_text(watching.content_text)(call.result)
	elseif call.does == "folder.File.read_part" then
		return texts.File(call.on) .. ": read_part(" .. texts.Range(call.given) .. ")" .. watching.result_text(watching.content_text)(call.result)
	elseif call.does == "folder.File.replace" then
		return texts.File(call.on) .. ": replace(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.File)(call.result)
	elseif call.does == "folder.File.remove" then
		return texts.File(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.File.replace_in_pieces" then
		return texts.File(call.on) .. ": replace_in_pieces()" .. watching.result_text(texts.Writing)(call.result)
	elseif call.does == "folder.File.rename" then
		return texts.File(call.on) .. ": rename(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.File)(call.result)
	elseif call.does == "folder.File.move_to" then
		return texts.File(call.on) .. ": move_to(" .. texts.NewPlace(call.given) .. ")" .. watching.result_text(texts.File)(call.result)
	elseif call.does == "folder.File.set_is_program" then
		return texts.File(call.on) .. ": set_is_program(" .. watching.boolean_text(call.given) .. ")" .. watching.result_text(texts.File)(call.result)
	elseif call.does == "folder.Folder.list" then
		return texts.Folder(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	elseif call.does == "folder.Folder.add_file" then
		return texts.Folder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. watching.result_text(texts.File)(call.result)
	elseif call.does == "folder.Folder.add_folder" then
		return texts.Folder(call.on) .. ": add_folder(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return texts.Folder(call.on) .. ": add_file_in_pieces(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Writing)(call.result)
	elseif call.does == "folder.Folder.add_link" then
		return texts.Folder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. watching.result_text(texts.Link)(call.result)
	elseif call.does == "folder.Folder.follow_changes" then
		return texts.Folder(call.on) .. ": follow_changes()" .. watching.heard_text(watching.quoted)(call.heard)
	elseif call.does == "folder.Subfolder.list" then
		return texts.Subfolder(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	elseif call.does == "folder.Subfolder.add_file" then
		return texts.Subfolder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. watching.result_text(texts.File)(call.result)
	elseif call.does == "folder.Subfolder.add_folder" then
		return texts.Subfolder(call.on) .. ": add_folder(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return texts.Subfolder(call.on) .. ": add_file_in_pieces(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Writing)(call.result)
	elseif call.does == "folder.Subfolder.add_link" then
		return texts.Subfolder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. watching.result_text(texts.Link)(call.result)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return texts.Subfolder(call.on) .. ": follow_changes()" .. watching.heard_text(watching.quoted)(call.heard)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return texts.Subfolder(call.on) .. ": remove_if_empty()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.Subfolder.rename" then
		return texts.Subfolder(call.on) .. ": rename(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.move_to" then
		return texts.Subfolder(call.on) .. ": move_to(" .. texts.NewPlace(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Link.remove" then
		return texts.Link(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Other(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
