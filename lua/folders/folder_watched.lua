-- From lua/folders/folder.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local folder = require("folders.folder")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "NewFile.content", "NewFileWriting.write", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read", "Writing.write")
--: NewFile = { name = String, content = watching.Content }
--: NewFileWriting_write = { does = "folder.NewFileWriting.write", on = folder.NewFileWriting, given = watching.Content, result = Optional(results.Result(results.Nothing)) }
--: NewFileWriting_finish = { does = "folder.NewFileWriting.finish", on = folder.NewFileWriting, result = Optional(results.Result(folder.PlacedFile)) }
--: NewFileWriting_give_up = { does = "folder.NewFileWriting.give_up", on = folder.NewFileWriting, result = Optional(results.Result(results.Nothing)) }
--: PlacedFile_remove = { does = "folder.PlacedFile.remove", on = folder.PlacedFile, result = Optional(results.Result(results.Nothing)) }
--: PlacedFile_rename = { does = "folder.PlacedFile.rename", on = folder.PlacedFile, given = String, result = Optional(results.Result(folder.PlacedFile)) }
--: PlacedFile_move_to = { does = "folder.PlacedFile.move_to", on = folder.PlacedFile, given = folder.NewPlace, result = Optional(results.Result(folder.PlacedFile)) }
--: PlacedFile_make_separate = { does = "folder.PlacedFile.make_separate", on = folder.PlacedFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Folder_list = { does = "folder.Folder.list", on = folder.Folder, part = Number, result = Optional(results.Result(watching.SomeOf(folder.Entry))) }
--: Folder_find_one = { does = "folder.Folder.find_one", on = folder.Folder, given = String, result = Optional(results.Result(Optional(folder.Entry))) }
--: Folder_add_file = { does = "folder.Folder.add_file", on = folder.Folder, given = NewFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Folder_add_file_in_pieces = { does = "folder.Folder.add_file_in_pieces", on = folder.Folder, given = folder.ComingFile, result = Optional(results.Result(folder.NewFileWriting)) }
--: Folder_add_same_file = { does = "folder.Folder.add_same_file", on = folder.Folder, given = folder.NewPlaceOfFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Folder_add_folder = { does = "folder.Folder.add_folder", on = folder.Folder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Folder_add_link = { does = "folder.Folder.add_link", on = folder.Folder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Folder_follow_changes = { does = "folder.Folder.follow_changes", on = folder.Folder, heard = Optional(watching.Heard(String)) }
--: Subfolder_remove_if_empty = { does = "folder.Subfolder.remove_if_empty", on = folder.Subfolder, result = Optional(results.Result(results.Nothing)) }
--: Subfolder_rename = { does = "folder.Subfolder.rename", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_move_to = { does = "folder.Subfolder.move_to", on = folder.Subfolder, given = folder.NewPlace, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_list = { does = "folder.Subfolder.list", on = folder.Subfolder, part = Number, result = Optional(results.Result(watching.SomeOf(folder.Entry))) }
--: Subfolder_find_one = { does = "folder.Subfolder.find_one", on = folder.Subfolder, given = String, result = Optional(results.Result(Optional(folder.Entry))) }
--: Subfolder_add_file = { does = "folder.Subfolder.add_file", on = folder.Subfolder, given = NewFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Subfolder_add_file_in_pieces = { does = "folder.Subfolder.add_file_in_pieces", on = folder.Subfolder, given = folder.ComingFile, result = Optional(results.Result(folder.NewFileWriting)) }
--: Subfolder_add_same_file = { does = "folder.Subfolder.add_same_file", on = folder.Subfolder, given = folder.NewPlaceOfFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Subfolder_add_folder = { does = "folder.Subfolder.add_folder", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_add_link = { does = "folder.Subfolder.add_link", on = folder.Subfolder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Subfolder_follow_changes = { does = "folder.Subfolder.follow_changes", on = folder.Subfolder, heard = Optional(watching.Heard(String)) }
--: Link_remove = { does = "folder.Link.remove", on = folder.Link, result = Optional(results.Result(results.Nothing)) }
--: Other_remove = { does = "folder.Other.remove", on = folder.Other, result = Optional(results.Result(results.Nothing)) }
--: InAnother_remove_if_empty = { does = "folder.InAnother.remove_if_empty", on = folder.InAnother, result = Optional(results.Result(results.Nothing)) }
--: InAnother_rename = { does = "folder.InAnother.rename", on = folder.InAnother, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: InAnother_move_to = { does = "folder.InAnother.move_to", on = folder.InAnother, given = folder.NewPlace, result = Optional(results.Result(folder.Subfolder)) }
--: Call = OneOf(NewFileWriting_write, NewFileWriting_finish, NewFileWriting_give_up, PlacedFile_remove, PlacedFile_rename, PlacedFile_move_to, PlacedFile_make_separate, Folder_list, Folder_find_one, Folder_add_file, Folder_add_file_in_pieces, Folder_add_same_file, Folder_add_folder, Folder_add_link, Folder_follow_changes, Subfolder_remove_if_empty, Subfolder_rename, Subfolder_move_to, Subfolder_list, Subfolder_find_one, Subfolder_add_file, Subfolder_add_file_in_pieces, Subfolder_add_same_file, Subfolder_add_folder, Subfolder_add_link, Subfolder_follow_changes, Link_remove, Other_remove, InAnother_remove_if_empty, InAnother_rename, InAnother_move_to, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_give_up, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), Other = Optional(Function({ folder.Other }, {})), InAnother = Optional(Function({ folder.InAnother }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local NewFileWriting_originals = weak_map() --: is(NewFileWriting_originals, Map(folder.NewFileWriting, folder.NewFileWriting))
local PlacedFile_originals = weak_map() --: is(PlacedFile_originals, Map(folder.PlacedFile, folder.PlacedFile))
local Folder_originals = weak_map() --: is(Folder_originals, Map(folder.Folder, folder.Folder))
local Subfolder_originals = weak_map() --: is(Subfolder_originals, Map(folder.Subfolder, folder.Subfolder))
local Link_originals = weak_map() --: is(Link_originals, Map(folder.Link, folder.Link))
local Other_originals = weak_map() --: is(Other_originals, Map(folder.Other, folder.Other))
local InAnother_originals = weak_map() --: is(InAnother_originals, Map(folder.InAnother, folder.InAnother))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(property_watcher, { Watcher }, { property_watched.Watcher })
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText }
end
--: is_function(property_visitor, { Visitor }, { property_watched.Visitor })

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(file_watcher, { Watcher }, { file_watched.Watcher })
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
--: is_function(file_visitor, { Visitor }, { file_watched.Visitor })
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	file_watched.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	return file_watched.kinds.File(file_watcher(watcher))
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
	return watching.fields("NewFile", watching.field("name", watching.quoted(value.name)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.ComingFile(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ComingFile, { Watcher }, { watching.Kind(folder.ComingFile, folder.ComingFile) })
function texts.ComingFile(value)
	--: is(value, folder.ComingFile)
	return watching.fields("ComingFile", watching.field("name", watching.quoted(value.name)) .. watching.field("size_bytes", watching.optional_text(watching.number_text)(value.size_bytes)))
end

function kinds.NewLink(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NewLink, { Watcher }, { watching.Kind(folder.NewLink, folder.NewLink) })
function texts.NewLink(value)
	--: is(value, folder.NewLink)
	return watching.fields("NewLink", watching.field("name", watching.quoted(value.name)) .. watching.field("leads_to", watching.quoted(value.leads_to)))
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
	return watching.fields("NewPlace", watching.field("folder", texts.Folder(value.folder)) .. watching.field("name", watching.quoted(value.name)))
end
function walks.NewPlace(value, visitor)
	--: is(value, folder.NewPlace)
	--: is(visitor, Visitor)
	walks.Folder(value.folder, visitor)
end

function kinds.NewPlaceOfFile(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.NewPlaceOfFile)
		return { file = kind_file_File(watcher).unwrap(value.file), name = value.name }
	end
	--: is_function(unwrap, { folder.NewPlaceOfFile }, { folder.NewPlaceOfFile })
	local function wrap(value)
		--: is(value, folder.NewPlaceOfFile)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			name = value.name,
		}
	end
	--: is_function(wrap, { folder.NewPlaceOfFile }, { folder.NewPlaceOfFile })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NewPlaceOfFile, { Watcher }, { watching.Kind(folder.NewPlaceOfFile, folder.NewPlaceOfFile) })
function texts.NewPlaceOfFile(value)
	--: is(value, folder.NewPlaceOfFile)
	return watching.fields("NewPlaceOfFile", watching.field("file", file_watched.texts.File(value.file)) .. watching.field("name", watching.quoted(value.name)))
end
function walks.NewPlaceOfFile(value, visitor)
	--: is(value, folder.NewPlaceOfFile)
	--: is(visitor, Visitor)
	walk_file_File(value.file, visitor)
end

function kinds.NewFileWriting(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.NewFileWriting)
		return NewFileWriting_originals[value] or value
	end
	--: is_function(unwrap, { folder.NewFileWriting }, { folder.NewFileWriting })
	local function wrap(value)
		--: is(value, folder.NewFileWriting)
		local own_write = value.write
		local own_finish = value.finish
		local own_give_up = value.give_up
		local kept = {} --: is(kept, List(folder.NewFileWriting))
		local function on() return kept[1] or value end
		local wrapped = {
			write = function(given, told)
			local given_noted = watching.content(keeps(watcher, "NewFileWriting.write")).note(given)
			return watching.called(function(own_told) return own_write(watching.content(keeps(watcher, "NewFileWriting.write")).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.NewFileWriting.write", on = on(), given = given_noted, result = result } --: is(call, NewFileWriting_write)
				return call
			end)(told)
		end,
			finish = watching.called(own_finish, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.NewFileWriting.finish", on = on(), result = result } --: is(call, NewFileWriting_finish)
				return call
			end),
			give_up = watching.called(own_give_up, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.NewFileWriting.give_up", on = on(), result = result } --: is(call, NewFileWriting_give_up)
				return call
			end),
		} --: is(wrapped, folder.NewFileWriting)
		kept[1] = wrapped
		NewFileWriting_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.NewFileWriting }, { folder.NewFileWriting })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.NewFileWriting, { Watcher }, { watching.Kind(folder.NewFileWriting, folder.NewFileWriting) })
function texts.NewFileWriting(_)
	--: is(_, folder.NewFileWriting)
	return "NewFileWriting"
end
function walks.NewFileWriting(value, visitor)
	--: is(value, folder.NewFileWriting)
	--: is(visitor, Visitor)
	local take = visitor.NewFileWriting
	if take then take(value) end
end

function kinds.PlacedFile(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.PlacedFile)
		return PlacedFile_originals[value] or value
	end
	--: is_function(unwrap, { folder.PlacedFile }, { folder.PlacedFile })
	local function wrap(value)
		--: is(value, folder.PlacedFile)
		local own_remove = value.remove
		local own_rename = value.rename
		local own_move_to = value.move_to
		local own_make_separate = value.make_separate
		local kept = {} --: is(kept, List(folder.PlacedFile))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "file",
			is_hidden = value.is_hidden,
			told_by = value.told_by,
			name = value.name,
			file = kind_file_File(watcher).wrap(value.file),
			is_same_place = watching.compared(value.is_same_place, kinds.PlacedFile(watcher)),
			count_places = value.count_places,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.PlacedFile.remove", on = on(), result = result } --: is(call, PlacedFile_remove)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_rename(watching.text.unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.PlacedFile.rename", on = on(), given = given_noted, result = result } --: is(call, PlacedFile_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.NewPlace(watcher).note(given)
			return watching.called(function(own_told) return own_move_to(kinds.NewPlace(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.PlacedFile.move_to", on = on(), given = given_noted, result = result } --: is(call, PlacedFile_move_to)
				return call
			end)(told)
		end or nil,
			make_separate = own_make_separate and watching.called(own_make_separate, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.PlacedFile.make_separate", on = on(), result = result } --: is(call, PlacedFile_make_separate)
				return call
			end) or nil,
		} --: is(wrapped, folder.PlacedFile)
		kept[1] = wrapped
		PlacedFile_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.PlacedFile }, { folder.PlacedFile })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.PlacedFile, { Watcher }, { watching.Kind(folder.PlacedFile, folder.PlacedFile) })
function texts.PlacedFile(value)
	--: is(value, folder.PlacedFile)
	return watching.fields("PlacedFile", watching.field("is_hidden", watching.optional_text(watching.boolean_text)(value.is_hidden)) .. watching.field("told_by", watching.quoted(value.told_by)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("file", file_watched.texts.File(value.file)) .. watching.field("count_places", watching.optional_text(watching.number_text)(value.count_places)))
end
function walks.PlacedFile(value, visitor)
	--: is(value, folder.PlacedFile)
	--: is(visitor, Visitor)
	local take = visitor.PlacedFile
	if take then take(value) end
	walk_file_File(value.file, visitor)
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
		local own_find_one = value.find_one
		local own_add_file = value.add_file
		local own_add_file_in_pieces = value.add_file_in_pieces
		local own_add_same_file = value.add_same_file
		local own_add_folder = value.add_folder
		local own_add_link = value.add_link
		local own_follow_changes = value.follow_changes
		local kept = {} --: is(kept, List(folder.Folder))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.listed(own_list, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "folder.Folder.list", on = on(), part = part, result = result } --: is(call, Folder_list)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "folder.Folder.find_one", on = on(), given = given_noted, result = result } --: is(call, Folder_find_one)
				return call
			end)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_pieces = own_add_file_in_pieces and function(given, told)
			local given_noted = kinds.ComingFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file_in_pieces(kinds.ComingFile(watcher).unwrap(given), own_told) end, kinds.NewFileWriting(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file_in_pieces", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file_in_pieces)
				return call
			end)(told)
		end or nil,
			add_same_file = own_add_same_file and function(given, told)
			local given_noted = kinds.NewPlaceOfFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_same_file(kinds.NewPlaceOfFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_same_file", on = on(), given = given_noted, result = result } --: is(call, Folder_add_same_file)
				return call
			end)(told)
		end or nil,
			add_folder = own_add_folder and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_folder(watching.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_folder", on = on(), given = given_noted, result = result } --: is(call, Folder_add_folder)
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

function kinds.ToMove(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ToMove, { Watcher }, { watching.Kind(folder.ToMove, folder.ToMove) })
function texts.ToMove(value)
	--: is(value, folder.ToMove)
	return watching.fields("ToMove", watching.field("name", watching.quoted(value.name)) .. watching.field("mark", watching.quoted(value.mark)) .. watching.field("to_name", watching.quoted(value.to_name)))
end

function kinds.MovedItem(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.MovedItem, { Watcher }, { watching.Kind(folder.MovedItem, folder.MovedItem) })
function texts.MovedItem(value)
	--: is(value, folder.MovedItem)
	return watching.fields("MovedItem", watching.field("name", watching.quoted(value.name)) .. watching.field("mark", watching.quoted(value.mark)))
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
		local own_remove_if_empty = value.remove_if_empty
		local own_rename = value.rename
		local own_move_to = value.move_to
		local own_list = value.list
		local own_find_one = value.find_one
		local own_add_file = value.add_file
		local own_add_file_in_pieces = value.add_file_in_pieces
		local own_add_same_file = value.add_same_file
		local own_add_folder = value.add_folder
		local own_add_link = value.add_link
		local own_follow_changes = value.follow_changes
		local kept = {} --: is(kept, List(folder.Subfolder))
		local function on() return kept[1] or value end
		local wrapped = {
			is = "folder",
			is_hidden = value.is_hidden,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			told_by = value.told_by,
			name = value.name,
			is_same_as = watching.compared(value.is_same_as, kinds.Subfolder(watcher)),
			is_same_place = watching.compared(value.is_same_place, kinds.Subfolder(watcher)),
			remove_if_empty = own_remove_if_empty and watching.called(own_remove_if_empty, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Subfolder.remove_if_empty", on = on(), result = result } --: is(call, Subfolder_remove_if_empty)
				return call
			end) or nil,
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
			list = watching.listed(own_list, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "folder.Subfolder.list", on = on(), part = part, result = result } --: is(call, Subfolder_list)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "folder.Subfolder.find_one", on = on(), given = given_noted, result = result } --: is(call, Subfolder_find_one)
				return call
			end)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_pieces = own_add_file_in_pieces and function(given, told)
			local given_noted = kinds.ComingFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_file_in_pieces(kinds.ComingFile(watcher).unwrap(given), own_told) end, kinds.NewFileWriting(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file_in_pieces", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file_in_pieces)
				return call
			end)(told)
		end or nil,
			add_same_file = own_add_same_file and function(given, told)
			local given_noted = kinds.NewPlaceOfFile(watcher).note(given)
			return watching.called(function(own_told) return own_add_same_file(kinds.NewPlaceOfFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_same_file", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_same_file)
				return call
			end)(told)
		end or nil,
			add_folder = own_add_folder and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_folder(watching.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_folder", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_folder)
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
	return watching.fields("Subfolder", watching.field("is_hidden", watching.optional_text(watching.boolean_text)(value.is_hidden)) .. watching.field("changed_at_unix_seconds", watching.optional_text(watching.number_text)(value.changed_at_unix_seconds)) .. watching.field("told_by", watching.quoted(value.told_by)) .. watching.field("name", watching.quoted(value.name)))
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
			is_hidden = value.is_hidden,
			told_by = value.told_by,
			name = value.name,
			leads_to = value.leads_to,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Link.remove", on = on(), result = result } --: is(call, Link_remove)
				return call
			end) or nil,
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
	return watching.fields("Link", watching.field("is_hidden", watching.optional_text(watching.boolean_text)(value.is_hidden)) .. watching.field("told_by", watching.quoted(value.told_by)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("leads_to", watching.quoted(value.leads_to)))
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
			is_hidden = value.is_hidden,
			told_by = value.told_by,
			name = value.name,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.Other.remove", on = on(), result = result } --: is(call, Other_remove)
				return call
			end) or nil,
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
	return watching.fields("Other", watching.field("is_hidden", watching.optional_text(watching.boolean_text)(value.is_hidden)) .. watching.field("told_by", watching.quoted(value.told_by)) .. watching.field("name", watching.quoted(value.name)))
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
		if value.is == "file" then return kinds.PlacedFile(watcher).unwrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).unwrap(value)
		elseif value.is == "link" then return kinds.Link(watcher).unwrap(value)
		else return kinds.Other(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, folder.Entry)
		if value.is == "file" then return kinds.PlacedFile(watcher).wrap(value)
		elseif value.is == "folder" then return kinds.Subfolder(watcher).wrap(value)
		elseif value.is == "link" then return kinds.Link(watcher).wrap(value)
		else return kinds.Other(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(folder.Entry, folder.Entry) })
function texts.Entry(value)
	--: is(value, folder.Entry)
		if value.is == "file" then return texts.PlacedFile(value)
		elseif value.is == "folder" then return texts.Subfolder(value)
		elseif value.is == "link" then return texts.Link(value)
		else return texts.Other(value) end
end
function walks.Entry(value, visitor)
	--: is(value, folder.Entry)
	--: is(visitor, Visitor)
		if value.is == "file" then walks.PlacedFile(value, visitor)
		elseif value.is == "folder" then walks.Subfolder(value, visitor)
		elseif value.is == "link" then walks.Link(value, visitor)
		else walks.Other(value, visitor) end
end

function kinds.InAnother(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, folder.InAnother)
		return InAnother_originals[value] or value
	end
	--: is_function(unwrap, { folder.InAnother }, { folder.InAnother })
	local function wrap(value)
		--: is(value, folder.InAnother)
		local own_remove_if_empty = value.remove_if_empty
		local own_rename = value.rename
		local own_move_to = value.move_to
		local kept = {} --: is(kept, List(folder.InAnother))
		local function on() return kept[1] or value end
		local wrapped = {
			is_hidden = value.is_hidden,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			told_by = value.told_by,
			is_same_as = watching.compared(value.is_same_as, kinds.Subfolder(watcher)),
			is_same_place = watching.compared(value.is_same_place, kinds.Subfolder(watcher)),
			remove_if_empty = own_remove_if_empty and watching.called(own_remove_if_empty, watching.nothing, watcher.began, function(result)
				local call = { does = "folder.InAnother.remove_if_empty", on = on(), result = result } --: is(call, InAnother_remove_if_empty)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_rename(watching.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.InAnother.rename", on = on(), given = given_noted, result = result } --: is(call, InAnother_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.NewPlace(watcher).note(given)
			return watching.called(function(own_told) return own_move_to(kinds.NewPlace(watcher).unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.InAnother.move_to", on = on(), given = given_noted, result = result } --: is(call, InAnother_move_to)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, folder.InAnother)
		kept[1] = wrapped
		InAnother_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { folder.InAnother }, { folder.InAnother })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.InAnother, { Watcher }, { watching.Kind(folder.InAnother, folder.InAnother) })
function texts.InAnother(value)
	--: is(value, folder.InAnother)
	return watching.fields("InAnother", watching.field("is_hidden", watching.optional_text(watching.boolean_text)(value.is_hidden)) .. watching.field("changed_at_unix_seconds", watching.optional_text(watching.number_text)(value.changed_at_unix_seconds)) .. watching.field("told_by", watching.quoted(value.told_by)))
end
function walks.InAnother(value, visitor)
	--: is(value, folder.InAnother)
	--: is(visitor, Visitor)
	local take = visitor.InAnother
	if take then take(value) end
end

function M.NewFileWriting(value, watcher)
	--: is(value, folder.NewFileWriting)
	--: is(watcher, Watcher)
	return kinds.NewFileWriting(watcher).wrap(value)
end
--: is_function(M.NewFileWriting, { folder.NewFileWriting, Watcher }, { folder.NewFileWriting })

function M.PlacedFile(value, watcher)
	--: is(value, folder.PlacedFile)
	--: is(watcher, Watcher)
	return kinds.PlacedFile(watcher).wrap(value)
end
--: is_function(M.PlacedFile, { folder.PlacedFile, Watcher }, { folder.PlacedFile })

function M.Folder(value, watcher)
	--: is(value, folder.Folder)
	--: is(watcher, Watcher)
	return kinds.Folder(watcher).wrap(value)
end
--: is_function(M.Folder, { folder.Folder, Watcher }, { folder.Folder })

function M.Subfolder(value, watcher)
	--: is(value, folder.Subfolder)
	--: is(watcher, Watcher)
	return kinds.Subfolder(watcher).wrap(value)
end
--: is_function(M.Subfolder, { folder.Subfolder, Watcher }, { folder.Subfolder })

function M.Link(value, watcher)
	--: is(value, folder.Link)
	--: is(watcher, Watcher)
	return kinds.Link(watcher).wrap(value)
end
--: is_function(M.Link, { folder.Link, Watcher }, { folder.Link })

function M.Other(value, watcher)
	--: is(value, folder.Other)
	--: is(watcher, Watcher)
	return kinds.Other(watcher).wrap(value)
end
--: is_function(M.Other, { folder.Other, Watcher }, { folder.Other })

function M.InAnother(value, watcher)
	--: is(value, folder.InAnother)
	--: is(watcher, Watcher)
	return kinds.InAnother(watcher).wrap(value)
end
--: is_function(M.InAnother, { folder.InAnother, Watcher }, { folder.InAnother })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.give_up" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.write" then
		walks.NewFileWriting(call.on, visitor)
	elseif call.does == "folder.NewFileWriting.finish" then
		walks.NewFileWriting(call.on, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.NewFileWriting.give_up" then
		walks.NewFileWriting(call.on, visitor)
	elseif call.does == "folder.PlacedFile.remove" then
		walks.PlacedFile(call.on, visitor)
	elseif call.does == "folder.PlacedFile.rename" then
		walks.PlacedFile(call.on, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.PlacedFile.move_to" then
		walks.PlacedFile(call.on, visitor)
		walks.NewPlace(call.given, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.PlacedFile.make_separate" then
		walks.PlacedFile(call.on, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Folder.list" then
		walks.Folder(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Folder.find_one" then
		walks.Folder(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Folder.add_file" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.NewFileWriting)(call.result, visitor)
	elseif call.does == "folder.Folder.add_same_file" then
		walks.Folder(call.on, visitor)
		walks.NewPlaceOfFile(call.given, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Folder.add_folder" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Folder.add_link" then
		walks.Folder(call.on, visitor)
		watching.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Folder.follow_changes" then
		walks.Folder(call.on, visitor)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		walks.Subfolder(call.on, visitor)
	elseif call.does == "folder.Subfolder.rename" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.move_to" then
		walks.Subfolder(call.on, visitor)
		walks.NewPlace(call.given, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.list" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Subfolder.find_one" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.NewFileWriting)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_same_file" then
		walks.Subfolder(call.on, visitor)
		walks.NewPlaceOfFile(call.given, visitor)
		watching.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_folder" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_link" then
		walks.Subfolder(call.on, visitor)
		watching.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Subfolder.follow_changes" then
		walks.Subfolder(call.on, visitor)
	elseif call.does == "folder.Link.remove" then
		walks.Link(call.on, visitor)
	elseif call.does == "folder.Other.remove" then
		walks.Other(call.on, visitor)
	elseif call.does == "folder.InAnother.remove_if_empty" then
		walks.InAnother(call.on, visitor)
	elseif call.does == "folder.InAnother.rename" then
		walks.InAnother(call.on, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	else
		walks.InAnother(call.on, visitor)
		walks.NewPlace(call.given, visitor)
		watching.walk_result(walks.Subfolder)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.give_up" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_watched.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.write" then
		return texts.NewFileWriting(call.on) .. ": write(" .. watching.content_text(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.NewFileWriting.finish" then
		return texts.NewFileWriting(call.on) .. ": finish()" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.NewFileWriting.give_up" then
		return texts.NewFileWriting(call.on) .. ": give_up()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.PlacedFile.remove" then
		return texts.PlacedFile(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.PlacedFile.rename" then
		return texts.PlacedFile(call.on) .. ": rename(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.PlacedFile.move_to" then
		return texts.PlacedFile(call.on) .. ": move_to(" .. texts.NewPlace(call.given) .. ")" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.PlacedFile.make_separate" then
		return texts.PlacedFile(call.on) .. ": make_separate()" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Folder.list" then
		return texts.Folder(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	elseif call.does == "folder.Folder.find_one" then
		return texts.Folder(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Entry))(call.result)
	elseif call.does == "folder.Folder.add_file" then
		return texts.Folder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return texts.Folder(call.on) .. ": add_file_in_pieces(" .. texts.ComingFile(call.given) .. ")" .. watching.result_text(texts.NewFileWriting)(call.result)
	elseif call.does == "folder.Folder.add_same_file" then
		return texts.Folder(call.on) .. ": add_same_file(" .. texts.NewPlaceOfFile(call.given) .. ")" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Folder.add_folder" then
		return texts.Folder(call.on) .. ": add_folder(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Folder.add_link" then
		return texts.Folder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. watching.result_text(texts.Link)(call.result)
	elseif call.does == "folder.Folder.follow_changes" then
		return texts.Folder(call.on) .. ": follow_changes()" .. watching.heard_text(watching.quoted)(call.heard)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return texts.Subfolder(call.on) .. ": remove_if_empty()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.Subfolder.rename" then
		return texts.Subfolder(call.on) .. ": rename(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.move_to" then
		return texts.Subfolder(call.on) .. ": move_to(" .. texts.NewPlace(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.list" then
		return texts.Subfolder(call.on) .. ": list(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	elseif call.does == "folder.Subfolder.find_one" then
		return texts.Subfolder(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Entry))(call.result)
	elseif call.does == "folder.Subfolder.add_file" then
		return texts.Subfolder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return texts.Subfolder(call.on) .. ": add_file_in_pieces(" .. texts.ComingFile(call.given) .. ")" .. watching.result_text(texts.NewFileWriting)(call.result)
	elseif call.does == "folder.Subfolder.add_same_file" then
		return texts.Subfolder(call.on) .. ": add_same_file(" .. texts.NewPlaceOfFile(call.given) .. ")" .. watching.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Subfolder.add_folder" then
		return texts.Subfolder(call.on) .. ": add_folder(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.add_link" then
		return texts.Subfolder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. watching.result_text(texts.Link)(call.result)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return texts.Subfolder(call.on) .. ": follow_changes()" .. watching.heard_text(watching.quoted)(call.heard)
	elseif call.does == "folder.Link.remove" then
		return texts.Link(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.Other.remove" then
		return texts.Other(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.InAnother.remove_if_empty" then
		return texts.InAnother(call.on) .. ": remove_if_empty()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "folder.InAnother.rename" then
		return texts.InAnother(call.on) .. ": rename(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	else
		return texts.InAnother(call.on) .. ": move_to(" .. texts.NewPlace(call.given) .. ")" .. watching.result_text(texts.Subfolder)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
