-- A channel of an IRC server (net.irc).
--
--   irc_chat({ tools, connection, nick, channel }) -> a chat.Chat. nick: what the connection was made with. channel: such as "#place"
--
-- It joins the channel once something is asked of it, and stays. A message is a line, and short: 512 bytes with all that the server puts around
-- it, which cuts off the rest without a word. So one that is longer, or has several lines, fails. Replies, reactions, editing and removing need message tags,
-- and several lines a batch of them (IRCv3), which net.irc doesn't speak. Files aren't sent over the server at all.
local chats = require("chats.chat")
local irc = require("services.irc")
local outcomes = require("services.results_from_responses")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }) }
--: extends(Tools, results.EventLoop)
--: Options = { tools = Tools, connection = services.Connection, nick = String, channel = String }
--: local Message = chats.Message


-- RFC 2812, section 2.3; "\r\n" is part of it. Until the server has said how it calls this user, the longest user and host that are usual.
local LONGEST, USER_AND_HOST = 512, 10 + 63
-- When to try again to join, if it was refused.
local AGAIN_MS = 60000

return function(options)
	--: is(options, Options)
	local tools, connection, channel = options.tools, options.connection, options.channel
	local nick, prefix = options.nick, options.nick .. "!" .. ("x"):rep(USER_AND_HOST) .. "@"
	local is_in, is_followed = false, false
	local followers = {}
	-- has_missed: whether it heard before the channel was left
	--: Hearer = { follower = results.EventListener(chats.Happening), has_missed = Boolean, has_begun = Boolean }
	--: is(followers, Set(Hearer))
	local function each(tell)
		--: is(tell, Function({ Hearer }, {}))
		--: returns()
		local all = {}
		--: is(all, List(Hearer))
		for one in pairs(followers) do all[#all + 1] = one end
		for _, one in ipairs(all) do if followers[one] then tell(one) end end
	end
	-- Nothing but the message itself says which one it is.
	local function say(sender, text)
		--: is(sender, String)
		--: is(text, String)
		--: returns(Message)
		local own = nil
		--: is(own, Optional(Message))
		local message = { key = nil, sender_name = sender, text = text, said_at_unix_seconds = tools.now_unix_seconds(), is_mine = sender == nick, answers = nil, file = nil,
			is_same_as = function(other) return other == own end }
		--: is(message, Message)
		own = message
		each(function(one) one.follower.on_event({ discriminator = "said", message = message }) end)
		return message
	end
	local function away(why)
		--: is(why, String)
		--: returns()
		is_in = false
		each(function(one)
			one.has_missed = one.has_begun
			one.follower.on_interrupted(why)
		end)
	end
	local function begin(one)
		--: is(one, Hearer)
		--: returns()
		local has_missed = one.has_missed
		one.has_begun, one.has_missed = true, false
		one.follower.on_started({ can_have_missed_events = has_missed })
	end
	local join
	local function heard(happening)
		--: is(happening, services.ServiceEvent)
		--: returns()
		if happening.discriminator == "disconnected" then return away(happening.error_message) end
		if happening.discriminator == "connected" then
			is_in, nick = false, options.nick
			if next(followers) then join(results.create_operation_sequence(), function() end, function() end) end
			return
		end
		local fields = schema.fields_from_json(happening.value)
		local from, given = schema.text_from_json(fields and fields.from) or "", schema.items_from_json(fields and fields.parameters) or {}
		local who, first = from:match("^[^!]*") or "", schema.text_from_json(given[1]) or ""
		if happening.event_name == "PRIVMSG" and first:lower() == channel:lower() then
			local text = schema.text_from_json(given[2]) or ""
			-- What "/me waves" sends; the others of this kind aren't for people (CTCP).
			local acted = text:match("^\1ACTION (.-)\1?$")
			if acted or text:sub(1, 1) ~= "\1" then say(who, acted or text) end
		elseif who == nick then
			prefix = from
			if happening.event_name == "NICK" then nick = first
			elseif happening.event_name == "PART" and first:lower() == channel:lower() then away("it has left the channel") end
		elseif happening.event_name == "KICK" and first:lower() == channel:lower() and schema.text_from_json(given[2]) == nick then
			away("it was removed from the channel")
			tools.schedule(function() if next(followers) then join(results.create_operation_sequence(), function() end, function() end) end end, tools.now_ms() + AGAIN_MS)
		end
	end

	join = function(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local follow = connection.subscribe_to_events
		if follow and not is_followed then
			is_followed = true
			follow(heard)
		end
		if is_in then return next_() end
		steps.set_current_operation(irc.JOIN(connection, { channel = { channel }, key = nil }, function(answer, outcome)
			if not answer then
				local why = outcomes.error_result_from_outcome(outcome, false)
				if why.discriminator == "failed" then
					away(why.error_message)
					tools.schedule(function() if next(followers) then join(results.create_operation_sequence(), function() end, function() end) end end, tools.now_ms() + AGAIN_MS)
				else is_in = false end
				return fail(why)
			end
			is_in = true
			each(begin)
			next_()
		end))
	end

	return {
		can_have_lines = false,
		list_people = function(told)
			--: is(told, results.ResultCallback(List(chats.Person)))
			local steps = results.create_operation_sequence()
			join(steps, told, function()
				steps.set_current_operation(irc.NAMES(connection, { channel = { channel }, target = nil }, outcomes.create_response_callback(false, told, function(replies)
					--: is(replies, List(irc.NAMES_result_item))
					local all = {}
					--: is(all, List(chats.Person))
					for _, one in ipairs(replies) do
						if one.reply == "RPL_NAMREPLY" then
							-- Before a name can stand what somebody may do here, such as "@" (RFC 2812, 353), and newer servers have more signs.
							for name in (one.parameters[#one.parameters] or ""):gmatch("[^ ]+") do
								local own = name:gsub("^[~&@%%+!]+", "")
								all[#all + 1] = { name = own, shown_name = nil, is_me = own == nick }
							end
						end
					end
					told(results.success(all))
				end)))
			end)
			return steps.operation
		end,
		send_text = function(text, told)
			--: is(text, String)
			--: is(told, results.ResultCallback(Message))
			if text == "" or text:find("[\r\n%z]") then return results.deliver_later(tools, told, results.failed("a message is one line here, with something in it")) end
			local steps = results.create_operation_sequence()
			join(steps, told, function()
				local around = #(":" .. prefix .. " PRIVMSG " .. channel .. " :\r\n")
				if around + #text > LONGEST then
					return steps.set_current_operation(results.deliver_later(tools, told, results.failed(("%d bytes are too long: a message has at most %d here"):format(#text, LONGEST - around))))
				end
				steps.set_current_operation(irc.PRIVMSG(connection, { msgtarget = channel, ["text to be sent"] = text }, outcomes.create_response_callback(true, told, function()
					-- The server doesn't tell anybody what they said themselves.
					told(results.success(say(nick, text)))
				end)))
			end)
			return steps.operation
		end,
		follow_messages = function(follower)
			--: is(follower, results.EventListener(chats.Happening))
			local own = { follower = results.create_order_enforcing_listener(follower), has_missed = false, has_begun = false }
			--: is(own, Hearer)
			tools.schedule(function()
				if not followers[own] then return end
				if not is_in then return join(results.create_operation_sequence(), function() end, function() end) end
				begin(own)
			end, tools.now_ms())
			followers[own] = true
			return { cancel = function() followers[own] = nil end }
		end,
	}
end
