-- What was said in a chat that doesn't keep it, as far as somebody was listening.
--
--   remembered(tools, chat, most) -> a chat.Chat that is the same, but for list_messages, and a Running that stops listening. It has the newest `most`
--     messages since then, as they were edited since, but not what nobody could hear during an interruption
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
	-- The number of the message in `all`, or nil if it isn't known any more.
	local function find(message)
		--: is(message, Message)
		for i = last, first, -1 do
			local one = all[i]
			if one and one.is_same_as(message) then return i end
		end
		return nil
	end
	local running = chat.follow_messages({ started = function() end, interrupted = function() end, heard = function(happening)
		if happening.is == "said" then
			last = last + 1
			all[last] = happening.message
			if last - first >= most then
				all[first] = nil
				first = first + 1
			end
		elseif happening.is == "edited" then
			local at = find(happening.message)
			if at then all[at] = happening.message end
		elseif happening.is == "removed" then
			local at = find(happening.message)
			if at then all[at] = nil end
		elseif happening.is == "reacted" then return
		else return end
	end })
	local function list(from, told)
		--: is(from, Number)
		--: is(told, results.Told(results.Part(Message)))
		local items, at = {}, from
		--: is(items, List(Message))
		-- There are gaps where one was removed.
		while at >= first and #items < PART do
			items[#items + 1] = all[at]
			at = at - 1
		end
		return results.later(tools, told, results.part(items, at >= first and function(more) return list(at, more) end or nil))
	end
	--: is_function(list, { Number, results.Told(results.Part(Message)) }, { results.Running })
	local own = { can_have_lines = chat.can_have_lines, send_text = chat.send_text, send_file = chat.send_file, list_people = chat.list_people, follow_messages = chat.follow_messages,
		list_messages = function(told) return list(last, told) end }
	--: is(own, chats.Chat)
	return own, running
end
