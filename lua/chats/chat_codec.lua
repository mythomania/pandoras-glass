-- From lua/chats/chat.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local chat = require("chats.chat")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "7f539362"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local SentFile_by_registered_object = weak_maps.create() --: is(SentFile_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, chat.SentFile))
local SentFile_addresses = weak_maps.create() --: is(SentFile_addresses, weak_maps.WeakTable(chat.SentFile, String))
local Reaction_by_registered_object = weak_maps.create() --: is(Reaction_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, chat.Reaction))
local Reaction_addresses = weak_maps.create() --: is(Reaction_addresses, weak_maps.WeakTable(chat.Reaction, String))
local Message_by_registered_object = weak_maps.create() --: is(Message_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, chat.Message))
local Message_addresses = weak_maps.create() --: is(Message_addresses, weak_maps.WeakTable(chat.Message, String))
local Chat_by_registered_object = weak_maps.create() --: is(Chat_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, chat.Chat))
local Chat_addresses = weak_maps.create() --: is(Chat_addresses, weak_maps.WeakTable(chat.Chat, String))

function M.Quoted(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Quoted))
	local function write(value, path)
		--: is(value, chat.Quoted)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "sender_name", json_field_value = codec.optional(codec.text).write(value.sender_name, path .. "/sender_name") }, { json_field_name = "text", json_field_value = codec.optional(codec.content).write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Quoted)
		local fields = json_validation.expect_fields(value)
		return { sender_name = codec.optional(codec.text).read(fields.sender_name), text = codec.optional(codec.content).read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SentFile(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.SentFile))
	local function write(value, path)
		--: is(value, chat.SentFile)
		--: is(path, String)
		--: returns(json.Json)
		local address = SentFile_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_function, codec.content, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "chats.chat.SentFile", codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "content_type", json_field_value = codec.text.write(value.content_type, path .. "/content_type") }, { json_field_name = "size_bytes", json_field_value = codec.optional(codec.number).write(value.size_bytes, path .. "/size_bytes") } }), remote_methods)
		SentFile_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.SentFile)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and SentFile_by_registered_object.get(registered_object) or json_validation.reject("SentFile")
		end
		local remote_object = {
			name = codec.text.read(fields.name),
			content_type = codec.text.read(fields.content_type),
			size_bytes = codec.optional(codec.number).read(fields.size_bytes),
			read = function(callback) return codec.call_remote_method(endpoint, address, "read", "reads", nil, codec.content, callback) end,
		} --: is(remote_object, chat.SentFile)
		SentFile_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewFile(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.NewFile))
	local function write(value, path)
		--: is(value, chat.NewFile)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "content_type", json_field_value = codec.text.write(value.content_type, path .. "/content_type") }, { json_field_name = "content", json_field_value = codec.content.write(value.content, path .. "/content") }, { json_field_name = "text", json_field_value = codec.optional(codec.content).write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.NewFile)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), content_type = codec.text.read(fields.content_type), content = codec.content.read(fields.content), text = codec.optional(codec.content).read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Reaction(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Reaction))
	local function write(value, path)
		--: is(value, chat.Reaction)
		--: is(path, String)
		--: returns(json.Json)
		local address = Reaction_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local take_back_function = value.take_back
		if take_back_function then
			remote_methods["take_back"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(take_back_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "chats.chat.Reaction", codec.create_json_object_without_null_fields({ { json_field_name = "text", json_field_value = codec.text.write(value.text, path .. "/text") }, { json_field_name = "by_name", json_field_value = codec.text.write(value.by_name, path .. "/by_name") }, { json_field_name = "is_mine", json_field_value = codec.boolean.write(value.is_mine, path .. "/is_mine") } }), remote_methods)
		Reaction_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Reaction)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Reaction_by_registered_object.get(registered_object) or json_validation.reject("Reaction")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			text = codec.text.read(fields.text),
			by_name = codec.text.read(fields.by_name),
			is_mine = codec.boolean.read(fields.is_mine),
			take_back = method_names["take_back"] and function(callback) return codec.call_remote_method(endpoint, address, "take_back", "can repeat", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, chat.Reaction)
		Reaction_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Message(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Message))
	local function write(value, path)
		--: is(value, chat.Message)
		--: is(path, String)
		--: returns(json.Json)
		local address = Message_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local reply_function = value.reply
		if reply_function then
			remote_methods["reply"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.content.read(json_value)
				return codec.serve_call(function(on_result) return reply_function(argument, on_result) end, M.Message(endpoint), result_path, callback)
			end }
		end
		local edit_function = value.edit
		if edit_function then
			remote_methods["edit"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
				local argument = codec.content.read(json_value)
				return codec.serve_call(function(on_result) return edit_function(argument, on_result) end, M.Message(endpoint), result_path, callback)
			end }
		end
		local remove_function = value.remove
		if remove_function then
			remote_methods["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(remove_function, codec.no_value, result_path, callback)
			end }
		end
		local react_function = value.react
		if react_function then
			remote_methods["react"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return react_function(argument, on_result) end, M.Reaction(endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "chats.chat.Message", codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.optional(codec.text).write(value.key, path .. "/key") }, { json_field_name = "sender_name", json_field_value = codec.text.write(value.sender_name, path .. "/sender_name") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") }, { json_field_name = "said_at_unix_seconds", json_field_value = codec.number.write(value.said_at_unix_seconds, path .. "/said_at_unix_seconds") }, { json_field_name = "is_mine", json_field_value = codec.boolean.write(value.is_mine, path .. "/is_mine") }, { json_field_name = "answers", json_field_value = codec.optional(M.Quoted(endpoint)).write(value.answers, path .. "/answers") }, { json_field_name = "file", json_field_value = codec.optional(M.SentFile(endpoint)).write(value.file, path .. "/file") } }), remote_methods)
		Message_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Message)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Message_by_registered_object.get(registered_object) or json_validation.reject("Message")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			key = codec.optional(codec.text).read(fields.key),
			sender_name = codec.text.read(fields.sender_name),
			text = codec.content.read(fields.text),
			said_at_unix_seconds = codec.number.read(fields.said_at_unix_seconds),
			is_mine = codec.boolean.read(fields.is_mine),
			answers = codec.optional(M.Quoted(endpoint)).read(fields.answers),
			file = codec.optional(M.SentFile(endpoint)).read(fields.file),
			is_same_as = function(other) return codec.is_same_address(address, Message_addresses.get(other)) end,
			reply = method_names["reply"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "reply", "changes", codec.content.write(argument, ""), M.Message(endpoint), callback) end or nil,
			edit = method_names["edit"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "edit", "can repeat", codec.content.write(argument, ""), M.Message(endpoint), callback) end or nil,
			remove = method_names["remove"] and function(callback) return codec.call_remote_method(endpoint, address, "remove", "can repeat", nil, codec.no_value, callback) end or nil,
			react = method_names["react"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "react", "changes", codec.text.write(argument, ""), M.Reaction(endpoint), callback) end or nil,
		} --: is(remote_object, chat.Message)
		Message_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, chat.Message)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Said(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Said))
	local function write(value, path)
		--: is(value, chat.Said)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "said" }, { json_field_name = "message", json_field_value = M.Message(endpoint).write(value.message, path .. "/message") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Said)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "said", message = M.Message(endpoint).read(fields.message) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Edited(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Edited))
	local function write(value, path)
		--: is(value, chat.Edited)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "edited" }, { json_field_name = "message", json_field_value = M.Message(endpoint).write(value.message, path .. "/message") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Edited)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "edited", message = M.Message(endpoint).read(fields.message) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Removed(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Removed))
	local function write(value, path)
		--: is(value, chat.Removed)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "removed" }, { json_field_name = "message", json_field_value = M.Message(endpoint).write(value.message, path .. "/message") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Removed)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "removed", message = M.Message(endpoint).read(fields.message) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Reacted(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Reacted))
	local function write(value, path)
		--: is(value, chat.Reacted)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "reacted" }, { json_field_name = "message", json_field_value = M.Message(endpoint).write(value.message, path .. "/message") }, { json_field_name = "reaction", json_field_value = M.Reaction(endpoint).write(value.reaction, path .. "/reaction") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Reacted)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "reacted", message = M.Message(endpoint).read(fields.message), reaction = M.Reaction(endpoint).read(fields.reaction) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TakenBack(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.TakenBack))
	local function write(value, path)
		--: is(value, chat.TakenBack)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "reaction taken back" }, { json_field_name = "message", json_field_value = M.Message(endpoint).write(value.message, path .. "/message") }, { json_field_name = "reaction", json_field_value = M.Reaction(endpoint).write(value.reaction, path .. "/reaction") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.TakenBack)
		local fields = json_validation.expect_fields(value)
		return { discriminator = "reaction taken back", message = M.Message(endpoint).read(fields.message), reaction = M.Reaction(endpoint).read(fields.reaction) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Happening(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Happening))
	local function write(value, path)
		--: is(value, chat.Happening)
		--: is(path, String)
		--: returns(json.Json)
		if value.discriminator == "said" then return M.Said(endpoint).write(value, path) end
		if value.discriminator == "edited" then return M.Edited(endpoint).write(value, path) end
		if value.discriminator == "removed" then return M.Removed(endpoint).write(value, path) end
		if value.discriminator == "reacted" then return M.Reacted(endpoint).write(value, path) end
		return M.TakenBack(endpoint).write(value, path)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Happening)
		local discriminator = json_validation.expect_text(json_validation.expect_fields(value).discriminator)
		if discriminator == "said" then return M.Said(endpoint).read(value) end
		if discriminator == "edited" then return M.Edited(endpoint).read(value) end
		if discriminator == "removed" then return M.Removed(endpoint).read(value) end
		if discriminator == "reacted" then return M.Reacted(endpoint).read(value) end
		if discriminator == "reaction taken back" then return M.TakenBack(endpoint).read(value) end
		return json_validation.reject("Happening")
	end
	local function key_from_value(value)
		--: is(value, chat.Happening)
		--: returns(Optional(String))
		if value.discriminator == "said" then return M.Said(endpoint).key_from_value(value) end
		if value.discriminator == "edited" then return M.Edited(endpoint).key_from_value(value) end
		if value.discriminator == "removed" then return M.Removed(endpoint).key_from_value(value) end
		if value.discriminator == "reacted" then return M.Reacted(endpoint).key_from_value(value) end
		return M.TakenBack(endpoint).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Person(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Person))
	local function write(value, path)
		--: is(value, chat.Person)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "shown_name", json_field_value = codec.optional(codec.text).write(value.shown_name, path .. "/shown_name") }, { json_field_name = "is_me", json_field_value = codec.boolean.write(value.is_me, path .. "/is_me") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Person)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), shown_name = codec.optional(codec.text).read(fields.shown_name), is_me = codec.boolean.read(fields.is_me) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Chat(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Chat))
	local function write(value, path)
		--: is(value, chat.Chat)
		--: is(path, String)
		--: returns(json.Json)
		local address = Chat_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local send_text_function = value.send_text
		remote_methods["send_text"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return send_text_function(argument, on_result) end, M.Message(endpoint), result_path, callback)
		end }
		local send_file_function = value.send_file
		if send_file_function then
			remote_methods["send_file"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewFile(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return send_file_function(argument, on_result) end, M.Message(endpoint), result_path, callback)
			end }
		end
		local list_people_function = value.list_people
		remote_methods["list_people"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_people_function, codec.list(M.Person(endpoint), endpoint), result_path, callback)
		end }
		local follow_messages_function = value.follow_messages
		remote_methods["follow_messages"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(follow_messages_function, M.Happening(endpoint), result_path, callback) end }
		local list_messages_function = value.list_messages
		if list_messages_function then
			remote_methods["list_messages"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, result_path, callback)
				return codec.serve_call(list_messages_function, codec.list_page(M.Message(endpoint), endpoint), result_path, callback)
			end }
		end
		local find_one_function = value.find_one
		if find_one_function then
			remote_methods["find_one"] = { side_effects = "reads", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return find_one_function(argument, on_result) end, codec.optional(M.Message(endpoint)), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "chats.chat.Chat", codec.create_json_object_without_null_fields({ { json_field_name = "can_have_lines", json_field_value = codec.boolean.write(value.can_have_lines, path .. "/can_have_lines") } }), remote_methods)
		Chat_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Chat)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Chat_by_registered_object.get(registered_object) or json_validation.reject("Chat")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			can_have_lines = codec.boolean.read(fields.can_have_lines),
			send_text = function(argument, callback) return codec.call_remote_method(endpoint, address, "send_text", "changes", codec.content.write(argument, ""), M.Message(endpoint), callback) end,
			send_file = method_names["send_file"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "send_file", "changes", M.NewFile(endpoint).write(argument, ""), M.Message(endpoint), callback) end or nil,
			list_people = function(callback) return codec.call_remote_method(endpoint, address, "list_people", "reads", nil, codec.list(M.Person(endpoint), endpoint), callback) end,
			follow_messages = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "follow_messages", M.Happening(endpoint), listener) end,
			list_messages = method_names["list_messages"] and function(callback) return codec.call_remote_method(endpoint, address, "list_messages", "reads", nil, codec.list_page(M.Message(endpoint), endpoint), callback) end or nil,
			find_one = method_names["find_one"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "find_one", "reads", codec.text.write(argument, ""), codec.optional(M.Message(endpoint)), callback) end or nil,
		} --: is(remote_object, chat.Chat)
		Chat_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Several(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(chat.Several))
	local function write(value, path)
		--: is(value, chat.Several)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "sent", json_field_value = codec.list(M.Message(endpoint), endpoint).write(value.sent, path .. "/sent") }, { json_field_name = "unclear", json_field_value = codec.optional(codec.text).write(value.unclear, path .. "/unclear") }, { json_field_name = "not_sent", json_field_value = codec.list(codec.text, endpoint).write(value.not_sent, path .. "/not_sent") }, { json_field_name = "why", json_field_value = codec.optional(codec.text).write(value.why, path .. "/why") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(chat.Several)
		local fields = json_validation.expect_fields(value)
		return { sent = codec.list(M.Message(endpoint), endpoint).read(fields.sent), unclear = codec.optional(codec.text).read(fields.unclear), not_sent = codec.list(codec.text, endpoint).read(fields.not_sent), why = codec.optional(codec.text).read(fields.why) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
