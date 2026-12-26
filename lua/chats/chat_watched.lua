-- From lua/chats/chat.lua. Made by tools/watched/write.lua: don't change it here.
local chat = require("chats.chat")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Chat_originals = weak_map() --: is(Chat_originals, Map(chat.Chat, chat.Chat))
local PastMessages_originals = weak_map() --: is(PastMessages_originals, Map(chat.PastMessages, chat.PastMessages))

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, chat.Message)
		return "Message { sender_name = " .. watching.text(watcher, "Message.sender_name").describe(value.sender_name) .. ", text = " .. watching.text(watcher, "Message.text").describe(value.text) .. ", said_at_unix_seconds = " .. watching.number.describe(value.said_at_unix_seconds) .. ", is_mine = " .. watching.boolean.describe(value.is_mine) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Message, { Watcher }, { watching.Kind(chat.Message) })

function kinds.Chat(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Chat"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.Chat)
		return Chat_originals[value] or value
	end, wrap = function(value)
		--: is(value, chat.Chat)
		local function on() return describe() end
		local wrapped = {
			send_text = watching.called_with(watcher, on, "send_text", value.send_text, watching.text(watcher, "Chat.send_text"), kinds.Message(watcher)),
			follow_messages = watching.following(watcher, on, "follow_messages", value.follow_messages, kinds.Message(watcher)),
		} --: is(wrapped, chat.Chat)
		Chat_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Chat, { Watcher }, { watching.Kind(chat.Chat) })

function kinds.PastMessages(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "PastMessages"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, chat.PastMessages)
		return PastMessages_originals[value] or value
	end, wrap = function(value)
		--: is(value, chat.PastMessages)
		local function on() return describe() end
		local wrapped = {
			list_messages = watching.called(watcher, on, "list_messages", value.list_messages, watching.part(watcher, on, "list_messages's list_more", kinds.Message(watcher))),
		} --: is(wrapped, chat.PastMessages)
		PastMessages_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.PastMessages, { Watcher }, { watching.Kind(chat.PastMessages) })

function M.Chat(value, watcher)
	--: is(value, chat.Chat)
	--: is(watcher, Watcher)
	return kinds.Chat(watcher).wrap(value)
end
--: is_function(M.Chat, { chat.Chat, Watcher }, { chat.Chat })

function M.PastMessages(value, watcher)
	--: is(value, chat.PastMessages)
	--: is(watcher, Watcher)
	return kinds.PastMessages(watcher).wrap(value)
end
--: is_function(M.PastMessages, { chat.PastMessages, Watcher }, { chat.PastMessages })

return M
