-- From lua/folders/folder.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local folder = require("folders.folder")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "NewFile.content", "NewFileWriter.write", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: NewFile = { name = String, content = call_observer.ObservedContent }
--: NewFileWriter_write = { does = "folder.NewFileWriter.write", on = folder.NewFileWriter, given = call_observer.ObservedContent, result = Optional(results.Result(results.NoValue)) }
--: NewFileWriter_finish = { does = "folder.NewFileWriter.finish", on = folder.NewFileWriter, result = Optional(results.Result(folder.FileEntry)) }
--: NewFileWriter_cancel = { does = "folder.NewFileWriter.cancel", on = folder.NewFileWriter, result = Optional(results.Result(results.NoValue)) }
--: FileEntry_remove = { does = "folder.FileEntry.remove", on = folder.FileEntry, result = Optional(results.Result(results.NoValue)) }
--: FileEntry_rename = { does = "folder.FileEntry.rename", on = folder.FileEntry, given = String, result = Optional(results.Result(folder.FileEntry)) }
--: FileEntry_move_to = { does = "folder.FileEntry.move_to", on = folder.FileEntry, given = folder.EntryDestination, result = Optional(results.Result(folder.FileEntry)) }
--: FileEntry_break_hard_link = { does = "folder.FileEntry.break_hard_link", on = folder.FileEntry, result = Optional(results.Result(folder.FileEntry)) }
--: Folder_list = { does = "folder.Folder.list", on = folder.Folder, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(folder.Entry))) }
--: Folder_find_entry_by_name = { does = "folder.Folder.find_entry_by_name", on = folder.Folder, given = String, result = Optional(results.Result(Optional(folder.Entry))) }
--: Folder_add_file = { does = "folder.Folder.add_file", on = folder.Folder, given = NewFile, result = Optional(results.Result(folder.FileEntry)) }
--: Folder_add_file_in_chunks = { does = "folder.Folder.add_file_in_chunks", on = folder.Folder, given = folder.NewFileMetadata, result = Optional(results.Result(folder.NewFileWriter)) }
--: Folder_add_hard_link = { does = "folder.Folder.add_hard_link", on = folder.Folder, given = folder.NewHardLink, result = Optional(results.Result(folder.FileEntry)) }
--: Folder_add_folder = { does = "folder.Folder.add_folder", on = folder.Folder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Folder_add_link = { does = "folder.Folder.add_link", on = folder.Folder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Folder_subscribe_to_changes = { does = "folder.Folder.subscribe_to_changes", on = folder.Folder, heard = Optional(call_observer.SubscriptionEvent(String)) }
--: Subfolder_remove_if_empty = { does = "folder.Subfolder.remove_if_empty", on = folder.Subfolder, result = Optional(results.Result(results.NoValue)) }
--: Subfolder_rename = { does = "folder.Subfolder.rename", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_move_to = { does = "folder.Subfolder.move_to", on = folder.Subfolder, given = folder.EntryDestination, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_list = { does = "folder.Subfolder.list", on = folder.Subfolder, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(folder.Entry))) }
--: Subfolder_find_entry_by_name = { does = "folder.Subfolder.find_entry_by_name", on = folder.Subfolder, given = String, result = Optional(results.Result(Optional(folder.Entry))) }
--: Subfolder_add_file = { does = "folder.Subfolder.add_file", on = folder.Subfolder, given = NewFile, result = Optional(results.Result(folder.FileEntry)) }
--: Subfolder_add_file_in_chunks = { does = "folder.Subfolder.add_file_in_chunks", on = folder.Subfolder, given = folder.NewFileMetadata, result = Optional(results.Result(folder.NewFileWriter)) }
--: Subfolder_add_hard_link = { does = "folder.Subfolder.add_hard_link", on = folder.Subfolder, given = folder.NewHardLink, result = Optional(results.Result(folder.FileEntry)) }
--: Subfolder_add_folder = { does = "folder.Subfolder.add_folder", on = folder.Subfolder, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: Subfolder_add_link = { does = "folder.Subfolder.add_link", on = folder.Subfolder, given = folder.NewLink, result = Optional(results.Result(folder.Link)) }
--: Subfolder_subscribe_to_changes = { does = "folder.Subfolder.subscribe_to_changes", on = folder.Subfolder, heard = Optional(call_observer.SubscriptionEvent(String)) }
--: Link_remove = { does = "folder.Link.remove", on = folder.Link, result = Optional(results.Result(results.NoValue)) }
--: OtherEntry_remove = { does = "folder.OtherEntry.remove", on = folder.OtherEntry, result = Optional(results.Result(results.NoValue)) }
--: SubfolderOnlyFields_remove_if_empty = { does = "folder.SubfolderOnlyFields.remove_if_empty", on = folder.SubfolderOnlyFields, result = Optional(results.Result(results.NoValue)) }
--: SubfolderOnlyFields_rename = { does = "folder.SubfolderOnlyFields.rename", on = folder.SubfolderOnlyFields, given = String, result = Optional(results.Result(folder.Subfolder)) }
--: SubfolderOnlyFields_move_to = { does = "folder.SubfolderOnlyFields.move_to", on = folder.SubfolderOnlyFields, given = folder.EntryDestination, result = Optional(results.Result(folder.Subfolder)) }
--: Call = OneOf(NewFileWriter_write, NewFileWriter_finish, NewFileWriter_cancel, FileEntry_remove, FileEntry_rename, FileEntry_move_to, FileEntry_break_hard_link, Folder_list, Folder_find_entry_by_name, Folder_add_file, Folder_add_file_in_chunks, Folder_add_hard_link, Folder_add_folder, Folder_add_link, Folder_subscribe_to_changes, Subfolder_remove_if_empty, Subfolder_rename, Subfolder_move_to, Subfolder_list, Subfolder_find_entry_by_name, Subfolder_add_file, Subfolder_add_file_in_chunks, Subfolder_add_hard_link, Subfolder_add_folder, Subfolder_add_link, Subfolder_subscribe_to_changes, Link_remove, OtherEntry_remove, SubfolderOnlyFields_remove_if_empty, SubfolderOnlyFields_rename, SubfolderOnlyFields_move_to, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { NewFileWriter = Optional(Function({ folder.NewFileWriter }, {})), FileEntry = Optional(Function({ folder.FileEntry }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local NewFileWriter_originals = weak_map() --: is(NewFileWriter_originals, Map(folder.NewFileWriter, folder.NewFileWriter))
local FileEntry_originals = weak_map() --: is(FileEntry_originals, Map(folder.FileEntry, folder.FileEntry))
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
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File }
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
		local own = { name = value.name, content = call_observer.create_content_wrapper(keeps(watcher, "NewFile.content")).create_observed_value(value.content) } --: is(own, NewFile)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewFile(value)
	--: is(value, NewFile)
	--: returns(String)
	return call_observer.format_record("NewFile", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.NewFileMetadata(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewFileMetadata, folder.NewFileMetadata))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NewFileMetadata(value)
	--: is(value, folder.NewFileMetadata)
	--: returns(String)
	return call_observer.format_record("NewFileMetadata", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.size_bytes)))
end

function kinds.NewLink(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewLink, folder.NewLink))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NewLink(value)
	--: is(value, folder.NewLink)
	--: returns(String)
	return call_observer.format_record("NewLink", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("link_target", call_observer.quote_text(value.link_target)))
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
	return call_observer.format_record("EntryDestination", call_observer.format_field("folder", texts.Folder(value.folder)) .. call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.EntryDestination(value, visitor)
	--: is(value, folder.EntryDestination)
	--: is(visitor, Visitor)
	--: returns()
	walks.Folder(value.folder, visitor)
end

function kinds.NewHardLink(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewHardLink, folder.NewHardLink))
	local function unwrap(value)
		--: is(value, folder.NewHardLink)
		--: returns(folder.NewHardLink)
		return { file = kind_file_File(watcher).unwrap(value.file), name = value.name }
	end
	local function wrap(value)
		--: is(value, folder.NewHardLink)
		--: returns(folder.NewHardLink)
		return {
			file = kind_file_File(watcher).wrap(value.file),
			name = value.name,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NewHardLink(value)
	--: is(value, folder.NewHardLink)
	--: returns(String)
	return call_observer.format_record("NewHardLink", call_observer.format_field("file", file_observer.texts.File(value.file)) .. call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.NewHardLink(value, visitor)
	--: is(value, folder.NewHardLink)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
end

function kinds.NewFileWriter(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.NewFileWriter, folder.NewFileWriter))
	local function unwrap(value)
		--: is(value, folder.NewFileWriter)
		--: returns(folder.NewFileWriter)
		return NewFileWriter_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.NewFileWriter)
		--: returns(folder.NewFileWriter)
		local own_write = value.write
		local own_finish = value.finish
		local own_cancel = value.cancel
		local kept = {} --: is(kept, List(folder.NewFileWriter))
		local function on() return kept[1] or value end
		local wrapped = {
			write = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "NewFileWriter.write")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_write(call_observer.create_content_wrapper(keeps(watcher, "NewFileWriter.write")).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "folder.NewFileWriter.write", on = on(), given = given_noted, result = result } --: is(call, NewFileWriter_write)
				return call
			end)(told)
		end,
			finish = call_observer.wrap_async_function(own_finish, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.NewFileWriter.finish", on = on(), result = result } --: is(call, NewFileWriter_finish)
				return call
			end),
			cancel = call_observer.wrap_async_function(own_cancel, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "folder.NewFileWriter.cancel", on = on(), result = result } --: is(call, NewFileWriter_cancel)
				return call
			end),
		} --: is(wrapped, folder.NewFileWriter)
		kept[1] = wrapped
		NewFileWriter_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NewFileWriter(_)
	--: is(_, folder.NewFileWriter)
	--: returns(String)
	return "NewFileWriter"
end
function walks.NewFileWriter(value, visitor)
	--: is(value, folder.NewFileWriter)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NewFileWriter
	if take then take(value) end
end

function kinds.FileEntry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.FileEntry, folder.FileEntry))
	local function unwrap(value)
		--: is(value, folder.FileEntry)
		--: returns(folder.FileEntry)
		return FileEntry_originals[value] or value
	end
	local function wrap(value)
		--: is(value, folder.FileEntry)
		--: returns(folder.FileEntry)
		local own_remove = value.remove
		local own_rename = value.rename
		local own_move_to = value.move_to
		local own_break_hard_link = value.break_hard_link
		local kept = {} --: is(kept, List(folder.FileEntry))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "file",
			is_hidden = value.is_hidden,
			entity_tag = value.entity_tag,
			name = value.name,
			file = kind_file_File(watcher).wrap(value.file),
			has_same_path = call_observer.wrap_comparison(value.has_same_path, kinds.FileEntry(watcher)),
			known_hard_link_count = value.known_hard_link_count,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "folder.FileEntry.remove", on = on(), result = result } --: is(call, FileEntry_remove)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.FileEntry.rename", on = on(), given = given_noted, result = result } --: is(call, FileEntry_rename)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.EntryDestination(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_move_to(kinds.EntryDestination(watcher).unwrap(given), own_told) end, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.FileEntry.move_to", on = on(), given = given_noted, result = result } --: is(call, FileEntry_move_to)
				return call
			end)(told)
		end or nil,
			break_hard_link = own_break_hard_link and call_observer.wrap_async_function(own_break_hard_link, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.FileEntry.break_hard_link", on = on(), result = result } --: is(call, FileEntry_break_hard_link)
				return call
			end) or nil,
		} --: is(wrapped, folder.FileEntry)
		kept[1] = wrapped
		FileEntry_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FileEntry(value)
	--: is(value, folder.FileEntry)
	--: returns(String)
	return call_observer.format_record("FileEntry", call_observer.format_field("is_hidden", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_hidden)) .. call_observer.format_field("entity_tag", call_observer.quote_text(value.entity_tag)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("file", file_observer.texts.File(value.file)) .. call_observer.format_field("known_hard_link_count", call_observer.create_optional_formatter(call_observer.text_from_number)(value.known_hard_link_count)))
end
function walks.FileEntry(value, visitor)
	--: is(value, folder.FileEntry)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.FileEntry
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
		local own_find_entry_by_name = value.find_entry_by_name
		local own_add_file = value.add_file
		local own_add_file_in_chunks = value.add_file_in_chunks
		local own_add_hard_link = value.add_hard_link
		local own_add_folder = value.add_folder
		local own_add_link = value.add_link
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(folder.Folder))
		local function on() return kept[1] or value end
		local wrapped = {
			list = call_observer.wrap_list_function(own_list, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "folder.Folder.list", on = on(), part = part, result = result } --: is(call, Folder_list)
				return call
			end, 1),
			find_entry_by_name = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_entry_by_name(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "folder.Folder.find_entry_by_name", on = on(), given = given_noted, result = result } --: is(call, Folder_find_entry_by_name)
				return call
			end)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_chunks = own_add_file_in_chunks and function(given, told)
			local given_noted = kinds.NewFileMetadata(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file_in_chunks(kinds.NewFileMetadata(watcher).unwrap(given), own_told) end, kinds.NewFileWriter(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_file_in_chunks", on = on(), given = given_noted, result = result } --: is(call, Folder_add_file_in_chunks)
				return call
			end)(told)
		end or nil,
			add_hard_link = own_add_hard_link and function(given, told)
			local given_noted = kinds.NewHardLink(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_hard_link(kinds.NewHardLink(watcher).unwrap(given), own_told) end, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.Folder.add_hard_link", on = on(), given = given_noted, result = result } --: is(call, Folder_add_hard_link)
				return call
			end)(told)
		end or nil,
			add_folder = own_add_folder and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_folder(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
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
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, call_observer.text_wrapper, watcher.began, function(heard)
				local call = { does = "folder.Folder.subscribe_to_changes", on = on(), heard = heard } --: is(call, Folder_subscribe_to_changes)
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

function kinds.EntryMoveRequest(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.EntryMoveRequest, folder.EntryMoveRequest))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.EntryMoveRequest(value)
	--: is(value, folder.EntryMoveRequest)
	--: returns(String)
	return call_observer.format_record("EntryMoveRequest", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("version_tag", call_observer.quote_text(value.version_tag)) .. call_observer.format_field("destination_name", call_observer.quote_text(value.destination_name)))
end

function kinds.MovedEntry(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(folder.MovedEntry, folder.MovedEntry))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MovedEntry(value)
	--: is(value, folder.MovedEntry)
	--: returns(String)
	return call_observer.format_record("MovedEntry", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("version_tag", call_observer.quote_text(value.version_tag)))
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
		local own_find_entry_by_name = value.find_entry_by_name
		local own_add_file = value.add_file
		local own_add_file_in_chunks = value.add_file_in_chunks
		local own_add_hard_link = value.add_hard_link
		local own_add_folder = value.add_folder
		local own_add_link = value.add_link
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(folder.Subfolder))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = "folder",
			is_hidden = value.is_hidden,
			changed_at_unix_seconds = value.changed_at_unix_seconds,
			entity_tag = value.entity_tag,
			name = value.name,
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Subfolder(watcher)),
			has_same_path = call_observer.wrap_comparison(value.has_same_path, kinds.Subfolder(watcher)),
			remove_if_empty = own_remove_if_empty and call_observer.wrap_async_function(own_remove_if_empty, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "folder.Subfolder.remove_if_empty", on = on(), result = result } --: is(call, Subfolder_remove_if_empty)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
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
			find_entry_by_name = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_entry_by_name(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "folder.Subfolder.find_entry_by_name", on = on(), given = given_noted, result = result } --: is(call, Subfolder_find_entry_by_name)
				return call
			end)(told)
		end,
			add_file = own_add_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file)
				return call
			end)(told)
		end or nil,
			add_file_in_chunks = own_add_file_in_chunks and function(given, told)
			local given_noted = kinds.NewFileMetadata(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_file_in_chunks(kinds.NewFileMetadata(watcher).unwrap(given), own_told) end, kinds.NewFileWriter(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_file_in_chunks", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_file_in_chunks)
				return call
			end)(told)
		end or nil,
			add_hard_link = own_add_hard_link and function(given, told)
			local given_noted = kinds.NewHardLink(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_hard_link(kinds.NewHardLink(watcher).unwrap(given), own_told) end, kinds.FileEntry(watcher), watcher.began, function(result)
				local call = { does = "folder.Subfolder.add_hard_link", on = on(), given = given_noted, result = result } --: is(call, Subfolder_add_hard_link)
				return call
			end)(told)
		end or nil,
			add_folder = own_add_folder and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_folder(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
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
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, call_observer.text_wrapper, watcher.began, function(heard)
				local call = { does = "folder.Subfolder.subscribe_to_changes", on = on(), heard = heard } --: is(call, Subfolder_subscribe_to_changes)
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
	return call_observer.format_record("Subfolder", call_observer.format_field("is_hidden", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_hidden)) .. call_observer.format_field("changed_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.changed_at_unix_seconds)) .. call_observer.format_field("entity_tag", call_observer.quote_text(value.entity_tag)) .. call_observer.format_field("name", call_observer.quote_text(value.name)))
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
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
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
	return call_observer.format_record("Link", call_observer.format_field("is_hidden", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_hidden)) .. call_observer.format_field("entity_tag", call_observer.quote_text(value.entity_tag)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("link_target", call_observer.quote_text(value.link_target)))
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
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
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
	return call_observer.format_record("OtherEntry", call_observer.format_field("is_hidden", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_hidden)) .. call_observer.format_field("entity_tag", call_observer.quote_text(value.entity_tag)) .. call_observer.format_field("name", call_observer.quote_text(value.name)))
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
		if value.discriminator == "file" then return kinds.FileEntry(watcher).unwrap(value)
		elseif value.discriminator == "folder" then return kinds.Subfolder(watcher).unwrap(value)
		elseif value.discriminator == "link" then return kinds.Link(watcher).unwrap(value)
		else return kinds.OtherEntry(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, folder.Entry)
		--: returns(folder.Entry)
		if value.discriminator == "file" then return kinds.FileEntry(watcher).wrap(value)
		elseif value.discriminator == "folder" then return kinds.Subfolder(watcher).wrap(value)
		elseif value.discriminator == "link" then return kinds.Link(watcher).wrap(value)
		else return kinds.OtherEntry(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Entry(value)
	--: is(value, folder.Entry)
	--: returns(String)
		if value.discriminator == "file" then return texts.FileEntry(value)
		elseif value.discriminator == "folder" then return texts.Subfolder(value)
		elseif value.discriminator == "link" then return texts.Link(value)
		else return texts.OtherEntry(value) end
end
function walks.Entry(value, visitor)
	--: is(value, folder.Entry)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "file" then walks.FileEntry(value, visitor)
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
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Subfolder(watcher)),
			has_same_path = call_observer.wrap_comparison(value.has_same_path, kinds.Subfolder(watcher)),
			remove_if_empty = own_remove_if_empty and call_observer.wrap_async_function(own_remove_if_empty, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "folder.SubfolderOnlyFields.remove_if_empty", on = on(), result = result } --: is(call, SubfolderOnlyFields_remove_if_empty)
				return call
			end) or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Subfolder(watcher), watcher.began, function(result)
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
	return call_observer.format_record("SubfolderOnlyFields", call_observer.format_field("is_hidden", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_hidden)) .. call_observer.format_field("changed_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.changed_at_unix_seconds)) .. call_observer.format_field("entity_tag", call_observer.quote_text(value.entity_tag)))
end
function walks.SubfolderOnlyFields(value, visitor)
	--: is(value, folder.SubfolderOnlyFields)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SubfolderOnlyFields
	if take then take(value) end
end

function M.NewFileWriter(value, watcher)
	--: is(value, folder.NewFileWriter)
	--: is(watcher, Watcher)
	--: returns(folder.NewFileWriter)
	return kinds.NewFileWriter(watcher).wrap(value)
end

function M.FileEntry(value, watcher)
	--: is(value, folder.FileEntry)
	--: is(watcher, Watcher)
	--: returns(folder.FileEntry)
	return kinds.FileEntry(watcher).wrap(value)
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
	elseif call.does == "file.FileContentWriter.write" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.finish" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.FileContentWriter.cancel" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.read_part" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace" then
		file_observer.visit(call, file_visitor(visitor))
	elseif call.does == "file.File.replace_in_chunks" then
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
	elseif call.does == "folder.NewFileWriter.write" then
		walks.NewFileWriter(call.on, visitor)
	elseif call.does == "folder.NewFileWriter.finish" then
		walks.NewFileWriter(call.on, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.NewFileWriter.cancel" then
		walks.NewFileWriter(call.on, visitor)
	elseif call.does == "folder.FileEntry.remove" then
		walks.FileEntry(call.on, visitor)
	elseif call.does == "folder.FileEntry.rename" then
		walks.FileEntry(call.on, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.FileEntry.move_to" then
		walks.FileEntry(call.on, visitor)
		walks.EntryDestination(call.given, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.FileEntry.break_hard_link" then
		walks.FileEntry(call.on, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.Folder.list" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Folder.find_entry_by_name" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Folder.add_file" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.NewFileWriter)(call.result, visitor)
	elseif call.does == "folder.Folder.add_hard_link" then
		walks.Folder(call.on, visitor)
		walks.NewHardLink(call.given, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.Folder.add_folder" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Folder.add_link" then
		walks.Folder(call.on, visitor)
		call_observer.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Folder.subscribe_to_changes" then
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
		call_observer.walk_result(call_observer.walk_list_page(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Entry))(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.NewFileWriter)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_hard_link" then
		walks.Subfolder(call.on, visitor)
		walks.NewHardLink(call.given, visitor)
		call_observer.walk_result(walks.FileEntry)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_folder" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.Subfolder)(call.result, visitor)
	elseif call.does == "folder.Subfolder.add_link" then
		walks.Subfolder(call.on, visitor)
		call_observer.walk_result(walks.Link)(call.result, visitor)
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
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
	elseif call.does == "file.FileContentWriter.write" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.finish" then
		return file_observer.to_text(call)
	elseif call.does == "file.FileContentWriter.cancel" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.read_part" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace" then
		return file_observer.to_text(call)
	elseif call.does == "file.File.replace_in_chunks" then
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
	elseif call.does == "folder.NewFileWriter.write" then
		return texts.NewFileWriter(call.on) .. ": write(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "folder.NewFileWriter.finish" then
		return texts.NewFileWriter(call.on) .. ": finish()" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.NewFileWriter.cancel" then
		return texts.NewFileWriter(call.on) .. ": cancel()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "folder.FileEntry.remove" then
		return texts.FileEntry(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "folder.FileEntry.rename" then
		return texts.FileEntry(call.on) .. ": rename(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.FileEntry.move_to" then
		return texts.FileEntry(call.on) .. ": move_to(" .. texts.EntryDestination(call.given) .. ")" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.FileEntry.break_hard_link" then
		return texts.FileEntry(call.on) .. ": break_hard_link()" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.Folder.list" then
		return texts.Folder(call.on) .. ": list(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Entry))(call.result)
	elseif call.does == "folder.Folder.find_entry_by_name" then
		return texts.Folder(call.on) .. ": find_entry_by_name(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Entry))(call.result)
	elseif call.does == "folder.Folder.add_file" then
		return texts.Folder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		return texts.Folder(call.on) .. ": add_file_in_chunks(" .. texts.NewFileMetadata(call.given) .. ")" .. call_observer.create_result_formatter(texts.NewFileWriter)(call.result)
	elseif call.does == "folder.Folder.add_hard_link" then
		return texts.Folder(call.on) .. ": add_hard_link(" .. texts.NewHardLink(call.given) .. ")" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.Folder.add_folder" then
		return texts.Folder(call.on) .. ": add_folder(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Subfolder)(call.result)
	elseif call.does == "folder.Folder.add_link" then
		return texts.Folder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. call_observer.create_result_formatter(texts.Link)(call.result)
	elseif call.does == "folder.Folder.subscribe_to_changes" then
		return texts.Folder(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(call_observer.quote_text)(call.heard)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return texts.Subfolder(call.on) .. ": remove_if_empty()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "folder.Subfolder.rename" then
		return texts.Subfolder(call.on) .. ": rename(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.move_to" then
		return texts.Subfolder(call.on) .. ": move_to(" .. texts.EntryDestination(call.given) .. ")" .. call_observer.create_result_formatter(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.list" then
		return texts.Subfolder(call.on) .. ": list(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Entry))(call.result)
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		return texts.Subfolder(call.on) .. ": find_entry_by_name(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Entry))(call.result)
	elseif call.does == "folder.Subfolder.add_file" then
		return texts.Subfolder(call.on) .. ": add_file(" .. texts.NewFile(call.given) .. ")" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		return texts.Subfolder(call.on) .. ": add_file_in_chunks(" .. texts.NewFileMetadata(call.given) .. ")" .. call_observer.create_result_formatter(texts.NewFileWriter)(call.result)
	elseif call.does == "folder.Subfolder.add_hard_link" then
		return texts.Subfolder(call.on) .. ": add_hard_link(" .. texts.NewHardLink(call.given) .. ")" .. call_observer.create_result_formatter(texts.FileEntry)(call.result)
	elseif call.does == "folder.Subfolder.add_folder" then
		return texts.Subfolder(call.on) .. ": add_folder(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Subfolder)(call.result)
	elseif call.does == "folder.Subfolder.add_link" then
		return texts.Subfolder(call.on) .. ": add_link(" .. texts.NewLink(call.given) .. ")" .. call_observer.create_result_formatter(texts.Link)(call.result)
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
		return texts.Subfolder(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(call_observer.quote_text)(call.heard)
	elseif call.does == "folder.Link.remove" then
		return texts.Link(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "folder.OtherEntry.remove" then
		return texts.OtherEntry(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return texts.SubfolderOnlyFields(call.on) .. ": remove_if_empty()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return texts.SubfolderOnlyFields(call.on) .. ": rename(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Subfolder)(call.result)
	else
		return texts.SubfolderOnlyFields(call.on) .. ": move_to(" .. texts.EntryDestination(call.given) .. ")" .. call_observer.create_result_formatter(texts.Subfolder)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
