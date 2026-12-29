-- From lua/feeds/feed.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local feed = require("feeds.feed")
local results = require("results")
local watching = require("watching")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")
local folder = require("folders.folder")
local folder_watched = require("folders.folder_watched")

--: Place = OneOf("About.text", "Entry.text", "File.read", "File.read_part", "File.replace", "NewFile.content", "NewFileWriting.write", "Text.text", "TextHas.text", "TextIs.text", "UnreadText.read", "Writing.write")
--: About = { title = String, text = watching.Content, page_address = String }
--: Entry = { key = String, title = String, text = watching.Content, page_address = String, authors = List(String), tags = List(String), published_at_unix_seconds = Optional(Number), list_media = Function({ results.Told(List(feed.Medium)) }, { results.Running }) }
--: Medium_save = { does = "feed.Medium.save", on = feed.Medium, given = folder.NewPlace, result = Optional(results.Result(folder.PlacedFile)) }
--: Entry_list_media = { does = "feed.Entry.list_media", on = Entry, result = Optional(results.Result(List(feed.Medium))) }
--: Feed_read_about = { does = "feed.Feed.read_about", on = feed.Feed, result = Optional(results.Result(About)) }
--: Feed_list_entries = { does = "feed.Feed.list_entries", on = feed.Feed, part = Number, result = Optional(results.Result(watching.SomeOf(Entry))) }
--: Feed_find_one = { does = "feed.Feed.find_one", on = feed.Feed, given = String, result = Optional(results.Result(Optional(Entry))) }
--: Feed_follow_new_entries = { does = "feed.Feed.follow_new_entries", on = feed.Feed, heard = Optional(watching.Heard(Entry)) }
--: Call = OneOf(Medium_save, Entry_list_media, Feed_read_about, Feed_list_entries, Feed_find_one, Feed_follow_new_entries, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_give_up, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, folder_watched.NewFileWriting_write, folder_watched.NewFileWriting_finish, folder_watched.NewFileWriting_give_up, folder_watched.PlacedFile_remove, folder_watched.PlacedFile_rename, folder_watched.PlacedFile_move_to, folder_watched.PlacedFile_make_separate, folder_watched.Folder_list, folder_watched.Folder_find_one, folder_watched.Folder_add_file, folder_watched.Folder_add_file_in_pieces, folder_watched.Folder_add_same_file, folder_watched.Folder_add_folder, folder_watched.Folder_add_link, folder_watched.Folder_follow_changes, folder_watched.Subfolder_remove_if_empty, folder_watched.Subfolder_rename, folder_watched.Subfolder_move_to, folder_watched.Subfolder_list, folder_watched.Subfolder_find_one, folder_watched.Subfolder_add_file, folder_watched.Subfolder_add_file_in_pieces, folder_watched.Subfolder_add_same_file, folder_watched.Subfolder_add_folder, folder_watched.Subfolder_add_link, folder_watched.Subfolder_follow_changes, folder_watched.Link_remove, folder_watched.Other_remove, folder_watched.InAnother_remove_if_empty, folder_watched.InAnother_rename, folder_watched.InAnother_move_to)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Medium = Optional(Function({ feed.Medium }, {})), Entry = Optional(Function({ Entry }, {})), Feed = Optional(Function({ feed.Feed }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), Link = Optional(Function({ folder.Link }, {})), Other = Optional(Function({ folder.Other }, {})), InAnother = Optional(Function({ folder.InAnother }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Medium_originals = weak_map() --: is(Medium_originals, Map(feed.Medium, feed.Medium))
local Entry_originals = weak_map() --: is(Entry_originals, Map(feed.Entry, feed.Entry))
local Feed_originals = weak_map() --: is(Feed_originals, Map(feed.Feed, feed.Feed))
local Entry_whole = weak_map() --: is(Entry_whole, Map(Entry, feed.Entry))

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

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
--: is_function(folder_watcher, { Watcher }, { folder_watched.Watcher })
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.Link, Other = visitor.Other, InAnother = visitor.InAnother }
end
--: is_function(folder_visitor, { Visitor }, { folder_watched.Visitor })
local function walk_folder_NewPlace(value, visitor)
	--: is(value, folder.NewPlace)
	--: is(visitor, Visitor)
	folder_watched.walks.NewPlace(value, folder_visitor(visitor))
end
local function kind_folder_NewPlace(watcher)
	--: is(watcher, Watcher)
	return folder_watched.kinds.NewPlace(folder_watcher(watcher))
end
local function walk_folder_PlacedFile(value, visitor)
	--: is(value, folder.PlacedFile)
	--: is(visitor, Visitor)
	folder_watched.walks.PlacedFile(value, folder_visitor(visitor))
end
local function kind_folder_PlacedFile(watcher)
	--: is(watcher, Watcher)
	return folder_watched.kinds.PlacedFile(folder_watcher(watcher))
end

function kinds.About(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, feed.About)
		local own = { title = value.title, text = watching.content(keeps(watcher, "About.text")).note(value.text), page_address = value.page_address } --: is(own, About)
		return own
	end
	--: is_function(note, { feed.About }, { About })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.About, { Watcher }, { watching.Kind(feed.About, About) })
function texts.About(value)
	--: is(value, About)
	return watching.fields("About", watching.field("title", watching.quoted(value.title)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("page_address", watching.quoted(value.page_address)))
end

function kinds.MediumType(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.MediumType, { Watcher }, { watching.Kind(feed.MediumType, feed.MediumType) })
function texts.MediumType(value)
	--: is(value, feed.MediumType)
	return watching.quoted(value)
end

function kinds.Medium(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, feed.Medium)
		return Medium_originals[value] or value
	end
	--: is_function(unwrap, { feed.Medium }, { feed.Medium })
	local function wrap(value)
		--: is(value, feed.Medium)
		local own_save = value.save
		local kept = {} --: is(kept, List(feed.Medium))
		local function on() return kept[1] or value end
		local wrapped = {
			is = value.is,
			label = value.label,
			content_type = value.content_type,
			size_bytes = value.size_bytes,
			seconds = value.seconds,
			height_pixels = value.height_pixels,
			save = function(given, told)
			local given_noted = kind_folder_NewPlace(watcher).note(given)
			return watching.called(function(own_told) return own_save(kind_folder_NewPlace(watcher).unwrap(given), own_told) end, kind_folder_PlacedFile(watcher), watcher.began, function(result)
				local call = { does = "feed.Medium.save", on = on(), given = given_noted, result = result } --: is(call, Medium_save)
				return call
			end)(told)
		end,
		} --: is(wrapped, feed.Medium)
		kept[1] = wrapped
		Medium_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { feed.Medium }, { feed.Medium })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Medium, { Watcher }, { watching.Kind(feed.Medium, feed.Medium) })
function texts.Medium(value)
	--: is(value, feed.Medium)
	return watching.fields("Medium", watching.field("is", texts.MediumType(value.is)) .. watching.field("label", watching.quoted(value.label)) .. watching.field("content_type", watching.quoted(value.content_type)) .. watching.field("size_bytes", watching.optional_text(watching.number_text)(value.size_bytes)) .. watching.field("seconds", watching.optional_text(watching.number_text)(value.seconds)) .. watching.field("height_pixels", watching.optional_text(watching.number_text)(value.height_pixels)))
end
function walks.Medium(value, visitor)
	--: is(value, feed.Medium)
	--: is(visitor, Visitor)
	local take = visitor.Medium
	if take then take(value) end
end

function kinds.Entry(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, feed.Entry)
		local own = { key = value.key, title = value.title, text = watching.content(keeps(watcher, "Entry.text")).note(value.text), page_address = value.page_address, authors = value.authors, tags = value.tags, published_at_unix_seconds = value.published_at_unix_seconds, list_media = value.list_media } --: is(own, Entry)
		if keeps(watcher, "Entry.text") then Entry_whole[own] = value end
		return own
	end
	--: is_function(note, { feed.Entry }, { Entry })
	local function unwrap(value)
		--: is(value, feed.Entry)
		return Entry_originals[value] or value
	end
	--: is_function(unwrap, { feed.Entry }, { feed.Entry })
	local function wrap(value)
		--: is(value, feed.Entry)
		local own_list_media = value.list_media
		local kept = {} --: is(kept, List(feed.Entry))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			title = value.title,
			text = value.text,
			page_address = value.page_address,
			authors = value.authors,
			tags = value.tags,
			published_at_unix_seconds = value.published_at_unix_seconds,
			list_media = watching.called(own_list_media, watching.list(kinds.Medium(watcher)), watcher.began, function(result)
				local call = { does = "feed.Entry.list_media", on = on(), result = result } --: is(call, Entry_list_media)
				return call
			end),
		} --: is(wrapped, feed.Entry)
		kept[1] = wrapped
		Entry_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { feed.Entry }, { feed.Entry })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Entry, { Watcher }, { watching.Kind(feed.Entry, Entry) })
function texts.Entry(value)
	--: is(value, Entry)
	return watching.fields("Entry", watching.field("key", watching.quoted(value.key)) .. watching.field("title", watching.quoted(value.title)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("page_address", watching.quoted(value.page_address)) .. watching.field("authors", watching.list_text(watching.quoted)(value.authors)) .. watching.field("tags", watching.list_text(watching.quoted)(value.tags)) .. watching.field("published_at_unix_seconds", watching.optional_text(watching.number_text)(value.published_at_unix_seconds)))
end
function walks.Entry(value, visitor)
	--: is(value, Entry)
	--: is(visitor, Visitor)
	local take = visitor.Entry
	if take then take(value) end
end

function kinds.Feed(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, feed.Feed)
		return Feed_originals[value] or value
	end
	--: is_function(unwrap, { feed.Feed }, { feed.Feed })
	local function wrap(value)
		--: is(value, feed.Feed)
		local own_read_about = value.read_about
		local own_list_entries = value.list_entries
		local own_find_one = value.find_one
		local own_follow_new_entries = value.follow_new_entries
		local kept = {} --: is(kept, List(feed.Feed))
		local function on() return kept[1] or value end
		local wrapped = {
			read_about = watching.called(own_read_about, kinds.About(watcher), watcher.began, function(result)
				local call = { does = "feed.Feed.read_about", on = on(), result = result } --: is(call, Feed_read_about)
				return call
			end),
			list_entries = watching.listed(own_list_entries, kinds.Entry(watcher), watcher.began, function(part, result)
				local call = { does = "feed.Feed.list_entries", on = on(), part = part, result = result } --: is(call, Feed_list_entries)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Entry(watcher)), watcher.began, function(result)
				local call = { does = "feed.Feed.find_one", on = on(), given = given_noted, result = result } --: is(call, Feed_find_one)
				return call
			end)(told)
		end,
			follow_new_entries = watching.followed(own_follow_new_entries, kinds.Entry(watcher), watcher.began, function(heard)
				local call = { does = "feed.Feed.follow_new_entries", on = on(), heard = heard } --: is(call, Feed_follow_new_entries)
				return call
			end),
		} --: is(wrapped, feed.Feed)
		kept[1] = wrapped
		Feed_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { feed.Feed }, { feed.Feed })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Feed, { Watcher }, { watching.Kind(feed.Feed, feed.Feed) })
function texts.Feed(_)
	--: is(_, feed.Feed)
	return "Feed"
end
function walks.Feed(value, visitor)
	--: is(value, feed.Feed)
	--: is(visitor, Visitor)
	local take = visitor.Feed
	if take then take(value) end
end

function M.Medium(value, watcher)
	--: is(value, feed.Medium)
	--: is(watcher, Watcher)
	return kinds.Medium(watcher).wrap(value)
end
--: is_function(M.Medium, { feed.Medium, Watcher }, { feed.Medium })

function M.Entry(value, watcher)
	--: is(value, feed.Entry)
	--: is(watcher, Watcher)
	return kinds.Entry(watcher).wrap(value)
end
--: is_function(M.Entry, { feed.Entry, Watcher }, { feed.Entry })

function M.Feed(value, watcher)
	--: is(value, feed.Feed)
	--: is(watcher, Watcher)
	return kinds.Feed(watcher).wrap(value)
end
--: is_function(M.Feed, { feed.Feed, Watcher }, { feed.Feed })

function M.whole_Entry(value)
	--: is(value, Entry)
	return Entry_whole[value]
end
--: is_function(M.whole_Entry, { Entry }, { Optional(feed.Entry) })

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
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.finish" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.NewFileWriting.give_up" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.PlacedFile.make_separate" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Folder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.list" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.find_one" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_same_file" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_folder" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.add_link" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Subfolder.follow_changes" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Link.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.Other.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.InAnother.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "feed.Medium.save" then
		walks.Medium(call.on, visitor)
		walk_folder_NewPlace(call.given, visitor)
		watching.walk_result(walk_folder_PlacedFile)(call.result, visitor)
	elseif call.does == "feed.Entry.list_media" then
		walks.Entry(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Medium))(call.result, visitor)
	elseif call.does == "feed.Feed.read_about" then
		walks.Feed(call.on, visitor)
	elseif call.does == "feed.Feed.list_entries" then
		walks.Feed(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Entry))(call.result, visitor)
	elseif call.does == "feed.Feed.find_one" then
		walks.Feed(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Entry))(call.result, visitor)
	else
		walks.Feed(call.on, visitor)
		watching.walk_heard(walks.Entry)(call.heard, visitor)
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
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.finish" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.NewFileWriting.give_up" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.PlacedFile.make_separate" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Folder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.list" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.find_one" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_file_in_pieces" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_same_file" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_folder" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.add_link" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Subfolder.follow_changes" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Link.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.Other.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.InAnother.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "feed.Medium.save" then
		return texts.Medium(call.on) .. ": save(" .. folder_watched.texts.NewPlace(call.given) .. ")" .. watching.result_text(folder_watched.texts.PlacedFile)(call.result)
	elseif call.does == "feed.Entry.list_media" then
		return texts.Entry(call.on) .. ": list_media()" .. watching.result_text(watching.list_text(texts.Medium))(call.result)
	elseif call.does == "feed.Feed.read_about" then
		return texts.Feed(call.on) .. ": read_about()" .. watching.result_text(texts.About)(call.result)
	elseif call.does == "feed.Feed.list_entries" then
		return texts.Feed(call.on) .. ": list_entries(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Entry))(call.result)
	elseif call.does == "feed.Feed.find_one" then
		return texts.Feed(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Entry))(call.result)
	else
		return texts.Feed(call.on) .. ": follow_new_entries()" .. watching.heard_text(texts.Entry)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
