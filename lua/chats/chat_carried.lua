-- From lua/chats/chat.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local chat = require("chats.chat")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "df77a560"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local SentFile_of = weak.create() --: is(SentFile_of, weak.Weak(carried.Entry, chat.SentFile))
local SentFile_at = weak.create() --: is(SentFile_at, weak.Weak(chat.SentFile, String))
local Reaction_of = weak.create() --: is(Reaction_of, weak.Weak(carried.Entry, chat.Reaction))
local Reaction_at = weak.create() --: is(Reaction_at, weak.Weak(chat.Reaction, String))
local Message_of = weak.create() --: is(Message_of, weak.Weak(carried.Entry, chat.Message))
local Message_at = weak.create() --: is(Message_at, weak.Weak(chat.Message, String))
local Chat_of = weak.create() --: is(Chat_of, weak.Weak(carried.Entry, chat.Chat))
local Chat_at = weak.create() --: is(Chat_at, weak.Weak(chat.Chat, String))

function M.Quoted(_)
	local function write(value, way)
		--: is(value, chat.Quoted)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("sender_name", carried.optional(carried.text).write(value.sender_name, way .. "/sender_name")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { chat.Quoted, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { sender_name = carried.optional(carried.text).read(f.sender_name), text = carried.optional(carried.content).read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Quoted })
	local function key() return nil end
	--: is_function(key, { chat.Quoted }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Quoted, { carried.Side }, { carried.Carried(chat.Quoted) })

function M.SentFile(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.SentFile)
		--: is(way, String)
		local at = SentFile_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_read, carried.content, own_way, hear)
		end }
		local entry = side.add(way, "chats.chat.SentFile", carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")) }), calls)
		SentFile_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { chat.SentFile, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and SentFile_of.get(entry) or values.wrong("SentFile")
		end
		local own = {
			name = carried.text.read(f.name),
			content_type = carried.text.read(f.content_type),
			size_bytes = carried.optional(carried.number).read(f.size_bytes),
			read = function(told) return carried.ask(side, at, "read", "reads", nil, carried.content, told) end,
		} --: is(own, chat.SentFile)
		SentFile_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { chat.SentFile })
	local function key() return nil end
	--: is_function(key, { chat.SentFile }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SentFile, { carried.Side }, { carried.Carried(chat.SentFile) })

function M.NewFile(_)
	local function write(value, way)
		--: is(value, chat.NewFile)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.field("content", carried.content.write(value.content, way .. "/content")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { chat.NewFile, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), content_type = carried.text.read(f.content_type), content = carried.content.read(f.content), text = carried.optional(carried.content).read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.NewFile })
	local function key() return nil end
	--: is_function(key, { chat.NewFile }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewFile, { carried.Side }, { carried.Carried(chat.NewFile) })

function M.Reaction(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Reaction)
		--: is(way, String)
		local at = Reaction_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_take_back = value.take_back
		if own_take_back then
			calls["take_back"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_take_back, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "chats.chat.Reaction", carried.join({ carried.field("text", carried.text.write(value.text, way .. "/text")), carried.field("by_name", carried.text.write(value.by_name, way .. "/by_name")), carried.field("is_mine", carried.boolean.write(value.is_mine, way .. "/is_mine")) }), calls)
		Reaction_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { chat.Reaction, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Reaction_of.get(entry) or values.wrong("Reaction")
		end
		local can = carried.names(f.can)
		local own = {
			text = carried.text.read(f.text),
			by_name = carried.text.read(f.by_name),
			is_mine = carried.boolean.read(f.is_mine),
			take_back = can["take_back"] and function(told) return carried.ask(side, at, "take_back", "can repeat", nil, carried.nothing, told) end or nil,
		} --: is(own, chat.Reaction)
		Reaction_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Reaction })
	local function key() return nil end
	--: is_function(key, { chat.Reaction }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Reaction, { carried.Side }, { carried.Carried(chat.Reaction) })

function M.Message(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Message)
		--: is(way, String)
		local at = Message_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_reply = value.reply
		if own_reply then
			calls["reply"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.content.read(given)
				return carried.give(function(told) return own_reply(own_given, told) end, M.Message(side), own_way, hear)
			end }
		end
		local own_edit = value.edit
		if own_edit then
			calls["edit"] = { does = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.content.read(given)
				return carried.give(function(told) return own_edit(own_given, told) end, M.Message(side), own_way, hear)
			end }
		end
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { does = "can repeat", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_remove, carried.nothing, own_way, hear)
			end }
		end
		local own_react = value.react
		if own_react then
			calls["react"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_react(own_given, told) end, M.Reaction(side), own_way, hear)
			end }
		end
		local entry = side.add(way, "chats.chat.Message", carried.join({ carried.field("key", carried.optional(carried.text).write(value.key, way .. "/key")), carried.field("sender_name", carried.text.write(value.sender_name, way .. "/sender_name")), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("said_at_unix_seconds", carried.number.write(value.said_at_unix_seconds, way .. "/said_at_unix_seconds")), carried.field("is_mine", carried.boolean.write(value.is_mine, way .. "/is_mine")), carried.field("answers", carried.optional(M.Quoted(side)).write(value.answers, way .. "/answers")), carried.field("file", carried.optional(M.SentFile(side)).write(value.file, way .. "/file")) }), calls)
		Message_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { chat.Message, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Message_of.get(entry) or values.wrong("Message")
		end
		local can = carried.names(f.can)
		local own = {
			key = carried.optional(carried.text).read(f.key),
			sender_name = carried.text.read(f.sender_name),
			text = carried.content.read(f.text),
			said_at_unix_seconds = carried.number.read(f.said_at_unix_seconds),
			is_mine = carried.boolean.read(f.is_mine),
			answers = carried.optional(M.Quoted(side)).read(f.answers),
			file = carried.optional(M.SentFile(side)).read(f.file),
			is_same_as = function(other) return carried.is_same(at, Message_at.get(other)) end,
			reply = can["reply"] and function(given, told) return carried.ask(side, at, "reply", "changes", carried.content.write(given, ""), M.Message(side), told) end or nil,
			edit = can["edit"] and function(given, told) return carried.ask(side, at, "edit", "can repeat", carried.content.write(given, ""), M.Message(side), told) end or nil,
			remove = can["remove"] and function(told) return carried.ask(side, at, "remove", "can repeat", nil, carried.nothing, told) end or nil,
			react = can["react"] and function(given, told) return carried.ask(side, at, "react", "changes", carried.text.write(given, ""), M.Reaction(side), told) end or nil,
		} --: is(own, chat.Message)
		Message_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Message })
	local function key(value)
		--: is(value, chat.Message)
		return value.key
	end
	--: is_function(key, { chat.Message }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Message, { carried.Side }, { carried.Carried(chat.Message) })

function M.Said(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Said)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"said\""), carried.field("message", M.Message(side).write(value.message, way .. "/message")) }) .. "}"
	end
	--: is_function(write, { chat.Said, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "said", message = M.Message(side).read(f.message) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Said })
	local function key() return nil end
	--: is_function(key, { chat.Said }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Said, { carried.Side }, { carried.Carried(chat.Said) })

function M.Edited(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Edited)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"edited\""), carried.field("message", M.Message(side).write(value.message, way .. "/message")) }) .. "}"
	end
	--: is_function(write, { chat.Edited, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "edited", message = M.Message(side).read(f.message) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Edited })
	local function key() return nil end
	--: is_function(key, { chat.Edited }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Edited, { carried.Side }, { carried.Carried(chat.Edited) })

function M.Removed(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Removed)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"removed\""), carried.field("message", M.Message(side).write(value.message, way .. "/message")) }) .. "}"
	end
	--: is_function(write, { chat.Removed, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "removed", message = M.Message(side).read(f.message) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Removed })
	local function key() return nil end
	--: is_function(key, { chat.Removed }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Removed, { carried.Side }, { carried.Carried(chat.Removed) })

function M.Reacted(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Reacted)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"reacted\""), carried.field("message", M.Message(side).write(value.message, way .. "/message")), carried.field("reaction", M.Reaction(side).write(value.reaction, way .. "/reaction")) }) .. "}"
	end
	--: is_function(write, { chat.Reacted, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "reacted", message = M.Message(side).read(f.message), reaction = M.Reaction(side).read(f.reaction) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Reacted })
	local function key() return nil end
	--: is_function(key, { chat.Reacted }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Reacted, { carried.Side }, { carried.Carried(chat.Reacted) })

function M.TakenBack(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.TakenBack)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"reaction taken back\""), carried.field("message", M.Message(side).write(value.message, way .. "/message")), carried.field("reaction", M.Reaction(side).write(value.reaction, way .. "/reaction")) }) .. "}"
	end
	--: is_function(write, { chat.TakenBack, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "reaction taken back", message = M.Message(side).read(f.message), reaction = M.Reaction(side).read(f.reaction) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.TakenBack })
	local function key() return nil end
	--: is_function(key, { chat.TakenBack }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.TakenBack, { carried.Side }, { carried.Carried(chat.TakenBack) })

function M.Happening(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Happening)
		--: is(way, String)
		if value.is == "said" then return M.Said(side).write(value, way) end
		if value.is == "edited" then return M.Edited(side).write(value, way) end
		if value.is == "removed" then return M.Removed(side).write(value, way) end
		if value.is == "reacted" then return M.Reacted(side).write(value, way) end
		return M.TakenBack(side).write(value, way)
	end
	--: is_function(write, { chat.Happening, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local which = values.text(values.fields(value).is)
		if which == "said" then return M.Said(side).read(value) end
		if which == "edited" then return M.Edited(side).read(value) end
		if which == "removed" then return M.Removed(side).read(value) end
		if which == "reacted" then return M.Reacted(side).read(value) end
		if which == "reaction taken back" then return M.TakenBack(side).read(value) end
		return values.wrong("Happening")
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Happening })
	local function key(value)
		--: is(value, chat.Happening)
		if value.is == "said" then return M.Said(side).key(value) end
		if value.is == "edited" then return M.Edited(side).key(value) end
		if value.is == "removed" then return M.Removed(side).key(value) end
		if value.is == "reacted" then return M.Reacted(side).key(value) end
		return M.TakenBack(side).key(value)
	end
	--: is_function(key, { chat.Happening }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Happening, { carried.Side }, { carried.Carried(chat.Happening) })

function M.Person(_)
	local function write(value, way)
		--: is(value, chat.Person)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("shown_name", carried.optional(carried.text).write(value.shown_name, way .. "/shown_name")), carried.field("is_me", carried.boolean.write(value.is_me, way .. "/is_me")) }) .. "}"
	end
	--: is_function(write, { chat.Person, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), shown_name = carried.optional(carried.text).read(f.shown_name), is_me = carried.boolean.read(f.is_me) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Person })
	local function key() return nil end
	--: is_function(key, { chat.Person }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Person, { carried.Side }, { carried.Carried(chat.Person) })

function M.Chat(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Chat)
		--: is(way, String)
		local at = Chat_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_send_text = value.send_text
		calls["send_text"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.give(function(told) return own_send_text(own_given, told) end, M.Message(side), own_way, hear)
		end }
		local own_send_file = value.send_file
		if own_send_file then
			calls["send_file"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewFile(side).read(given)
				return carried.give(function(told) return own_send_file(own_given, told) end, M.Message(side), own_way, hear)
			end }
		end
		local own_list_people = value.list_people
		calls["list_people"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list_people, carried.list(M.Person(side), side), own_way, hear)
		end }
		local own_follow_messages = value.follow_messages
		calls["follow_messages"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow_messages, M.Happening(side), own_way, hear) end }
		local own_list_messages = value.list_messages
		if own_list_messages then
			calls["list_messages"] = { does = "reads", one = "find_one", call = function(_, own_way, hear)
				return carried.give(own_list_messages, carried.part(M.Message(side), side), own_way, hear)
			end }
		end
		local own_find_one = value.find_one
		if own_find_one then
			calls["find_one"] = { does = "reads", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_find_one(own_given, told) end, carried.optional(M.Message(side)), own_way, hear)
			end }
		end
		local entry = side.add(way, "chats.chat.Chat", carried.join({ carried.field("can_have_lines", carried.boolean.write(value.can_have_lines, way .. "/can_have_lines")) }), calls)
		Chat_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { chat.Chat, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Chat_of.get(entry) or values.wrong("Chat")
		end
		local can = carried.names(f.can)
		local own = {
			can_have_lines = carried.boolean.read(f.can_have_lines),
			send_text = function(given, told) return carried.ask(side, at, "send_text", "changes", carried.content.write(given, ""), M.Message(side), told) end,
			send_file = can["send_file"] and function(given, told) return carried.ask(side, at, "send_file", "changes", M.NewFile(side).write(given, ""), M.Message(side), told) end or nil,
			list_people = function(told) return carried.ask(side, at, "list_people", "reads", nil, carried.list(M.Person(side), side), told) end,
			follow_messages = function(follower) return carried.follow(side, at, "follow_messages", M.Happening(side), follower) end,
			list_messages = can["list_messages"] and function(told) return carried.ask(side, at, "list_messages", "reads", nil, carried.part(M.Message(side), side), told) end or nil,
			find_one = can["find_one"] and function(given, told) return carried.ask(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Message(side)), told) end or nil,
		} --: is(own, chat.Chat)
		Chat_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Chat })
	local function key() return nil end
	--: is_function(key, { chat.Chat }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Chat, { carried.Side }, { carried.Carried(chat.Chat) })

function M.Several(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, chat.Several)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("sent", carried.list(M.Message(side), side).write(value.sent, way .. "/sent")), carried.field("unclear", carried.optional(carried.text).write(value.unclear, way .. "/unclear")), carried.field("not_sent", carried.list(carried.text, side).write(value.not_sent, way .. "/not_sent")), carried.field("why", carried.optional(carried.text).write(value.why, way .. "/why")) }) .. "}"
	end
	--: is_function(write, { chat.Several, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { sent = carried.list(M.Message(side), side).read(f.sent), unclear = carried.optional(carried.text).read(f.unclear), not_sent = carried.list(carried.text, side).read(f.not_sent), why = carried.optional(carried.text).read(f.why) }
	end
	--: is_function(read, { Optional(json.Json) }, { chat.Several })
	local function key() return nil end
	--: is_function(key, { chat.Several }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Several, { carried.Side }, { carried.Carried(chat.Several) })

return M
