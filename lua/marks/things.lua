-- One shelf (marks.mark) for things of all kinds that marks.kinds has.
--
--   marks.kinds has what a shelf needs for them: kinds.things. A Thing has what it is in the field of the same name
--   Thing.is: "page", "game", "mail", "message" or "file". library_name, chat_name: what it's in. folder_names: those that lead to it from the folder that the shelf was given
local chat_messages = require("chats.chat")
local folders = require("folders.folder")
local games = require("games.game")
local mails = require("mails.mail")
local marks = require("marks.mark")
local pages = require("pages.page")
local results = require("results")

--: Page = { is = "page", page = pages.Page }
--: Game = { is = "game", library_name = String, game = games.Entry }
--: Mail = { is = "mail", mail = mails.Mail }
--: Message = { is = "message", chat_name = String, message = chat_messages.Message }
--: File = { is = "file", folder_names = List(String), file = folders.PlacedFile }
--: Thing = OneOf(Page, Game, Mail, Message, File)
--: NewMark = marks.NewMark(Thing)
--: Mark = marks.Mark(Thing)
--: Shelf = marks.Shelf(Thing)

return {}
