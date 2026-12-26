-- How one comes back to pages, games, mails, messages in chats and files, for shelves of them (marks.mark).
--
--   kinds.pages(tools, web): pages.page's, by their address
--   kinds.games(tools, libraries): Entries of games.game, by the library and the title. Two with one title in one library can't be told apart, so neither is taken
--   kinds.mails(tools, mailboxes): by what other mails call them when they answer them, so also once it's in another one of these mailboxes. One without that isn't taken
--   kinds.messages(tools, chats): { name, chat } each: by who said it, and when. Only where chat.list_messages is there
--   kinds.files(folder): PlacedFiles, by the names that lead to them from this folder. One that was renamed isn't found again; what is said about a file can also be on
--     the File itself, as its properties, which stay with it wherever it is
--   kinds.things(tools, some): marks.things', for one shelf of all these. some: those above; without one, such things aren't taken
--   For all: looking for it can take as long as listing what there is.
local chat_messages = require("chats.chat")
local folders = require("folders.folder")
local games = require("games.game")
local mails = require("mails.mail")
local marks = require("marks.mark")
local pages = require("pages.page")
local results = require("results")
local things = require("marks.things")

local M = {}

--: local Running = results.Running
--: local Thing = things.Thing
--: Some = { pages = Optional(marks.Kind(pages.Page)), games = Optional(marks.Kind(games.Entry)), mails = Optional(marks.Kind(mails.Mail)), messages = Optional(marks.Kind(chat_messages.Message)), files = Optional(marks.Kind(folders.PlacedFile)) }
--: NamedChat = { name = String, chat = chat_messages.Chat }

local function gone(what)
	--: is(what, String)
	return results.failed(what .. " isn't there any more")
end
--: is_function(gone, { String }, { results.Failed })

-- Goes through parts until next_ says that it was enough: take(items) -> whether it was.
local function go_through(steps, list, take, fail, next_)
	--: is(steps, results.Steps)
	--: is(list, Function({ results.Told(results.Part(T)) }, { Running }))
	--: is(take, Function({ List(T) }, { Boolean }))
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({}, {}))
	steps.now(list(function(part)
		if part.is ~= "done" then return fail(part) end
		if steps.is_stopped() then return fail({ is = "stopped" }) end
		local more = part.value.list_more
		if take(part.value.items) or not more then return next_() end
		go_through(steps, more, take, fail, next_)
	end))
end
--: is_function(go_through, { results.Steps, Function({ results.Told(results.Part(T)) }, { Running }), Function({ List(T) }, { Boolean }), Function({ results.Trouble }, {}), Function({}, {}) }, {})

function M.pages(tools, web)
	--: is(tools, results.Tools)
	--: is(web, pages.Web)
	return { name = "page", note = function(page, told) return results.later(tools, told, results.done(page.address)) end, find = web.open }
end
--: is_function(M.pages, { results.Tools, pages.Web }, { marks.Kind(pages.Page) })

function M.games(tools, libraries)
	--: is(tools, results.Tools)
	--: is(libraries, List(games.Library))
	-- Those with this title, of the library with this name or of all.
	local function look(library_name, title, told)
		--: is(library_name, Optional(String))
		--: is(title, String)
		--: is(told, results.Told(List(Found)))
		local steps, found, at = results.steps(), {}, 0
		--: is(found, List(Found))
		local function next_library()
			at = at + 1
			local library = libraries[at]
			if not library then return told(results.done(found)) end
			if library_name and library.name ~= library_name then return next_library() end
			steps.now(library.list_games(function(listed)
				if listed.is ~= "done" then return told(listed) end
				for _, one in ipairs(listed.value.value) do if one.about.title == title then found[#found + 1] = { library = library.name, entry = one } end end
				next_library()
			end))
		end
		--: is_function(next_library, {}, {})
		if #libraries == 0 then return results.later(tools, told, results.done(found)) end
		next_library()
		return steps.running
	end
	--: is_function(look, { Optional(String), String, results.Told(List(Found)) }, { Running })
	return { name = "game", note = function(entry, told)
		--: is(entry, games.Entry)
		return look(nil, entry.about.title, function(result)
			if result.is ~= "done" then return told(result) end
			-- Listing makes new Entries, so only the title is the same.
			local one = result.value[1]
			if not one or #result.value > 1 then return told(results.failed(one and "there are several games called " .. entry.about.title or "no library has this game")) end
			told(results.done(one.library .. "\t" .. entry.about.title))
		end)
	end, find = function(note, told)
		local library, title = note:match("^([^\t]*)\t(.*)$")
		return look(library or "", title or "", function(result)
			if result.is ~= "done" then return told(result) end
			local one = result.value[1]
			if one and #result.value == 1 then told(results.done(one.entry)) else told(gone("the game")) end
		end)
	end }
end
--: Found = { library = String, entry = games.Entry }
--: is_function(M.games, { results.Tools, List(games.Library) }, { marks.Kind(games.Entry) })

function M.mails(tools, mailboxes)
	--: is(tools, results.Tools)
	--: is(mailboxes, List(mails.Mailbox))
	return { name = "mail", note = function(mail, told)
		--: is(mail, mails.Mail)
		local id = mail.reference and mail.reference.message_id
		return results.later(tools, told, id and results.done(id) or results.failed("nothing says which mail it is"))
	end, find = function(note, told)
		local steps, at, found = results.steps(), 0, nil
		--: is(found, Optional(mails.Mail))
		local function next_mailbox()
			at = at + 1
			local mailbox = mailboxes[at]
			if found then return told(results.done(found)) end
			if not mailbox then return told(gone("the mail")) end
			go_through(steps, mailbox.list_mails, function(some)
				--: is(some, List(mails.Mail))
				for _, one in ipairs(some) do if one.reference and one.reference.message_id == note then found = one end end
				return found ~= nil
			end, told, next_mailbox)
		end
		--: is_function(next_mailbox, {}, {})
		if #mailboxes == 0 then return results.later(tools, told, gone("the mail")) end
		next_mailbox()
		return steps.running
	end }
end
--: is_function(M.mails, { results.Tools, List(mails.Mailbox) }, { marks.Kind(mails.Mail) })

function M.messages(tools, chats)
	--: is(tools, results.Tools)
	--: is(chats, List(NamedChat))
	-- All in this chat that somebody with this name said at this time.
	local function look(named, sender_name, at_unix_seconds, told)
		--: is(named, NamedChat)
		--: is(sender_name, String)
		--: is(at_unix_seconds, Number)
		--: is(told, results.Told(List(chat_messages.Message)))
		local list, steps, found = named.chat.list_messages, results.steps(), {}
		--: is(found, List(chat_messages.Message))
		if not list then return results.later(tools, told, results.failed("nobody keeps what is said there")) end
		go_through(steps, list, function(some)
			--: is(some, List(chat_messages.Message))
			local is_past = false
			for _, one in ipairs(some) do
				-- Clocks of servers can be a little apart, and then the order isn't that of the times.
				if one.said_at_unix_seconds < at_unix_seconds - 3600 then is_past = true end
				if one.said_at_unix_seconds == at_unix_seconds and one.sender_name == sender_name then found[#found + 1] = one end
			end
			return is_past
		end, told, function() told(results.done(found)) end)
		return steps.running
	end
	--: is_function(look, { NamedChat, String, Number, results.Told(List(chat_messages.Message)) }, { Running })
	return { name = "message", note = function(message, told)
		--: is(message, chat_messages.Message)
		local steps, at = results.steps(), 0
		local function next_chat()
			at = at + 1
			local named = chats[at]
			if not named then return told(results.failed("none of these chats has this message")) end
			if not named.chat.list_messages then return next_chat() end
			steps.now(look(named, message.sender_name, message.said_at_unix_seconds, function(result)
				if result.is ~= "done" then return told(result) end
				for i, one in ipairs(result.value) do
					if one.is_same_as(message) then return told(results.done(("%.17g %d %s\t%s"):format(message.said_at_unix_seconds, #result.value - i, named.name, message.sender_name))) end
				end
				next_chat()
			end))
		end
		--: is_function(next_chat, {}, {})
		steps.now(results.later(tools, function() next_chat() end, results.nothing))
		return steps.running
	end, find = function(note, told)
		local seconds, before, name, sender_name = note:match("^(%S+) (%d+) ([^\t]*)\t(.*)$")
		for _, named in ipairs(chats) do
			if named.name == name then
				return look(named, sender_name or "", tonumber(seconds or "") or 0, function(result)
					if result.is ~= "done" then return told(result) end
					local one = result.value[#result.value - (tonumber(before or "") or 0)]
					told(one and results.done(one) or gone("the message"))
				end)
			end
		end
		return results.later(tools, told, gone("the chat"))
	end }
end
--: is_function(M.messages, { results.Tools, List(NamedChat) }, { marks.Kind(chat_messages.Message) })

function M.files(folder)
	--: is(folder, folders.Folder)
	-- The path from here to it, or nil: only what has the same name is compared.
	local function look(steps, inside, path, placed, fail, next_)
		--: is(steps, results.Steps)
		--: is(inside, folders.Folder)
		--: is(path, String)
		--: is(placed, folders.PlacedFile)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Optional(String) }, {}))
		steps.now(results.list_all(inside.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return fail(listed) end
			for _, one in ipairs(listed.value) do if one.is == "file" then if one.name == placed.name and one.is_same_place(placed) then return next_(path .. one.name) end else continue end end
			local at = 0
			local function next_entry(found)
				--: is(found, Optional(String))
				at = at + 1
				local one = listed.value[at]
				if found or not one then return next_(found) end
				if steps.is_stopped() then return fail({ is = "stopped" }) end
				if one.is == "folder" then return look(steps, one, path .. one.name .. "/", placed, fail, next_entry) end
				next_entry(nil)
			end
			--: is_function(next_entry, { Optional(String) }, {})
			next_entry(nil)
		end))
	end
	--: is_function(look, { results.Steps, folders.Folder, String, folders.PlacedFile, Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {})
	return { name = "file", note = function(placed, told)
		--: is(placed, folders.PlacedFile)
		local steps = results.steps()
		look(steps, folder, "", placed, told, function(path) told(path and results.done(path) or results.failed(placed.name .. " isn't in this folder")) end)
		return steps.running
	end, find = function(note, told)
		local steps = results.steps()
		local function go(inside, path)
			--: is(inside, folders.Folder)
			--: is(path, String)
			local name, rest = path:match("^([^/]*)/?(.*)$")
			steps.now(folders.find(inside, name or "", function(found)
				if found.is ~= "done" then return told(found) end
				local entry = found.value
				if entry.is == "folder" and rest and rest ~= "" then return go(entry, rest) end
				if entry.is == "file" and rest == "" then told(results.done(entry)) else told(gone("the file")) end
			end))
		end
		--: is_function(go, { folders.Folder, String }, {})
		go(folder, note)
		return steps.running
	end }
end
--: is_function(M.files, { folders.Folder }, { marks.Kind(folders.PlacedFile) })

function M.things(tools, some)
	--: is(tools, results.Tools)
	--: is(some, Some)
	local all, of_pages, of_games, of_mails, of_messages, of_files = {}, some.pages, some.games, some.mails, some.messages, some.files
	--: is(all, List(marks.Kind(Thing)))
	if of_pages then all[#all + 1] = marks.part_of(tools, of_pages, function(one)
		--: is(one, Thing)
		return one.is == "page" and one.page or nil
	end, function(own) return { is = "page", page = own } end) end
	if of_games then all[#all + 1] = marks.part_of(tools, of_games, function(one)
		--: is(one, Thing)
		return one.is == "game" and one.game or nil
	end, function(own) return { is = "game", game = own } end) end
	if of_mails then all[#all + 1] = marks.part_of(tools, of_mails, function(one)
		--: is(one, Thing)
		return one.is == "mail" and one.mail or nil
	end, function(own) return { is = "mail", mail = own } end) end
	if of_messages then all[#all + 1] = marks.part_of(tools, of_messages, function(one)
		--: is(one, Thing)
		return one.is == "message" and one.message or nil
	end, function(own) return { is = "message", message = own } end) end
	if of_files then all[#all + 1] = marks.part_of(tools, of_files, function(one)
		--: is(one, Thing)
		return one.is == "file" and one.file or nil
	end, function(own) return { is = "file", file = own } end) end
	return marks.one_of(tools, all)
end
--: is_function(M.things, { results.Tools, Some }, { marks.Kind(Thing) })

return M
