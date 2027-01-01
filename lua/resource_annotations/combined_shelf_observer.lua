-- From lua/resource_annotations/combined_shelf.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local combined_shelf = require("resource_annotations.combined_shelf")
local results = require("results")
local call_observer = require("call_observer")
local chat = require("chats.chat")
local chat_observer = require("chats.chat_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local file = require("files.file")
local file_observer = require("files.file_observer")
local folder = require("folders.folder")
local folder_observer = require("folders.folder_observer")
local people = require("people.people")
local people_observer = require("people.people_observer")
local game = require("games.game")
local game_observer = require("games.game_observer")
local mail = require("mail.mail")
local mail_observer = require("mail.mail_observer")
local structured_data = require("pages.structured_data")
local structured_data_observer = require("pages.structured_data_observer")
local page = require("pages.page")
local page_observer = require("pages.page_observer")

--: Place = OneOf("Answer.values", "Attachment.read", "Chat.send_text", "File.read", "File.read_part", "File.replace", "FileContentWriter.write", "Mail.subject", "MailContent.html", "MailContent.text", "Message.edit", "Message.reply", "Message.text", "NewAttachment.content", "NewFile.content", "NewFile.text", "NewFileWriter.write", "NewMail.html", "NewMail.subject", "NewMail.text", "NewPerson.notes", "Page.text", "Person.notes", "PersonChanges.notes", "Picture.content", "Quoted.text", "SentFile.read", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: Page = { discriminator = "page", page = page_observer.Page }
--: Mail = { discriminator = "mail", mail = mail_observer.Mail }
--: Message = { discriminator = "message", chat_name = String, message = chat_observer.Message }
--: Thing = OneOf(Page, combined_shelf.Game, Mail, Message, combined_shelf.File)
--: NewMark = { thing = Thing, properties = List(property_observer.Property) }
--: Mark = { properties = List(property_observer.Property), open = Function({ results.ResultCallback(combined_shelf.Thing) }, { results.Operation }), change = Function({ List(property.Property), results.ResultCallback(combined_shelf.Mark) }, { results.Operation }), take_out = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: Mark_open = { does = "combined_shelf.Mark.open", on = Mark, result = Optional(results.Result(Thing)) }
--: Mark_change = { does = "combined_shelf.Mark.change", on = Mark, given = List(property_observer.Property), result = Optional(results.Result(Mark)) }
--: Mark_take_out = { does = "combined_shelf.Mark.take_out", on = Mark, result = Optional(results.Result(results.NoValue)) }
--: Shelf_put_on = { does = "combined_shelf.Shelf.put_on", on = combined_shelf.Shelf, given = NewMark, result = Optional(results.Result(Mark)) }
--: Shelf_list_marks_of = { does = "combined_shelf.Shelf.list_marks_of", on = combined_shelf.Shelf, given = Thing, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(Mark)))) }
--: Shelf_find_items = { does = "combined_shelf.Shelf.find_items", on = combined_shelf.Shelf, given = List(property_observer.Condition), part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Mark))) }
--: Call = OneOf(Mark_open, Mark_change, Mark_take_out, Shelf_put_on, Shelf_list_marks_of, Shelf_find_items, chat_observer.SentFile_read, chat_observer.Reaction_take_back, chat_observer.Message_reply, chat_observer.Message_edit, chat_observer.Message_remove, chat_observer.Message_react, chat_observer.Chat_send_text, chat_observer.Chat_send_file, chat_observer.Chat_list_people, chat_observer.Chat_follow_messages, chat_observer.Chat_list_messages, chat_observer.Chat_find_one, property_observer.Call, file_observer.FileContentWriter_write, file_observer.FileContentWriter_finish, file_observer.FileContentWriter_cancel, file_observer.File_read, file_observer.File_read_part, file_observer.File_replace, file_observer.File_replace_in_chunks, file_observer.File_set_is_program, file_observer.File_set_changed_at, file_observer.File_delete_everywhere, file_observer.File_list_properties, file_observer.File_set_property, file_observer.File_add_another_property, file_observer.File_remove_property, folder_observer.NewFileWriter_write, folder_observer.NewFileWriter_finish, folder_observer.NewFileWriter_cancel, folder_observer.FileEntry_remove, folder_observer.FileEntry_rename, folder_observer.FileEntry_move_to, folder_observer.FileEntry_break_hard_link, folder_observer.Folder_list, folder_observer.Folder_find_entry_by_name, folder_observer.Folder_add_file, folder_observer.Folder_add_file_in_chunks, folder_observer.Folder_add_hard_link, folder_observer.Folder_add_folder, folder_observer.Folder_add_link, folder_observer.Folder_subscribe_to_changes, folder_observer.Subfolder_remove_if_empty, folder_observer.Subfolder_rename, folder_observer.Subfolder_move_to, folder_observer.Subfolder_list, folder_observer.Subfolder_find_entry_by_name, folder_observer.Subfolder_add_file, folder_observer.Subfolder_add_file_in_chunks, folder_observer.Subfolder_add_hard_link, folder_observer.Subfolder_add_folder, folder_observer.Subfolder_add_link, folder_observer.Subfolder_subscribe_to_changes, folder_observer.Link_remove, folder_observer.OtherEntry_remove, folder_observer.SubfolderOnlyFields_remove_if_empty, folder_observer.SubfolderOnlyFields_rename, folder_observer.SubfolderOnlyFields_move_to, people_observer.Person_read_picture, people_observer.Person_change, people_observer.Person_remove, people_observer.AddressBook_list_people, people_observer.AddressBook_find_one, people_observer.AddressBook_add_person, people_observer.AddressBook_subscribe_to_changes, people_observer.AddressBook_remove_with_all_people, people_observer.AddressBookAccount_list_address_books, people_observer.AddressBookAccount_add_address_book, game_observer.GameSession_wait_for_end, game_observer.GameSession_quit, game_observer.Game_launch, game_observer.Game_list_running_sessions, game_observer.GameMetadata_read_cover, game_observer.Mod_turn_on, game_observer.Mod_turn_off, game_observer.Language_choose, game_observer.LaunchOption_choose, game_observer.LibraryEntry_install, game_observer.LibraryEntry_uninstall, game_observer.LibraryEntry_list_mods, game_observer.Library_list_games, game_observer.Library_find_game, mail_observer.Attachment_read, mail_observer.Mail_read, mail_observer.Mail_mark_as_read, mail_observer.Mail_mark_as_unread, mail_observer.Mail_mark_as_flagged, mail_observer.Mail_mark_as_unflagged, mail_observer.Mail_set_labels, mail_observer.Mail_move_to, mail_observer.Mail_move_to_trash, mail_observer.Mail_remove_for_good, mail_observer.Draft_read, mail_observer.Draft_replace, mail_observer.Mailbox_list_mails, mail_observer.Mailbox_find_one, mail_observer.Mailbox_find_one_by_message_id, mail_observer.Mailbox_follow_new_mails, mail_observer.Mailbox_find_items, mail_observer.Mailbox_add_draft, mail_observer.Mailbox_add_sent_mail, mail_observer.Mailbox_rename, mail_observer.Mailbox_remove_with_all_mails, mail_observer.MailAccount_list_mailboxes, mail_observer.MailAccount_add_mailbox, mail_observer.MailSender_send_mail, page_observer.Link_load_target_page, page_observer.Form_submit, page_observer.PageLoader_load_page)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Mark = Optional(Function({ Mark }, {})), Shelf = Optional(Function({ combined_shelf.Shelf }, {})), SentFile = Optional(Function({ chat.SentFile }, {})), Reaction = Optional(Function({ chat.Reaction }, {})), Message = Optional(Function({ chat_observer.Message }, {})), Chat = Optional(Function({ chat.Chat }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), FileContentWriter = Optional(Function({ file.FileContentWriter }, {})), File = Optional(Function({ file.File }, {})), NewFileWriter = Optional(Function({ folder.NewFileWriter }, {})), FileEntry = Optional(Function({ folder.FileEntry }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), folder_Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), Person = Optional(Function({ people_observer.Person }, {})), AddressBook = Optional(Function({ people.AddressBook }, {})), AddressBookAccount = Optional(Function({ people.AddressBookAccount }, {})), GameSession = Optional(Function({ game.GameSession }, {})), Game = Optional(Function({ game.Game }, {})), GameMetadata = Optional(Function({ game.GameMetadata }, {})), Mod = Optional(Function({ game.Mod }, {})), Language = Optional(Function({ game.Language }, {})), LaunchOption = Optional(Function({ game.LaunchOption }, {})), LibraryEntry = Optional(Function({ game.LibraryEntry }, {})), Library = Optional(Function({ game.Library }, {})), Attachment = Optional(Function({ mail.Attachment }, {})), Mail = Optional(Function({ mail_observer.Mail }, {})), Draft = Optional(Function({ mail.Draft }, {})), Mailbox = Optional(Function({ mail.Mailbox }, {})), MailAccount = Optional(Function({ mail.MailAccount }, {})), MailSender = Optional(Function({ mail.MailSender }, {})), page_Link = Optional(Function({ page.Link }, {})), Form = Optional(Function({ page.Form }, {})), PageLoader = Optional(Function({ page.PageLoader }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Mark_originals = weak_map() --: is(Mark_originals, Map(combined_shelf.Mark, combined_shelf.Mark))
local Shelf_originals = weak_map() --: is(Shelf_originals, Map(combined_shelf.Shelf, combined_shelf.Shelf))
local Mark_whole = weak_map() --: is(Mark_whole, Map(Mark, combined_shelf.Mark))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function chat_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(chat_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function chat_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(chat_observer.Visitor)
	return { SentFile = visitor.SentFile, Reaction = visitor.Reaction, Message = visitor.Message, Chat = visitor.Chat }
end
local function walk_chat_Message(value, visitor)
	--: is(value, chat_observer.Message)
	--: is(visitor, Visitor)
	--: returns()
	chat_observer.walks.Message(value, chat_visitor(visitor))
end
local function kind_chat_Message(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Message, chat_observer.Message))
	return chat_observer.kinds.Message(chat_watcher(watcher))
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
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Property, property_observer.Property))
	return property_observer.kinds.Property(property_watcher(watcher))
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Condition, property_observer.Condition))
	return property_observer.kinds.Condition(property_watcher(watcher))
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
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File, NewFileWriter = visitor.NewFileWriter, FileEntry = visitor.FileEntry, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.folder_Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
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

local function people_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(people_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function people_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(people_observer.Visitor)
	return { Person = visitor.Person, AddressBook = visitor.AddressBook, AddressBookAccount = visitor.AddressBookAccount }
end

local function game_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(game_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function game_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(game_observer.Visitor)
	return { UnreadText = visitor.UnreadText, FileContentWriter = visitor.FileContentWriter, File = visitor.File, NewFileWriter = visitor.NewFileWriter, FileEntry = visitor.FileEntry, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.folder_Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields, Person = visitor.Person, AddressBook = visitor.AddressBook, AddressBookAccount = visitor.AddressBookAccount, GameSession = visitor.GameSession, Game = visitor.Game, GameMetadata = visitor.GameMetadata, Mod = visitor.Mod, Language = visitor.Language, LaunchOption = visitor.LaunchOption, LibraryEntry = visitor.LibraryEntry, Library = visitor.Library }
end
local function walk_game_LibraryEntry(value, visitor)
	--: is(value, game.LibraryEntry)
	--: is(visitor, Visitor)
	--: returns()
	game_observer.walks.LibraryEntry(value, game_visitor(visitor))
end
local function kind_game_LibraryEntry(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(game.LibraryEntry, game.LibraryEntry))
	return game_observer.kinds.LibraryEntry(game_watcher(watcher))
end

local function mail_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(mail_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function mail_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(mail_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Attachment = visitor.Attachment, Mail = visitor.Mail, Draft = visitor.Draft, Mailbox = visitor.Mailbox, MailAccount = visitor.MailAccount, MailSender = visitor.MailSender }
end
local function walk_mail_Mail(value, visitor)
	--: is(value, mail_observer.Mail)
	--: is(visitor, Visitor)
	--: returns()
	mail_observer.walks.Mail(value, mail_visitor(visitor))
end
local function kind_mail_Mail(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.Mail, mail_observer.Mail))
	return mail_observer.kinds.Mail(mail_watcher(watcher))
end

local function structured_data_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(structured_data_observer.Watcher)
	return {  }
end

local function page_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(page_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function page_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(page_observer.Visitor)
	return { Link = visitor.page_Link, Form = visitor.Form, PageLoader = visitor.PageLoader }
end
local function walk_page_Page(value, visitor)
	--: is(value, page_observer.Page)
	--: is(visitor, Visitor)
	--: returns()
	page_observer.walks.Page(value, page_visitor(visitor))
end
local function kind_page_Page(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(page.Page, page_observer.Page))
	return page_observer.kinds.Page(page_watcher(watcher))
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.Page, Page))
	local function create_observed_value(value)
		--: is(value, combined_shelf.Page)
		--: returns(Page)
		local own = { discriminator = "page", page = kind_page_Page(watcher).create_observed_value(value.page) } --: is(own, Page)
		return own
	end
	local function unwrap(value)
		--: is(value, combined_shelf.Page)
		--: returns(combined_shelf.Page)
		return { discriminator = "page", page = kind_page_Page(watcher).unwrap(value.page) }
	end
	local function wrap(value)
		--: is(value, combined_shelf.Page)
		--: returns(combined_shelf.Page)
		return {
			discriminator = "page",
			page = kind_page_Page(watcher).wrap(value.page),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Page(value)
	--: is(value, Page)
	--: returns(String)
	return call_observer.format_record("Page", call_observer.format_field("page", page_observer.texts.Page(value.page)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	--: returns()
	walk_page_Page(value.page, visitor)
end

function kinds.Game(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.Game, combined_shelf.Game))
	local function unwrap(value)
		--: is(value, combined_shelf.Game)
		--: returns(combined_shelf.Game)
		return { discriminator = "game", library_name = value.library_name, game = kind_game_LibraryEntry(watcher).unwrap(value.game) }
	end
	local function wrap(value)
		--: is(value, combined_shelf.Game)
		--: returns(combined_shelf.Game)
		return {
			discriminator = "game",
			library_name = value.library_name,
			game = kind_game_LibraryEntry(watcher).wrap(value.game),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Game(value)
	--: is(value, combined_shelf.Game)
	--: returns(String)
	return call_observer.format_record("Game", call_observer.format_field("library_name", call_observer.quote_text(value.library_name)) .. call_observer.format_field("game", game_observer.texts.LibraryEntry(value.game)))
end
function walks.Game(value, visitor)
	--: is(value, combined_shelf.Game)
	--: is(visitor, Visitor)
	--: returns()
	walk_game_LibraryEntry(value.game, visitor)
end

function kinds.Mail(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.Mail, Mail))
	local function create_observed_value(value)
		--: is(value, combined_shelf.Mail)
		--: returns(Mail)
		local own = { discriminator = "mail", mail = kind_mail_Mail(watcher).create_observed_value(value.mail) } --: is(own, Mail)
		return own
	end
	local function unwrap(value)
		--: is(value, combined_shelf.Mail)
		--: returns(combined_shelf.Mail)
		return { discriminator = "mail", mail = kind_mail_Mail(watcher).unwrap(value.mail) }
	end
	local function wrap(value)
		--: is(value, combined_shelf.Mail)
		--: returns(combined_shelf.Mail)
		return {
			discriminator = "mail",
			mail = kind_mail_Mail(watcher).wrap(value.mail),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Mail(value)
	--: is(value, Mail)
	--: returns(String)
	return call_observer.format_record("Mail", call_observer.format_field("mail", mail_observer.texts.Mail(value.mail)))
end
function walks.Mail(value, visitor)
	--: is(value, Mail)
	--: is(visitor, Visitor)
	--: returns()
	walk_mail_Mail(value.mail, visitor)
end

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.Message, Message))
	local function create_observed_value(value)
		--: is(value, combined_shelf.Message)
		--: returns(Message)
		local own = { discriminator = "message", chat_name = value.chat_name, message = kind_chat_Message(watcher).create_observed_value(value.message) } --: is(own, Message)
		return own
	end
	local function unwrap(value)
		--: is(value, combined_shelf.Message)
		--: returns(combined_shelf.Message)
		return { discriminator = "message", chat_name = value.chat_name, message = kind_chat_Message(watcher).unwrap(value.message) }
	end
	local function wrap(value)
		--: is(value, combined_shelf.Message)
		--: returns(combined_shelf.Message)
		return {
			discriminator = "message",
			chat_name = value.chat_name,
			message = kind_chat_Message(watcher).wrap(value.message),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Message(value)
	--: is(value, Message)
	--: returns(String)
	return call_observer.format_record("Message", call_observer.format_field("chat_name", call_observer.quote_text(value.chat_name)) .. call_observer.format_field("message", chat_observer.texts.Message(value.message)))
end
function walks.Message(value, visitor)
	--: is(value, Message)
	--: is(visitor, Visitor)
	--: returns()
	walk_chat_Message(value.message, visitor)
end

function kinds.File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.File, combined_shelf.File))
	local function unwrap(value)
		--: is(value, combined_shelf.File)
		--: returns(combined_shelf.File)
		return { discriminator = "file", folder_names = value.folder_names, file = kind_folder_FileEntry(watcher).unwrap(value.file) }
	end
	local function wrap(value)
		--: is(value, combined_shelf.File)
		--: returns(combined_shelf.File)
		return {
			discriminator = "file",
			folder_names = value.folder_names,
			file = kind_folder_FileEntry(watcher).wrap(value.file),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.File(value)
	--: is(value, combined_shelf.File)
	--: returns(String)
	return call_observer.format_record("File", call_observer.format_field("folder_names", call_observer.create_list_formatter(call_observer.quote_text)(value.folder_names)) .. call_observer.format_field("file", folder_observer.texts.FileEntry(value.file)))
end
function walks.File(value, visitor)
	--: is(value, combined_shelf.File)
	--: is(visitor, Visitor)
	--: returns()
	walk_folder_FileEntry(value.file, visitor)
end

function kinds.Thing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.Thing, Thing))
	local function create_observed_value(value)
		--: is(value, combined_shelf.Thing)
		--: returns(Thing)
		if value.discriminator == "page" then return kinds.Page(watcher).create_observed_value(value)
		elseif value.discriminator == "game" then return kinds.Game(watcher).create_observed_value(value)
		elseif value.discriminator == "mail" then return kinds.Mail(watcher).create_observed_value(value)
		elseif value.discriminator == "message" then return kinds.Message(watcher).create_observed_value(value)
		else return kinds.File(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, combined_shelf.Thing)
		--: returns(combined_shelf.Thing)
		if value.discriminator == "page" then return kinds.Page(watcher).unwrap(value)
		elseif value.discriminator == "game" then return kinds.Game(watcher).unwrap(value)
		elseif value.discriminator == "mail" then return kinds.Mail(watcher).unwrap(value)
		elseif value.discriminator == "message" then return kinds.Message(watcher).unwrap(value)
		else return kinds.File(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, combined_shelf.Thing)
		--: returns(combined_shelf.Thing)
		if value.discriminator == "page" then return kinds.Page(watcher).wrap(value)
		elseif value.discriminator == "game" then return kinds.Game(watcher).wrap(value)
		elseif value.discriminator == "mail" then return kinds.Mail(watcher).wrap(value)
		elseif value.discriminator == "message" then return kinds.Message(watcher).wrap(value)
		else return kinds.File(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Thing(value)
	--: is(value, Thing)
	--: returns(String)
		if value.discriminator == "page" then return texts.Page(value)
		elseif value.discriminator == "game" then return texts.Game(value)
		elseif value.discriminator == "mail" then return texts.Mail(value)
		elseif value.discriminator == "message" then return texts.Message(value)
		else return texts.File(value) end
end
function walks.Thing(value, visitor)
	--: is(value, Thing)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "page" then walks.Page(value, visitor)
		elseif value.discriminator == "game" then walks.Game(value, visitor)
		elseif value.discriminator == "mail" then walks.Mail(value, visitor)
		elseif value.discriminator == "message" then walks.Message(value, visitor)
		else walks.File(value, visitor) end
end

function kinds.NewMark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.NewMark, NewMark))
	local function create_observed_value(value)
		--: is(value, combined_shelf.NewMark)
		--: returns(NewMark)
		local own = { thing = kinds.Thing(watcher).create_observed_value(value.thing), properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties) } --: is(own, NewMark)
		return own
	end
	local function unwrap(value)
		--: is(value, combined_shelf.NewMark)
		--: returns(combined_shelf.NewMark)
		return { thing = kinds.Thing(watcher).unwrap(value.thing), properties = value.properties }
	end
	local function wrap(value)
		--: is(value, combined_shelf.NewMark)
		--: returns(combined_shelf.NewMark)
		return {
			thing = kinds.Thing(watcher).wrap(value.thing),
			properties = value.properties,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.NewMark(value)
	--: is(value, NewMark)
	--: returns(String)
	return call_observer.format_record("NewMark", call_observer.format_field("thing", texts.Thing(value.thing)) .. call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end
function walks.NewMark(value, visitor)
	--: is(value, NewMark)
	--: is(visitor, Visitor)
	--: returns()
	walks.Thing(value.thing, visitor)
end

function kinds.Mark(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.Mark, Mark))
	local function create_observed_value(value)
		--: is(value, combined_shelf.Mark)
		--: returns(Mark)
		local own = { properties = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(value.properties), open = value.open, change = value.change, take_out = value.take_out } --: is(own, Mark)
		if keeps(watcher, "TextProperty.text") then Mark_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, combined_shelf.Mark)
		--: returns(combined_shelf.Mark)
		return Mark_originals[value] or value
	end
	local function wrap(value)
		--: is(value, combined_shelf.Mark)
		--: returns(combined_shelf.Mark)
		local own_open = value.open
		local own_change = value.change
		local own_take_out = value.take_out
		local kept = {} --: is(kept, List(combined_shelf.Mark))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			properties = value.properties,
			open = call_observer.wrap_async_function(own_open, kinds.Thing(watcher), watcher.began, function(result)
				local call = { does = "combined_shelf.Mark.open", on = on(), result = result } --: is(call, Mark_open)
				return call
			end),
			change = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kind_property_Property(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(call_observer.create_list_wrapper(kind_property_Property(watcher)).unwrap(given), own_told) end, kinds.Mark(watcher), watcher.began, function(result)
				local call = { does = "combined_shelf.Mark.change", on = on(), given = given_noted, result = result } --: is(call, Mark_change)
				return call
			end)(told)
		end,
			take_out = call_observer.wrap_async_function(own_take_out, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "combined_shelf.Mark.take_out", on = on(), result = result } --: is(call, Mark_take_out)
				return call
			end),
		} --: is(wrapped, combined_shelf.Mark)
		kept[1] = wrapped
		Mark_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Mark(value)
	--: is(value, Mark)
	--: returns(String)
	return call_observer.format_record("Mark", call_observer.format_field("properties", call_observer.create_list_formatter(property_observer.texts.Property)(value.properties)))
end
function walks.Mark(value, visitor)
	--: is(value, Mark)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Mark
	if take then take(value) end
end

function kinds.Shelf(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(combined_shelf.Shelf, combined_shelf.Shelf))
	local function unwrap(value)
		--: is(value, combined_shelf.Shelf)
		--: returns(combined_shelf.Shelf)
		return Shelf_originals[value] or value
	end
	local function wrap(value)
		--: is(value, combined_shelf.Shelf)
		--: returns(combined_shelf.Shelf)
		local own_put_on = value.put_on
		local own_list_marks_of = value.list_marks_of
		local own_find_items = value.find_items
		local kept = {} --: is(kept, List(combined_shelf.Shelf))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			put_on = function(given, told)
			local given_noted = kinds.NewMark(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_put_on(kinds.NewMark(watcher).unwrap(given), own_told) end, kinds.Mark(watcher), watcher.began, function(result)
				local call = { does = "combined_shelf.Shelf.put_on", on = on(), given = given_noted, result = result } --: is(call, Shelf_put_on)
				return call
			end)(told)
		end,
			list_marks_of = function(given, told)
			local given_noted = kinds.Thing(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_list_marks_of(kinds.Thing(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(call_observer.create_list_wrapper(kinds.Mark(watcher))), watcher.began, function(result)
				local call = { does = "combined_shelf.Shelf.list_marks_of", on = on(), given = given_noted, result = result } --: is(call, Shelf_list_marks_of)
				return call
			end)(told)
		end,
			find_items = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kind_property_Condition(watcher)).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_find_items(call_observer.create_list_wrapper(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Mark(watcher), watcher.began, function(part, result)
				local call = { does = "combined_shelf.Shelf.find_items", on = on(), given = given_noted, part = part, result = result } --: is(call, Shelf_find_items)
				return call
			end, 1)(told)
		end,
		} --: is(wrapped, combined_shelf.Shelf)
		kept[1] = wrapped
		Shelf_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Shelf(value)
	--: is(value, combined_shelf.Shelf)
	--: returns(String)
	return call_observer.format_record("Shelf", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.Shelf(value, visitor)
	--: is(value, combined_shelf.Shelf)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Shelf
	if take then take(value) end
end

function M.Mark(value, watcher)
	--: is(value, combined_shelf.Mark)
	--: is(watcher, Watcher)
	--: returns(combined_shelf.Mark)
	return kinds.Mark(watcher).wrap(value)
end

function M.Shelf(value, watcher)
	--: is(value, combined_shelf.Shelf)
	--: is(watcher, Watcher)
	--: returns(combined_shelf.Shelf)
	return kinds.Shelf(watcher).wrap(value)
end

function M.whole_Mark(value)
	--: is(value, Mark)
	--: returns(Optional(combined_shelf.Mark))
	return Mark_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "chat.SentFile.read" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Reaction.take_back" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.reply" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.edit" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.remove" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.react" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.send_text" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.send_file" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.list_people" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.follow_messages" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.list_messages" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.find_one" then
		chat_observer.visit(call, chat_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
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
	elseif call.does == "people.Person.read_picture" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.change" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.remove" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.list_people" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.find_one" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.add_person" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.subscribe_to_changes" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		people_observer.visit(call, people_visitor(visitor))
	elseif call.does == "game.GameSession.wait_for_end" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.GameSession.quit" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.Game.launch" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.Game.list_running_sessions" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.GameMetadata.read_cover" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.Mod.turn_on" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.Mod.turn_off" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.Language.choose" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.LaunchOption.choose" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.LibraryEntry.install" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.LibraryEntry.uninstall" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.LibraryEntry.list_mods" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.Library.list_games" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "game.Library.find_game" then
		game_observer.visit(call, game_visitor(visitor))
	elseif call.does == "mail.Attachment.read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unread" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_flagged" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.set_labels" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to_trash" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.remove_for_good" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.replace" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.list_mails" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_items" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_draft" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.rename" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.add_mailbox" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailSender.send_mail" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "page.Link.load_target_page" then
		page_observer.visit(call, page_visitor(visitor))
	elseif call.does == "page.Form.submit" then
		page_observer.visit(call, page_visitor(visitor))
	elseif call.does == "page.PageLoader.load_page" then
		page_observer.visit(call, page_visitor(visitor))
	elseif call.does == "combined_shelf.Mark.open" then
		walks.Mark(call.on, visitor)
		call_observer.walk_result(walks.Thing)(call.result, visitor)
	elseif call.does == "combined_shelf.Mark.change" then
		walks.Mark(call.on, visitor)
		call_observer.walk_result(walks.Mark)(call.result, visitor)
	elseif call.does == "combined_shelf.Mark.take_out" then
		walks.Mark(call.on, visitor)
	elseif call.does == "combined_shelf.Shelf.put_on" then
		walks.Shelf(call.on, visitor)
		walks.NewMark(call.given, visitor)
		call_observer.walk_result(walks.Mark)(call.result, visitor)
	elseif call.does == "combined_shelf.Shelf.list_marks_of" then
		walks.Shelf(call.on, visitor)
		walks.Thing(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(call_observer.walk_list(walks.Mark)))(call.result, visitor)
	else
		walks.Shelf(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Mark))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "chat.SentFile.read" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Reaction.take_back" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Message.reply" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Message.edit" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Message.remove" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Message.react" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Chat.send_text" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Chat.send_file" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Chat.list_people" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Chat.follow_messages" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Chat.list_messages" then
		return chat_observer.to_text(call)
	elseif call.does == "chat.Chat.find_one" then
		return chat_observer.to_text(call)
	elseif call.does == "property.UnreadText.read" then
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
	elseif call.does == "people.Person.read_picture" then
		return people_observer.to_text(call)
	elseif call.does == "people.Person.change" then
		return people_observer.to_text(call)
	elseif call.does == "people.Person.remove" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.list_people" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.find_one" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.add_person" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.subscribe_to_changes" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		return people_observer.to_text(call)
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		return people_observer.to_text(call)
	elseif call.does == "game.GameSession.wait_for_end" then
		return game_observer.to_text(call)
	elseif call.does == "game.GameSession.quit" then
		return game_observer.to_text(call)
	elseif call.does == "game.Game.launch" then
		return game_observer.to_text(call)
	elseif call.does == "game.Game.list_running_sessions" then
		return game_observer.to_text(call)
	elseif call.does == "game.GameMetadata.read_cover" then
		return game_observer.to_text(call)
	elseif call.does == "game.Mod.turn_on" then
		return game_observer.to_text(call)
	elseif call.does == "game.Mod.turn_off" then
		return game_observer.to_text(call)
	elseif call.does == "game.Language.choose" then
		return game_observer.to_text(call)
	elseif call.does == "game.LaunchOption.choose" then
		return game_observer.to_text(call)
	elseif call.does == "game.LibraryEntry.install" then
		return game_observer.to_text(call)
	elseif call.does == "game.LibraryEntry.uninstall" then
		return game_observer.to_text(call)
	elseif call.does == "game.LibraryEntry.list_mods" then
		return game_observer.to_text(call)
	elseif call.does == "game.Library.list_games" then
		return game_observer.to_text(call)
	elseif call.does == "game.Library.find_game" then
		return game_observer.to_text(call)
	elseif call.does == "mail.Attachment.read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unread" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.set_labels" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.move_to" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.move_to_trash" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.remove_for_good" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Draft.read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Draft.replace" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.list_mails" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.find_one" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.find_items" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.add_draft" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.rename" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.MailSender.send_mail" then
		return mail_observer.to_text(call)
	elseif call.does == "page.Link.load_target_page" then
		return page_observer.to_text(call)
	elseif call.does == "page.Form.submit" then
		return page_observer.to_text(call)
	elseif call.does == "page.PageLoader.load_page" then
		return page_observer.to_text(call)
	elseif call.does == "combined_shelf.Mark.open" then
		return texts.Mark(call.on) .. ": open()" .. call_observer.create_result_formatter(texts.Thing)(call.result)
	elseif call.does == "combined_shelf.Mark.change" then
		return texts.Mark(call.on) .. ": change(" .. call_observer.create_list_formatter(property_observer.texts.Property)(call.given) .. ")" .. call_observer.create_result_formatter(texts.Mark)(call.result)
	elseif call.does == "combined_shelf.Mark.take_out" then
		return texts.Mark(call.on) .. ": take_out()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "combined_shelf.Shelf.put_on" then
		return texts.Shelf(call.on) .. ": put_on(" .. texts.NewMark(call.given) .. ")" .. call_observer.create_result_formatter(texts.Mark)(call.result)
	elseif call.does == "combined_shelf.Shelf.list_marks_of" then
		return texts.Shelf(call.on) .. ": list_marks_of(" .. texts.Thing(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.create_list_formatter(texts.Mark)))(call.result)
	else
		return texts.Shelf(call.on) .. ": find_items(" .. call_observer.create_list_formatter(property_observer.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Mark))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
