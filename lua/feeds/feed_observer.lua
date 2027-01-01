-- From lua/feeds/feed.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local feed = require("feeds.feed")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
local folder = require("folders.folder")
local folder_observer = require("folders.folder_observer")

--: Place = OneOf("About.text", "Entry.text", "File.read", "File.read_part", "File.replace", "FileContentWriter.write", "NewFile.content", "NewFileWriter.write", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: About = { title = String, text = call_observer.ObservedContent, page_address = String }
--: Entry = { key = String, title = String, text = call_observer.ObservedContent, page_address = String, authors = List(String), tags = List(String), published_at_unix_seconds = Optional(Number), list_media = Function({ results.ResultCallback(List(feed.Medium)) }, { results.Operation }) }
--: Medium_save = { does = "feed.Medium.save", on = feed.Medium, given = folder.EntryDestination, result = Optional(results.Result(folder.FileEntry)) }
--: Entry_list_media = { does = "feed.Entry.list_media", on = Entry, result = Optional(results.Result(List(feed.Medium))) }
--: Feed_read_about = { does = "feed.Feed.read_about", on = feed.Feed, result = Optional(results.Result(About)) }
--: Feed_list_entries = { does = "feed.Feed.list_entries", on = feed.Feed, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Entry))) }
--: Feed_find_one = { does = "feed.Feed.find_one", on = feed.Feed, given = String, result = Optional(results.Result(Optional(Entry))) }
--: Feed_follow_new_entries = { does = "feed.Feed.follow_new_entries", on = feed.Feed, heard = Optional(call_observer.SubscriptionEvent(Entry)) }
--: Call = OneOf(Medium_save, Entry_list_media, Feed_read_about, Feed_list_entries, Feed_find_one, Feed_follow_new_entries, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, folder_observer.NewFileWriter_write, folder_observer.NewFileWriter_finish, folder_observer.NewFileWriter_cancel, folder_observer.FileEntry_remove, folder_observer.FileEntry_rename, folder_observer.FileEntry_move_to, folder_observer.FileEntry_break_hard_link, folder_observer.Folder_list, folder_observer.Folder_find_entry_by_name, folder_observer.Folder_add_file, folder_observer.Folder_add_file_in_chunks, folder_observer.Folder_add_hard_link, folder_observer.Folder_add_folder, folder_observer.Folder_add_link, folder_observer.Folder_subscribe_to_changes, folder_observer.Subfolder_remove_if_empty, folder_observer.Subfolder_rename, folder_observer.Subfolder_move_to, folder_observer.Subfolder_list, folder_observer.Subfolder_find_entry_by_name, folder_observer.Subfolder_add_file, folder_observer.Subfolder_add_file_in_chunks, folder_observer.Subfolder_add_hard_link, folder_observer.Subfolder_add_folder, folder_observer.Subfolder_add_link, folder_observer.Subfolder_subscribe_to_changes, folder_observer.Link_remove, folder_observer.OtherEntry_remove, folder_observer.SubfolderOnlyFields_remove_if_empty, folder_observer.SubfolderOnlyFields_rename, folder_observer.SubfolderOnlyFields_move_to)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Medium = Optional(Function({ feed.Medium }, {})), Entry = Optional(Function({ Entry }, {})), Feed = Optional(Function({ feed.Feed }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})), NewFileWriter = Optional(Function({ folder.NewFileWriter }, {})), FileEntry = Optional(Function({ folder.FileEntry }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Medium_originals = weak_map() --: is(Medium_originals, Map(feed.Medium, feed.Medium))
local Entry_originals = weak_map() --: is(Entry_originals, Map(feed.Entry, feed.Entry))
local Feed_originals = weak_map() --: is(Feed_originals, Map(feed.Feed, feed.Feed))
local Entry_whole = weak_map() --: is(Entry_whole, Map(Entry, feed.Entry))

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
local function walk_folder_EntryDestination(value, visitor)
	--: is(value, folder.EntryDestination)
	--: is(visitor, Visitor)
	--: returns()
	folder_observer.walks.EntryDestination(value, folder_visitor(visitor))
end
local function kind_folder_EntryDestination(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.EntryDestination, folder.EntryDestination))
	return folder_observer.kinds.EntryDestination(folder_watcher(watcher))
end
local function walk_folder_FileEntry(value, visitor)
	--: is(value, folder.FileEntry)
	--: is(visitor, Visitor)
	--: returns()
	folder_observer.walks.FileEntry(value, folder_visitor(visitor))
end
local function kind_folder_FileEntry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(folder.FileEntry, folder.FileEntry))
	return folder_observer.kinds.FileEntry(folder_watcher(watcher))
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(feed.About, About))
	local function create_observed_value(value)
		--: is(value, feed.About)
		--: returns(About)
		local own = { title = value.title, text = call_observer.create_content_wrapper(keeps(watcher, "About.text")).create_observed_value(value.text), page_address = value.page_address } --: is(own, About)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.About(value)
	--: is(value, About)
	--: returns(String)
	return call_observer.format_record("About", call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("page_address", call_observer.quote_text(value.page_address)))
end

function kinds.MediumType(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(feed.MediumType, feed.MediumType))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MediumType(value)
	--: is(value, feed.MediumType)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Medium(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(feed.Medium, feed.Medium))
	local function unwrap(value)
		--: is(value, feed.Medium)
		--: returns(feed.Medium)
		return Medium_originals[value] or value
	end
	local function wrap(value)
		--: is(value, feed.Medium)
		--: returns(feed.Medium)
		local own_save = value.save
		local kept = {} --: is(kept, List(feed.Medium))
		local function on() return kept[1] or value end
		local wrapped = {
			discriminator = value.discriminator,
			label = value.label,
			content_type = value.content_type,
			size_bytes = value.size_bytes,
			seconds = value.seconds,
			height_pixels = value.height_pixels,
			save = function(given, told)
			local given_noted = kind_folder_EntryDestination(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_save(kind_folder_EntryDestination(watcher).unwrap(given), own_told) end, kind_folder_FileEntry(watcher), watcher.began, function(result)
				local call = { does = "feed.Medium.save", on = on(), given = given_noted, result = result } --: is(call, Medium_save)
				return call
			end)(told)
		end,
		} --: is(wrapped, feed.Medium)
		kept[1] = wrapped
		Medium_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Medium(value)
	--: is(value, feed.Medium)
	--: returns(String)
	return call_observer.format_record("Medium", call_observer.format_field("discriminator", texts.MediumType(value.discriminator)) .. call_observer.format_field("label", call_observer.quote_text(value.label)) .. call_observer.format_field("content_type", call_observer.quote_text(value.content_type)) .. call_observer.format_field("size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.size_bytes)) .. call_observer.format_field("seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.seconds)) .. call_observer.format_field("height_pixels", call_observer.create_optional_formatter(call_observer.text_from_number)(value.height_pixels)))
end
function walks.Medium(value, visitor)
	--: is(value, feed.Medium)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Medium
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(feed.Entry, Entry))
	local function create_observed_value(value)
		--: is(value, feed.Entry)
		--: returns(Entry)
		local own = { key = value.key, title = value.title, text = call_observer.create_content_wrapper(keeps(watcher, "Entry.text")).create_observed_value(value.text), page_address = value.page_address, authors = value.authors, tags = value.tags, published_at_unix_seconds = value.published_at_unix_seconds, list_media = value.list_media } --: is(own, Entry)
		if keeps(watcher, "Entry.text") then Entry_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, feed.Entry)
		--: returns(feed.Entry)
		return Entry_originals[value] or value
	end
	local function wrap(value)
		--: is(value, feed.Entry)
		--: returns(feed.Entry)
		local own_list_media = value.list_media
		local kept = {} --: is(kept, List(feed.Entry))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			title = value.title,
			text = value.text,
			page_address = value.page_address,
			authors = value.authors,
			tags = value.tags,
			published_at_unix_seconds = value.published_at_unix_seconds,
			list_media = call_observer.wrap_async_function(own_list_media, call_observer.create_list_wrapper(kinds.Medium(watcher)), watcher.began, function(result)
				local call = { does = "feed.Entry.list_media", on = on(), result = result } --: is(call, Entry_list_media)
				return call
			end),
		} --: is(wrapped, feed.Entry)
		kept[1] = wrapped
		Entry_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Entry(value)
	--: is(value, Entry)
	--: returns(String)
	return call_observer.format_record("Entry", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("title", call_observer.quote_text(value.title)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("page_address", call_observer.quote_text(value.page_address)) .. call_observer.format_field("authors", call_observer.create_list_formatter(call_observer.quote_text)(value.authors)) .. call_observer.format_field("tags", call_observer.create_list_formatter(call_observer.quote_text)(value.tags)) .. call_observer.format_field("published_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.published_at_unix_seconds)))
end
function walks.Entry(value, visitor)
	--: is(value, Entry)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Entry
	if take then take(value) end
end

function kinds.Feed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(feed.Feed, feed.Feed))
	local function unwrap(value)
		--: is(value, feed.Feed)
		--: returns(feed.Feed)
		return Feed_originals[value] or value
	end
	local function wrap(value)
		--: is(value, feed.Feed)
		--: returns(feed.Feed)
		local own_read_about = value.read_about
		local own_list_entries = value.list_entries
		local own_find_one = value.find_one
		local own_follow_new_entries = value.follow_new_entries
		local kept = {} --: is(kept, List(feed.Feed))
		local function on() return kept[1] or value end
		local wrapped = {
			read_about = call_observer.wrap_async_function(own_read_about, kinds.About(watcher), watcher.began, function(result)
				local call = { does = "feed.Feed.read_about", on = on(), result = result } --: is(call, Feed_read_about)
				return call
			end),
			list_entries = call_observer.wrap_list_function(own_list_entries, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "feed.Feed.list_entries", on = on(), part = part, result = result } --: is(call, Feed_list_entries)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "feed.Feed.find_one", on = on(), given = given_noted, result = result } --: is(call, Feed_find_one)
				return call
			end)(told)
		end,
			follow_new_entries = call_observer.wrap_subscription(own_follow_new_entries, kinds.Entry(watcher), watcher.began, function(heard)
				local call = { does = "feed.Feed.follow_new_entries", on = on(), heard = heard } --: is(call, Feed_follow_new_entries)
				return call
			end),
		} --: is(wrapped, feed.Feed)
		kept[1] = wrapped
		Feed_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Feed(_)
	--: is(_, feed.Feed)
	--: returns(String)
	return "Feed"
end
function walks.Feed(value, visitor)
	--: is(value, feed.Feed)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Feed
	if take then take(value) end
end

function M.Medium(value, watcher)
	--: is(value, feed.Medium)
	--: is(watcher, Watcher)
	--: returns(feed.Medium)
	return kinds.Medium(watcher).wrap(value)
end

function M.Entry(value, watcher)
	--: is(value, feed.Entry)
	--: is(watcher, Watcher)
	--: returns(feed.Entry)
	return kinds.Entry(watcher).wrap(value)
end

function M.Feed(value, watcher)
	--: is(value, feed.Feed)
	--: is(watcher, Watcher)
	--: returns(feed.Feed)
	return kinds.Feed(watcher).wrap(value)
end

function M.whole_Entry(value)
	--: is(value, Entry)
	--: returns(Optional(feed.Entry))
	return Entry_whole[value]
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
	elseif call.does == "feed.Medium.save" then
		walks.Medium(call.on, visitor)
		walk_folder_EntryDestination(call.given, visitor)
		call_observer.walk_result(walk_folder_FileEntry)(call.result, visitor)
	elseif call.does == "feed.Entry.list_media" then
		walks.Entry(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Medium))(call.result, visitor)
	elseif call.does == "feed.Feed.read_about" then
		walks.Feed(call.on, visitor)
	elseif call.does == "feed.Feed.list_entries" then
		walks.Feed(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Entry))(call.result, visitor)
	elseif call.does == "feed.Feed.find_one" then
		walks.Feed(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Entry))(call.result, visitor)
	else
		walks.Feed(call.on, visitor)
		call_observer.walk_subscription_event(walks.Entry)(call.heard, visitor)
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
	elseif call.does == "feed.Medium.save" then
		return texts.Medium(call.on) .. ": save(" .. folder_observer.texts.EntryDestination(call.given) .. ")" .. call_observer.create_result_formatter(folder_observer.texts.FileEntry)(call.result)
	elseif call.does == "feed.Entry.list_media" then
		return texts.Entry(call.on) .. ": list_media()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Medium))(call.result)
	elseif call.does == "feed.Feed.read_about" then
		return texts.Feed(call.on) .. ": read_about()" .. call_observer.create_result_formatter(texts.About)(call.result)
	elseif call.does == "feed.Feed.list_entries" then
		return texts.Feed(call.on) .. ": list_entries(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Entry))(call.result)
	elseif call.does == "feed.Feed.find_one" then
		return texts.Feed(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Entry))(call.result)
	else
		return texts.Feed(call.on) .. ": follow_new_entries()" .. call_observer.create_subscription_event_formatter(texts.Entry)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
