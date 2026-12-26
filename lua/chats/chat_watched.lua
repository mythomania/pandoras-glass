-- From lua/chats/chat.lua. Made by tools/watched/write.lua: don't change it here.
local chat = require("chats.chat")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local SentFile_originals = weak_map() --: is(SentFile_originals, Map(chat.SentFile, chat.SentFile))
local Reaction_originals = weak_map() --: is(Reaction_originals, Map(chat.Reaction, chat.Reaction))
local Message_originals = weak_map() --: is(Message_originals, Map(chat.Message, chat.Message))
local Chat_originals = weak_map() --: is(Chat_originals, Map(chat.Chat, chat.Chat))

function kinds.Quoted(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Quoted)
		return "Quoted { sender_name = " .. watching.optional(watching.text(watcher, "Quoted.sender_name")).describe(value.sender_name) .. ", text = " .. watching.optional(watching.text(watcher, "Quoted.text")).describe(value.text) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Quoted, { Watcher }, { watching.Kind(chat.Quoted) })

function kinds.SentFile(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.SentFile)
		return "SentFile { name = " .. watching.text(watcher, "SentFile.name").describe(value.name) .. ", content_type = " .. watching.text(watcher, "SentFile.content_type").describe(value.content_type) .. ", size_bytes = " .. watching.optional(watching.number).describe(value.size_bytes) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.SentFile)
		return SentFile_originals[value] or value
	end, wrap = function(value)
		--: is(value, chat.SentFile)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			content_type = value.content_type,
			size_bytes = value.size_bytes,
			read = watching.called(watcher, on, "read", value.read, watching.text(watcher, "SentFile.read")),
		} --: is(wrapped, chat.SentFile)
		SentFile_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.SentFile, { Watcher }, { watching.Kind(chat.SentFile) })

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.NewFile)
		return "NewFile { name = " .. watching.text(watcher, "NewFile.name").describe(value.name) .. ", content_type = " .. watching.text(watcher, "NewFile.content_type").describe(value.content_type) .. ", content = " .. watching.text(watcher, "NewFile.content").describe(value.content) .. ", text = " .. watching.optional(watching.text(watcher, "NewFile.text")).describe(value.text) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(chat.NewFile) })

function kinds.Reaction(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Reaction)
		return "Reaction { text = " .. watching.text(watcher, "Reaction.text").describe(value.text) .. ", by_name = " .. watching.text(watcher, "Reaction.by_name").describe(value.by_name) .. ", is_mine = " .. watching.boolean.describe(value.is_mine) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Reaction)
		return Reaction_originals[value] or value
	end, wrap = function(value)
		--: is(value, chat.Reaction)
		local function on() return describe(value) end
		local wrapped = {
			text = value.text,
			by_name = value.by_name,
			is_mine = value.is_mine,
			take_back = value.take_back and watching.called(watcher, on, "take_back", value.take_back, watching.nothing) or nil,
		} --: is(wrapped, chat.Reaction)
		Reaction_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Reaction, { Watcher }, { watching.Kind(chat.Reaction) })

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Message)
		return "Message { sender_name = " .. watching.text(watcher, "Message.sender_name").describe(value.sender_name) .. ", text = " .. watching.text(watcher, "Message.text").describe(value.text) .. ", said_at_unix_seconds = " .. watching.number.describe(value.said_at_unix_seconds) .. ", is_mine = " .. watching.boolean.describe(value.is_mine) .. ", answers = " .. watching.optional(kinds.Quoted(watcher)).describe(value.answers) .. ", file = " .. watching.optional(kinds.SentFile(watcher)).describe(value.file) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Message)
		return Message_originals[value] or value
	end, wrap = function(value)
		--: is(value, chat.Message)
		local function on() return describe(value) end
		local wrapped = {
			sender_name = value.sender_name,
			text = value.text,
			said_at_unix_seconds = value.said_at_unix_seconds,
			is_mine = value.is_mine,
			answers = value.answers,
			file = watching.optional(kinds.SentFile(watcher)).wrap(value.file),
			is_same_as = watching.same(value.is_same_as, kinds.Message(watcher)),
			reply = value.reply and watching.called_with(watcher, on, "reply", value.reply, watching.text(watcher, "Message.reply"), kinds.Message(watcher)) or nil,
			edit = value.edit and watching.called_with(watcher, on, "edit", value.edit, watching.text(watcher, "Message.edit"), kinds.Message(watcher)) or nil,
			remove = value.remove and watching.called(watcher, on, "remove", value.remove, watching.nothing) or nil,
			react = value.react and watching.called_with(watcher, on, "react", value.react, watching.text(watcher, "Message.react"), kinds.Reaction(watcher)) or nil,
		} --: is(wrapped, chat.Message)
		Message_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Message, { Watcher }, { watching.Kind(chat.Message) })

function kinds.Said(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Said)
		return "Said { message = " .. kinds.Message(watcher).describe(value.message) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Said)
		return { is = "said", message = kinds.Message(watcher).unwrap(value.message) }
	end, wrap = function(value)
		--: is(value, chat.Said)
		return {
			is = "said",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end }
end
--: is_function(kinds.Said, { Watcher }, { watching.Kind(chat.Said) })

function kinds.Edited(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Edited)
		return "Edited { message = " .. kinds.Message(watcher).describe(value.message) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Edited)
		return { is = "edited", message = kinds.Message(watcher).unwrap(value.message) }
	end, wrap = function(value)
		--: is(value, chat.Edited)
		return {
			is = "edited",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end }
end
--: is_function(kinds.Edited, { Watcher }, { watching.Kind(chat.Edited) })

function kinds.Removed(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Removed)
		return "Removed { message = " .. kinds.Message(watcher).describe(value.message) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Removed)
		return { is = "removed", message = kinds.Message(watcher).unwrap(value.message) }
	end, wrap = function(value)
		--: is(value, chat.Removed)
		return {
			is = "removed",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end }
end
--: is_function(kinds.Removed, { Watcher }, { watching.Kind(chat.Removed) })

function kinds.Reacted(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Reacted)
		return "Reacted { message = " .. kinds.Message(watcher).describe(value.message) .. ", reaction = " .. kinds.Reaction(watcher).describe(value.reaction) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Reacted)
		return { is = "reacted", message = kinds.Message(watcher).unwrap(value.message), reaction = kinds.Reaction(watcher).unwrap(value.reaction) }
	end, wrap = function(value)
		--: is(value, chat.Reacted)
		return {
			is = "reacted",
			message = kinds.Message(watcher).wrap(value.message),
			reaction = kinds.Reaction(watcher).wrap(value.reaction),
		}
	end }
end
--: is_function(kinds.Reacted, { Watcher }, { watching.Kind(chat.Reacted) })

function kinds.TakenBack(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.TakenBack)
		return "TakenBack { message = " .. kinds.Message(watcher).describe(value.message) .. ", reaction = " .. kinds.Reaction(watcher).describe(value.reaction) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.TakenBack)
		return { is = "reaction taken back", message = kinds.Message(watcher).unwrap(value.message), reaction = kinds.Reaction(watcher).unwrap(value.reaction) }
	end, wrap = function(value)
		--: is(value, chat.TakenBack)
		return {
			is = "reaction taken back",
			message = kinds.Message(watcher).wrap(value.message),
			reaction = kinds.Reaction(watcher).wrap(value.reaction),
		}
	end }
end
--: is_function(kinds.TakenBack, { Watcher }, { watching.Kind(chat.TakenBack) })

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, chat.Happening)
		if value.is == "said" then return kinds.Said(watcher).describe(value)
		elseif value.is == "edited" then return kinds.Edited(watcher).describe(value)
		elseif value.is == "removed" then return kinds.Removed(watcher).describe(value)
		elseif value.is == "reacted" then return kinds.Reacted(watcher).describe(value)
		else return kinds.TakenBack(watcher).describe(value) end
	end, wrap = function(value)
		--: is(value, chat.Happening)
		if value.is == "said" then return kinds.Said(watcher).wrap(value)
		elseif value.is == "edited" then return kinds.Edited(watcher).wrap(value)
		elseif value.is == "removed" then return kinds.Removed(watcher).wrap(value)
		elseif value.is == "reacted" then return kinds.Reacted(watcher).wrap(value)
		else return kinds.TakenBack(watcher).wrap(value) end
	end, unwrap = function(value)
		--: is(value, chat.Happening)
		if value.is == "said" then return kinds.Said(watcher).unwrap(value)
		elseif value.is == "edited" then return kinds.Edited(watcher).unwrap(value)
		elseif value.is == "removed" then return kinds.Removed(watcher).unwrap(value)
		elseif value.is == "reacted" then return kinds.Reacted(watcher).unwrap(value)
		else return kinds.TakenBack(watcher).unwrap(value) end
	end }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(chat.Happening) })

function kinds.Person(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Person)
		return "Person { name = " .. watching.text(watcher, "Person.name").describe(value.name) .. ", shown_name = " .. watching.optional(watching.text(watcher, "Person.shown_name")).describe(value.shown_name) .. ", is_me = " .. watching.boolean.describe(value.is_me) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Person, { Watcher }, { watching.Kind(chat.Person) })

function kinds.Chat(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Chat)
		return "Chat { can_have_lines = " .. watching.boolean.describe(value.can_have_lines) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Chat)
		return Chat_originals[value] or value
	end, wrap = function(value)
		--: is(value, chat.Chat)
		local function on() return describe(value) end
		local wrapped = {
			can_have_lines = value.can_have_lines,
			send_text = watching.called_with(watcher, on, "send_text", value.send_text, watching.text(watcher, "Chat.send_text"), kinds.Message(watcher)),
			send_file = value.send_file and watching.called_with(watcher, on, "send_file", value.send_file, kinds.NewFile(watcher), kinds.Message(watcher)) or nil,
			list_people = watching.called(watcher, on, "list_people", value.list_people, watching.list(kinds.Person(watcher))),
			follow_messages = watching.following(watcher, on, "follow_messages", value.follow_messages, kinds.Happening(watcher)),
			list_messages = value.list_messages and watching.called(watcher, on, "list_messages", value.list_messages, watching.part(watcher, on, "list_messages's list_more", kinds.Message(watcher))) or nil,
		} --: is(wrapped, chat.Chat)
		Chat_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Chat, { Watcher }, { watching.Kind(chat.Chat) })

function kinds.Several(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Several)
		return "Several { sent = " .. watching.list(kinds.Message(watcher)).describe(value.sent) .. ", unclear = " .. watching.optional(watching.text(watcher, "Several.unclear")).describe(value.unclear) .. ", not_sent = " .. watching.list(watching.text(watcher, "Several.not_sent")).describe(value.not_sent) .. ", why = " .. watching.optional(watching.text(watcher, "Several.why")).describe(value.why) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Several)
		return { sent = watching.list(kinds.Message(watcher)).unwrap(value.sent), unclear = value.unclear, not_sent = value.not_sent, why = value.why }
	end, wrap = function(value)
		--: is(value, chat.Several)
		return {
			sent = watching.list(kinds.Message(watcher)).wrap(value.sent),
			unclear = value.unclear,
			not_sent = value.not_sent,
			why = value.why,
		}
	end }
end
--: is_function(kinds.Several, { Watcher }, { watching.Kind(chat.Several) })

function M.Chat(value, watcher)
	--: is(value, chat.Chat)
	--: is(watcher, Watcher)
	return kinds.Chat(watcher).wrap(value)
end
--: is_function(M.Chat, { chat.Chat, Watcher }, { chat.Chat })

function M.Several(value, watcher)
	--: is(value, chat.Several)
	--: is(watcher, Watcher)
	return kinds.Several(watcher).wrap(value)
end
--: is_function(M.Several, { chat.Several, Watcher }, { chat.Several })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
