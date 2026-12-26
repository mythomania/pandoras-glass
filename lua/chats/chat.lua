-- A place where people talk to each other, such as a channel or a room. That is two interfaces: not every one keeps what was said.
--
--   Chat:
--     send_text(text, told): the Message, once the others can see it. It's one Message, or fails where it can't be one
--     follow_messages(follower) -> a Running: hears each Message from now on, one's own, too, wherever it was sent from
--   PastMessages:
--     list_messages(told): the newest first
--   Message: sender_name: as the others know them there. is_mine: whether whoever has the Chat said it
--     said_at_unix_seconds: by the clock of whoever took it, or of this computer where nobody says it
local results = require("results")

local M = {}

--: local Running = results.Running
--: Message = { sender_name = String, text = String, said_at_unix_seconds = Number, is_mine = Boolean }
--: Chat = { send_text = Function({ String, results.Told(Message) }, { Running }), follow_messages = Function({ results.Follower(Message) }, { Running }) }
--: PastMessages = { list_messages = Function({ results.Told(results.Part(Message)) }, { Running }) }

return M
