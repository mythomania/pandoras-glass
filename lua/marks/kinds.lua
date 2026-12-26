-- How one comes back to pages, games, mails, messages in chats and files, for shelves of them (marks.mark). Each by its container and its key, so nothing is searched.
--
--   kinds.pages(web): marks.things' Pages, by their address
--   kinds.games(tools, libraries): Games, by the library's name and the key
--   kinds.mails(tools, mailboxes): Mails, by what other mails call them when they answer them, so also once it's in another one of these mailboxes. One without that isn't taken
--   kinds.messages(tools, chats): Messages, by the chat's name and the key. chats: by their names. One without a key isn't taken
--   kinds.files(folder): Files, by the names that lead to them from this folder. One that was renamed isn't found again; what is said about a file can also be on
--     the File itself, as its properties, which stay with it wherever it is
--   kinds.things(tools, some): marks.things' Things, for one shelf of all these. some: those above; without one, such things aren't taken
local chat_messages = require("chats.chat")
local folders = require("folders.folder")
local games = require("games.game")
local http = require("net.http")
local mails = require("mails.mail")
local marks = require("marks.mark")
local pages = require("pages.page")
local results = require("results")
local things = require("marks.things")

local M = {}

--: local Running = results.Running
--: local Thing = things.Thing
--: Some = { pages = Optional(marks.Kind(things.Page)), games = Optional(marks.Kind(things.Game)), mails = Optional(marks.Kind(things.Mail)), messages = Optional(marks.Kind(things.Message)), files = Optional(marks.Kind(things.File)) }

local function gone(what)
	--: is(what, String)
	return results.failed(what .. " isn't there any more")
end
--: is_function(gone, { String }, { results.Failed })

-- A note of several parts, of which only the last can have a blank in it as it is.
local function joined(name, key)
	--: is(name, String); is(key, String)
	return http.escape(name, " ") .. "\t" .. key
end
--: is_function(joined, { String, String }, { String })
local function split(note)
	--: is(note, String)
	local name, key = note:match("^([^\t]*)\t(.*)$")
	return http.unescape(name or ""), key or ""
end
--: is_function(split, { String }, { String, String })

-- told: what was found, or that it's gone.
local function found_as(what, make, told)
	--: is(what, String); is(make, Function({ T }, { U })); is(told, results.Told(U))
	return function(found)
		--: is(found, results.Result(Optional(T)))
		if found.is ~= "done" then return told(found) end
		local own = found.value
		if own == nil then return told(gone(what)) end
		told(results.done(make(own)))
	end
end
--: is_function(found_as, { String, Function({ T }, { U }), results.Told(U) }, { results.Told(Optional(T)) })

function M.pages(web)
	--: is(web, pages.Web)
	return { name = "page", note = function(one) return one.page.address, nil end, find = function(note, told)
		return web.open(note, function(opened)
			if opened.is ~= "done" then return told(opened) end
			local own = { is = "page", page = opened.value } --: is(own, things.Page)
			told(results.done(own))
		end)
	end }
end
--: is_function(M.pages, { pages.Web }, { marks.Kind(things.Page) })

function M.games(tools, libraries)
	--: is(tools, results.Tools)
	--: is(libraries, List(games.Library))
	local by_name = {}
	--: is(by_name, Map(String, games.Library))
	for _, one in ipairs(libraries) do by_name[one.name] = one end
	return { name = "game", note = function(one)
		if not by_name[one.library_name] then return nil, "no library has this game" end
		return joined(one.library_name, one.game.key), nil
	end, find = function(note, told)
		local name, key = split(note)
		local library = by_name[name]
		if not library then return results.later(tools, told, gone("the library")) end
		return library.find_one(key, found_as("the game", function(entry)
			--: is(entry, games.Entry)
			local own = { is = "game", library_name = name, game = entry } --: is(own, things.Game)
			return own
		end, told))
	end }
end
--: is_function(M.games, { results.Tools, List(games.Library) }, { marks.Kind(things.Game) })

function M.mails(tools, mailboxes)
	--: is(tools, results.Tools)
	--: is(mailboxes, List(mails.Mailbox))
	return { name = "mail", note = function(one)
		local id = one.mail.reference and one.mail.reference.message_id
		return id, not id and "nothing says which mail it is" or nil
	end, find = function(note, told)
		local steps, at = results.steps(), 0
		local function next_mailbox()
			at = at + 1
			local mailbox = mailboxes[at]
			if not mailbox then return told(gone("the mail")) end
			steps.now(mailbox.find_one_by_message_id(note, function(found)
				if found.is ~= "done" then return told(found) end
				local mail = found.value
				if not mail then return next_mailbox() end
				local own = { is = "mail", mail = mail } --: is(own, things.Mail)
				told(results.done(own))
			end))
		end
		--: is_function(next_mailbox, {}, {})
		if #mailboxes == 0 then return results.later(tools, told, gone("the mail")) end
		next_mailbox()
		return steps.running
	end }
end
--: is_function(M.mails, { results.Tools, List(mails.Mailbox) }, { marks.Kind(things.Mail) })

function M.messages(tools, chats)
	--: is(tools, results.Tools)
	--: is(chats, Map(String, chat_messages.Chat))
	return { name = "message", note = function(one)
		local chat, key = chats[one.chat_name], one.message.key
		if not chat then return nil, "none of these chats has this message" end
		if not chat.find_one or not key then return nil, "nobody keeps what is said there" end
		return joined(one.chat_name, key), nil
	end, find = function(note, told)
		local name, key = split(note)
		local chat = chats[name]
		local find_one = chat and chat.find_one
		if not find_one then return results.later(tools, told, gone("the chat")) end
		return find_one(key, found_as("the message", function(message)
			--: is(message, chat_messages.Message)
			local own = { is = "message", chat_name = name, message = message } --: is(own, things.Message)
			return own
		end, told))
	end }
end
--: is_function(M.messages, { results.Tools, Map(String, chat_messages.Chat) }, { marks.Kind(things.Message) })

function M.files(folder)
	--: is(folder, folders.Folder)
	return { name = "file", note = function(one)
		local names = {}
		--: is(names, List(String))
		for i, name in ipairs(one.folder_names) do names[i] = name end
		names[#names + 1] = one.file.name
		return table.concat(names, "/"), nil
	end, find = function(note, told)
		local steps, names = results.steps(), {}
		--: is(names, List(String))
		local function go(inside, rest)
			--: is(inside, folders.Folder); is(rest, String)
			local name, more = rest:match("^([^/]*)/?(.*)$")
			steps.now(inside.find_one(name or "", function(found)
				if found.is ~= "done" then return told(found) end
				local entry = found.value
				if not entry then return told(gone("the file")) end
				if entry.is == "folder" and more and more ~= "" then
					names[#names + 1] = entry.name
					return go(entry, more)
				end
				if entry.is ~= "file" or more ~= "" then return told(gone("the file")) end
				local own = { is = "file", folder_names = names, file = entry } --: is(own, things.File)
				told(results.done(own))
			end))
		end
		--: is_function(go, { folders.Folder, String }, {})
		go(folder, note)
		return steps.running
	end }
end
--: is_function(M.files, { folders.Folder }, { marks.Kind(things.File) })

function M.things(tools, some)
	--: is(tools, results.Tools)
	--: is(some, Some)
	local all, of_pages, of_games, of_mails, of_messages, of_files = {}, some.pages, some.games, some.mails, some.messages, some.files
	--: is(all, List(marks.Kind(Thing)))
	if of_pages then all[#all + 1] = marks.part_of(of_pages, function(one)
		--: is(one, Thing)
		return one.is == "page" and one or nil
	end, function(own) return own end) end
	if of_games then all[#all + 1] = marks.part_of(of_games, function(one)
		--: is(one, Thing)
		return one.is == "game" and one or nil
	end, function(own) return own end) end
	if of_mails then all[#all + 1] = marks.part_of(of_mails, function(one)
		--: is(one, Thing)
		return one.is == "mail" and one or nil
	end, function(own) return own end) end
	if of_messages then all[#all + 1] = marks.part_of(of_messages, function(one)
		--: is(one, Thing)
		return one.is == "message" and one or nil
	end, function(own) return own end) end
	if of_files then all[#all + 1] = marks.part_of(of_files, function(one)
		--: is(one, Thing)
		return one.is == "file" and one or nil
	end, function(own) return own end) end
	return marks.one_of(tools, all)
end
--: is_function(M.things, { results.Tools, Some }, { marks.Kind(Thing) })

return M
