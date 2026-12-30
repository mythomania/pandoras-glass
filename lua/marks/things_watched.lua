-- From lua/marks/things.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local things = require("marks.things")
local results = require("results")
local watching = require("watching")
local chat = require("chats.chat")
local chat_watched = require("chats.chat_watched")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local file = require("files.file")
local file_watched = require("files.file_watched")
local folder = require("folders.folder")
local folder_watched = require("folders.folder_watched")
local people = require("people.people")
local people_watched = require("people.people_watched")
local game = require("games.game")
local game_watched = require("games.game_watched")
local mail = require("mails.mail")
local mail_watched = require("mails.mail_watched")
local facts = require("pages.facts")
local facts_watched = require("pages.facts_watched")
local page = require("pages.page")
local page_watched = require("pages.page_watched")

--: Place = OneOf("Answer.values", "Attachment.read", "Chat.send_text", "File.read", "File.read_part", "File.replace", "Mail.subject", "MailContent.html", "MailContent.text", "Message.edit", "Message.reply", "Message.text", "NewAttachment.content", "NewFile.content", "NewFile.text", "NewFileWriting.write", "NewMail.html", "NewMail.subject", "NewMail.text", "NewPerson.notes", "Page.text", "Person.notes", "PersonChanges.notes", "Picture.content", "Quoted.text", "SentFile.read", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read", "Writing.write")
--: Page = { discriminator = "page", page = page_watched.Page }
--: Mail = { discriminator = "mail", mail = mail_watched.Mail }
--: Message = { discriminator = "message", chat_name = String, message = chat_watched.Message }
--: Thing = OneOf(Page, things.Game, Mail, Message, things.File)
--: NewMark = { thing = Thing, properties = List(property_watched.Property) }
--: Mark = { properties = List(property_watched.Property), open = Function({ results.ResultCallback(things.Thing) }, { results.Operation }), change = Function({ List(property.Property), results.ResultCallback(things.Mark) }, { results.Operation }), take_out = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }
--: Mark_open = { does = "things.Mark.open", on = Mark, result = Optional(results.Result(Thing)) }
--: Mark_change = { does = "things.Mark.change", on = Mark, given = List(property_watched.Property), result = Optional(results.Result(Mark)) }
--: Mark_take_out = { does = "things.Mark.take_out", on = Mark, result = Optional(results.Result(results.NoValue)) }
--: Shelf_put_on = { does = "things.Shelf.put_on", on = things.Shelf, given = NewMark, result = Optional(results.Result(Mark)) }
--: Shelf_list_marks_of = { does = "things.Shelf.list_marks_of", on = things.Shelf, given = Thing, result = Optional(results.Result(watching.ObservedWithDataLosses(List(Mark)))) }
--: Shelf_find_items = { does = "things.Shelf.find_items", on = things.Shelf, given = List(property_watched.Condition), part = Number, result = Optional(results.Result(watching.ObservedListPage(Mark))) }
--: Call = OneOf(Mark_open, Mark_change, Mark_take_out, Shelf_put_on, Shelf_list_marks_of, Shelf_find_items, chat_watched.SentFile_read, chat_watched.Reaction_take_back, chat_watched.Message_reply, chat_watched.Message_edit, chat_watched.Message_remove, chat_watched.Message_react, chat_watched.Chat_send_text, chat_watched.Chat_send_file, chat_watched.Chat_list_people, chat_watched.Chat_follow_messages, chat_watched.Chat_list_messages, chat_watched.Chat_find_one, property_watched.Call, file_watched.Writing_write, file_watched.Writing_finish, file_watched.Writing_cancel, file_watched.File_read, file_watched.File_read_part, file_watched.File_replace, file_watched.File_replace_in_pieces, file_watched.File_set_is_program, file_watched.File_set_changed_at, file_watched.File_delete_everywhere, file_watched.File_list_properties, file_watched.File_set_property, file_watched.File_add_another_property, file_watched.File_remove_property, folder_watched.NewFileWriting_write, folder_watched.NewFileWriting_finish, folder_watched.NewFileWriting_cancel, folder_watched.PlacedFile_remove, folder_watched.PlacedFile_rename, folder_watched.PlacedFile_move_to, folder_watched.PlacedFile_make_separate, folder_watched.Folder_list, folder_watched.Folder_find_one, folder_watched.Folder_add_file, folder_watched.Folder_add_file_in_pieces, folder_watched.Folder_add_same_file, folder_watched.Folder_add_folder, folder_watched.Folder_add_link, folder_watched.Folder_follow_changes, folder_watched.Subfolder_remove_if_empty, folder_watched.Subfolder_rename, folder_watched.Subfolder_move_to, folder_watched.Subfolder_list, folder_watched.Subfolder_find_one, folder_watched.Subfolder_add_file, folder_watched.Subfolder_add_file_in_pieces, folder_watched.Subfolder_add_same_file, folder_watched.Subfolder_add_folder, folder_watched.Subfolder_add_link, folder_watched.Subfolder_follow_changes, folder_watched.Link_remove, folder_watched.OtherEntry_remove, folder_watched.SubfolderOnlyFields_remove_if_empty, folder_watched.SubfolderOnlyFields_rename, folder_watched.SubfolderOnlyFields_move_to, people_watched.Person_read_picture, people_watched.Person_change, people_watched.Person_remove, people_watched.AddressBook_list_people, people_watched.AddressBook_find_one, people_watched.AddressBook_add_person, people_watched.AddressBook_follow_changes, people_watched.AddressBook_remove_with_all_people, people_watched.AddressBookAccount_list_address_books, people_watched.AddressBookAccount_add_address_book, game_watched.Play_wait_for_end, game_watched.Play_quit, game_watched.Game_launch, game_watched.Game_list_plays, game_watched.GameMetadata_read_cover, game_watched.Mod_turn_on, game_watched.Mod_turn_off, game_watched.Language_choose, game_watched.LaunchOption_choose, game_watched.Entry_install, game_watched.Entry_uninstall, game_watched.Entry_list_mods, game_watched.Library_list_games, game_watched.Library_find_one, mail_watched.Attachment_read, mail_watched.Mail_read, mail_watched.Mail_mark_as_read, mail_watched.Mail_mark_as_unread, mail_watched.Mail_mark_as_flagged, mail_watched.Mail_mark_as_unflagged, mail_watched.Mail_set_labels, mail_watched.Mail_move_to, mail_watched.Mail_move_to_trash, mail_watched.Mail_remove_for_good, mail_watched.Draft_read, mail_watched.Draft_replace, mail_watched.Mailbox_list_mails, mail_watched.Mailbox_find_one, mail_watched.Mailbox_find_one_by_message_id, mail_watched.Mailbox_follow_new_mails, mail_watched.Mailbox_find_items, mail_watched.Mailbox_add_draft, mail_watched.Mailbox_add_sent_mail, mail_watched.Mailbox_rename, mail_watched.Mailbox_remove_with_all_mails, mail_watched.MailAccount_list_mailboxes, mail_watched.MailAccount_add_mailbox, mail_watched.MailSender_send_mail, page_watched.Link_open, page_watched.Form_submit, page_watched.Web_open)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Mark = Optional(Function({ Mark }, {})), Shelf = Optional(Function({ things.Shelf }, {})), SentFile = Optional(Function({ chat.SentFile }, {})), Reaction = Optional(Function({ chat.Reaction }, {})), Message = Optional(Function({ chat_watched.Message }, {})), Chat = Optional(Function({ chat.Chat }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Writing = Optional(Function({ file.Writing }, {})), File = Optional(Function({ file.File }, {})), NewFileWriting = Optional(Function({ folder.NewFileWriting }, {})), PlacedFile = Optional(Function({ folder.PlacedFile }, {})), Folder = Optional(Function({ folder.Folder }, {})), Subfolder = Optional(Function({ folder.Subfolder }, {})), folder_Link = Optional(Function({ folder.Link }, {})), OtherEntry = Optional(Function({ folder.OtherEntry }, {})), SubfolderOnlyFields = Optional(Function({ folder.SubfolderOnlyFields }, {})), Person = Optional(Function({ people_watched.Person }, {})), AddressBook = Optional(Function({ people.AddressBook }, {})), AddressBookAccount = Optional(Function({ people.AddressBookAccount }, {})), Play = Optional(Function({ game.Play }, {})), Game = Optional(Function({ game.Game }, {})), GameMetadata = Optional(Function({ game.GameMetadata }, {})), Mod = Optional(Function({ game.Mod }, {})), Language = Optional(Function({ game.Language }, {})), LaunchOption = Optional(Function({ game.LaunchOption }, {})), Entry = Optional(Function({ game.Entry }, {})), Library = Optional(Function({ game.Library }, {})), Attachment = Optional(Function({ mail.Attachment }, {})), Mail = Optional(Function({ mail_watched.Mail }, {})), Draft = Optional(Function({ mail.Draft }, {})), Mailbox = Optional(Function({ mail.Mailbox }, {})), MailAccount = Optional(Function({ mail.MailAccount }, {})), MailSender = Optional(Function({ mail.MailSender }, {})), page_Link = Optional(Function({ page.Link }, {})), Form = Optional(Function({ page.Form }, {})), Web = Optional(Function({ page.Web }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Mark_originals = weak_map() --: is(Mark_originals, Map(things.Mark, things.Mark))
local Shelf_originals = weak_map() --: is(Shelf_originals, Map(things.Shelf, things.Shelf))
local Mark_whole = weak_map() --: is(Mark_whole, Map(Mark, things.Mark))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function chat_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(chat_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function chat_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(chat_watched.Visitor)
	return { SentFile = visitor.SentFile, Reaction = visitor.Reaction, Message = visitor.Message, Chat = visitor.Chat }
end
local function walk_chat_Message(value, visitor)
	--: is(value, chat_watched.Message)
	--: is(visitor, Visitor)
	--: returns()
	chat_watched.walks.Message(value, chat_visitor(visitor))
end
local function kind_chat_Message(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(chat.Message, chat_watched.Message))
	return chat_watched.kinds.Message(chat_watcher(watcher))
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_watched.Visitor)
	return { UnreadText = visitor.UnreadText }
end
local function kind_property_Property(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(property.Property, property_watched.Property))
	return property_watched.kinds.Property(property_watcher(watcher))
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(property.Condition, property_watched.Condition))
	return property_watched.kinds.Condition(property_watcher(watcher))
end

local function file_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(file_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function file_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(file_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File }
end

local function folder_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(folder_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function folder_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(folder_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.folder_Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields }
end
local function walk_folder_PlacedFile(value, visitor)
	--: is(value, folder.PlacedFile)
	--: is(visitor, Visitor)
	--: returns()
	folder_watched.walks.PlacedFile(value, folder_visitor(visitor))
end
local function kind_folder_PlacedFile(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(folder.PlacedFile, folder.PlacedFile))
	return folder_watched.kinds.PlacedFile(folder_watcher(watcher))
end

local function people_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(people_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function people_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(people_watched.Visitor)
	return { Person = visitor.Person, AddressBook = visitor.AddressBook, AddressBookAccount = visitor.AddressBookAccount }
end

local function game_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(game_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function game_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(game_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Writing = visitor.Writing, File = visitor.File, NewFileWriting = visitor.NewFileWriting, PlacedFile = visitor.PlacedFile, Folder = visitor.Folder, Subfolder = visitor.Subfolder, Link = visitor.folder_Link, OtherEntry = visitor.OtherEntry, SubfolderOnlyFields = visitor.SubfolderOnlyFields, Person = visitor.Person, AddressBook = visitor.AddressBook, AddressBookAccount = visitor.AddressBookAccount, Play = visitor.Play, Game = visitor.Game, GameMetadata = visitor.GameMetadata, Mod = visitor.Mod, Language = visitor.Language, LaunchOption = visitor.LaunchOption, Entry = visitor.Entry, Library = visitor.Library }
end
local function walk_game_Entry(value, visitor)
	--: is(value, game.Entry)
	--: is(visitor, Visitor)
	--: returns()
	game_watched.walks.Entry(value, game_visitor(visitor))
end
local function kind_game_Entry(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(game.Entry, game.Entry))
	return game_watched.kinds.Entry(game_watcher(watcher))
end

local function mail_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(mail_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function mail_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(mail_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Attachment = visitor.Attachment, Mail = visitor.Mail, Draft = visitor.Draft, Mailbox = visitor.Mailbox, MailAccount = visitor.MailAccount, MailSender = visitor.MailSender }
end
local function walk_mail_Mail(value, visitor)
	--: is(value, mail_watched.Mail)
	--: is(visitor, Visitor)
	--: returns()
	mail_watched.walks.Mail(value, mail_visitor(visitor))
end
local function kind_mail_Mail(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(mail.Mail, mail_watched.Mail))
	return mail_watched.kinds.Mail(mail_watcher(watcher))
end

local function facts_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(facts_watched.Watcher)
	return {  }
end

local function page_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(page_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function page_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(page_watched.Visitor)
	return { Link = visitor.page_Link, Form = visitor.Form, Web = visitor.Web }
end
local function walk_page_Page(value, visitor)
	--: is(value, page_watched.Page)
	--: is(visitor, Visitor)
	--: returns()
	page_watched.walks.Page(value, page_visitor(visitor))
end
local function kind_page_Page(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(page.Page, page_watched.Page))
	return page_watched.kinds.Page(page_watcher(watcher))
end

function kinds.Page(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(things.Page, Page))
	local function create_observed_value(value)
		--: is(value, things.Page)
		--: returns(Page)
		local own = { discriminator = "page", page = kind_page_Page(watcher).create_observed_value(value.page) } --: is(own, Page)
		return own
	end
	local function unwrap(value)
		--: is(value, things.Page)
		--: returns(things.Page)
		return { discriminator = "page", page = kind_page_Page(watcher).unwrap(value.page) }
	end
	local function wrap(value)
		--: is(value, things.Page)
		--: returns(things.Page)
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
	return watching.fields("Page", watching.field("page", page_watched.texts.Page(value.page)))
end
function walks.Page(value, visitor)
	--: is(value, Page)
	--: is(visitor, Visitor)
	--: returns()
	walk_page_Page(value.page, visitor)
end

function kinds.Game(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(things.Game, things.Game))
	local function unwrap(value)
		--: is(value, things.Game)
		--: returns(things.Game)
		return { discriminator = "game", library_name = value.library_name, game = kind_game_Entry(watcher).unwrap(value.game) }
	end
	local function wrap(value)
		--: is(value, things.Game)
		--: returns(things.Game)
		return {
			discriminator = "game",
			library_name = value.library_name,
			game = kind_game_Entry(watcher).wrap(value.game),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Game(value)
	--: is(value, things.Game)
	--: returns(String)
	return watching.fields("Game", watching.field("library_name", watching.quoted(value.library_name)) .. watching.field("game", game_watched.texts.Entry(value.game)))
end
function walks.Game(value, visitor)
	--: is(value, things.Game)
	--: is(visitor, Visitor)
	--: returns()
	walk_game_Entry(value.game, visitor)
end

function kinds.Mail(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(things.Mail, Mail))
	local function create_observed_value(value)
		--: is(value, things.Mail)
		--: returns(Mail)
		local own = { discriminator = "mail", mail = kind_mail_Mail(watcher).create_observed_value(value.mail) } --: is(own, Mail)
		return own
	end
	local function unwrap(value)
		--: is(value, things.Mail)
		--: returns(things.Mail)
		return { discriminator = "mail", mail = kind_mail_Mail(watcher).unwrap(value.mail) }
	end
	local function wrap(value)
		--: is(value, things.Mail)
		--: returns(things.Mail)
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
	return watching.fields("Mail", watching.field("mail", mail_watched.texts.Mail(value.mail)))
end
function walks.Mail(value, visitor)
	--: is(value, Mail)
	--: is(visitor, Visitor)
	--: returns()
	walk_mail_Mail(value.mail, visitor)
end

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(things.Message, Message))
	local function create_observed_value(value)
		--: is(value, things.Message)
		--: returns(Message)
		local own = { discriminator = "message", chat_name = value.chat_name, message = kind_chat_Message(watcher).create_observed_value(value.message) } --: is(own, Message)
		return own
	end
	local function unwrap(value)
		--: is(value, things.Message)
		--: returns(things.Message)
		return { discriminator = "message", chat_name = value.chat_name, message = kind_chat_Message(watcher).unwrap(value.message) }
	end
	local function wrap(value)
		--: is(value, things.Message)
		--: returns(things.Message)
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
	return watching.fields("Message", watching.field("chat_name", watching.quoted(value.chat_name)) .. watching.field("message", chat_watched.texts.Message(value.message)))
end
function walks.Message(value, visitor)
	--: is(value, Message)
	--: is(visitor, Visitor)
	--: returns()
	walk_chat_Message(value.message, visitor)
end

function kinds.File(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(things.File, things.File))
	local function unwrap(value)
		--: is(value, things.File)
		--: returns(things.File)
		return { discriminator = "file", folder_names = value.folder_names, file = kind_folder_PlacedFile(watcher).unwrap(value.file) }
	end
	local function wrap(value)
		--: is(value, things.File)
		--: returns(things.File)
		return {
			discriminator = "file",
			folder_names = value.folder_names,
			file = kind_folder_PlacedFile(watcher).wrap(value.file),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.File(value)
	--: is(value, things.File)
	--: returns(String)
	return watching.fields("File", watching.field("folder_names", watching.list_text(watching.quoted)(value.folder_names)) .. watching.field("file", folder_watched.texts.PlacedFile(value.file)))
end
function walks.File(value, visitor)
	--: is(value, things.File)
	--: is(visitor, Visitor)
	--: returns()
	walk_folder_PlacedFile(value.file, visitor)
end

function kinds.Thing(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(things.Thing, Thing))
	local function create_observed_value(value)
		--: is(value, things.Thing)
		--: returns(Thing)
		if value.discriminator == "page" then return kinds.Page(watcher).create_observed_value(value)
		elseif value.discriminator == "game" then return kinds.Game(watcher).create_observed_value(value)
		elseif value.discriminator == "mail" then return kinds.Mail(watcher).create_observed_value(value)
		elseif value.discriminator == "message" then return kinds.Message(watcher).create_observed_value(value)
		else return kinds.File(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, things.Thing)
		--: returns(things.Thing)
		if value.discriminator == "page" then return kinds.Page(watcher).unwrap(value)
		elseif value.discriminator == "game" then return kinds.Game(watcher).unwrap(value)
		elseif value.discriminator == "mail" then return kinds.Mail(watcher).unwrap(value)
		elseif value.discriminator == "message" then return kinds.Message(watcher).unwrap(value)
		else return kinds.File(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, things.Thing)
		--: returns(things.Thing)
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
	--: returns(watching.ValueWrapper(things.NewMark, NewMark))
	local function create_observed_value(value)
		--: is(value, things.NewMark)
		--: returns(NewMark)
		local own = { thing = kinds.Thing(watcher).create_observed_value(value.thing), properties = watching.list(kind_property_Property(watcher)).create_observed_value(value.properties) } --: is(own, NewMark)
		return own
	end
	local function unwrap(value)
		--: is(value, things.NewMark)
		--: returns(things.NewMark)
		return { thing = kinds.Thing(watcher).unwrap(value.thing), properties = value.properties }
	end
	local function wrap(value)
		--: is(value, things.NewMark)
		--: returns(things.NewMark)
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
	return watching.fields("NewMark", watching.field("thing", texts.Thing(value.thing)) .. watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)))
end
function walks.NewMark(value, visitor)
	--: is(value, NewMark)
	--: is(visitor, Visitor)
	--: returns()
	walks.Thing(value.thing, visitor)
end

function kinds.Mark(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(things.Mark, Mark))
	local function create_observed_value(value)
		--: is(value, things.Mark)
		--: returns(Mark)
		local own = { properties = watching.list(kind_property_Property(watcher)).create_observed_value(value.properties), open = value.open, change = value.change, take_out = value.take_out } --: is(own, Mark)
		if keeps(watcher, "Text.text") then Mark_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, things.Mark)
		--: returns(things.Mark)
		return Mark_originals[value] or value
	end
	local function wrap(value)
		--: is(value, things.Mark)
		--: returns(things.Mark)
		local own_open = value.open
		local own_change = value.change
		local own_take_out = value.take_out
		local kept = {} --: is(kept, List(things.Mark))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			properties = value.properties,
			open = watching.wrap_async_function(own_open, kinds.Thing(watcher), watcher.began, function(result)
				local call = { does = "things.Mark.open", on = on(), result = result } --: is(call, Mark_open)
				return call
			end),
			change = function(given, told)
			local given_noted = watching.list(kind_property_Property(watcher)).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_change(watching.list(kind_property_Property(watcher)).unwrap(given), own_told) end, kinds.Mark(watcher), watcher.began, function(result)
				local call = { does = "things.Mark.change", on = on(), given = given_noted, result = result } --: is(call, Mark_change)
				return call
			end)(told)
		end,
			take_out = watching.wrap_async_function(own_take_out, watching.no_value, watcher.began, function(result)
				local call = { does = "things.Mark.take_out", on = on(), result = result } --: is(call, Mark_take_out)
				return call
			end),
		} --: is(wrapped, things.Mark)
		kept[1] = wrapped
		Mark_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Mark(value)
	--: is(value, Mark)
	--: returns(String)
	return watching.fields("Mark", watching.field("properties", watching.list_text(property_watched.texts.Property)(value.properties)))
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
	--: returns(watching.ValueWrapper(things.Shelf, things.Shelf))
	local function unwrap(value)
		--: is(value, things.Shelf)
		--: returns(things.Shelf)
		return Shelf_originals[value] or value
	end
	local function wrap(value)
		--: is(value, things.Shelf)
		--: returns(things.Shelf)
		local own_put_on = value.put_on
		local own_list_marks_of = value.list_marks_of
		local own_find_items = value.find_items
		local kept = {} --: is(kept, List(things.Shelf))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			put_on = function(given, told)
			local given_noted = kinds.NewMark(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_put_on(kinds.NewMark(watcher).unwrap(given), own_told) end, kinds.Mark(watcher), watcher.began, function(result)
				local call = { does = "things.Shelf.put_on", on = on(), given = given_noted, result = result } --: is(call, Shelf_put_on)
				return call
			end)(told)
		end,
			list_marks_of = function(given, told)
			local given_noted = kinds.Thing(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_list_marks_of(kinds.Thing(watcher).unwrap(given), own_told) end, watching.with_losses(watching.list(kinds.Mark(watcher))), watcher.began, function(result)
				local call = { does = "things.Shelf.list_marks_of", on = on(), given = given_noted, result = result } --: is(call, Shelf_list_marks_of)
				return call
			end)(told)
		end,
			find_items = function(given, told)
			local given_noted = watching.list(kind_property_Condition(watcher)).create_observed_value(given)
			return watching.wrap_list_function(function(own_told) return own_find_items(watching.list(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Mark(watcher), watcher.began, function(part, result)
				local call = { does = "things.Shelf.find_items", on = on(), given = given_noted, part = part, result = result } --: is(call, Shelf_find_items)
				return call
			end, 1)(told)
		end,
		} --: is(wrapped, things.Shelf)
		kept[1] = wrapped
		Shelf_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Shelf(value)
	--: is(value, things.Shelf)
	--: returns(String)
	return watching.fields("Shelf", watching.field("name", watching.quoted(value.name)))
end
function walks.Shelf(value, visitor)
	--: is(value, things.Shelf)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Shelf
	if take then take(value) end
end

function M.Mark(value, watcher)
	--: is(value, things.Mark)
	--: is(watcher, Watcher)
	--: returns(things.Mark)
	return kinds.Mark(watcher).wrap(value)
end

function M.Shelf(value, watcher)
	--: is(value, things.Shelf)
	--: is(watcher, Watcher)
	--: returns(things.Shelf)
	return kinds.Shelf(watcher).wrap(value)
end

function M.whole_Mark(value)
	--: is(value, Mark)
	--: returns(Optional(things.Mark))
	return Mark_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "chat.SentFile.read" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Reaction.take_back" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.reply" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.edit" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.remove" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Message.react" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.send_text" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.send_file" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.list_people" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.follow_messages" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.list_messages" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "chat.Chat.find_one" then
		chat_watched.visit(call, chat_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "file.Writing.write" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.finish" then
		file_watched.visit(call, file_visitor(visitor))
	elseif call.does == "file.Writing.cancel" then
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
	elseif call.does == "folder.NewFileWriting.cancel" then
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
	elseif call.does == "folder.OtherEntry.remove" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		folder_watched.visit(call, folder_visitor(visitor))
	elseif call.does == "people.Person.read_picture" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.change" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.Person.remove" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.list_people" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.find_one" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.add_person" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.follow_changes" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		people_watched.visit(call, people_visitor(visitor))
	elseif call.does == "game.Play.wait_for_end" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Play.quit" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Game.launch" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Game.list_plays" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.GameMetadata.read_cover" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Mod.turn_on" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Mod.turn_off" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Language.choose" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.LaunchOption.choose" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Entry.install" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Entry.uninstall" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Entry.list_mods" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Library.list_games" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "game.Library.find_one" then
		game_watched.visit(call, game_visitor(visitor))
	elseif call.does == "mail.Attachment.read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unread" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_flagged" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.set_labels" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to_trash" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.remove_for_good" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.replace" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.list_mails" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_items" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_draft" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.rename" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.add_mailbox" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailSender.send_mail" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "page.Link.open" then
		page_watched.visit(call, page_visitor(visitor))
	elseif call.does == "page.Form.submit" then
		page_watched.visit(call, page_visitor(visitor))
	elseif call.does == "page.Web.open" then
		page_watched.visit(call, page_visitor(visitor))
	elseif call.does == "things.Mark.open" then
		walks.Mark(call.on, visitor)
		watching.walk_result(walks.Thing)(call.result, visitor)
	elseif call.does == "things.Mark.change" then
		walks.Mark(call.on, visitor)
		watching.walk_result(walks.Mark)(call.result, visitor)
	elseif call.does == "things.Mark.take_out" then
		walks.Mark(call.on, visitor)
	elseif call.does == "things.Shelf.put_on" then
		walks.Shelf(call.on, visitor)
		walks.NewMark(call.given, visitor)
		watching.walk_result(walks.Mark)(call.result, visitor)
	elseif call.does == "things.Shelf.list_marks_of" then
		walks.Shelf(call.on, visitor)
		walks.Thing(call.given, visitor)
		watching.walk_result(watching.walk_losses(watching.walk_list(walks.Mark)))(call.result, visitor)
	else
		walks.Shelf(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Mark))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "chat.SentFile.read" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Reaction.take_back" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Message.reply" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Message.edit" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Message.remove" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Message.react" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Chat.send_text" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Chat.send_file" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Chat.list_people" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Chat.follow_messages" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Chat.list_messages" then
		return chat_watched.to_text(call)
	elseif call.does == "chat.Chat.find_one" then
		return chat_watched.to_text(call)
	elseif call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "file.Writing.write" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.finish" then
		return file_watched.to_text(call)
	elseif call.does == "file.Writing.cancel" then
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
	elseif call.does == "folder.NewFileWriting.cancel" then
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
	elseif call.does == "folder.OtherEntry.remove" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.remove_if_empty" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.rename" then
		return folder_watched.to_text(call)
	elseif call.does == "folder.SubfolderOnlyFields.move_to" then
		return folder_watched.to_text(call)
	elseif call.does == "people.Person.read_picture" then
		return people_watched.to_text(call)
	elseif call.does == "people.Person.change" then
		return people_watched.to_text(call)
	elseif call.does == "people.Person.remove" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.list_people" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.find_one" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.add_person" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.follow_changes" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBook.remove_with_all_people" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBookAccount.list_address_books" then
		return people_watched.to_text(call)
	elseif call.does == "people.AddressBookAccount.add_address_book" then
		return people_watched.to_text(call)
	elseif call.does == "game.Play.wait_for_end" then
		return game_watched.to_text(call)
	elseif call.does == "game.Play.quit" then
		return game_watched.to_text(call)
	elseif call.does == "game.Game.launch" then
		return game_watched.to_text(call)
	elseif call.does == "game.Game.list_plays" then
		return game_watched.to_text(call)
	elseif call.does == "game.GameMetadata.read_cover" then
		return game_watched.to_text(call)
	elseif call.does == "game.Mod.turn_on" then
		return game_watched.to_text(call)
	elseif call.does == "game.Mod.turn_off" then
		return game_watched.to_text(call)
	elseif call.does == "game.Language.choose" then
		return game_watched.to_text(call)
	elseif call.does == "game.LaunchOption.choose" then
		return game_watched.to_text(call)
	elseif call.does == "game.Entry.install" then
		return game_watched.to_text(call)
	elseif call.does == "game.Entry.uninstall" then
		return game_watched.to_text(call)
	elseif call.does == "game.Entry.list_mods" then
		return game_watched.to_text(call)
	elseif call.does == "game.Library.list_games" then
		return game_watched.to_text(call)
	elseif call.does == "game.Library.find_one" then
		return game_watched.to_text(call)
	elseif call.does == "mail.Attachment.read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unread" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.set_labels" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.move_to" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.move_to_trash" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.remove_for_good" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Draft.read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Draft.replace" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.list_mails" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.find_one" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.find_items" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.add_draft" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.rename" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.MailSender.send_mail" then
		return mail_watched.to_text(call)
	elseif call.does == "page.Link.open" then
		return page_watched.to_text(call)
	elseif call.does == "page.Form.submit" then
		return page_watched.to_text(call)
	elseif call.does == "page.Web.open" then
		return page_watched.to_text(call)
	elseif call.does == "things.Mark.open" then
		return texts.Mark(call.on) .. ": open()" .. watching.result_text(texts.Thing)(call.result)
	elseif call.does == "things.Mark.change" then
		return texts.Mark(call.on) .. ": change(" .. watching.list_text(property_watched.texts.Property)(call.given) .. ")" .. watching.result_text(texts.Mark)(call.result)
	elseif call.does == "things.Mark.take_out" then
		return texts.Mark(call.on) .. ": take_out()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "things.Shelf.put_on" then
		return texts.Shelf(call.on) .. ": put_on(" .. texts.NewMark(call.given) .. ")" .. watching.result_text(texts.Mark)(call.result)
	elseif call.does == "things.Shelf.list_marks_of" then
		return texts.Shelf(call.on) .. ": list_marks_of(" .. texts.Thing(call.given) .. ")" .. watching.result_text(watching.losses_text(watching.list_text(texts.Mark)))(call.result)
	else
		return texts.Shelf(call.on) .. ": find_items(" .. watching.list_text(property_watched.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Mark))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
