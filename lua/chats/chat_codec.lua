-- From lua/chats/chat.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local chat = require("chats.chat")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "58df6ea3"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local SentFile_of = weak.create() --: is(SentFile_of, weak.WeakTable(carried.RegisteredObject, chat.SentFile))
local SentFile_at = weak.create() --: is(SentFile_at, weak.WeakTable(chat.SentFile, String))
local Reaction_of = weak.create() --: is(Reaction_of, weak.WeakTable(carried.RegisteredObject, chat.Reaction))
local Reaction_at = weak.create() --: is(Reaction_at, weak.WeakTable(chat.Reaction, String))
local Message_of = weak.create() --: is(Message_of, weak.WeakTable(carried.RegisteredObject, chat.Message))
local Message_at = weak.create() --: is(Message_at, weak.WeakTable(chat.Message, String))
local Chat_of = weak.create() --: is(Chat_of, weak.WeakTable(carried.RegisteredObject, chat.Chat))
local Chat_at = weak.create() --: is(Chat_at, weak.WeakTable(chat.Chat, String))

function M.Quoted(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Quoted))
	local function write(value, way)
		--: is(value, chat.Quoted)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("sender_name", carried.optional(carried.text).write(value.sender_name, way .. "/sender_name")), carried.serialize_field("text", carried.optional(carried.content).write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Quoted)
		local f = values.expect_fields(value)
		return { sender_name = carried.optional(carried.text).read(f.sender_name), text = carried.optional(carried.content).read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SentFile(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.SentFile))
	local function write(value, way)
		--: is(value, chat.SentFile)
		--: is(way, String)
		--: returns(String)
		local at = SentFile_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "chats.chat.SentFile", carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.serialize_field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")) }), calls)
		SentFile_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.SentFile)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and SentFile_of.get(entry) or values.reject("SentFile")
		end
		local own = {
			name = carried.text.read(f.name),
			content_type = carried.text.read(f.content_type),
			size_bytes = carried.optional(carried.number).read(f.size_bytes),
			read = function(told) return carried.call_remote_method(side, at, "read", "reads", nil, carried.content, told) end,
		} --: is(own, chat.SentFile)
		SentFile_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewFile(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.NewFile))
	local function write(value, way)
		--: is(value, chat.NewFile)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.serialize_field("content", carried.content.write(value.content, way .. "/content")), carried.serialize_field("text", carried.optional(carried.content).write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.NewFile)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), content_type = carried.text.read(f.content_type), content = carried.content.read(f.content), text = carried.optional(carried.content).read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Reaction(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Reaction))
	local function write(value, way)
		--: is(value, chat.Reaction)
		--: is(way, String)
		--: returns(String)
		local at = Reaction_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_take_back = value.take_back
		if own_take_back then
			calls["take_back"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_take_back, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "chats.chat.Reaction", carried.join_fields({ carried.serialize_field("text", carried.text.write(value.text, way .. "/text")), carried.serialize_field("by_name", carried.text.write(value.by_name, way .. "/by_name")), carried.serialize_field("is_mine", carried.boolean.write(value.is_mine, way .. "/is_mine")) }), calls)
		Reaction_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Reaction)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Reaction_of.get(entry) or values.reject("Reaction")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			text = carried.text.read(f.text),
			by_name = carried.text.read(f.by_name),
			is_mine = carried.boolean.read(f.is_mine),
			take_back = can["take_back"] and function(told) return carried.call_remote_method(side, at, "take_back", "can repeat", nil, carried.no_value, told) end or nil,
		} --: is(own, chat.Reaction)
		Reaction_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Message(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Message))
	local function write(value, way)
		--: is(value, chat.Message)
		--: is(way, String)
		--: returns(String)
		local at = Message_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_reply = value.reply
		if own_reply then
			calls["reply"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.content.read(given)
				return carried.serve_call(function(told) return own_reply(own_given, told) end, M.Message(side), own_way, hear)
			end }
		end
		local own_edit = value.edit
		if own_edit then
			calls["edit"] = { side_effects = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.content.read(given)
				return carried.serve_call(function(told) return own_edit(own_given, told) end, M.Message(side), own_way, hear)
			end }
		end
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_remove, carried.no_value, own_way, hear)
			end }
		end
		local own_react = value.react
		if own_react then
			calls["react"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_react(own_given, told) end, M.Reaction(side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "chats.chat.Message", carried.join_fields({ carried.serialize_field("key", carried.optional(carried.text).write(value.key, way .. "/key")), carried.serialize_field("sender_name", carried.text.write(value.sender_name, way .. "/sender_name")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")), carried.serialize_field("said_at_unix_seconds", carried.number.write(value.said_at_unix_seconds, way .. "/said_at_unix_seconds")), carried.serialize_field("is_mine", carried.boolean.write(value.is_mine, way .. "/is_mine")), carried.serialize_field("answers", carried.optional(M.Quoted(side)).write(value.answers, way .. "/answers")), carried.serialize_field("file", carried.optional(M.SentFile(side)).write(value.file, way .. "/file")) }), calls)
		Message_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Message)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Message_of.get(entry) or values.reject("Message")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			key = carried.optional(carried.text).read(f.key),
			sender_name = carried.text.read(f.sender_name),
			text = carried.content.read(f.text),
			said_at_unix_seconds = carried.number.read(f.said_at_unix_seconds),
			is_mine = carried.boolean.read(f.is_mine),
			answers = carried.optional(M.Quoted(side)).read(f.answers),
			file = carried.optional(M.SentFile(side)).read(f.file),
			is_same_as = function(other) return carried.is_same_address(at, Message_at.get(other)) end,
			reply = can["reply"] and function(given, told) return carried.call_remote_method(side, at, "reply", "changes", carried.content.write(given, ""), M.Message(side), told) end or nil,
			edit = can["edit"] and function(given, told) return carried.call_remote_method(side, at, "edit", "can repeat", carried.content.write(given, ""), M.Message(side), told) end or nil,
			remove = can["remove"] and function(told) return carried.call_remote_method(side, at, "remove", "can repeat", nil, carried.no_value, told) end or nil,
			react = can["react"] and function(given, told) return carried.call_remote_method(side, at, "react", "changes", carried.text.write(given, ""), M.Reaction(side), told) end or nil,
		} --: is(own, chat.Message)
		Message_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, chat.Message)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Said(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Said))
	local function write(value, way)
		--: is(value, chat.Said)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"said\""), carried.serialize_field("message", M.Message(side).write(value.message, way .. "/message")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Said)
		local f = values.expect_fields(value)
		return { discriminator = "said", message = M.Message(side).read(f.message) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Edited(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Edited))
	local function write(value, way)
		--: is(value, chat.Edited)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"edited\""), carried.serialize_field("message", M.Message(side).write(value.message, way .. "/message")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Edited)
		local f = values.expect_fields(value)
		return { discriminator = "edited", message = M.Message(side).read(f.message) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Removed(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Removed))
	local function write(value, way)
		--: is(value, chat.Removed)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"removed\""), carried.serialize_field("message", M.Message(side).write(value.message, way .. "/message")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Removed)
		local f = values.expect_fields(value)
		return { discriminator = "removed", message = M.Message(side).read(f.message) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Reacted(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Reacted))
	local function write(value, way)
		--: is(value, chat.Reacted)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"reacted\""), carried.serialize_field("message", M.Message(side).write(value.message, way .. "/message")), carried.serialize_field("reaction", M.Reaction(side).write(value.reaction, way .. "/reaction")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Reacted)
		local f = values.expect_fields(value)
		return { discriminator = "reacted", message = M.Message(side).read(f.message), reaction = M.Reaction(side).read(f.reaction) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.TakenBack(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.TakenBack))
	local function write(value, way)
		--: is(value, chat.TakenBack)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("discriminator", "\"reaction taken back\""), carried.serialize_field("message", M.Message(side).write(value.message, way .. "/message")), carried.serialize_field("reaction", M.Reaction(side).write(value.reaction, way .. "/reaction")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.TakenBack)
		local f = values.expect_fields(value)
		return { discriminator = "reaction taken back", message = M.Message(side).read(f.message), reaction = M.Reaction(side).read(f.reaction) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Happening(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Happening))
	local function write(value, way)
		--: is(value, chat.Happening)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "said" then return M.Said(side).write(value, way) end
		if value.discriminator == "edited" then return M.Edited(side).write(value, way) end
		if value.discriminator == "removed" then return M.Removed(side).write(value, way) end
		if value.discriminator == "reacted" then return M.Reacted(side).write(value, way) end
		return M.TakenBack(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Happening)
		local which = values.expect_text(values.expect_fields(value).discriminator)
		if which == "said" then return M.Said(side).read(value) end
		if which == "edited" then return M.Edited(side).read(value) end
		if which == "removed" then return M.Removed(side).read(value) end
		if which == "reacted" then return M.Reacted(side).read(value) end
		if which == "reaction taken back" then return M.TakenBack(side).read(value) end
		return values.reject("Happening")
	end
	local function key(value)
		--: is(value, chat.Happening)
		--: returns(Optional(String))
		if value.discriminator == "said" then return M.Said(side).key_from_value(value) end
		if value.discriminator == "edited" then return M.Edited(side).key_from_value(value) end
		if value.discriminator == "removed" then return M.Removed(side).key_from_value(value) end
		if value.discriminator == "reacted" then return M.Reacted(side).key_from_value(value) end
		return M.TakenBack(side).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Person(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Person))
	local function write(value, way)
		--: is(value, chat.Person)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("shown_name", carried.optional(carried.text).write(value.shown_name, way .. "/shown_name")), carried.serialize_field("is_me", carried.boolean.write(value.is_me, way .. "/is_me")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Person)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), shown_name = carried.optional(carried.text).read(f.shown_name), is_me = carried.boolean.read(f.is_me) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Chat(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Chat))
	local function write(value, way)
		--: is(value, chat.Chat)
		--: is(way, String)
		--: returns(String)
		local at = Chat_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_send_text = value.send_text
		calls["send_text"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_send_text(own_given, told) end, M.Message(side), own_way, hear)
		end }
		local own_send_file = value.send_file
		if own_send_file then
			calls["send_file"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewFile(side).read(given)
				return carried.serve_call(function(told) return own_send_file(own_given, told) end, M.Message(side), own_way, hear)
			end }
		end
		local own_list_people = value.list_people
		calls["list_people"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list_people, carried.list(M.Person(side), side), own_way, hear)
		end }
		local own_follow_messages = value.follow_messages
		calls["follow_messages"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow_messages, M.Happening(side), own_way, hear) end }
		local own_list_messages = value.list_messages
		if own_list_messages then
			calls["list_messages"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, own_way, hear)
				return carried.serve_call(own_list_messages, carried.list_page(M.Message(side), side), own_way, hear)
			end }
		end
		local own_find_one = value.find_one
		if own_find_one then
			calls["find_one"] = { side_effects = "reads", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_find_one(own_given, told) end, carried.optional(M.Message(side)), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "chats.chat.Chat", carried.join_fields({ carried.serialize_field("can_have_lines", carried.boolean.write(value.can_have_lines, way .. "/can_have_lines")) }), calls)
		Chat_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Chat)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Chat_of.get(entry) or values.reject("Chat")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			can_have_lines = carried.boolean.read(f.can_have_lines),
			send_text = function(given, told) return carried.call_remote_method(side, at, "send_text", "changes", carried.content.write(given, ""), M.Message(side), told) end,
			send_file = can["send_file"] and function(given, told) return carried.call_remote_method(side, at, "send_file", "changes", M.NewFile(side).write(given, ""), M.Message(side), told) end or nil,
			list_people = function(told) return carried.call_remote_method(side, at, "list_people", "reads", nil, carried.list(M.Person(side), side), told) end,
			follow_messages = function(follower) return carried.subscribe_to_remote_events(side, at, "follow_messages", M.Happening(side), follower) end,
			list_messages = can["list_messages"] and function(told) return carried.call_remote_method(side, at, "list_messages", "reads", nil, carried.list_page(M.Message(side), side), told) end or nil,
			find_one = can["find_one"] and function(given, told) return carried.call_remote_method(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Message(side)), told) end or nil,
		} --: is(own, chat.Chat)
		Chat_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Several(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(chat.Several))
	local function write(value, way)
		--: is(value, chat.Several)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("sent", carried.list(M.Message(side), side).write(value.sent, way .. "/sent")), carried.serialize_field("unclear", carried.optional(carried.text).write(value.unclear, way .. "/unclear")), carried.serialize_field("not_sent", carried.list(carried.text, side).write(value.not_sent, way .. "/not_sent")), carried.serialize_field("why", carried.optional(carried.text).write(value.why, way .. "/why")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Several)
		local f = values.expect_fields(value)
		return { sent = carried.list(M.Message(side), side).read(f.sent), unclear = carried.optional(carried.text).read(f.unclear), not_sent = carried.list(carried.text, side).read(f.not_sent), why = carried.optional(carried.text).read(f.why) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
