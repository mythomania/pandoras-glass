-- From lua/folders/folder.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local folder = require("folders.folder")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "NewFile.content", "NewFileWriting.write", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read", "Writing.write")
--: NewFile = { name = String, content = call_observer.Content }
--: NewFileWriting_write = { does = "folder.NewFileWriting.write", on = folder.NewFileWriting, given = call_observer.Content, result = Optional(results.Result(results.NoValue)) }
--: NewFileWriting_finish = { does = "folder.NewFileWriting.finish", on = folder.NewFileWriting, result = Optional(results.Result(folder.PlacedFile)) }
--: NewFileWriting_cancel = { does = "folder.NewFileWriting.cancel", on = folder.NewFileWriting, result = Optional(results.Result(results.NoValue)) }
--: PlacedFile_remove = { does = "folder.PlacedFile.remove", on = folder.PlacedFile, result = Optional(results.Result(results.NoValue)) }
--: PlacedFile_rename = { does = "folder.PlacedFile.rename", on = folder.PlacedFile, given = String, result = Optional(results.Result(folder.PlacedFile)) }
--: PlacedFile_move_to = { does = "folder.PlacedFile.move_to", on = folder.PlacedFile, given = folder.EntryDestination, result = Optional(results.Result(folder.PlacedFile)) }
--: PlacedFile_make_separate = { does = "folder.PlacedFile.make_separate", on = folder.PlacedFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Folder_list = { does = "folder.Folder.list", on = folder.Folder, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(folder.Entry))) }
--: Folder_find_one = { does = "folder.Folder.find_one", on = folder.Folder, given = String, result = Optional(results.Result(Optional(folder.Entry))) }
--: Folder_add_file = { does = "folder.Folder.add_file", on = folder.Folder, given = NewFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Folder_add_file_in_pieces = { does = "folder.Folder.add_file_in_pieces", on = folder.Folder, given = folder.ComingFile, result = Optional(results.Result(folder.NewFileWriting)) }
--: Folder_add_same_file = { does = "folder.Folder.add_same_file", on = folder.Folder, given = folder.NewPlaceOfFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Folder_add_folder = { does = "folder.Folder.add_folder", on = folder.Folder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Folder_add_link = { does = "folder.Folder.add_link", on = folder.Folder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Folder_follow_changes = { does = "folder.Folder.follow_changes", on = folder.Folder, heard = Optional(call_observer.SubscriptionEvent(String)) }
--: Subfolder_remove_if_empty = { does = "folder.Subfolder.remove_if_empty", on = folder.Subfolder, result = Optional(results.Result(results.NoValue)) }
--: Subfolder_rename = { does = "folder.Subfolder.rename", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_move_to = { does = "folder.Subfolder.move_to", on = folder.Subfolder, given = folder.EntryDestination, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_list = { does = "folder.Subfolder.list", on = folder.Subfolder, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(folder.Entry))) }
--: Subfolder_find_one = { does = "folder.Subfolder.find_one", on = folder.Subfolder, given = String, result = Optional(results.Result(Optional(folder.Entry))) }
--: Subfolder_add_file = { does = "folder.Subfolder.add_file", on = folder.Subfolder, given = NewFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Subfolder_add_file_in_pieces = { does = "folder.Subfolder.add_file_in_pieces", on = folder.Subfolder, given = folder.ComingFile, result = Optional(results.Result(folder.NewFileWriting)) }
--: Subfolder_add_same_file = { does = "folder.Subfolder.add_same_file", on = folder.Subfolder, given = folder.NewPlaceOfFile, result = Optional(results.Result(folder.PlacedFile)) }
--: Subfolder_add_folder = { does = "folder.Subfolder.add_folder", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_add_link = { does = "folder.Subfolder.add_link", on = folder.Subfolder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Subfolder_follow_changes = { does = "folder.Subfolder.follow_changes", on = folder.Subfolder, heard = Optional(call_observer.SubscriptionEvent(String)) }
--: Link_remove = { does = "folder.Link.remove", on = folder.Link, result = Optional(results.Result(results.NoValue)) }
--: OtherEntry_remove = { does = "folder.OtherEntry.remove", on = folder.OtherEntry, result = Optional(results.Result(results.NoValue)) }
--: SubfolderOnlyFields_remove_if_empty = { does = "folder.SubfolderOnlyFields.remove_if_empty", on = folder.SubfolderOnlyFields, result = Optional(results.Result(results.NoValue)) }
--: SubfolderOnlyFields_rename = { does = "folder.SubfolderOnlyFields.rename", on = folder.SubfolderOnlyFields, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: SubfolderOnlyFields_move_to = { does = "folder.SubfolderOnlyFields.move_to", on = folder.SubfolderOnlyFields, given = folder.EntryDestination, result = Optional(results.Result(folder.Subfolder)) }
--: Call = OneOf(NewFileWriting_write, NewFileWriting_finish, NewFileWriting_cancel, PlacedFile_remove, PlacedFile_rename, PlacedFile_move_to, PlacedFile_make_separate, Folder_list, Folder_find_one, Folder_add_file, Folder_add_file_in_pieces, Folder_add_same_file, Folder_add_folder, Folder_add_link, Folder_follow_changes, Subfolder_remove_if_empty, Subfolder_rename, Subfolder_move_to, Subfolder_list, Subfolder_find_one, Subfolder_add_file, Subfolder_add_file_in_pieces, Subfolder_add_same_file, Subfolder_add_folder, Subfolder_add_link, Subfolder_follow_changes, Link_remove, OtherEntry_remove, SubfolderOnlyFields_remove_if_empty, SubfolderOnlyFields_rename, SubfolderOnlyFields_move_to, property_observer.Call, file_observer.Writing_write, file_observer.Writing_finish, file_observer.Writing_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_pieces, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local NewFileWriting_originals = weak_map() --: is(NewFileWriting_originals, Map(folder.NewFileWriting, folder.NewFileWriting))
local PlacedFile_originals = weak_map() --: is(PlacedFile_originals, Map(folder.PlacedFile, folder.PlacedFile))
local Folder_originals = weak_map() --: is(Folder_originals, Map(folder.Folder, folder.Folder))
local Subfolder_originals = weak_map() --: is(Subfolder_originals, Map(folder.Subfolder, folder.Subfolder))
local Link_originals = weak_map() --: is(Link_originals, Map(folder.Link, folder.Link))
local OtherEntry_originals = weak_map() --: is(OtherEntry_originals, Map(folder.OtherEntry, folder.OtherEntry))
local SubfolderOnlyFields_originals = weak_map() --: is(SubfolderOnlyFields_originals, Map(folder.SubfolderOnlyFields, folder.SubfolderOnlyFields))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end
local function walk_file_File(value, visitor)
	--: is(value, file.File)
	--: is(visitor, Visitor)
	--: returns()
	file_observer.walks.File(value, file_visitor(visitor))
end
local function kind_file_File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(file.File, file.File))
	return file_observer.kinds.File(file_watcher(watcher))
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewFile, NewFile))
	local function create_observed_value(value)
		--: is(value, folder.NewFile)
		--: returns(NewFile)
		local own = { name = value.name, content = call_observer.content(keeps(watcher, "NewFile.content")).create_observed_value(value.content) } --: is(own, NewFile)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewFile(value)
	--: is(value, NewFile)
	--: returns(String)
	return call_observer.fields("NewFile", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("content", call_observer.content_text(value.content)))
end

function kinds.ComingFile(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.ComingFile, folder.ComingFile))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ComingFile(value)
	--: is(value, folder.ComingFile)
	--: returns(String)
	return call_observer.fields("ComingFile", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("size_bytes", call_observer.optional_text(call_observer.number_text)(value.size_bytes)))
end

function kinds.NewLink(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewLink, folder.NewLink))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NewLink(value)
	--: is(value, folder.NewLink)
	--: returns(String)
	return call_observer.fields("NewLink", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("link_target", call_observer.quoted(value.link_target)))
end

function kinds.EntryDestination(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.EntryDestination, folder.EntryDestination))
	local function unwrap(value)
		--: is(value, folder.EntryDestination)
		--: returns(folder.EntryDestination)
		return { folder = kinds.Folder(watcher).unwrap(value.folder), name = value.name }
	end
	local function wrap(value)
		--: is(value, folder.EntryDestination)
		--: returns(folder.EntryDestination)
		return {
			folder = kinds.Folder(watcher).wrap(value.folder),
			name = value.name,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.EntryDestination(value)
	--: is(value, folder.EntryDestination)
	--: returns(String)
	return call_observer.fields("EntryDestination", call_observer.field("folder", texts.Folder(value.folder)) .. call_observer.field("name", call_observer.quoted(value.name)))
end
function walks.EntryDestination(value, visitor)
	--: is(value, folder.EntryDestination)
	--: is(visitor, Visitor)
	--: returns()
	walks.Folder(value.folder, visitor)
end

function kinds.NewPlaceOfFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewPlaceOfFile, folder.NewPlaceOfFile))
	local function unwrap(value)
		--: is(value, folder.NewPlaceOfFile)
		--: returns(folder.NewPlaceOfFile)
		return { file = kind_file_File(watcher).unwrap(value.file), name = value.name }
	end
	local function wrap(value)
		--: is(value, folder.NewPlaceOfFile)
		--: returns(folder.NewPlaceOfFile)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			name = value.name,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NewPlaceOfFile(value)
	--: is(value, folder.NewPlaceOfFile)
	--: returns(String)
	return call_observer.fields("NewPlaceOfFile", call_observer.field("file", file_observer.texts.File(value.file)) .. call_observer.field("name", call_observer.quoted(value.name)))
end
function walks.NewPlaceOfFile(value, visitor)
	--: is(value, folder.NewPlaceOfFile)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
end

function kinds.NewFileWriting(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewFileWriting, folder.NewFileWriting))
	local function unwrap(value)
		--: is(value, folder.NewFileWriting)
		--: returns(folder.NewFileWriting)
		return NewFileWriting_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.NewFileWriting)
		--: returns(folder.NewFileWriting)
		local own_write = value.write
		local own_finish = value.finish
		local own_cancel = value.cancel
		local kept = {} --: is(kept, List(folder.NewFileWriting))
		local function on() return kept[1] or value end
		local wrapped = {
			write = function(given, told)
			local given_noted = call_observer.content(keeps(watcher, "NewFileWriting.write")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_write(call_observer.content(keeps(watcher, "NewFileWriting.write")).unwrap(given), own_told) end, call_observer.no_value, watcher.began, function(result)
				local call = { does = "folder.NewFileWriting.write", on = on(), given = given_noted, result = result } --: is(call, NewFileWriting_write)
				return call
			end)(told)
		end,
			finish = call_observer.wrap_async_function(own_finish, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.NewFileWriting.finish", on = on(), result = result } --: is(call, NewFileWriting_finish)
				return call
			end),
			cancel = call_observer.wrap_async_function(own_cancel, call_observer.no_value, watcher.began, function(result)
				local call = { does = "folder.NewFileWriting.cancel", on = on(), result = result } --: is(call, NewFileWriting_cancel)
				return call
			end),
		} --: is(wrapped, folder.NewFileWriting)
		kept[1] = wrapped
		NewFileWriting_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NewFileWriting(_)
	--: is(_, folder.NewFileWriting)
	--: returns(String)
	return "NewFileWriting"
end
function walks.NewFileWriting(value, visitor)
	--: is(value, folder.NewFileWriting)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NewFileWriting
	if take then take(value) end
end

function kinds.PlacedFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.PlacedFile, folder.PlacedFile))
	local function unwrap(value)
		--: is(value, folder.PlacedFile)
		--: returns(folder.PlacedFile)
		return PlacedFile_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.PlacedFile)
		--: returns(folder.PlacedFile)
		local own_remove = value.remove
		local own_rename = value.rename
		local own_move_to = value.move_to
		local own_make_separate = value.make_separate
		local kept = {} --: is(kept, List(folder.PlacedFile))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "file",
			is_hidden = value.is_hidden,
			entity_tag = value.entity_tag,
			name = value.name,
			file = kind_file_File(watcher).wrap(value.file),
			is_same_place = call_observer.compared(value.is_same_place, kinds.PlacedFile(watcher)),
			count_places = value.count_places,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value, watcher.began, function(result)
				local call = { does = "folder.PlacedFile.remove", on = on(), result = result } --: is(call, PlacedFile_remove)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text.unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.PlacedFile.rename", on = on(), given = given_noted, result = result } --: is(call, PlacedFile_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.EntryDestination(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_move_to(kinds.EntryDestination(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.PlacedFile.move_to", on = on(), given = given_noted, result = result } --: is(call, PlacedFile_move_to)
				return call
			end)(told)
		end or nil,
			make_separate = own_make_separate and call_observer.wrap_async_function(own_make_separate, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.PlacedFile.make_separate", on = on(), result = result } --: is(call, PlacedFile_make_separate)
				return call
			end) or nil,
		} --: is(wrapped, folder.PlacedFile)
		kept[1] = wrapped
		PlacedFile_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PlacedFile(value)
	--: is(value, folder.PlacedFile)
	--: returns(String)
	return call_observer.fields("PlacedFile", call_observer.field("is_hidden", call_observer.optional_text(call_observer.boolean_text)(value.is_hidden)) .. call_observer.field("entity_tag", call_observer.quoted(value.entity_tag)) .. call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("file", file_observer.texts.File(value.file)) .. call_observer.field("count_places", call_observer.optional_text(call_observer.number_text)(value.count_places)))
end
function walks.PlacedFile(value, visitor)
	--: is(value, folder.PlacedFile)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PlacedFile
	if take then take(value) end
	walk_file_File(value.file, visitor)
end

function kinds.Folder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Folder, folder.Folder))
	local function unwrap(value)
		--: is(value, folder.Folder)
		--: returns(folder.Folder)
		return Folder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.Folder)
		--: returns(folder.Folder)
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
			list = call_observer.wrap_list_function(own_list, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "folder.Folder.list", on = on(), part = part, result = result } --: is(call, Folder_list)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text.unwrap(given), own_told) end, call_observer.optional(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "folder.Folder.find_one", on = on(), given = given_noted, result = result } --: is(call, Folder_find_one)
				return call
			end)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_pieces = own_add_file_in_pieces and function(given, told)
			local given_noted = kinds.ComingFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file_in_pieces(kinds.ComingFile(watcher).unwrap(given), own_told) end, kinds.NewFileWriting(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file_in_pieces", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file_in_pieces)
				return call
			end)(told)
		end or nil,
			add_same_file = own_add_same_file and function(given, told)
			local given_noted = kinds.NewPlaceOfFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_same_file(kinds.NewPlaceOfFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_same_file", on = on(), given = given_noted, result = result } --: is(call, Folder_add_same_file)
				return call
			end)(told)
		end or nil,
			add_folder = own_add_folder and function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_folder(call_observer.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_folder", on = on(), given = given_noted, result = result } --: is(call, Folder_add_folder)
				return call
			end)(told)
		end or nil,
			add_link = own_add_link and function(given, told)
			local given_noted = kinds.NewLink(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_link(kinds.NewLink(watcher).unwrap(given), own_told) end, kinds.Link(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_link", on = on(), given = given_noted, result = result } --: is(call, Folder_add_link)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and call_observer.observe_subscription(own_follow_changes, call_observer.text, watcher.began, function(heard)
				local call = { does = "folder.Folder.follow_changes", on = on(), heard = heard } --: is(call, Folder_follow_changes)
				return call
			end) or nil,
		} --: is(wrapped, folder.Folder)
		kept[1] = wrapped
		Folder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Folder(_)
	--: is(_, folder.Folder)
	--: returns(String)
	return "Folder"
end
function walks.Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Folder
	if take then take(value) end
end

function kinds.ToMove(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.ToMove, folder.ToMove))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ToMove(value)
	--: is(value, folder.ToMove)
	--: returns(String)
	return call_observer.fields("ToMove", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("version_tag", call_observer.quoted(value.version_tag)) .. call_observer.field("to_name", call_observer.quoted(value.to_name)))
end

function kinds.MovedItem(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.MovedItem, folder.MovedItem))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MovedItem(value)
	--: is(value, folder.MovedItem)
	--: returns(String)
	return call_observer.fields("MovedItem", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("version_tag", call_observer.quoted(value.version_tag)))
end

function kinds.Subfolder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Subfolder, folder.Subfolder))
	local function unwrap(value)
		--: is(value, folder.Subfolder)
		--: returns(folder.Subfolder)
		return Subfolder_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.Subfolder)
		--: returns(folder.Subfolder)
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
			discriminator = "folder",
			is_hidden = value.is_hidden,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			entity_tag = value.entity_tag,
			name = value.name,
			is_same_as = call_observer.compared(value.is_same_as, kinds.Subfolder(watcher)),
			is_same_place = call_observer.compared(value.is_same_place, kinds.Subfolder(watcher)),
			remove_if_empty = own_remove_if_empty and call_observer.wrap_async_function(own_remove_if_empty, call_observer.no_value, watcher.began, function(result)
				local call = { does = "folder.Subfolder.remove_if_empty", on = on(), result = result } --: is(call, Subfolder_remove_if_empty)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.rename", on = on(), given = given_noted, result = result } --: is(call, Subfolder_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.EntryDestination(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_move_to(kinds.EntryDestination(watcher).unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.move_to", on = on(), given = given_noted, result = result } --: is(call, Subfolder_move_to)
				return call
			end)(told)
		end or nil,
			list = call_observer.wrap_list_function(own_list, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "folder.Subfolder.list", on = on(), part = part, result = result } --: is(call, Subfolder_list)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text.unwrap(given), own_told) end, call_observer.optional(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "folder.Subfolder.find_one", on = on(), given = given_noted, result = result } --: is(call, Subfolder_find_one)
				return call
			end)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_pieces = own_add_file_in_pieces and function(given, told)
			local given_noted = kinds.ComingFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file_in_pieces(kinds.ComingFile(watcher).unwrap(given), own_told) end, kinds.NewFileWriting(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file_in_pieces", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file_in_pieces)
				return call
			end)(told)
		end or nil,
			add_same_file = own_add_same_file and function(given, told)
			local given_noted = kinds.NewPlaceOfFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_same_file(kinds.NewPlaceOfFile(watcher).unwrap(given), own_told) end, kinds.PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_same_file", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_same_file)
				return call
			end)(told)
		end or nil,
			add_folder = own_add_folder and function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_folder(call_observer.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_folder", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_folder)
				return call
			end)(told)
		end or nil,
			add_link = own_add_link and function(given, told)
			local given_noted = kinds.NewLink(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_link(kinds.NewLink(watcher).unwrap(given), own_told) end, kinds.Link(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_link", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_link)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and call_observer.observe_subscription(own_follow_changes, call_observer.text, watcher.began, function(heard)
				local call = { does = "folder.Subfolder.follow_changes", on = on(), heard = heard } --: is(call, Subfolder_follow_changes)
				return call
			end) or nil,
		} --: is(wrapped, folder.Subfolder)
		kept[1] = wrapped
		Subfolder_originals[wrapped] = value
		Folder_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Subfolder(value)
	--: is(value, folder.Subfolder)
	--: returns(String)
	return call_observer.fields("Subfolder", call_observer.field("is_hidden", call_observer.optional_text(call_observer.boolean_text)(value.is_hidden)) .. call_observer.field("changed_at_unix_seconds", call_observer.optional_text(call_observer.number_text)(value.changed_at_unix_seconds)) .. call_observer.field("entity_tag", call_observer.quoted(value.entity_tag)) .. call_observer.field("name", call_observer.quoted(value.name)))
end
function walks.Subfolder(value, visitor)
	--: is(value, folder.Subfolder)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Subfolder
	if take then take(value) end
end

function kinds.Link(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Link, folder.Link))
	local function unwrap(value)
		--: is(value, folder.Link)
		--: returns(folder.Link)
		return Link_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.Link)
		--: returns(folder.Link)
		local own_remove = value.remove
		local kept = {} --: is(kept, List(folder.Link))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "link",
			is_hidden = value.is_hidden,
			entity_tag = value.entity_tag,
			name = value.name,
			link_target = value.link_target,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value, watcher.began, function(result)
				local call = { does = "folder.Link.remove", on = on(), result = result } --: is(call, Link_remove)
				return call
			end) or nil,
		} --: is(wrapped, folder.Link)
		kept[1] = wrapped
		Link_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Link(value)
	--: is(value, folder.Link)
	--: returns(String)
	return call_observer.fields("Link", call_observer.field("is_hidden", call_observer.optional_text(call_observer.boolean_text)(value.is_hidden)) .. call_observer.field("entity_tag", call_observer.quoted(value.entity_tag)) .. call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("link_target", call_observer.quoted(value.link_target)))
end
function walks.Link(value, visitor)
	--: is(value, folder.Link)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Link
	if take then take(value) end
end

function kinds.OtherEntry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.OtherEntry, folder.OtherEntry))
	local function unwrap(value)
		--: is(value, folder.OtherEntry)
		--: returns(folder.OtherEntry)
		return OtherEntry_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.OtherEntry)
		--: returns(folder.OtherEntry)
		local own_remove = value.remove
		local kept = {} --: is(kept, List(folder.OtherEntry))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "other",
			is_hidden = value.is_hidden,
			entity_tag = value.entity_tag,
			name = value.name,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value, watcher.began, function(result)
				local call = { does = "folder.OtherEntry.remove", on = on(), result = result } --: is(call, OtherEntry_remove)
				return call
			end) or nil,
		} --: is(wrapped, folder.OtherEntry)
		kept[1] = wrapped
		OtherEntry_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.OtherEntry(value)
	--: is(value, folder.OtherEntry)
	--: returns(String)
	return call_observer.fields("OtherEntry", call_observer.field("is_hidden", call_observer.optional_text(call_observer.boolean_text)(value.is_hidden)) .. call_observer.field("entity_tag", call_observer.quoted(value.entity_tag)) .. call_observer.field("name", call_observer.quoted(value.name)))
end
function walks.OtherEntry(value, visitor)
	--: is(value, folder.OtherEntry)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OtherEntry
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Entry, folder.Entry))
	local function unwrap(value)
		--: is(value, folder.Entry)
		--: returns(folder.Entry)
		if value.discriminator == "file" then return kinds.PlacedFile(watcher).unwrap(value)
		elseif value.discriminator == "folder" then return kinds.Subfolder(watcher).unwrap(value)
		elseif value.discriminator == "link" then return kinds.Link(watcher).unwrap(value)
		else return kinds.OtherEntry(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, folder.Entry)
		--: returns(folder.Entry)
		if value.discriminator == "file" then return kinds.PlacedFile(watcher).wrap(value)
		elseif value.discriminator == "folder" then return kinds.Subfolder(watcher).wrap(value)
		elseif value.discriminator == "link" then return kinds.Link(watcher).wrap(value)
		else return kinds.OtherEntry(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Entry(value)
	--: is(value, folder.Entry)
	--: returns(String)
		if value.discriminator == "file" then return texts.PlacedFile(value)
		elseif value.discriminator == "folder" then return texts.Subfolder(value)
		elseif value.discriminator == "link" then return texts.Link(value)
		else return texts.OtherEntry(value) end
end
function walks.Entry(value, visitor)
	--: is(value, folder.Entry)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "file" then walks.PlacedFile(value, visitor)
		elseif value.discriminator == "folder" then walks.Subfolder(value, visitor)
		elseif value.discriminator == "link" then walks.Link(value, visitor)
		else walks.OtherEntry(value, visitor) end
end

function kinds.SubfolderOnlyFields(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.SubfolderOnlyFields, folder.SubfolderOnlyFields))
	local function unwrap(value)
		--: is(value, folder.SubfolderOnlyFields)
		--: returns(folder.SubfolderOnlyFields)
		return SubfolderOnlyFields_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.SubfolderOnlyFields)
		--: returns(folder.SubfolderOnlyFields)
		local own_remove_if_empty = value.remove_if_empty
		local own_rename = value.rename
		local own_move_to = value.move_to
		local kept = {} --: is(kept, List(folder.SubfolderOnlyFields))
		local function on() return kept[1] or value end
		local wrapped = {
			is_hidden = value.is_hidden,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			entity_tag = value.entity_tag,
			is_same_as = call_observer.compared(value.is_same_as, kinds.Subfolder(watcher)),
			is_same_place = call_observer.compared(value.is_same_place, kinds.Subfolder(watcher)),
			remove_if_empty = own_remove_if_empty and call_observer.wrap_async_function(own_remove_if_empty, call_observer.no_value, watcher.began, function(result)
				local call = { does = "folder.SubfolderOnlyFields.remove_if_empty", on = on(), result = result } --: is(call, SubfolderOnlyFields_remove_if_empty)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.SubfolderOnlyFields.rename", on = on(), given = given_noted, result = result } --: is(call, SubfolderOnlyFields_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.EntryDestination(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_move_to(kinds.EntryDestination(watcher).unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
				local call = { does = "folder.SubfolderOnlyFields.move_to", on = on(), given = given_noted, result = result } --: is(call, SubfolderOnlyFields_move_to)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, folder.SubfolderOnlyFields)
		kept[1] = wrapped
		SubfolderOnlyFields_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SubfolderOnlyFields(value)
	--: is(value, folder.SubfolderOnlyFields)
	--: returns(String)
	return call_observer.fields("SubfolderOnlyFields", call_observer.field("is_hidden", call_observer.optional_text(call_observer.boolean_text)(value.is_hidden)) .. call_observer.field("changed_at_unix_seconds", call_observer.optional_text(call_observer.number_text)(value.changed_at_unix_seconds)) .. call_observer.field("entity_tag", call_observer.quoted(value.entity_tag)))
end
function walks.SubfolderOnlyFields(value, visitor)
	--: is(value, folder.SubfolderOnlyFields)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SubfolderOnlyFields
	if take then take(value) end
end

function M.NewFileWriting(value, watcher)
	--: is(value, folder.NewFileWriting)
	--: is(watcher, Watcher)
	--: returns(folder.NewFileWriting)
	return kinds.NewFileWriting(watcher).wrap(value)
end

function M.PlacedFile(value, watcher)
	--: is(value, folder.PlacedFile)
	--: is(watcher, Watcher)
	--: returns(folder.PlacedFile)
	return kinds.PlacedFile(watcher).wrap(value)
end

function M.Folder(value, watcher)
	--: is(value, folder.Folder)
	--: is(watcher, Watcher)
	--: returns(folder.Folder)
	return kinds.Folder(watcher).wrap(value)
end

function M.Subfolder(value, watcher)
	--: is(value, folder.Subfolder)
	--: is(watcher, Watcher)
	--: returns(folder.Subfolder)
	return kinds.Subfolder(watcher).wrap(value)
end

function M.Link(value, watcher)
	--: is(value, folder.Link)
	--: is(watcher, Watcher)
	--: returns(folder.Link)
	return kinds.Link(watcher).wrap(value)
end

function M.OtherEntry(value, watcher)
	--: is(value, folder.OtherEntry)
	--: is(watcher, Watcher)
	--: returns(folder.OtherEntry)
	return kinds.OtherEntry(watcher).wrap(value)
end

function M.SubfolderOnlyFields(value, watcher)
	--: is(value, folder.SubfolderOnlyFields)
	--: is(watcher, Watcher)
	--: returns(folder.SubfolderOnlyFields)
	return kinds.SubfolderOnlyFields(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_pieces" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_is_program" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_changed_at" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.delete_everywhere" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.list_properties" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.set_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.add_another_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.remove_property" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.write" then
		walks.NewFileWriting(call.on, visitor)
	elseif call.does == "folder.NewFileWriting.finish" then
		walks.NewFileWriting(call.on, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.NewFileWriting.cancel" then
		walks.NewFileWriting(call.on, visitor)
	elseif call.does == "folder.PlacedFile.remove" then
		walks.PlacedFile(call.on, visitor)
	elseif call.does == "folder.PlacedFile.rename" then
		walks.PlacedFile(call.on, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.PlacedFile.move_to" then
		walks.PlacedFile(call.on, visitor)
		walks.EntryDestination(call.given, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.PlacedFile.make_separate" then
		walks.PlacedFile(call.on, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Folder.list" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(call_observer.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Folder.find_one" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Folder.add_file" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.NewFileWriting)(call.result, visitor)
	elseif call.does == "folder.Folder.add_same_file" then
		walks.Folder(call.on, visitor)
		walks.NewPlaceOfFile(call.given, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Folder.add_folder" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Folder.add_link" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Folder.follow_changes" then
		walks.Folder(call.on, visitor)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		walks.Subfolder(call.on, visitor)
	elseif call.does == "folder.Subfolder.rename" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.move_to" then
		walks.Subfolder(call.on, visitor)
		walks.EntryDestination(call.given, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.list" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(call_observer.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Subfolder.find_one" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.NewFileWriting)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_same_file" then
		walks.Subfolder(call.on, visitor)
		walks.NewPlaceOfFile(call.given, visitor)
		call_observer.walk_result(walks.PlacedFile)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_folder" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_link" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Subfolder.follow_changes" then
		walks.Subfolder(call.on, visitor)
	elseif call.does == "folder.Link.remove" then
		walks.Link(call.on, visitor)
	elseif call.does == "folder.OtherEntry.remove" then
		walks.OtherEntry(call.on, visitor)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		walks.SubfolderOnlyFields(call.on, visitor)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		walks.SubfolderOnlyFields(call.on, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	else
		walks.SubfolderOnlyFields(call.on, visitor)
		walks.EntryDestination(call.given, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.Writing.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_pieces" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_is_program" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_changed_at" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.delete_everywhere" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.list_properties" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.set_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.add_another_property" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.remove_property" then
		return file_observer.to_text(call)
	elseif call.does == "folder.NewFileWriting.write" then
		return texts.NewFileWriting(call.on) .. ": write(" .. call_observer.content_text(call.given) .. ")" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "folder.NewFileWriting.finish" then
		return texts.NewFileWriting(call.on) .. ": finish()" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.NewFileWriting.cancel" then
		return texts.NewFileWriting(call.on) .. ": cancel()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "folder.PlacedFile.remove" then
		return texts.PlacedFile(call.on) .. ": remove()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "folder.PlacedFile.rename" then
		return texts.PlacedFile(call.on) .. ": rename(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.PlacedFile.move_to" then
		return texts.PlacedFile(call.on) .. ": move_to(" .. texts.EntryDestination(call.given) .. ")" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.PlacedFile.make_separate" then
		return texts.PlacedFile(call.on) .. ": make_separate()" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Folder.list" then
		return texts.Folder(call.on) .. ": list(part " .. call.part .. ")" .. call_observer.result_text(call_observer.some_text(texts.Entry))(call.result)
	elseif call.does == "folder.Folder.find_one" then
		return texts.Folder(call.on) .. ": find_one(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(call_observer.optional_text(texts.Entry))(call.result)
	elseif call.does == "folder.Folder.add_file" then
		return texts.Folder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return texts.Folder(call.on) .. ": add_file_in_pieces(" .. texts.ComingFile(call.given) .. ")" .. call_observer.result_text(texts.NewFileWriting)(call.result)
	elseif call.does == "folder.Folder.add_same_file" then
		return texts.Folder(call.on) .. ": add_same_file(" .. texts.NewPlaceOfFile(call.given) .. ")" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Folder.add_folder" then
		return texts.Folder(call.on) .. ": add_folder(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Folder.add_link" then
		return texts.Folder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. call_observer.result_text(texts.Link)(call.result)
	elseif call.does == "folder.Folder.follow_changes" then
		return texts.Folder(call.on) .. ": follow_changes()" .. call_observer.heard_text(call_observer.quoted)(call.heard)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return texts.Subfolder(call.on) .. ": remove_if_empty()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "folder.Subfolder.rename" then
		return texts.Subfolder(call.on) .. ": rename(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.move_to" then
		return texts.Subfolder(call.on) .. ": move_to(" .. texts.EntryDestination(call.given) .. ")" .. call_observer.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.list" then
		return texts.Subfolder(call.on) .. ": list(part " .. call.part .. ")" .. call_observer.result_text(call_observer.some_text(texts.Entry))(call.result)
	elseif call.does == "folder.Subfolder.find_one" then
		return texts.Subfolder(call.on) .. ": find_one(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(call_observer.optional_text(texts.Entry))(call.result)
	elseif call.does == "folder.Subfolder.add_file" then
		return texts.Subfolder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return texts.Subfolder(call.on) .. ": add_file_in_pieces(" .. texts.ComingFile(call.given) .. ")" .. call_observer.result_text(texts.NewFileWriting)(call.result)
	elseif call.does == "folder.Subfolder.add_same_file" then
		return texts.Subfolder(call.on) .. ": add_same_file(" .. texts.NewPlaceOfFile(call.given) .. ")" .. call_observer.result_text(texts.PlacedFile)(call.result)
	elseif call.does == "folder.Subfolder.add_folder" then
		return texts.Subfolder(call.on) .. ": add_folder(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.add_link" then
		return texts.Subfolder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. call_observer.result_text(texts.Link)(call.result)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return texts.Subfolder(call.on) .. ": follow_changes()" .. call_observer.heard_text(call_observer.quoted)(call.heard)
	elseif call.does == "folder.Link.remove" then
		return texts.Link(call.on) .. ": remove()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "folder.OtherEntry.remove" then
		return texts.OtherEntry(call.on) .. ": remove()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return texts.SubfolderOnlyFields(call.on) .. ": remove_if_empty()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return texts.SubfolderOnlyFields(call.on) .. ": rename(" .. call_observer.quoted(call.given) .. ")" .. call_observer.result_text(texts.Subfolder)(call.result)
	else
		return texts.SubfolderOnlyFields(call.on) .. ": move_to(" .. texts.EntryDestination(call.given) .. ")" .. call_observer.result_text(texts.Subfolder)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
