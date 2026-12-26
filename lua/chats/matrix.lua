-- A room on a Matrix server (net.openapi, data/net/matrix.json).
--
--   matrix({ tools, connection, room, user }) -> a chat.Chat and a chat.PastMessages. room: its id, "!...". user: "@name:server", who the connection is
--     signed for, and who has to be in the room
--
-- It can't encrypt, so in a room that is encrypted nothing is sent, and all of this fails. Pictures and the like are only there as the text that
-- comes with them. sender_name is "@name:server".
local chats = require("chats.chat")
local hash = require("web.hash")
local json = require("web.json")
local matrix = require("services.matrix")
local outcomes = require("services.outcomes")
local results = require("results")
local services = require("net.service")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, connection = services.Connection, room = String, user = String }
--: local Message = chats.Message
--: local Json = json.Json
--: Fail = Function({ results.Trouble }, {})

-- How many messages are told at a time, how long the server may wait for something to happen, and when to ask again after it couldn't.
local PART, WAIT_MS, AGAIN_MS = 50, 30000, 5000

return function(options)
	--: is(options, Options)
	local tools, connection, room, user = options.tools, options.connection, options.room, options.user
	local is_open = false

	-- What sync is to tell: of this room only what was said, and of its state only these.
	local function filter(state, most)
		--: is(state, String)
		--: is(most, Number)
		return ('{"presence":{"types":[]},"account_data":{"types":[]},"room":{"rooms":[%s],"account_data":{"types":[]},"ephemeral":{"types":[]},"state":{"types":[%s]},"timeline":{"limit":%d}}}'):format(json.text(room), state, most)
	end
	--: is_function(filter, { String, Number }, { String })
	local FILTER, ENCRYPTION = filter("", PART), filter('"m.room.encryption"', 1)

	-- next_ only if the room isn't encrypted. Once it is, it stays so.
	local function check(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Fail)
		--: is(next_, Function({}, {}))
		if is_open then return next_() end
		steps.now(matrix.sync(connection, { since = nil, filter = ENCRYPTION, timeout = 0, full_state = nil, set_presence = "offline" }, outcomes.expect(false, fail, function(answer)
			--: is(answer, matrix.Sync_gives)
			local own = answer.rooms and answer.rooms.join and answer.rooms.join[room]
			if not own then return fail(results.failed(user .. " isn't in this room")) end
			for _, one in ipairs(own.state and own.state.events or {}) do
				if one.type == "m.room.encryption" then return fail(results.failed("the room is encrypted, which this can't do")) end
			end
			for _, one in ipairs(own.timeline and own.timeline.events or {}) do
				if one.type == "m.room.encryption" then return fail(results.failed("the room is encrypted, which this can't do")) end
			end
			is_open = true
			next_()
		end)))
	end

	-- nil: it isn't something that somebody said.
	local function read(kind, sender, at_ms, content)
		--: is(kind, String)
		--: is(sender, String)
		--: is(at_ms, Number)
		--: is(content, Map(String, Json))
		if kind == "m.room.encryption" or kind == "m.room.encrypted" then is_open = false end
		local text = content.body
		-- What was taken back has no text any more.
		if kind ~= "m.room.message" or type(text) ~= "string" then return nil end
		return { sender_name = sender, text = text, said_at_unix_seconds = at_ms / 1000, is_mine = sender == user }
	end
	--: is_function(read, { String, String, Number, Map(String, Json) }, { Optional(Message) })

	-- Backwards from one place to another; nil: from the newest, and to the first.
	local function past(steps, from, to, fail, next_)
		--: is(steps, results.Steps)
		--: is(from, Optional(String))
		--: is(to, Optional(String))
		--: is(fail, Fail)
		--: is(next_, Function({ List(Message), Optional(String) }, {}))
		steps.now(matrix.getRoomEvents(connection, { roomId = room, dir = "b", from = from, to = to, limit = PART, filter = nil }, outcomes.expect(false, fail, function(answer)
			--: is(answer, matrix.GetRoomEvents_gives)
			local all = {}
			--: is(all, List(Message))
			for _, one in ipairs(answer.chunk) do all[#all + 1] = read(one.type, one.sender, one.origin_server_ts, one.content) end
			next_(all, #answer.chunk > 0 and answer["end"] or nil)
		end)))
	end


	local chat = {
		send_text = function(text, told)
			--: is(text, String)
			--: is(told, results.Told(Message))
			local steps = results.steps()
			if text == "" then return results.later(tools, told, results.failed("there is nothing to say")) end
			if not json.is_utf8(text) then return results.later(tools, told, results.failed("it isn't text")) end
			check(steps, told, function()
				steps.now(matrix.sendMessage(connection, { roomId = room, eventType = "m.room.message", txnId = hash.hex(tools.random(16)), body = { msgtype = "m.text", body = text } }, outcomes.expect(true, told, function()
					local message = { sender_name = user, text = text, said_at_unix_seconds = tools.unix_time(), is_mine = true }
					--: is(message, Message)
					told(results.done(message))
				end)))
			end)
			return steps.running
		end,
		follow_messages = function(given)
			--: is(given, results.Follower(Message))
			local steps, is_over, follower = results.steps(), false, results.steady(given)
			-- What the server calls the place up to which all was heard.
			local since = nil
			--: is(since, Optional(String))
			local look
			local function fail(result)
				--: is(result, results.Trouble)
				if is_over then return end
				follower.interrupted(results.why(result))
				tools.wake(function() if not is_over then look() end end, tools.now_ms() + AGAIN_MS)
			end
			local function tell(messages, now)
				--: is(messages, List(Message))
				--: is(now, String)
				if is_over then return end
				local is_first = since == nil
				since = now
				follower.started({ can_have_missed_some = false })
				if not is_first then
					for _, one in ipairs(messages) do if not is_over then follower.heard(one) end end
				end
				look()
			end
			look = function() check(steps, fail, function()
				local from = since
				steps.now(matrix.sync(connection, { since = from, filter = FILTER, timeout = from and WAIT_MS or 0, full_state = nil, set_presence = "offline" }, outcomes.expect(false, fail, function(answer)
					--: is(answer, matrix.Sync_gives)
					local joined = answer.rooms and answer.rooms.join and answer.rooms.join[room]
					local timeline, all = joined and joined.timeline, {}
					--: is(all, List(Message))
					for _, one in ipairs(timeline and timeline.events or {}) do all[#all + 1] = read(one.type, one.sender, one.origin_server_ts, one.content) end
					if not from or not timeline or not timeline.limited then return tell(all, answer.next_batch) end
					-- There were more than it tells at once: those between are asked for.
					local function fill(at)
						--: is(at, Optional(String))
						past(steps, at, from, fail, function(older, more)
							for _, one in ipairs(older) do table.insert(all, 1, one) end
							if more and more ~= from then fill(more) else tell(all, answer.next_batch) end
						end)
					end
					--: is_function(fill, { Optional(String) }, {})
					fill(timeline.prev_batch)
				end)))
			end) end
			look()
			return { stop = function()
				is_over = true
				steps.running.stop()
			end }
		end,
	}
	--: is(chat, chats.Chat)

	local function list(from, told)
		--: is(from, Optional(String))
		--: is(told, results.Told(results.Part(Message)))
		local steps = results.steps()
		check(steps, told, function()
			past(steps, from, nil, told, function(all, more) told(results.part(all, more and function(next_) return list(more, next_) end or nil)) end)
		end)
		return steps.running
	end
	--: is_function(list, { Optional(String), results.Told(results.Part(Message)) }, { results.Running })
	local past_messages = { list_messages = function(told) return list(nil, told) end }
	--: is(past_messages, chats.PastMessages)
	return chat, past_messages
end
