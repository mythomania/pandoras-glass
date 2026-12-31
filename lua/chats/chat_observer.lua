-- From lua/chats/chat.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local chat = require("chats.chat")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Chat.send_text", "Message.edit", "Message.reply", "Message.text", "NewFile.content", "NewFile.text", "Quoted.text", "SentFile.read")
--: Quoted = { sender_name = Optional(String), text = Optional(call_observer.ObservedContent) }
--: NewFile = { name = String, content_type = String, content = call_observer.ObservedContent, text = Optional(call_observer.ObservedContent) }
--: Message = { key = Optional(String), sender_name = String, text = call_observer.ObservedContent, said_at_unix_seconds = Number, is_mine = Boolean, answers = Optional(Quoted), file = Optional(chat.SentFile), is_same_as = Function({ chat.Message }, { Boolean }), reply = Optional(Function({ results.Content(String), results.ResultCallback(chat.Message) }, { results.Operation })), edit = Optional(Function({ results.Content(String), results.ResultCallback(chat.Message) }, { results.Operation })), remove = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), react = Optional(Function({ String, results.ResultCallback(chat.Reaction) }, { results.Operation })) }
--: Said = { discriminator = "said", message = Message }
--: Edited = { discriminator = "edited", message = Message }
--: Removed = { discriminator = "removed", message = Message }
--: Reacted = { discriminator = "reacted", message = Message, reaction = chat.Reaction }
--: TakenBack = { discriminator = "reaction taken back", message = Message, reaction = chat.Reaction }
--: Happening = OneOf(Said, Edited, Removed, Reacted, TakenBack)
--: Several = { sent = List(Message), unclear = Optional(String), not_sent = List(String), why = Optional(String) }
--: SentFile_read = { does = "chat.SentFile.read", on = chat.SentFile, result = Optional(results.Result(call_observer.ObservedContent)) }
--: Reaction_take_back = { does = "chat.Reaction.take_back", on = chat.Reaction, result = Optional(results.Result(results.NoValue)) }
--: Message_reply = { does = "chat.Message.reply", on = Message, given = call_observer.ObservedContent, result = Optional(results.Result(Message)) }
--: Message_edit = { does = "chat.Message.edit", on = Message, given = call_observer.ObservedContent, result = Optional(results.Result(Message)) }
--: Message_remove = { does = "chat.Message.remove", on = Message, result = Optional(results.Result(results.NoValue)) }
--: Message_react = { does = "chat.Message.react", on = Message, given = String, result = Optional(results.Result(chat.Reaction)) }
--: Chat_send_text = { does = "chat.Chat.send_text", on = chat.Chat, given = call_observer.ObservedContent, result = Optional(results.Result(Message)) }
--: Chat_send_file = { does = "chat.Chat.send_file", on = chat.Chat, given = NewFile, result = Optional(results.Result(Message)) }
--: Chat_list_people = { does = "chat.Chat.list_people", on = chat.Chat, result = Optional(results.Result(List(chat.Person))) }
--: Chat_follow_messages = { does = "chat.Chat.follow_messages", on = chat.Chat, heard = Optional(call_observer.SubscriptionEvent(Happening)) }
--: Chat_list_messages = { does = "chat.Chat.list_messages", on = chat.Chat, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Message))) }
--: Chat_find_one = { does = "chat.Chat.find_one", on = chat.Chat, given = String, result = Optional(results.Result(Optional(Message))) }
--: Call = OneOf(SentFile_read, Reaction_take_back, Message_reply, Message_edit, Message_remove, Message_react, Chat_send_text, Chat_send_file, Chat_list_people, Chat_follow_messages, Chat_list_messages, Chat_find_one)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SentFile = Optional(Function({ chat.SentFile }, {})), Reaction = Optional(Function({ chat.Reaction }, {})), Message = Optional(Function({ Message }, {})), Chat = Optional(Function({ chat.Chat }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local SentFile_originals = weak_map() --: is(SentFile_originals, Map(chat.SentFile, chat.SentFile))
local Reaction_originals = weak_map() --: is(Reaction_originals, Map(chat.Reaction, chat.Reaction))
local Message_originals = weak_map() --: is(Message_originals, Map(chat.Message, chat.Message))
local Chat_originals = weak_map() --: is(Chat_originals, Map(chat.Chat, chat.Chat))
local Message_whole = weak_map() --: is(Message_whole, Map(Message, chat.Message))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Quoted(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Quoted, Quoted))
	local function create_observed_value(value)
		--: is(value, chat.Quoted)
		--: returns(Quoted)
		local own = { sender_name = value.sender_name, text = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Quoted.text"))).create_observed_value(value.text) } --: is(own, Quoted)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Quoted(value)
	--: is(value, Quoted)
	--: returns(String)
	return call_observer.format_record("Quoted", call_observer.format_field("sender_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.sender_name)) .. call_observer.format_field("text", call_observer.create_optional_formatter(call_observer.text_from_content)(value.text)))
end

function kinds.SentFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.SentFile, chat.SentFile))
	local function unwrap(value)
		--: is(value, chat.SentFile)
		--: returns(chat.SentFile)
		return SentFile_originals[value] or value
	end
	local function wrap(value)
		--: is(value, chat.SentFile)
		--: returns(chat.SentFile)
		local own_read = value.read
		local kept = {} --: is(kept, List(chat.SentFile))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			content_type = value.content_type,
			size_bytes = value.size_bytes,
			read = call_observer.wrap_async_function(own_read, call_observer.create_content_wrapper(keeps(watcher, "SentFile.read")), watcher.began, function(result)
				local call = { does = "chat.SentFile.read", on = on(), result = result } --: is(call, SentFile_read)
				return call
			end),
		} --: is(wrapped, chat.SentFile)
		kept[1] = wrapped
		SentFile_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SentFile(value)
	--: is(value, chat.SentFile)
	--: returns(String)
	return call_observer.format_record("SentFile", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content_type", call_observer.quote_text(value.content_type)) .. call_observer.format_field("size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.size_bytes)))
end
function walks.SentFile(value, visitor)
	--: is(value, chat.SentFile)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SentFile
	if take then take(value) end
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.NewFile, NewFile))
	local function create_observed_value(value)
		--: is(value, chat.NewFile)
		--: returns(NewFile)
		local own = { name = value.name, content_type = value.content_type, content = call_observer.create_content_wrapper(keeps(watcher, "NewFile.content")).create_observed_value(value.content), text = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "NewFile.text"))).create_observed_value(value.text) } --: is(own, NewFile)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewFile(value)
	--: is(value, NewFile)
	--: returns(String)
	return call_observer.format_record("NewFile", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content_type", call_observer.quote_text(value.content_type)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("text", call_observer.create_optional_formatter(call_observer.text_from_content)(value.text)))
end

function kinds.Reaction(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Reaction, chat.Reaction))
	local function unwrap(value)
		--: is(value, chat.Reaction)
		--: returns(chat.Reaction)
		return Reaction_originals[value] or value
	end
	local function wrap(value)
		--: is(value, chat.Reaction)
		--: returns(chat.Reaction)
		local own_take_back = value.take_back
		local kept = {} --: is(kept, List(chat.Reaction))
		local function on() return kept[1] or value end
		local wrapped = {
			text = value.text,
			by_name = value.by_name,
			is_mine = value.is_mine,
			take_back = own_take_back and call_observer.wrap_async_function(own_take_back, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "chat.Reaction.take_back", on = on(), result = result } --: is(call, Reaction_take_back)
				return call
			end) or nil,
		} --: is(wrapped, chat.Reaction)
		kept[1] = wrapped
		Reaction_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Reaction(value)
	--: is(value, chat.Reaction)
	--: returns(String)
	return call_observer.format_record("Reaction", call_observer.format_field("text", call_observer.quote_text(value.text)) .. call_observer.format_field("by_name", call_observer.quote_text(value.by_name)) .. call_observer.format_field("is_mine", call_observer.text_from_boolean(value.is_mine)))
end
function walks.Reaction(value, visitor)
	--: is(value, chat.Reaction)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Reaction
	if take then take(value) end
end

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Message, Message))
	local function create_observed_value(value)
		--: is(value, chat.Message)
		--: returns(Message)
		local own = { key = value.key, sender_name = value.sender_name, text = call_observer.create_content_wrapper(keeps(watcher, "Message.text")).create_observed_value(value.text), said_at_unix_seconds = value.said_at_unix_seconds, is_mine = value.is_mine, answers = call_observer.create_optional_wrapper(kinds.Quoted(watcher)).create_observed_value(value.answers), file = value.file, is_same_as = value.is_same_as, reply = value.reply, edit = value.edit, remove = value.remove, react = value.react } --: is(own, Message)
		if keeps(watcher, "Message.text") and keeps(watcher, "Quoted.text") then Message_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, chat.Message)
		--: returns(chat.Message)
		return Message_originals[value] or value
	end
	local function wrap(value)
		--: is(value, chat.Message)
		--: returns(chat.Message)
		local own_reply = value.reply
		local own_edit = value.edit
		local own_remove = value.remove
		local own_react = value.react
		local kept = {} --: is(kept, List(chat.Message))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			sender_name = value.sender_name,
			text = value.text,
			said_at_unix_seconds = value.said_at_unix_seconds,
			is_mine = value.is_mine,
			answers = value.answers,
			file = call_observer.create_optional_wrapper(kinds.SentFile(watcher)).wrap(value.file),
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Message(watcher)),
			reply = own_reply and function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "Message.reply")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_reply(call_observer.create_content_wrapper(keeps(watcher, "Message.reply")).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Message.reply", on = on(), given = given_noted, result = result } --: is(call, Message_reply)
				return call
			end)(told)
		end or nil,
			edit = own_edit and function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "Message.edit")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_edit(call_observer.create_content_wrapper(keeps(watcher, "Message.edit")).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Message.edit", on = on(), given = given_noted, result = result } --: is(call, Message_edit)
				return call
			end)(told)
		end or nil,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "chat.Message.remove", on = on(), result = result } --: is(call, Message_remove)
				return call
			end) or nil,
			react = own_react and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_react(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Reaction(watcher), watcher.began, function(result)
				local call = { does = "chat.Message.react", on = on(), given = given_noted, result = result } --: is(call, Message_react)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, chat.Message)
		kept[1] = wrapped
		Message_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Message(value)
	--: is(value, Message)
	--: returns(String)
	return call_observer.format_record("Message", call_observer.format_field("key", call_observer.create_optional_formatter(call_observer.quote_text)(value.key)) .. call_observer.format_field("sender_name", call_observer.quote_text(value.sender_name)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("said_at_unix_seconds", call_observer.text_from_number(value.said_at_unix_seconds)) .. call_observer.format_field("is_mine", call_observer.text_from_boolean(value.is_mine)) .. call_observer.format_field("answers", call_observer.create_optional_formatter(texts.Quoted)(value.answers)) .. call_observer.format_field("file", call_observer.create_optional_formatter(texts.SentFile)(value.file)))
end
function walks.Message(value, visitor)
	--: is(value, Message)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Message
	if take then take(value) end
	call_observer.walk_optional(walks.SentFile)(value.file, visitor)
end

function kinds.Said(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Said, Said))
	local function create_observed_value(value)
		--: is(value, chat.Said)
		--: returns(Said)
		local own = { discriminator = "said", message = kinds.Message(watcher).create_observed_value(value.message) } --: is(own, Said)
		return own
	end
	local function unwrap(value)
		--: is(value, chat.Said)
		--: returns(chat.Said)
		return { discriminator = "said", message = kinds.Message(watcher).unwrap(value.message) }
	end
	local function wrap(value)
		--: is(value, chat.Said)
		--: returns(chat.Said)
		return {
			discriminator = "said",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Said(value)
	--: is(value, Said)
	--: returns(String)
	return call_observer.format_record("Said", call_observer.format_field("message", texts.Message(value.message)))
end
function walks.Said(value, visitor)
	--: is(value, Said)
	--: is(visitor, Visitor)
	--: returns()
	walks.Message(value.message, visitor)
end

function kinds.Edited(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Edited, Edited))
	local function create_observed_value(value)
		--: is(value, chat.Edited)
		--: returns(Edited)
		local own = { discriminator = "edited", message = kinds.Message(watcher).create_observed_value(value.message) } --: is(own, Edited)
		return own
	end
	local function unwrap(value)
		--: is(value, chat.Edited)
		--: returns(chat.Edited)
		return { discriminator = "edited", message = kinds.Message(watcher).unwrap(value.message) }
	end
	local function wrap(value)
		--: is(value, chat.Edited)
		--: returns(chat.Edited)
		return {
			discriminator = "edited",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Edited(value)
	--: is(value, Edited)
	--: returns(String)
	return call_observer.format_record("Edited", call_observer.format_field("message", texts.Message(value.message)))
end
function walks.Edited(value, visitor)
	--: is(value, Edited)
	--: is(visitor, Visitor)
	--: returns()
	walks.Message(value.message, visitor)
end

function kinds.Removed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Removed, Removed))
	local function create_observed_value(value)
		--: is(value, chat.Removed)
		--: returns(Removed)
		local own = { discriminator = "removed", message = kinds.Message(watcher).create_observed_value(value.message) } --: is(own, Removed)
		return own
	end
	local function unwrap(value)
		--: is(value, chat.Removed)
		--: returns(chat.Removed)
		return { discriminator = "removed", message = kinds.Message(watcher).unwrap(value.message) }
	end
	local function wrap(value)
		--: is(value, chat.Removed)
		--: returns(chat.Removed)
		return {
			discriminator = "removed",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Removed(value)
	--: is(value, Removed)
	--: returns(String)
	return call_observer.format_record("Removed", call_observer.format_field("message", texts.Message(value.message)))
end
function walks.Removed(value, visitor)
	--: is(value, Removed)
	--: is(visitor, Visitor)
	--: returns()
	walks.Message(value.message, visitor)
end

function kinds.Reacted(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Reacted, Reacted))
	local function create_observed_value(value)
		--: is(value, chat.Reacted)
		--: returns(Reacted)
		local own = { discriminator = "reacted", message = kinds.Message(watcher).create_observed_value(value.message), reaction = value.reaction } --: is(own, Reacted)
		return own
	end
	local function unwrap(value)
		--: is(value, chat.Reacted)
		--: returns(chat.Reacted)
		return { discriminator = "reacted", message = kinds.Message(watcher).unwrap(value.message), reaction = kinds.Reaction(watcher).unwrap(value.reaction) }
	end
	local function wrap(value)
		--: is(value, chat.Reacted)
		--: returns(chat.Reacted)
		return {
			discriminator = "reacted",
			message = kinds.Message(watcher).wrap(value.message),
			reaction = kinds.Reaction(watcher).wrap(value.reaction),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Reacted(value)
	--: is(value, Reacted)
	--: returns(String)
	return call_observer.format_record("Reacted", call_observer.format_field("message", texts.Message(value.message)) .. call_observer.format_field("reaction", texts.Reaction(value.reaction)))
end
function walks.Reacted(value, visitor)
	--: is(value, Reacted)
	--: is(visitor, Visitor)
	--: returns()
	walks.Message(value.message, visitor)
	walks.Reaction(value.reaction, visitor)
end

function kinds.TakenBack(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.TakenBack, TakenBack))
	local function create_observed_value(value)
		--: is(value, chat.TakenBack)
		--: returns(TakenBack)
		local own = { discriminator = "reaction taken back", message = kinds.Message(watcher).create_observed_value(value.message), reaction = value.reaction } --: is(own, TakenBack)
		return own
	end
	local function unwrap(value)
		--: is(value, chat.TakenBack)
		--: returns(chat.TakenBack)
		return { discriminator = "reaction taken back", message = kinds.Message(watcher).unwrap(value.message), reaction = kinds.Reaction(watcher).unwrap(value.reaction) }
	end
	local function wrap(value)
		--: is(value, chat.TakenBack)
		--: returns(chat.TakenBack)
		return {
			discriminator = "reaction taken back",
			message = kinds.Message(watcher).wrap(value.message),
			reaction = kinds.Reaction(watcher).wrap(value.reaction),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TakenBack(value)
	--: is(value, TakenBack)
	--: returns(String)
	return call_observer.format_record("TakenBack", call_observer.format_field("message", texts.Message(value.message)) .. call_observer.format_field("reaction", texts.Reaction(value.reaction)))
end
function walks.TakenBack(value, visitor)
	--: is(value, TakenBack)
	--: is(visitor, Visitor)
	--: returns()
	walks.Message(value.message, visitor)
	walks.Reaction(value.reaction, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Happening, Happening))
	local function create_observed_value(value)
		--: is(value, chat.Happening)
		--: returns(Happening)
		if value.discriminator == "said" then return kinds.Said(watcher).create_observed_value(value)
		elseif value.discriminator == "edited" then return kinds.Edited(watcher).create_observed_value(value)
		elseif value.discriminator == "removed" then return kinds.Removed(watcher).create_observed_value(value)
		elseif value.discriminator == "reacted" then return kinds.Reacted(watcher).create_observed_value(value)
		else return kinds.TakenBack(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, chat.Happening)
		--: returns(chat.Happening)
		if value.discriminator == "said" then return kinds.Said(watcher).unwrap(value)
		elseif value.discriminator == "edited" then return kinds.Edited(watcher).unwrap(value)
		elseif value.discriminator == "removed" then return kinds.Removed(watcher).unwrap(value)
		elseif value.discriminator == "reacted" then return kinds.Reacted(watcher).unwrap(value)
		else return kinds.TakenBack(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, chat.Happening)
		--: returns(chat.Happening)
		if value.discriminator == "said" then return kinds.Said(watcher).wrap(value)
		elseif value.discriminator == "edited" then return kinds.Edited(watcher).wrap(value)
		elseif value.discriminator == "removed" then return kinds.Removed(watcher).wrap(value)
		elseif value.discriminator == "reacted" then return kinds.Reacted(watcher).wrap(value)
		else return kinds.TakenBack(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Happening(value)
	--: is(value, Happening)
	--: returns(String)
		if value.discriminator == "said" then return texts.Said(value)
		elseif value.discriminator == "edited" then return texts.Edited(value)
		elseif value.discriminator == "removed" then return texts.Removed(value)
		elseif value.discriminator == "reacted" then return texts.Reacted(value)
		else return texts.TakenBack(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "said" then walks.Said(value, visitor)
		elseif value.discriminator == "edited" then walks.Edited(value, visitor)
		elseif value.discriminator == "removed" then walks.Removed(value, visitor)
		elseif value.discriminator == "reacted" then walks.Reacted(value, visitor)
		else walks.TakenBack(value, visitor) end
end

function kinds.Person(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Person, chat.Person))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Person(value)
	--: is(value, chat.Person)
	--: returns(String)
	return call_observer.format_record("Person", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("shown_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.shown_name)) .. call_observer.format_field("is_me", call_observer.text_from_boolean(value.is_me)))
end

function kinds.Chat(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Chat, chat.Chat))
	local function unwrap(value)
		--: is(value, chat.Chat)
		--: returns(chat.Chat)
		return Chat_originals[value] or value
	end
	local function wrap(value)
		--: is(value, chat.Chat)
		--: returns(chat.Chat)
		local own_send_text = value.send_text
		local own_send_file = value.send_file
		local own_list_people = value.list_people
		local own_follow_messages = value.follow_messages
		local own_list_messages = value.list_messages
		local own_find_one = value.find_one
		local kept = {} --: is(kept, List(chat.Chat))
		local function on() return kept[1] or value end
		local wrapped = {
			can_have_lines = value.can_have_lines,
			send_text = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "Chat.send_text")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_send_text(call_observer.create_content_wrapper(keeps(watcher, "Chat.send_text")).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Chat.send_text", on = on(), given = given_noted, result = result } --: is(call, Chat_send_text)
				return call
			end)(told)
		end,
			send_file = own_send_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_send_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Chat.send_file", on = on(), given = given_noted, result = result } --: is(call, Chat_send_file)
				return call
			end)(told)
		end or nil,
			list_people = call_observer.wrap_async_function(own_list_people, call_observer.create_list_wrapper(kinds.Person(watcher)), watcher.began, function(result)
				local call = { does = "chat.Chat.list_people", on = on(), result = result } --: is(call, Chat_list_people)
				return call
			end),
			follow_messages = call_observer.observe_subscription(own_follow_messages, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "chat.Chat.follow_messages", on = on(), heard = heard } --: is(call, Chat_follow_messages)
				return call
			end),
			list_messages = own_list_messages and call_observer.wrap_list_function(own_list_messages, kinds.Message(watcher), watcher.began, function(part, result)
				local call = { does = "chat.Chat.list_messages", on = on(), part = part, result = result } --: is(call, Chat_list_messages)
				return call
			end, 1) or nil,
			find_one = own_find_one and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Message(watcher)), watcher.began, function(result)
				local call = { does = "chat.Chat.find_one", on = on(), given = given_noted, result = result } --: is(call, Chat_find_one)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, chat.Chat)
		kept[1] = wrapped
		Chat_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Chat(value)
	--: is(value, chat.Chat)
	--: returns(String)
	return call_observer.format_record("Chat", call_observer.format_field("can_have_lines", call_observer.text_from_boolean(value.can_have_lines)))
end
function walks.Chat(value, visitor)
	--: is(value, chat.Chat)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Chat
	if take then take(value) end
end

function kinds.Several(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(chat.Several, Several))
	local function create_observed_value(value)
		--: is(value, chat.Several)
		--: returns(Several)
		local own = { sent = call_observer.create_list_wrapper(kinds.Message(watcher)).create_observed_value(value.sent), unclear = value.unclear, not_sent = value.not_sent, why = value.why } --: is(own, Several)
		return own
	end
	local function unwrap(value)
		--: is(value, chat.Several)
		--: returns(chat.Several)
		return { sent = call_observer.create_list_wrapper(kinds.Message(watcher)).unwrap(value.sent), unclear = value.unclear, not_sent = value.not_sent, why = value.why }
	end
	local function wrap(value)
		--: is(value, chat.Several)
		--: returns(chat.Several)
		return {
			sent = call_observer.create_list_wrapper(kinds.Message(watcher)).wrap(value.sent),
			unclear = value.unclear,
			not_sent = value.not_sent,
			why = value.why,
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Several(value)
	--: is(value, Several)
	--: returns(String)
	return call_observer.format_record("Several", call_observer.format_field("sent", call_observer.create_list_formatter(texts.Message)(value.sent)) .. call_observer.format_field("unclear", call_observer.create_optional_formatter(call_observer.quote_text)(value.unclear)) .. call_observer.format_field("not_sent", call_observer.create_list_formatter(call_observer.quote_text)(value.not_sent)) .. call_observer.format_field("why", call_observer.create_optional_formatter(call_observer.quote_text)(value.why)))
end
function walks.Several(value, visitor)
	--: is(value, Several)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Message)(value.sent, visitor)
end

function M.SentFile(value, watcher)
	--: is(value, chat.SentFile)
	--: is(watcher, Watcher)
	--: returns(chat.SentFile)
	return kinds.SentFile(watcher).wrap(value)
end

function M.Reaction(value, watcher)
	--: is(value, chat.Reaction)
	--: is(watcher, Watcher)
	--: returns(chat.Reaction)
	return kinds.Reaction(watcher).wrap(value)
end

function M.Message(value, watcher)
	--: is(value, chat.Message)
	--: is(watcher, Watcher)
	--: returns(chat.Message)
	return kinds.Message(watcher).wrap(value)
end

function M.Chat(value, watcher)
	--: is(value, chat.Chat)
	--: is(watcher, Watcher)
	--: returns(chat.Chat)
	return kinds.Chat(watcher).wrap(value)
end

function M.whole_Message(value)
	--: is(value, Message)
	--: returns(Optional(chat.Message))
	return Message_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "chat.SentFile.read" then
		walks.SentFile(call.on, visitor)
	elseif call.does == "chat.Reaction.take_back" then
		walks.Reaction(call.on, visitor)
	elseif call.does == "chat.Message.reply" then
		walks.Message(call.on, visitor)
		call_observer.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Message.edit" then
		walks.Message(call.on, visitor)
		call_observer.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Message.remove" then
		walks.Message(call.on, visitor)
	elseif call.does == "chat.Message.react" then
		walks.Message(call.on, visitor)
		call_observer.walk_result(walks.Reaction)(call.result, visitor)
	elseif call.does == "chat.Chat.send_text" then
		walks.Chat(call.on, visitor)
		call_observer.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Chat.send_file" then
		walks.Chat(call.on, visitor)
		call_observer.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Chat.list_people" then
		walks.Chat(call.on, visitor)
	elseif call.does == "chat.Chat.follow_messages" then
		walks.Chat(call.on, visitor)
		call_observer.walk_subscription_event(walks.Happening)(call.heard, visitor)
	elseif call.does == "chat.Chat.list_messages" then
		walks.Chat(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Message))(call.result, visitor)
	else
		walks.Chat(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Message))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "chat.SentFile.read" then
		return texts.SentFile(call.on) .. ": read()" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "chat.Reaction.take_back" then
		return texts.Reaction(call.on) .. ": take_back()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "chat.Message.reply" then
		return texts.Message(call.on) .. ": reply(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.Message)(call.result)
	elseif call.does == "chat.Message.edit" then
		return texts.Message(call.on) .. ": edit(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.Message)(call.result)
	elseif call.does == "chat.Message.remove" then
		return texts.Message(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "chat.Message.react" then
		return texts.Message(call.on) .. ": react(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Reaction)(call.result)
	elseif call.does == "chat.Chat.send_text" then
		return texts.Chat(call.on) .. ": send_text(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.Message)(call.result)
	elseif call.does == "chat.Chat.send_file" then
		return texts.Chat(call.on) .. ": send_file(" .. texts.NewFile(call.given) .. ")" .. call_observer.create_result_formatter(texts.Message)(call.result)
	elseif call.does == "chat.Chat.list_people" then
		return texts.Chat(call.on) .. ": list_people()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Person))(call.result)
	elseif call.does == "chat.Chat.follow_messages" then
		return texts.Chat(call.on) .. ": follow_messages()" .. call_observer.create_subscription_event_formatter(texts.Happening)(call.heard)
	elseif call.does == "chat.Chat.list_messages" then
		return texts.Chat(call.on) .. ": list_messages(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Message))(call.result)
	else
		return texts.Chat(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Message))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
