-- One shelf (resource_annotations.mark) for things of all kinds that resource_annotations.item_types has.
--
--   resource_annotations.item_types has what a shelf needs for them: kinds.things. A Thing has what it is in the field of the same name
--   Thing.discriminator: "page", "game", "mail", "message" or "file". library_name, chat_name: what it's in. folder_names: those that lead to it from the folder that the shelf was given
local chat_messages = require("chats.chat")
local folders = require("folders.folder")
local games = require("games.game")
local mails = require("mail.mail")
local marks = require("resource_annotations.mark")
local pages = require("pages.page")
local results = require("results")

--: Page = { discriminator = "page", page = pages.Page }
--: Game = { discriminator = "game", library_name = String, game = games.LibraryEntry }
--: Mail = { discriminator = "mail", mail = mails.Mail }
--: Message = { discriminator = "message", chat_name = String, message = chat_messages.Message }
--: File = { discriminator = "file", folder_names = List(String), file = folders.PlacedFile }
--: Thing = OneOf(Page, Game, Mail, Message, File)
--: NewMark = marks.NewMark(Thing)
--: Mark = marks.Mark(Thing)
--: Shelf = marks.Shelf(Thing)

return {}
