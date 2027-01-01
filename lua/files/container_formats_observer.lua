-- From lua/files/container_formats.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local container_formats = require("files.container_formats")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
local collection = require("files.collection")
local collection_observer = require("files.collection_observer")
local folder = require("folders.folder")
local folder_observer = require("folders.folder_observer")

--: Place = OneOf("File.read", "File.read_part", "File.replace", "FileContentWriter.write", "NewCollectionFile.content", "NewFile.content", "NewFileWriter.write", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: ContainerFormat_is_recognized = { does = "container_formats.ContainerFormat.is_recognized", on = container_formats.ContainerFormat, given = file.File, result = Optional(results.Result(Boolean)) }
--: ContainerFormat_read_inner_content = { does = "container_formats.ContainerFormat.read_inner_content", on = container_formats.ContainerFormat, given = file.File, result = Optional(results.Result(container_formats.InnerContent)) }
--: Call = OneOf(ContainerFormat_is_recognized, ContainerFormat_read_inner_content, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, collection_observer.Collection_find_items, collection_observer.Collection_add_file, collection_observer.Collection_add_file_in_chunks, collection_observer.Collection_list_property_names, folder_observer.NewFileWriter_write, folder_observer.NewFileWriter_finish, folder_observer.NewFileWriter_cancel, folder_observer.FileEntry_remove, folder_observer.FileEntry_rename, folder_observer.FileEntry_move_to, folder_observer.FileEntry_break_hard_link, folder_observer.Folder_list, folder_observer.Folder_find_entry_by_name, folder_observer.Folder_add_file, folder_observer.Folder_add_file_in_chunks, folder_observer.Folder_add_hard_link, folder_observer.Folder_add_folder, folder_observer.Folder_add_link, folder_observer.Folder_subscribe_to_changes, folder_observer.Subfolder_remove_if_empty, folder_observer.Subfolder_rename, folder_observer.Subfolder_move_to, folder_observer.Subfolder_list, folder_observer.Subfolder_find_entry_by_name, folder_observer.Subfolder_add_file, folder_observer.Subfolder_add_file_in_chunks, folder_observer.Subfolder_add_hard_link, folder_observer.Subfolder_add_folder, folder_observer.Subfolder_add_link, folder_observer.Subfolder_subscribe_to_changes, folder_observer.Link_remove, folder_observer.OtherEntry_remove, folder_observer.SubfolderOnlyFields_remove_if_empty, folder_observer.SubfolderOnlyFields_rename, folder_observer.SubfolderOnlyFields_move_to)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { ContainerFormat = Optional(Function({ container_formats.ContainerFormat }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})), Collection = Optional(Function({ collection.Collection }, {})), NewFileWriter = Optional(Function({ folder.NewFileWriter }, {})), FileEntry = Optional(Function({ folder.FileEntry }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local ContainerFormat_originals = weak_map() --: is(ContainerFormat_originals, Map(container_formats.ContainerFormat, container_formats.ContainerFormat))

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

local function collection_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(collection_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function collection_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(collection_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File, Collection = visitor.Collection }
end
local function walk_collection_Collection(value, visitor)
	--: is(value, collection.Collection)
	--: is(visitor, Visitor)
	--: returns()
	collection_observer.walks.Collection(value, collection_visitor(visitor))
end
local function kind_collection_Collection(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(collection.Collection, collection.Collection))
	return collection_observer.kinds.Collection(collection_watcher(watcher))
end

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File, NewFileWriter = visitor.NewFileWriter, FileEntry = visitor.FileEntry, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
end
local function walk_folder_Folder(value, visitor)
	--: is(value, folder.Folder)
	--: is(visitor, Visitor)
	--: returns()
	folder_observer.walks.Folder(value, folder_visitor(visitor))
end
local function kind_folder_Folder(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.Folder, folder.Folder))
	return folder_observer.kinds.Folder(folder_watcher(watcher))
end

function kinds.SingleFileContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(container_formats.SingleFileContent, container_formats.SingleFileContent))
	local function unwrap(value)
		--: is(value, container_formats.SingleFileContent)
		--: returns(container_formats.SingleFileContent)
		return { discriminator = "one content", file = kind_file_File(watcher).unwrap(value.file) }
	end
	local function wrap(value)
		--: is(value, container_formats.SingleFileContent)
		--: returns(container_formats.SingleFileContent)
		return {
			discriminator = "one content",
			file = kind_file_File(watcher).wrap(value.file),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SingleFileContent(value)
	--: is(value, container_formats.SingleFileContent)
	--: returns(String)
	return call_observer.format_record("SingleFileContent", call_observer.format_field("file", file_observer.texts.File(value.file)))
end
function walks.SingleFileContent(value, visitor)
	--: is(value, container_formats.SingleFileContent)
	--: is(visitor, Visitor)
	--: returns()
	walk_file_File(value.file, visitor)
end

function kinds.FolderContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(container_formats.FolderContent, container_formats.FolderContent))
	local function unwrap(value)
		--: is(value, container_formats.FolderContent)
		--: returns(container_formats.FolderContent)
		return { discriminator = "folder", folder = kind_folder_Folder(watcher).unwrap(value.folder), problems = value.problems, data_losses_on_inner_change = value.data_losses_on_inner_change }
	end
	local function wrap(value)
		--: is(value, container_formats.FolderContent)
		--: returns(container_formats.FolderContent)
		return {
			discriminator = "folder",
			folder = kind_folder_Folder(watcher).wrap(value.folder),
			problems = value.problems,
			data_losses_on_inner_change = value.data_losses_on_inner_change,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.FolderContent(value)
	--: is(value, container_formats.FolderContent)
	--: returns(String)
	return call_observer.format_record("FolderContent", call_observer.format_field("folder", folder_observer.texts.Folder(value.folder)) .. call_observer.format_field("problems", call_observer.create_list_formatter(call_observer.quote_text)(value.problems)) .. call_observer.format_field("data_losses_on_inner_change", call_observer.create_list_formatter(call_observer.text_from_data_loss)(value.data_losses_on_inner_change)))
end
function walks.FolderContent(value, visitor)
	--: is(value, container_formats.FolderContent)
	--: is(visitor, Visitor)
	--: returns()
	walk_folder_Folder(value.folder, visitor)
end

function kinds.CollectionContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(container_formats.CollectionContent, container_formats.CollectionContent))
	local function unwrap(value)
		--: is(value, container_formats.CollectionContent)
		--: returns(container_formats.CollectionContent)
		return { discriminator = "files", collection = kind_collection_Collection(watcher).unwrap(value.collection), problems = value.problems, data_losses_on_inner_change = value.data_losses_on_inner_change }
	end
	local function wrap(value)
		--: is(value, container_formats.CollectionContent)
		--: returns(container_formats.CollectionContent)
		return {
			discriminator = "files",
			collection = kind_collection_Collection(watcher).wrap(value.collection),
			problems = value.problems,
			data_losses_on_inner_change = value.data_losses_on_inner_change,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.CollectionContent(value)
	--: is(value, container_formats.CollectionContent)
	--: returns(String)
	return call_observer.format_record("CollectionContent", call_observer.format_field("collection", collection_observer.texts.Collection(value.collection)) .. call_observer.format_field("problems", call_observer.create_list_formatter(call_observer.quote_text)(value.problems)) .. call_observer.format_field("data_losses_on_inner_change", call_observer.create_list_formatter(call_observer.text_from_data_loss)(value.data_losses_on_inner_change)))
end
function walks.CollectionContent(value, visitor)
	--: is(value, container_formats.CollectionContent)
	--: is(visitor, Visitor)
	--: returns()
	walk_collection_Collection(value.collection, visitor)
end

function kinds.InnerContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(container_formats.InnerContent, container_formats.InnerContent))
	local function unwrap(value)
		--: is(value, container_formats.InnerContent)
		--: returns(container_formats.InnerContent)
		if value.discriminator == "one content" then return kinds.SingleFileContent(watcher).unwrap(value)
		elseif value.discriminator == "folder" then return kinds.FolderContent(watcher).unwrap(value)
		else return kinds.CollectionContent(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, container_formats.InnerContent)
		--: returns(container_formats.InnerContent)
		if value.discriminator == "one content" then return kinds.SingleFileContent(watcher).wrap(value)
		elseif value.discriminator == "folder" then return kinds.FolderContent(watcher).wrap(value)
		else return kinds.CollectionContent(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.InnerContent(value)
	--: is(value, container_formats.InnerContent)
	--: returns(String)
		if value.discriminator == "one content" then return texts.SingleFileContent(value)
		elseif value.discriminator == "folder" then return texts.FolderContent(value)
		else return texts.CollectionContent(value) end
end
function walks.InnerContent(value, visitor)
	--: is(value, container_formats.InnerContent)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "one content" then walks.SingleFileContent(value, visitor)
		elseif value.discriminator == "folder" then walks.FolderContent(value, visitor)
		else walks.CollectionContent(value, visitor) end
end

function kinds.ContainerFormat(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(container_formats.ContainerFormat, container_formats.ContainerFormat))
	local function unwrap(value)
		--: is(value, container_formats.ContainerFormat)
		--: returns(container_formats.ContainerFormat)
		return ContainerFormat_originals[value] or value
	end
	local function wrap(value)
		--: is(value, container_formats.ContainerFormat)
		--: returns(container_formats.ContainerFormat)
		local own_is_recognized = value.is_recognized
		local own_read_inner_content = value.read_inner_content
		local kept = {} --: is(kept, List(container_formats.ContainerFormat))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_recognized = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_is_recognized(kind_file_File(watcher).unwrap(given), own_told) end, call_observer.boolean_wrapper, watcher.began, function(result)
				local call = { does = "container_formats.ContainerFormat.is_recognized", on = on(), given = given_noted, result = result } --: is(call, ContainerFormat_is_recognized)
				return call
			end)(told)
		end,
			read_inner_content = function(given, told)
			local given_noted = kind_file_File(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_read_inner_content(kind_file_File(watcher).unwrap(given), own_told) end, kinds.InnerContent(watcher), watcher.began, function(result)
				local call = { does = "container_formats.ContainerFormat.read_inner_content", on = on(), given = given_noted, result = result } --: is(call, ContainerFormat_read_inner_content)
				return call
			end)(told)
		end,
		} --: is(wrapped, container_formats.ContainerFormat)
		kept[1] = wrapped
		ContainerFormat_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ContainerFormat(value)
	--: is(value, container_formats.ContainerFormat)
	--: returns(String)
	return call_observer.format_record("ContainerFormat", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.ContainerFormat(value, visitor)
	--: is(value, container_formats.ContainerFormat)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ContainerFormat
	if take then take(value) end
end

function M.ContainerFormat(value, watcher)
	--: is(value, container_formats.ContainerFormat)
	--: is(watcher, Watcher)
	--: returns(container_formats.ContainerFormat)
	return kinds.ContainerFormat(watcher).wrap(value)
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
	elseif call.does == "collection.Collection.find_items" then
		collection_observer.visit(call, collection_visitor(visitor))
	elseif call.does == "collection.Collection.add_file" then
		collection_observer.visit(call, collection_visitor(visitor))
	elseif call.does == "collection.Collection.add_file_in_chunks" then
		collection_observer.visit(call, collection_visitor(visitor))
	elseif call.does == "collection.Collection.list_property_names" then
		collection_observer.visit(call, collection_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.write" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.finish" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriter.cancel" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.FileEntry.break_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_entry_by_name" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.subscribe_to_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_hard_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.OtherEntry.remove" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		folder_observer.visit(call, folder_visitor(visitor))
	elseif call.does == "container_formats.ContainerFormat.is_recognized" then
		walks.ContainerFormat(call.on, visitor)
		walk_file_File(call.given, visitor)
	else
		walks.ContainerFormat(call.on, visitor)
		walk_file_File(call.given, visitor)
		call_observer.walk_result(walks.InnerContent)(call.result, visitor)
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
	elseif call.does == "collection.Collection.find_items" then
		return collection_observer.to_text(call)
	elseif call.does == "collection.Collection.add_file" then
		return collection_observer.to_text(call)
	elseif call.does == "collection.Collection.add_file_in_chunks" then
		return collection_observer.to_text(call)
	elseif call.does == "collection.Collection.list_property_names" then
		return collection_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.write" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.finish" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.NewFileWriter.cancel" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.FileEntry.break_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.find_entry_by_name" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_chunks" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Folder.subscribe_to_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.find_entry_by_name" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_chunks" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_hard_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Subfolder.subscribe_to_changes" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.OtherEntry.remove" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return folder_observer.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		return folder_observer.to_text(call)
	elseif call.does == "container_formats.ContainerFormat.is_recognized" then
		return texts.ContainerFormat(call.on) .. ": is_recognized(" .. file_observer.texts.File(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_boolean)(call.result)
	else
		return texts.ContainerFormat(call.on) .. ": read_inner_content(" .. file_observer.texts.File(call.given) .. ")" .. call_observer.create_result_formatter(texts.InnerContent)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
