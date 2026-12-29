-- From lua/chats/chat.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local chat = require("chats.chat")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Chat.send_text", "Message.edit", "Message.reply", "Message.text", "NewFile.content", "NewFile.text", "Quoted.text", "SentFile.read")
--: Quoted = { sender_name = Optional(String), text = Optional(watching.Content) }
--: NewFile = { name = String, content_type = String, content = watching.Content, text = Optional(watching.Content) }
--: Message = { key = Optional(String), sender_name = String, text = watching.Content, said_at_unix_seconds = Number, is_mine = Boolean, answers = Optional(Quoted), file = Optional(chat.SentFile), is_same_as = Function({ chat.Message }, { Boolean }), reply = Optional(Function({ results.Content(String), results.Told(chat.Message) }, { results.Running })), edit = Optional(Function({ results.Content(String), results.Told(chat.Message) }, { results.Running })), remove = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), react = Optional(Function({ String, results.Told(chat.Reaction) }, { results.Running })) }
--: Said = { is = "said", message = Message }
--: Edited = { is = "edited", message = Message }
--: Removed = { is = "removed", message = Message }
--: Reacted = { is = "reacted", message = Message, reaction = chat.Reaction }
--: TakenBack = { is = "reaction taken back", message = Message, reaction = chat.Reaction }
--: Happening = OneOf(Said, Edited, Removed, Reacted, TakenBack)
--: Several = { sent = List(Message), unclear = Optional(String), not_sent = List(String), why = Optional(String) }
--: SentFile_read = { does = "chat.SentFile.read", on = chat.SentFile, result = Optional(results.Result(watching.Content)) }
--: Reaction_take_back = { does = "chat.Reaction.take_back", on = chat.Reaction, result = Optional(results.Result(results.Nothing)) }
--: Message_reply = { does = "chat.Message.reply", on = Message, given = watching.Content, result = Optional(results.Result(Message)) }
--: Message_edit = { does = "chat.Message.edit", on = Message, given = watching.Content, result = Optional(results.Result(Message)) }
--: Message_remove = { does = "chat.Message.remove", on = Message, result = Optional(results.Result(results.Nothing)) }
--: Message_react = { does = "chat.Message.react", on = Message, given = String, result = Optional(results.Result(chat.Reaction)) }
--: Chat_send_text = { does = "chat.Chat.send_text", on = chat.Chat, given = watching.Content, result = Optional(results.Result(Message)) }
--: Chat_send_file = { does = "chat.Chat.send_file", on = chat.Chat, given = NewFile, result = Optional(results.Result(Message)) }
--: Chat_list_people = { does = "chat.Chat.list_people", on = chat.Chat, result = Optional(results.Result(List(chat.Person))) }
--: Chat_follow_messages = { does = "chat.Chat.follow_messages", on = chat.Chat, heard = Optional(watching.Heard(Happening)) }
--: Chat_list_messages = { does = "chat.Chat.list_messages", on = chat.Chat, part = Number, result = Optional(results.Result(watching.SomeOf(Message))) }
--: Chat_find_one = { does = "chat.Chat.find_one", on = chat.Chat, given = String, result = Optional(results.Result(Optional(Message))) }
--: Call = OneOf(SentFile_read, Reaction_take_back, Message_reply, Message_edit, Message_remove, Message_react, Chat_send_text, Chat_send_file, Chat_list_people, Chat_follow_messages, Chat_list_messages, Chat_find_one)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { SentFile = Optional(Function({ chat.SentFile }, {})), Reaction = Optional(Function({ chat.Reaction }, {})), Message = Optional(Function({ Message }, {})), Chat = Optional(Function({ chat.Chat }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local SentFile_originals = weak_map() --: is(SentFile_originals, Map(chat.SentFile, chat.SentFile))
local Reaction_originals = weak_map() --: is(Reaction_originals, Map(chat.Reaction, chat.Reaction))
local Message_originals = weak_map() --: is(Message_originals, Map(chat.Message, chat.Message))
local Chat_originals = weak_map() --: is(Chat_originals, Map(chat.Chat, chat.Chat))
local Message_whole = weak_map() --: is(Message_whole, Map(Message, chat.Message))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Quoted(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Quoted)
		local own = { sender_name = value.sender_name, text = watching.optional(watching.content(keeps(watcher, "Quoted.text"))).note(value.text) } --: is(own, Quoted)
		return own
	end
	--: is_function(note, { chat.Quoted }, { Quoted })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Quoted, { Watcher }, { watching.Kind(chat.Quoted, Quoted) })
function texts.Quoted(value)
	--: is(value, Quoted)
	return watching.fields("Quoted", watching.field("sender_name", watching.optional_text(watching.quoted)(value.sender_name)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)))
end

function kinds.SentFile(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, chat.SentFile)
		return SentFile_originals[value] or value
	end
	--: is_function(unwrap, { chat.SentFile }, { chat.SentFile })
	local function wrap(value)
		--: is(value, chat.SentFile)
		local own_read = value.read
		local kept = {} --: is(kept, List(chat.SentFile))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			content_type = value.content_type,
			size_bytes = value.size_bytes,
			read = watching.called(own_read, watching.content(keeps(watcher, "SentFile.read")), watcher.began, function(result)
				local call = { does = "chat.SentFile.read", on = on(), result = result } --: is(call, SentFile_read)
				return call
			end),
		} --: is(wrapped, chat.SentFile)
		kept[1] = wrapped
		SentFile_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { chat.SentFile }, { chat.SentFile })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.SentFile, { Watcher }, { watching.Kind(chat.SentFile, chat.SentFile) })
function texts.SentFile(value)
	--: is(value, chat.SentFile)
	return watching.fields("SentFile", watching.field("name", watching.quoted(value.name)) .. watching.field("content_type", watching.quoted(value.content_type)) .. watching.field("size_bytes", watching.optional_text(watching.number_text)(value.size_bytes)))
end
function walks.SentFile(value, visitor)
	--: is(value, chat.SentFile)
	--: is(visitor, Visitor)
	local take = visitor.SentFile
	if take then take(value) end
end

function kinds.NewFile(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.NewFile)
		local own = { name = value.name, content_type = value.content_type, content = watching.content(keeps(watcher, "NewFile.content")).note(value.content), text = watching.optional(watching.content(keeps(watcher, "NewFile.text"))).note(value.text) } --: is(own, NewFile)
		return own
	end
	--: is_function(note, { chat.NewFile }, { NewFile })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewFile, { Watcher }, { watching.Kind(chat.NewFile, NewFile) })
function texts.NewFile(value)
	--: is(value, NewFile)
	return watching.fields("NewFile", watching.field("name", watching.quoted(value.name)) .. watching.field("content_type", watching.quoted(value.content_type)) .. watching.field("content", watching.content_text(value.content)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)))
end

function kinds.Reaction(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, chat.Reaction)
		return Reaction_originals[value] or value
	end
	--: is_function(unwrap, { chat.Reaction }, { chat.Reaction })
	local function wrap(value)
		--: is(value, chat.Reaction)
		local own_take_back = value.take_back
		local kept = {} --: is(kept, List(chat.Reaction))
		local function on() return kept[1] or value end
		local wrapped = {
			text = value.text,
			by_name = value.by_name,
			is_mine = value.is_mine,
			take_back = own_take_back and watching.called(own_take_back, watching.nothing, watcher.began, function(result)
				local call = { does = "chat.Reaction.take_back", on = on(), result = result } --: is(call, Reaction_take_back)
				return call
			end) or nil,
		} --: is(wrapped, chat.Reaction)
		kept[1] = wrapped
		Reaction_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { chat.Reaction }, { chat.Reaction })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Reaction, { Watcher }, { watching.Kind(chat.Reaction, chat.Reaction) })
function texts.Reaction(value)
	--: is(value, chat.Reaction)
	return watching.fields("Reaction", watching.field("text", watching.quoted(value.text)) .. watching.field("by_name", watching.quoted(value.by_name)) .. watching.field("is_mine", watching.boolean_text(value.is_mine)))
end
function walks.Reaction(value, visitor)
	--: is(value, chat.Reaction)
	--: is(visitor, Visitor)
	local take = visitor.Reaction
	if take then take(value) end
end

function kinds.Message(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Message)
		local own = { key = value.key, sender_name = value.sender_name, text = watching.content(keeps(watcher, "Message.text")).note(value.text), said_at_unix_seconds = value.said_at_unix_seconds, is_mine = value.is_mine, answers = watching.optional(kinds.Quoted(watcher)).note(value.answers), file = value.file, is_same_as = value.is_same_as, reply = value.reply, edit = value.edit, remove = value.remove, react = value.react } --: is(own, Message)
		if keeps(watcher, "Message.text") and keeps(watcher, "Quoted.text") then Message_whole[own] = value end
		return own
	end
	--: is_function(note, { chat.Message }, { Message })
	local function unwrap(value)
		--: is(value, chat.Message)
		return Message_originals[value] or value
	end
	--: is_function(unwrap, { chat.Message }, { chat.Message })
	local function wrap(value)
		--: is(value, chat.Message)
		local own_reply = value.reply
		local own_edit = value.edit
		local own_remove = value.remove
		local own_react = value.react
		local kept = {} --: is(kept, List(chat.Message))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			key = value.key,
			sender_name = value.sender_name,
			text = value.text,
			said_at_unix_seconds = value.said_at_unix_seconds,
			is_mine = value.is_mine,
			answers = value.answers,
			file = watching.optional(kinds.SentFile(watcher)).wrap(value.file),
			is_same_as = watching.compared(value.is_same_as, kinds.Message(watcher)),
			reply = own_reply and function(given, told)
			local given_noted = watching.content(keeps(watcher, "Message.reply")).note(given)
			return watching.called(function(own_told) return own_reply(watching.content(keeps(watcher, "Message.reply")).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Message.reply", on = on(), given = given_noted, result = result } --: is(call, Message_reply)
				return call
			end)(told)
		end or nil,
			edit = own_edit and function(given, told)
			local given_noted = watching.content(keeps(watcher, "Message.edit")).note(given)
			return watching.called(function(own_told) return own_edit(watching.content(keeps(watcher, "Message.edit")).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Message.edit", on = on(), given = given_noted, result = result } --: is(call, Message_edit)
				return call
			end)(told)
		end or nil,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "chat.Message.remove", on = on(), result = result } --: is(call, Message_remove)
				return call
			end) or nil,
			react = own_react and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_react(watching.text.unwrap(given), own_told) end, kinds.Reaction(watcher), watcher.began, function(result)
				local call = { does = "chat.Message.react", on = on(), given = given_noted, result = result } --: is(call, Message_react)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, chat.Message)
		kept[1] = wrapped
		Message_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { chat.Message }, { chat.Message })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Message, { Watcher }, { watching.Kind(chat.Message, Message) })
function texts.Message(value)
	--: is(value, Message)
	return watching.fields("Message", watching.field("key", watching.optional_text(watching.quoted)(value.key)) .. watching.field("sender_name", watching.quoted(value.sender_name)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("said_at_unix_seconds", watching.number_text(value.said_at_unix_seconds)) .. watching.field("is_mine", watching.boolean_text(value.is_mine)) .. watching.field("answers", watching.optional_text(texts.Quoted)(value.answers)) .. watching.field("file", watching.optional_text(texts.SentFile)(value.file)))
end
function walks.Message(value, visitor)
	--: is(value, Message)
	--: is(visitor, Visitor)
	local take = visitor.Message
	if take then take(value) end
	watching.walk_optional(walks.SentFile)(value.file, visitor)
end

function kinds.Said(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Said)
		local own = { is = "said", message = kinds.Message(watcher).note(value.message) } --: is(own, Said)
		return own
	end
	--: is_function(note, { chat.Said }, { Said })
	local function unwrap(value)
		--: is(value, chat.Said)
		return { is = "said", message = kinds.Message(watcher).unwrap(value.message) }
	end
	--: is_function(unwrap, { chat.Said }, { chat.Said })
	local function wrap(value)
		--: is(value, chat.Said)
		return {
			is = "said",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end
	--: is_function(wrap, { chat.Said }, { chat.Said })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Said, { Watcher }, { watching.Kind(chat.Said, Said) })
function texts.Said(value)
	--: is(value, Said)
	return watching.fields("Said", watching.field("message", texts.Message(value.message)))
end
function walks.Said(value, visitor)
	--: is(value, Said)
	--: is(visitor, Visitor)
	walks.Message(value.message, visitor)
end

function kinds.Edited(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Edited)
		local own = { is = "edited", message = kinds.Message(watcher).note(value.message) } --: is(own, Edited)
		return own
	end
	--: is_function(note, { chat.Edited }, { Edited })
	local function unwrap(value)
		--: is(value, chat.Edited)
		return { is = "edited", message = kinds.Message(watcher).unwrap(value.message) }
	end
	--: is_function(unwrap, { chat.Edited }, { chat.Edited })
	local function wrap(value)
		--: is(value, chat.Edited)
		return {
			is = "edited",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end
	--: is_function(wrap, { chat.Edited }, { chat.Edited })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Edited, { Watcher }, { watching.Kind(chat.Edited, Edited) })
function texts.Edited(value)
	--: is(value, Edited)
	return watching.fields("Edited", watching.field("message", texts.Message(value.message)))
end
function walks.Edited(value, visitor)
	--: is(value, Edited)
	--: is(visitor, Visitor)
	walks.Message(value.message, visitor)
end

function kinds.Removed(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Removed)
		local own = { is = "removed", message = kinds.Message(watcher).note(value.message) } --: is(own, Removed)
		return own
	end
	--: is_function(note, { chat.Removed }, { Removed })
	local function unwrap(value)
		--: is(value, chat.Removed)
		return { is = "removed", message = kinds.Message(watcher).unwrap(value.message) }
	end
	--: is_function(unwrap, { chat.Removed }, { chat.Removed })
	local function wrap(value)
		--: is(value, chat.Removed)
		return {
			is = "removed",
			message = kinds.Message(watcher).wrap(value.message),
		}
	end
	--: is_function(wrap, { chat.Removed }, { chat.Removed })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Removed, { Watcher }, { watching.Kind(chat.Removed, Removed) })
function texts.Removed(value)
	--: is(value, Removed)
	return watching.fields("Removed", watching.field("message", texts.Message(value.message)))
end
function walks.Removed(value, visitor)
	--: is(value, Removed)
	--: is(visitor, Visitor)
	walks.Message(value.message, visitor)
end

function kinds.Reacted(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Reacted)
		local own = { is = "reacted", message = kinds.Message(watcher).note(value.message), reaction = value.reaction } --: is(own, Reacted)
		return own
	end
	--: is_function(note, { chat.Reacted }, { Reacted })
	local function unwrap(value)
		--: is(value, chat.Reacted)
		return { is = "reacted", message = kinds.Message(watcher).unwrap(value.message), reaction = kinds.Reaction(watcher).unwrap(value.reaction) }
	end
	--: is_function(unwrap, { chat.Reacted }, { chat.Reacted })
	local function wrap(value)
		--: is(value, chat.Reacted)
		return {
			is = "reacted",
			message = kinds.Message(watcher).wrap(value.message),
			reaction = kinds.Reaction(watcher).wrap(value.reaction),
		}
	end
	--: is_function(wrap, { chat.Reacted }, { chat.Reacted })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Reacted, { Watcher }, { watching.Kind(chat.Reacted, Reacted) })
function texts.Reacted(value)
	--: is(value, Reacted)
	return watching.fields("Reacted", watching.field("message", texts.Message(value.message)) .. watching.field("reaction", texts.Reaction(value.reaction)))
end
function walks.Reacted(value, visitor)
	--: is(value, Reacted)
	--: is(visitor, Visitor)
	walks.Message(value.message, visitor)
	walks.Reaction(value.reaction, visitor)
end

function kinds.TakenBack(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.TakenBack)
		local own = { is = "reaction taken back", message = kinds.Message(watcher).note(value.message), reaction = value.reaction } --: is(own, TakenBack)
		return own
	end
	--: is_function(note, { chat.TakenBack }, { TakenBack })
	local function unwrap(value)
		--: is(value, chat.TakenBack)
		return { is = "reaction taken back", message = kinds.Message(watcher).unwrap(value.message), reaction = kinds.Reaction(watcher).unwrap(value.reaction) }
	end
	--: is_function(unwrap, { chat.TakenBack }, { chat.TakenBack })
	local function wrap(value)
		--: is(value, chat.TakenBack)
		return {
			is = "reaction taken back",
			message = kinds.Message(watcher).wrap(value.message),
			reaction = kinds.Reaction(watcher).wrap(value.reaction),
		}
	end
	--: is_function(wrap, { chat.TakenBack }, { chat.TakenBack })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.TakenBack, { Watcher }, { watching.Kind(chat.TakenBack, TakenBack) })
function texts.TakenBack(value)
	--: is(value, TakenBack)
	return watching.fields("TakenBack", watching.field("message", texts.Message(value.message)) .. watching.field("reaction", texts.Reaction(value.reaction)))
end
function walks.TakenBack(value, visitor)
	--: is(value, TakenBack)
	--: is(visitor, Visitor)
	walks.Message(value.message, visitor)
	walks.Reaction(value.reaction, visitor)
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Happening)
		if value.is == "said" then return kinds.Said(watcher).note(value)
		elseif value.is == "edited" then return kinds.Edited(watcher).note(value)
		elseif value.is == "removed" then return kinds.Removed(watcher).note(value)
		elseif value.is == "reacted" then return kinds.Reacted(watcher).note(value)
		else return kinds.TakenBack(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, chat.Happening)
		if value.is == "said" then return kinds.Said(watcher).unwrap(value)
		elseif value.is == "edited" then return kinds.Edited(watcher).unwrap(value)
		elseif value.is == "removed" then return kinds.Removed(watcher).unwrap(value)
		elseif value.is == "reacted" then return kinds.Reacted(watcher).unwrap(value)
		else return kinds.TakenBack(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, chat.Happening)
		if value.is == "said" then return kinds.Said(watcher).wrap(value)
		elseif value.is == "edited" then return kinds.Edited(watcher).wrap(value)
		elseif value.is == "removed" then return kinds.Removed(watcher).wrap(value)
		elseif value.is == "reacted" then return kinds.Reacted(watcher).wrap(value)
		else return kinds.TakenBack(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(chat.Happening, Happening) })
function texts.Happening(value)
	--: is(value, Happening)
		if value.is == "said" then return texts.Said(value)
		elseif value.is == "edited" then return texts.Edited(value)
		elseif value.is == "removed" then return texts.Removed(value)
		elseif value.is == "reacted" then return texts.Reacted(value)
		else return texts.TakenBack(value) end
end
function walks.Happening(value, visitor)
	--: is(value, Happening)
	--: is(visitor, Visitor)
		if value.is == "said" then walks.Said(value, visitor)
		elseif value.is == "edited" then walks.Edited(value, visitor)
		elseif value.is == "removed" then walks.Removed(value, visitor)
		elseif value.is == "reacted" then walks.Reacted(value, visitor)
		else walks.TakenBack(value, visitor) end
end

function kinds.Person(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Person, { Watcher }, { watching.Kind(chat.Person, chat.Person) })
function texts.Person(value)
	--: is(value, chat.Person)
	return watching.fields("Person", watching.field("name", watching.quoted(value.name)) .. watching.field("shown_name", watching.optional_text(watching.quoted)(value.shown_name)) .. watching.field("is_me", watching.boolean_text(value.is_me)))
end

function kinds.Chat(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, chat.Chat)
		return Chat_originals[value] or value
	end
	--: is_function(unwrap, { chat.Chat }, { chat.Chat })
	local function wrap(value)
		--: is(value, chat.Chat)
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
			local given_noted = watching.content(keeps(watcher, "Chat.send_text")).note(given)
			return watching.called(function(own_told) return own_send_text(watching.content(keeps(watcher, "Chat.send_text")).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Chat.send_text", on = on(), given = given_noted, result = result } --: is(call, Chat_send_text)
				return call
			end)(told)
		end,
			send_file = own_send_file and function(given, told)
			local given_noted = kinds.NewFile(watcher).note(given)
			return watching.called(function(own_told) return own_send_file(kinds.NewFile(watcher).unwrap(given), own_told) end, kinds.Message(watcher), watcher.began, function(result)
				local call = { does = "chat.Chat.send_file", on = on(), given = given_noted, result = result } --: is(call, Chat_send_file)
				return call
			end)(told)
		end or nil,
			list_people = watching.called(own_list_people, watching.list(kinds.Person(watcher)), watcher.began, function(result)
				local call = { does = "chat.Chat.list_people", on = on(), result = result } --: is(call, Chat_list_people)
				return call
			end),
			follow_messages = watching.followed(own_follow_messages, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "chat.Chat.follow_messages", on = on(), heard = heard } --: is(call, Chat_follow_messages)
				return call
			end),
			list_messages = own_list_messages and watching.listed(own_list_messages, kinds.Message(watcher), watcher.began, function(part, result)
				local call = { does = "chat.Chat.list_messages", on = on(), part = part, result = result } --: is(call, Chat_list_messages)
				return call
			end, 1) or nil,
			find_one = own_find_one and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Message(watcher)), watcher.began, function(result)
				local call = { does = "chat.Chat.find_one", on = on(), given = given_noted, result = result } --: is(call, Chat_find_one)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, chat.Chat)
		kept[1] = wrapped
		Chat_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { chat.Chat }, { chat.Chat })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Chat, { Watcher }, { watching.Kind(chat.Chat, chat.Chat) })
function texts.Chat(value)
	--: is(value, chat.Chat)
	return watching.fields("Chat", watching.field("can_have_lines", watching.boolean_text(value.can_have_lines)))
end
function walks.Chat(value, visitor)
	--: is(value, chat.Chat)
	--: is(visitor, Visitor)
	local take = visitor.Chat
	if take then take(value) end
end

function kinds.Several(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, chat.Several)
		local own = { sent = watching.list(kinds.Message(watcher)).note(value.sent), unclear = value.unclear, not_sent = value.not_sent, why = value.why } --: is(own, Several)
		return own
	end
	--: is_function(note, { chat.Several }, { Several })
	local function unwrap(value)
		--: is(value, chat.Several)
		return { sent = watching.list(kinds.Message(watcher)).unwrap(value.sent), unclear = value.unclear, not_sent = value.not_sent, why = value.why }
	end
	--: is_function(unwrap, { chat.Several }, { chat.Several })
	local function wrap(value)
		--: is(value, chat.Several)
		return {
			sent = watching.list(kinds.Message(watcher)).wrap(value.sent),
			unclear = value.unclear,
			not_sent = value.not_sent,
			why = value.why,
		}
	end
	--: is_function(wrap, { chat.Several }, { chat.Several })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Several, { Watcher }, { watching.Kind(chat.Several, Several) })
function texts.Several(value)
	--: is(value, Several)
	return watching.fields("Several", watching.field("sent", watching.list_text(texts.Message)(value.sent)) .. watching.field("unclear", watching.optional_text(watching.quoted)(value.unclear)) .. watching.field("not_sent", watching.list_text(watching.quoted)(value.not_sent)) .. watching.field("why", watching.optional_text(watching.quoted)(value.why)))
end
function walks.Several(value, visitor)
	--: is(value, Several)
	--: is(visitor, Visitor)
	watching.walk_list(walks.Message)(value.sent, visitor)
end

function M.SentFile(value, watcher)
	--: is(value, chat.SentFile)
	--: is(watcher, Watcher)
	return kinds.SentFile(watcher).wrap(value)
end
--: is_function(M.SentFile, { chat.SentFile, Watcher }, { chat.SentFile })

function M.Reaction(value, watcher)
	--: is(value, chat.Reaction)
	--: is(watcher, Watcher)
	return kinds.Reaction(watcher).wrap(value)
end
--: is_function(M.Reaction, { chat.Reaction, Watcher }, { chat.Reaction })

function M.Message(value, watcher)
	--: is(value, chat.Message)
	--: is(watcher, Watcher)
	return kinds.Message(watcher).wrap(value)
end
--: is_function(M.Message, { chat.Message, Watcher }, { chat.Message })

function M.Chat(value, watcher)
	--: is(value, chat.Chat)
	--: is(watcher, Watcher)
	return kinds.Chat(watcher).wrap(value)
end
--: is_function(M.Chat, { chat.Chat, Watcher }, { chat.Chat })

function M.whole_Message(value)
	--: is(value, Message)
	return Message_whole[value]
end
--: is_function(M.whole_Message, { Message }, { Optional(chat.Message) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "chat.SentFile.read" then
		walks.SentFile(call.on, visitor)
	elseif call.does == "chat.Reaction.take_back" then
		walks.Reaction(call.on, visitor)
	elseif call.does == "chat.Message.reply" then
		walks.Message(call.on, visitor)
		watching.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Message.edit" then
		walks.Message(call.on, visitor)
		watching.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Message.remove" then
		walks.Message(call.on, visitor)
	elseif call.does == "chat.Message.react" then
		walks.Message(call.on, visitor)
		watching.walk_result(walks.Reaction)(call.result, visitor)
	elseif call.does == "chat.Chat.send_text" then
		walks.Chat(call.on, visitor)
		watching.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Chat.send_file" then
		walks.Chat(call.on, visitor)
		watching.walk_result(walks.Message)(call.result, visitor)
	elseif call.does == "chat.Chat.list_people" then
		walks.Chat(call.on, visitor)
	elseif call.does == "chat.Chat.follow_messages" then
		walks.Chat(call.on, visitor)
		watching.walk_heard(walks.Happening)(call.heard, visitor)
	elseif call.does == "chat.Chat.list_messages" then
		walks.Chat(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Message))(call.result, visitor)
	else
		walks.Chat(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Message))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "chat.SentFile.read" then
		return texts.SentFile(call.on) .. ": read()" .. watching.result_text(watching.content_text)(call.result)
	elseif call.does == "chat.Reaction.take_back" then
		return texts.Reaction(call.on) .. ": take_back()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "chat.Message.reply" then
		return texts.Message(call.on) .. ": reply(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Message)(call.result)
	elseif call.does == "chat.Message.edit" then
		return texts.Message(call.on) .. ": edit(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Message)(call.result)
	elseif call.does == "chat.Message.remove" then
		return texts.Message(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "chat.Message.react" then
		return texts.Message(call.on) .. ": react(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Reaction)(call.result)
	elseif call.does == "chat.Chat.send_text" then
		return texts.Chat(call.on) .. ": send_text(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.Message)(call.result)
	elseif call.does == "chat.Chat.send_file" then
		return texts.Chat(call.on) .. ": send_file(" .. texts.NewFile(call.given) .. ")" .. watching.result_text(texts.Message)(call.result)
	elseif call.does == "chat.Chat.list_people" then
		return texts.Chat(call.on) .. ": list_people()" .. watching.result_text(watching.list_text(texts.Person))(call.result)
	elseif call.does == "chat.Chat.follow_messages" then
		return texts.Chat(call.on) .. ": follow_messages()" .. watching.heard_text(texts.Happening)(call.heard)
	elseif call.does == "chat.Chat.list_messages" then
		return texts.Chat(call.on) .. ": list_messages(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Message))(call.result)
	else
		return texts.Chat(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Message))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
