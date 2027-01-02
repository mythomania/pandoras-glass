-- A place where people talk to each other, such as a channel or a room.
--
--   Chat:
--     can_have_lines: whether a text can have several lines. Which others are possible, only trying shows
--     send_text(text, told): the Message, once the others can see it. It's one Message, or fails where it can't be one
--     send_file(file, told): likewise. text: what is said about it, or nil
--     list_people(told): who is there, also those who don't look right now, where they still belong to it
--     follow_messages(follower) -> a Running: hears what happens from now on, one's own doing, too, wherever that was done
--     list_messages(told): the newest first, as they are now. nil where nobody keeps them; chats.message_log makes a Chat that does
--     find_one(key, told): the Message with this key, as it is now, or nil if it was removed. nil where list_messages is
--   Happening.discriminator:
--     "said": message
--     "edited": message, as it is now
--     "removed": message, as it was, if somebody has heard it: otherwise its text is ""
--     "reacted" and "reaction taken back": message, reaction. The second only of what was heard of this Chat before
--   Message: sender_name: as they are known there, and nobody else. said_at_unix_seconds: by the clock of whoever took it, or of this computer where
--     nobody says it
--     is_mine: whether whoever has the Chat said it
--     answers: what it replies to, or nil if it's no reply. What nobody can tell of that any more is nil
--     file: with it; the text is what is said about it. size_bytes: nil if nobody said it
--     key: which one of its Chat it is, also after a new start and once it was edited. nil where nobody says that, as in IRC
--     is_same_as(other): whether it's the same one, perhaps before or after it was edited
--     reply(text, told): the new Message. edit(text, told): this one with another text. remove(told): for everybody. react(reaction, told): with an
--       emoji, or a short text. edit and remove are nil where that isn't allowed, as with most messages of others
--   Reaction: text: the emoji. take_back: nil if it's somebody else's, or can't be
--   Person: name: what sender_name has. shown_name: what they'd like to be called, or nil
--
--   chat.send_in_several(chat, text, told): each line that isn't empty as a Message of its own: { sent, unclear, not_sent, why }. It stops at the first that
--     can't be sent. If some were sent before, that's still "done": not_sent has it and all that follow, or `unclear` has it, if nobody knows whether the
--     others see it. For where can_have_lines is false
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Quoted = { sender_name = Optional(String), text = Optional(results.Content(String)) }
local SentFile = {} --: is_interface(SentFile)
SentFile.name = {} --: is_interface_field(SentFile.name, String)
SentFile.content_type = {} --: is_interface_field(SentFile.content_type, String)
SentFile.size_bytes = {} --: is_interface_field(SentFile.size_bytes, Optional(Number))
function SentFile.read(on_sent_file_read_result)
	--: is(on_sent_file_read_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
--: NewFile = { name = String, content_type = String, content = results.Content(String), text = Optional(results.Content(String)) }
local Reaction = {} --: is_interface(Reaction)
Reaction.text = {} --: is_interface_field(Reaction.text, String)
Reaction.by_name = {} --: is_interface_field(Reaction.by_name, String)
Reaction.is_mine = {} --: is_interface_field(Reaction.is_mine, Boolean)
Reaction.take_back = {} --: is_interface_field(Reaction.take_back, Optional(Function({ results.ResultCallback(results.NoValue) }, { Running })))
local Message = {} --: is_interface(Message)
Message.key = {} --: is_interface_field(Message.key, Optional(results.Key(String)))
Message.sender_name = {} --: is_interface_field(Message.sender_name, String)
Message.text = {} --: is_interface_field(Message.text, results.Content(String))
Message.said_at_unix_seconds = {} --: is_interface_field(Message.said_at_unix_seconds, Number)
Message.is_mine = {} --: is_interface_field(Message.is_mine, Boolean)
Message.answers = {} --: is_interface_field(Message.answers, Optional(Quoted))
Message.file = {} --: is_interface_field(Message.file, Optional(SentFile))
function Message.is_same_as(other_chat_message)
	--: is(other_chat_message, Message)
	--: returns(Boolean)
end
Message.reply = {} --: is_interface_field(Message.reply, Optional(Function({ results.Content(String), results.ResultCallback(Message) }, { Running })))
Message.edit = {} --: is_interface_field(Message.edit, Optional(Function({ results.Content(String), results.ResultCallback(Message) }, { Running })))
Message.remove = {} --: is_interface_field(Message.remove, Optional(Function({ results.ResultCallback(results.NoValue) }, { Running })))
Message.react = {} --: is_interface_field(Message.react, Optional(Function({ String, results.ResultCallback(Reaction) }, { Running })))
--: Said = { discriminator = "said", message = Message }
--: Edited = { discriminator = "edited", message = Message }
--: Removed = { discriminator = "removed", message = Message }
--: Reacted = { discriminator = "reacted", message = Message, reaction = Reaction }
--: TakenBack = { discriminator = "reaction taken back", message = Message, reaction = Reaction }
--: Happening = OneOf(Said, Edited, Removed, Reacted, TakenBack)
--: Person = { name = String, shown_name = Optional(String), is_me = Boolean }
local Chat = {} --: is_interface(Chat)
Chat.can_have_lines = {} --: is_interface_field(Chat.can_have_lines, Boolean)
function Chat.send_text(sent_message_text, on_chat_send_text_result)
	--: is(sent_message_text, results.Content(String))
	--: is(on_chat_send_text_result, results.ResultCallback(Message))
	--: returns(Running)
end
Chat.send_file = {} --: is_interface_field(Chat.send_file, Optional(Function({ NewFile, results.ResultCallback(Message) }, { Running })))
function Chat.list_people(on_chat_list_people_result)
	--: is(on_chat_list_people_result, results.ResultCallback(List(Person)))
	--: returns(Running)
end
function Chat.follow_messages(chat_follow_messages_event_listener)
	--: is(chat_follow_messages_event_listener, results.EventListener(Happening))
	--: returns(Running)
end
Chat.list_messages = {} --: is_interface_field(Chat.list_messages, Optional(Function({ results.ResultCallback(results.ListPage(Message)) }, { Running })))
Chat.find_one = {} --: is_interface_field(Chat.find_one, Optional(Function({ results.Key(String), results.ResultCallback(Optional(Message)) }, { Running })))

--: Several = { sent = List(Message), unclear = Optional(String), not_sent = List(String), why = Optional(String) }

function M.send_in_several(chat, text, told)
	--: is(chat, Chat)
	--: is(text, String)
	--: is(told, results.ResultCallback(Several))
	--: returns(Running)
	local steps, left, sent = results.create_operation_sequence(), {}, {}
	--: is(left, List(String)); is(sent, List(Message))
	for line in text:gmatch("[^\r\n]+") do if line:find("%S") then left[#left + 1] = line end end
	local function tell(unclear, why)
		--: is(unclear, Optional(String))
		--: is(why, Optional(String))
		--: returns()
		local several = { sent = sent, unclear = unclear, not_sent = left, why = why } --: is(several, Several)
		told(results.success(several))
	end
	local function send_next()
		--: returns()
		local line = left[1]
		if not line then return tell(nil, nil) end
		steps.set_current_operation(chat.send_text(line, function(result)
			if result.discriminator == "done" then
				sent[#sent + 1] = result.value
				table.remove(left, 1)
				return send_next()
			end
			if #sent == 0 then return told(result) end
			if result.discriminator ~= "unclear" then return tell(nil, results.error_message_from_result(result)) end
			table.remove(left, 1)
			tell(line, result.error_message)
		end))
	end
	if #left == 0 then left[1] = text end
	send_next()
	return steps.operation
end

M.SentFile, M.Reaction, M.Message, M.Chat = SentFile, Reaction, Message, Chat
M.chat_interface_function_effects = {
	[SentFile.read] = { changes_nothing_observable = true },
	[Reaction.take_back] = { is_safe_to_repeat = true },
	[Message.edit] = { is_safe_to_repeat = true },
	[Message.remove] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[Chat.list_people] = { changes_nothing_observable = true },
	[Chat.follow_messages] = { changes_nothing_observable = true },
	[Chat.list_messages] = { changes_nothing_observable = true },
	[Chat.find_one] = { changes_nothing_observable = true },
}
--: is(M.chat_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
