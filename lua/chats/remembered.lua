-- What was said in a chat that doesn't keep it, as far as somebody was listening.
--
--   remembered(tools, chat, most) -> a chat.PastMessages, and a Running that stops listening. It has the newest `most` messages since
--     then, but not what nobody could hear during an interruption
local chats = require("chats.chat")
local results = require("results")

--: local Message = chats.Message

-- How many are told at a time.
local PART = 50

return function(tools, chat, most)
	--: is(tools, results.Tools)
	--: is(chat, chats.Chat)
	--: is(most, Number)
	local all, first = {}, 1
	--: is(all, Map(Number, Message))
	local last = 0
	local running = chat.follow_messages({ started = function() end, interrupted = function() end, heard = function(message)
		last = last + 1
		all[last] = message
		if last - first >= most then
			all[first] = nil
			first = first + 1
		end
	end })
	local function list(from, told)
		--: is(from, Number)
		--: is(told, results.Told(results.Part(Message)))
		local items = {}
		--: is(items, List(Message))
		for i = from, math.max(from - PART + 1, first), -1 do items[#items + 1] = all[i] end
		local after = from - PART
		return results.later(tools, told, results.part(items, after >= first and function(more) return list(after, more) end or nil))
	end
	--: is_function(list, { Number, results.Told(results.Part(Message)) }, { results.Running })
	local past = { list_messages = function(told) return list(last, told) end }
	--: is(past, chats.PastMessages)
	return past, running
end
