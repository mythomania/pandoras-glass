-- A room on a Matrix server (net.openapi, data/net/matrix.json).
--
--   matrix({ tools, connection, room, user }) -> a chat.Chat. room: its id, "!...". user: "@name:server", who the connection is signed for, and who has
--     to be in the room
--
-- It can't encrypt, so in a room that is encrypted nothing is sent, and all of this fails. sender_name is "@name:server".
-- What was edited, and what a reaction or a reply is about, only comes as the id of a message. If that one wasn't heard here before, it's asked for,
-- and is told as it was before all edits. A file is kept by the server even when its message is removed.
local chats = require("chats.chat")
local hash = require("web.hash")
local json = require("web.json")
local matrix = require("services.matrix")
local outcomes = require("services.results_from_responses")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), random_bytes = Function({ Number }, { String }) }
--: extends(Tools, results.EventLoop)
--: Options = { tools = Tools, connection = services.Connection, room = String, user = String }
--: local Message = chats.Message
--: local Happening = chats.Happening
--: local Steps = results.OperationSequence
--: local Json = json.Json
--: Event = { type = String, event_id = String, sender = String, origin_server_ts = Number, content = Map(String, Json) }
-- Of a reaction, by the event that made it.
--: Kept = { message = Message, reaction = chats.Reaction }

-- How many messages are told at a time, how long the server may wait for something to happen, and when to ask again after it couldn't.
local PART, WAIT_MS, AGAIN_MS = 50, 30000, 5000
-- How many messages are known at least, for what is said about them later.
local KNOWN = 1000
-- What somebody has to be allowed to redact what others said, unless the room says something else (m.room.power_levels).
local REDACT = 50

-- step(i, go_on) for each number, one after the other, and then done(). Without recursion, as most of them go on at once.
local function each(count, step, done)
	--: is(count, Number)
	--: is(step, Function({ Number, Function({}, {}) }, {}))
	--: is(done, Function({}, {}))
	--: returns()
	local i, is_running, is_ready = 0, false, false
	local function go()
		--: returns()
		is_ready = true
		if is_running then return end
		is_running = true
		while is_ready do
			is_ready, i = false, i + 1
			if i > count then return done() end
			step(i, go)
		end
		is_running = false
	end
	go()
end
local function object(fields)
	--: is(fields, Map(String, Json))
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

return function(options)
	--: is(options, Options)
	local tools, connection, room, user = options.tools, options.connection, options.room, options.user
	local is_open, is_moderator = false, false
	-- What is known, by the ids of the events. The oldest go once there are too many.
	local known, reactions, removed, edits, order = {}, {}, {}, {}, {}
	--: is(known, Map(String, Message)); is(reactions, Map(String, Kept)); is(removed, Set(String)); is(edits, Set(String)); is(order, List(String))
	local ids = weak_map() --: is(ids, Map(Message, String))
	local function keep(id)
		--: is(id, String)
		--: returns()
		order[#order + 1] = id
		if #order < 2 * KNOWN then return end
		for i = 1, KNOWN do
			local old = order[i] or ""
			known[old], reactions[old], removed[old], edits[old] = nil, nil, nil, nil
		end
		local left = {}
		--: is(left, List(String))
		for i = KNOWN + 1, #order do left[#left + 1] = order[i] end
		order = left
	end

	-- What the state of the room says about who may do what.
	local owners = {}
	--: is(owners, Set(String))
	local function take_state(kind, sender, content)
		--: is(kind, String)
		--: is(sender, String)
		--: is(content, Map(String, Json))
		--: returns()
		if kind == "m.room.power_levels" then
			local users = schema.fields_from_json(content.users)
			local own = schema.number_from_json(users and users[user]) or schema.number_from_json(content.users_default) or 0
			is_moderator = own >= (schema.number_from_json(content.redact) or REDACT)
		elseif kind == "m.room.create" and (tonumber(schema.text_from_json(content.room_version) or "") or 0) >= 12 then
			-- Since room version 12, who made it isn't in m.room.power_levels, and may do everything.
			owners[sender] = true
			for _, one in ipairs(schema.items_from_json(content.additional_creators) or {}) do
				local name = schema.text_from_json(one)
				if name then owners[name] = true end
			end
		end
	end

	-- What sync is to tell: of this room only what was said, and of its state only these.
	local function filter(state, most)
		--: is(state, String)
		--: is(most, Number)
		--: returns(String)
		return ('{"presence":{"types":[]},"account_data":{"types":[]},"room":{"rooms":[%s],"account_data":{"types":[]},"ephemeral":{"types":[]},"state":{"types":[%s]},"timeline":{"limit":%d}}}'):format(json.serialize_text(room), state, most)
	end
	local FILTER, ENCRYPTION = filter("", PART), filter('"m.room.encryption","m.room.power_levels","m.room.create"', 1)

	-- next_ only if the room isn't encrypted. Once it is, it stays so.
	local function check(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		if is_open then return next_() end
		steps.set_current_operation(matrix.sync(connection, { since = nil, filter = ENCRYPTION, timeout = 0, full_state = nil, set_presence = "offline" }, outcomes.create_response_callback(false, fail, function(answer)
			--: is(answer, matrix.Sync_result)
			local own = answer.rooms and answer.rooms.join and answer.rooms.join[room]
			if not own then return fail(results.failed(user .. " isn't in this room")) end
			for _, one in ipairs(own.state and own.state.events or {}) do
				take_state(one.type, one.sender, one.content)
				if one.type == "m.room.encryption" then return fail(results.failed("the room is encrypted, which this can't do")) end
			end
			for _, one in ipairs(own.timeline and own.timeline.events or {}) do
				take_state(one.type, one.sender, one.content)
				if one.type == "m.room.encryption" then return fail(results.failed("the room is encrypted, which this can't do")) end
			end
			is_open = true
			next_()
		end)))
	end

	-- Something in the room, told once it's there.
	local function send(steps, kind, content, told, next_)
		--: is(steps, Steps)
		--: is(kind, String)
		--: is(content, Map(String, Json))
		--: is(told, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		check(steps, told, function()
			steps.set_current_operation(matrix.sendMessage(connection, { roomId = room, eventType = kind, txnId = hash.hex_from_bytes(tools.random_bytes(16)), body = content }, outcomes.create_response_callback(true, told, function(answer)
				--: is(answer, matrix.SendMessage_result)
				next_(answer.event_id)
			end)))
		end)
	end
	local function redact(id, told)
		--: is(id, String)
		--: is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		return matrix.redactEvent(connection, { roomId = room, eventId = id, txnId = hash.hex_from_bytes(tools.random_bytes(16)), body = { reason = nil } }, outcomes.create_response_callback(true, told, function() told(results.success_without_value) end))
	end
	local function problem_of(text)
		--: is(text, String)
		if text == "" then return "there is nothing to say" end
		if not json.is_utf8(text) then return "it isn't text" end
		return nil
	end

	local message_of, reaction_of
	local function say(content, quoted, told)
		--: is(content, Map(String, Json))
		--: is(quoted, Optional(chats.Quoted))
		--: is(told, results.ResultCallback(Message))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		send(steps, "m.room.message", content, told, function(id)
			local message = message_of({ type = "m.room.message", event_id = id, sender = user, origin_server_ts = tools.now_unix_seconds() * 1000, content = content }, content, quoted)
			if message then told(results.success(message)) else told(outcomes.error_result_for_invalid_response(true)) end
		end)
		return steps.operation
	end

	-- event: that of the message itself. content: how it is now. nil: it isn't something that somebody said, or has been removed.
	message_of = function(event, content, answers)
		--: is(event, Event)
		--: is(content, Map(String, Json))
		--: is(answers, Optional(chats.Quoted))
		--: returns(Optional(Message))
		local body, kind, id = schema.text_from_json(content.body), schema.text_from_json(content.msgtype) or "m.text", event.event_id
		if event.type ~= "m.room.message" or not body then return nil end
		local text = body
		local server, media = (schema.text_from_json(content.url) or ""):match("^mxc://([^/]+)/([^/]+)$")
		local file, about = nil, schema.fields_from_json(content.info)
		--: is(file, Optional(chats.SentFile))
		if server and media then
			local given = schema.text_from_json(content.filename)
			local name = given or body
			file = { name = name, content_type = schema.text_from_json(about and about.mimetype) or "application/octet-stream", size_bytes = schema.number_from_json(about and about.size), read = function(told)
				local steps = results.create_operation_sequence_with_progress()
				steps.set_current_operation(matrix.getContentAuthed(connection, { serverName = server, mediaId = media, timeout_ms = nil }, outcomes.create_response_callback(false, told, function(value)
					local own = schema.text_from_json(value)
					if own then told(results.success(own)) else told(outcomes.error_result_for_invalid_response(false)) end
				end), { on_partial_result = nil, on_progress = function(done, total) steps.report_progress({ completed_count = done, total_count = total, unit = "bytes" }) end }))
				return steps.operation
			end }
			if name == text then text = "" end
		elseif answers then
			-- What older programs put before a reply, for those that don't know replies: "> <@bob:example.org> what he said".
			local rest = text:match("^> <@[^\n]*\n(.*)$")
			while rest and rest:find("^>") do rest = rest:match("^[^\n]*\n(.*)$") end
			text = rest and rest:gsub("^\n", "") or text
		end
		local is_mine = event.sender == user
		local message = { key = id, sender_name = event.sender, text = text, said_at_unix_seconds = event.origin_server_ts / 1000, is_mine = is_mine, answers = answers, file = file,
			is_same_as = function(other) return ids[other] == id end,
			reply = function(own, told)
				local problem = problem_of(own)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				return say({ msgtype = "m.text", body = own, ["m.relates_to"] = object({ ["m.in_reply_to"] = object({ event_id = id }) }) }, { sender_name = event.sender, text = text }, told)
			end,
			edit = is_mine and not file and function(own, told)
				local problem = problem_of(own)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				local steps, now = results.create_operation_sequence(), { msgtype = kind, body = own }
				--: is(now, Map(String, Json))
				-- The body is for those that don't know what editing is.
				send(steps, "m.room.message", { msgtype = kind, body = "* " .. own, ["m.new_content"] = object(now), ["m.relates_to"] = object({ rel_type = "m.replace", event_id = id }) }, told, function()
					local edited = message_of(event, now, answers)
					if edited then told(results.success(edited)) else told(outcomes.error_result_for_invalid_response(true)) end
				end)
				return steps.operation
			end or nil,
			remove = (is_mine or is_moderator or owners[user]) and function(told) return redact(id, told) end or nil,
			react = function(own, told)
				local problem = problem_of(own)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				local steps = results.create_operation_sequence()
				send(steps, "m.reaction", { ["m.relates_to"] = object({ rel_type = "m.annotation", event_id = id, key = own }) }, told, function(reaction_id) told(results.success(reaction_of(reaction_id, own, user))) end)
				return steps.operation
			end }
		--: is(message, Message)
		if not known[id] then keep(id) end
		ids[message], known[id] = id, message
		return message
	end
	reaction_of = function(id, text, by)
		--: is(id, String)
		--: is(text, String)
		--: is(by, String)
		--: returns(chats.Reaction)
		return { text = text, by_name = by, is_mine = by == user, take_back = by == user and function(told) return redact(id, told) end or nil }
	end

	-- The event with this id as next_ gets it, or nil if there is none that this user may see.
	local function fetch(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(Event) }, {}))
		--: returns()
		steps.set_current_operation(matrix.getOneRoomEvent(connection, { roomId = room, eventId = id }, function(answer, outcome)
			if answer then return next_({ type = answer.type, event_id = answer.event_id, sender = answer.sender, origin_server_ts = answer.origin_server_ts, content = answer.content }) end
			if outcome.discriminator == "refused" then return next_(nil) end
			fail(outcomes.error_result_from_outcome(outcome, false))
		end))
	end
	-- What something is about: next_(nil) if it isn't a message, or not any more.
	local function find(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(Message) }, {}))
		--: returns()
		local own = known[id]
		if own then return next_(own) end
		fetch(steps, id, fail, function(event)
			-- Asked for on and on, a chain of replies would lead to the beginning of the room.
			local relation = event and schema.fields_from_json(event.content["m.relates_to"])
			next_(event and message_of(event, event.content, relation and relation["m.in_reply_to"] ~= nil and { sender_name = nil, text = nil } or nil))
		end)
	end
	local function said(steps, event, content, fail, next_)
		--: is(steps, Steps)
		--: is(event, Event)
		--: is(content, Map(String, Json))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(Message) }, {}))
		--: returns()
		local relation = schema.fields_from_json(event.content["m.relates_to"])
		local answered = schema.fields_from_json(relation and relation["m.in_reply_to"])
		local id = schema.text_from_json(answered and answered.event_id)
		if not id or schema.text_from_json(event.content.body) == nil then return next_(message_of(event, content, nil)) end
		find(steps, id, fail, function(message)
			local quoted = { sender_name = message and message.sender_name, text = not removed[id] and message and message.text or nil }
			--: is(quoted, chats.Quoted)
			next_(message_of(event, content, quoted))
		end)
	end
	-- What an event replaces, or nil, and with what.
	local function replaced_by(event)
		--: is(event, Event)
		--: returns(Optional(String), Optional(Map(String, Json)))
		local relation = schema.fields_from_json(event.content["m.relates_to"])
		if event.type ~= "m.room.message" or not relation or schema.text_from_json(relation.rel_type) ~= "m.replace" then return nil, nil end
		return schema.text_from_json(relation.event_id), schema.fields_from_json(event.content["m.new_content"])
	end

	-- What an event means, or nil if it's nothing that a Chat tells.
	local function understand(steps, event, fail, next_)
		--: is(steps, Steps)
		--: is(event, Event)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(Happening) }, {}))
		--: returns()
		local kind, content = event.type, event.content
		if kind == "m.room.encryption" or kind == "m.room.encrypted" then is_open = false end
		take_state(kind, event.sender, content)
		local replaced, new = replaced_by(event)
		if replaced then
			edits[event.event_id] = true
			keep(event.event_id)
			return find(steps, replaced, fail, function(message)
				-- Nobody can edit what others said, though anybody can send this.
				if not message or not new or message.sender_name ~= event.sender then return next_(nil) end
				local before = { type = "m.room.message", event_id = replaced, sender = event.sender, origin_server_ts = message.said_at_unix_seconds * 1000, content = new }
				--: is(before, Event)
				local now = message_of(before, new, message.answers)
				if now then next_({ discriminator = "edited", message = now }) else next_(nil) end
			end)
		elseif kind == "m.room.message" then
			return said(steps, event, content, fail, function(message) if message then next_({ discriminator = "said", message = message }) else next_(nil) end end)
		elseif kind == "m.reaction" then
			local relation = schema.fields_from_json(content["m.relates_to"])
			local id, text = schema.text_from_json(relation and relation.event_id), schema.text_from_json(relation and relation.key)
			if not id or not text then return next_(nil) end
			return find(steps, id, fail, function(message)
				if not message then return next_(nil) end
				local reaction = reaction_of(event.event_id, text, event.sender)
				reactions[event.event_id] = { message = message, reaction = reaction }
				keep(event.event_id)
				next_({ discriminator = "reacted", message = message, reaction = reaction })
			end)
		elseif kind == "m.room.redaction" then
			local id = schema.text_from_json(content.redacts) or ""
			local taken, message = reactions[id], known[id]
			if taken then return next_({ discriminator = "reaction taken back", message = taken.message, reaction = taken.reaction }) end
			if edits[id] then return next_(nil) end
			removed[id] = true
			if message then return next_({ discriminator = "removed", message = message }) end
			return fetch(steps, id, fail, function(own)
				local gone = own and message_of(own, { body = "" }, nil)
				if gone then next_({ discriminator = "removed", message = gone }) else next_(nil) end
			end)
		end
		next_(nil)
	end

	-- Backwards from one place to another; nil: from the newest, and to the first.
	local function past(steps, from, to, fail, next_)
		--: is(steps, Steps)
		--: is(from, Optional(String))
		--: is(to, Optional(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Event), Optional(String) }, {}))
		--: returns()
		steps.set_current_operation(matrix.getRoomEvents(connection, { roomId = room, dir = "b", from = from, to = to, limit = PART, filter = nil }, outcomes.create_response_callback(false, fail, function(answer)
			--: is(answer, matrix.GetRoomEvents_result)
			local all = {}
			--: is(all, List(Event))
			for i, one in ipairs(answer.chunk) do all[i] = { type = one.type, event_id = one.event_id, sender = one.sender, origin_server_ts = one.origin_server_ts, content = one.content } end
			next_(all, #answer.chunk > 0 and answer["end"] or nil)
		end)))
	end

	local chat = {
		can_have_lines = true,
		send_text = function(text, told)
			--: is(text, String)
			--: is(told, results.ResultCallback(Message))
			local problem = problem_of(text)
			if problem then return results.deliver_later(tools, told, results.failed(problem)) end
			return say({ msgtype = "m.text", body = text }, nil, told)
		end,
		send_file = function(file, told)
			--: is(file, chats.NewFile)
			--: is(told, results.ResultCallback(Message))
			local problem = problem_of(file.name) or problem_of(file.content_type) or file.text and problem_of(file.text)
			if problem then return results.deliver_later(tools, told, results.failed(problem)) end
			local steps = results.create_operation_sequence_with_progress()
			check(steps, told, function()
				-- Until there is a message, nobody sees it. The server then has it for nothing.
				steps.set_current_operation(matrix.uploadContent(connection, { filename = nil, body = file.content }, outcomes.create_response_callback(false, told, function(answer)
					--: is(answer, matrix.UploadContent_result)
					local kind = file.content_type:match("^(%a+)/") or ""
					local content = { msgtype = (kind == "image" or kind == "audio" or kind == "video") and "m." .. kind or "m.file", body = file.text or file.name, filename = file.name, url = answer.content_uri,
						info = object({ mimetype = file.content_type, size = #file.content }) }
					--: is(content, Map(String, Json))
					steps.set_current_operation(say(content, nil, told))
				end), { on_partial_result = nil, on_progress = function(done, total)
					-- That of the answer comes here, too.
					if total == #file.content then steps.report_progress({ completed_count = done, total_count = total, unit = "bytes" }) end
				end }))
			end)
			return steps.operation
		end,
		list_people = function(told)
			--: is(told, results.ResultCallback(List(chats.Person)))
			return matrix.getJoinedMembersByRoom(connection, { roomId = room }, outcomes.create_response_callback(false, told, function(answer)
				--: is(answer, matrix.GetJoinedMembersByRoom_result)
				local all = {}
				--: is(all, List(chats.Person))
				for name, one in pairs(answer.joined or {}) do all[#all + 1] = { name = name, shown_name = one.display_name, is_me = name == user } end
				told(results.success(all))
			end))
		end,
		follow_messages = function(given)
			--: is(given, results.EventListener(Happening))
			local steps, is_over, follower = results.create_operation_sequence(), false, results.create_order_enforcing_listener(given)
			-- What the server calls the place up to which all was heard.
			local since = nil
			--: is(since, Optional(String))
			local look
			local function fail(result)
				--: is(result, results.ErrorResult)
				--: returns()
				if is_over then return end
				follower.on_interrupted(results.error_message_from_result(result))
				tools.schedule(function() if not is_over then look() end end, tools.now_ms() + AGAIN_MS)
			end
			local function tell(events, now)
				--: is(events, List(Event))
				--: is(now, String)
				--: returns()
				local happenings = {}
				--: is(happenings, List(Happening))
				-- Nothing is told before all of it is understood: if that fails, it begins again at the same place.
				each(since and #events or 0, function(i, go_on)
					local event = events[i]
					if event then understand(steps, event, fail, function(happening)
						happenings[#happenings + 1] = happening
						go_on()
					end) end
				end, function()
					if is_over then return end
					since = now
					follower.on_started({ can_have_missed_events = false })
					for _, one in ipairs(happenings) do if not is_over then follower.on_event(one) end end
					look()
				end)
			end
			look = function() check(steps, fail, function()
				local from = since
				steps.set_current_operation(matrix.sync(connection, { since = from, filter = FILTER, timeout = from and WAIT_MS or 0, full_state = nil, set_presence = "offline" }, outcomes.create_response_callback(false, fail, function(answer)
					--: is(answer, matrix.Sync_result)
					local joined = answer.rooms and answer.rooms.join and answer.rooms.join[room]
					local timeline, all = joined and joined.timeline, {}
					--: is(all, List(Event))
					for i, one in ipairs(timeline and timeline.events or {}) do all[i] = { type = one.type, event_id = one.event_id, sender = one.sender, origin_server_ts = one.origin_server_ts, content = one.content } end
					if not from or not timeline or not timeline.limited then return tell(all, answer.next_batch) end
					-- There were more than it tells at once: those between are asked for.
					local function fill(at)
						--: is(at, Optional(String))
						--: returns()
						past(steps, at, from, fail, function(older, more)
							for _, one in ipairs(older) do table.insert(all, 1, one) end
							if more and more ~= from then fill(more) else tell(all, answer.next_batch) end
						end)
					end
					fill(timeline.prev_batch)
				end)))
			end) end
			look()
			return { cancel = function()
				is_over = true
				steps.operation.cancel()
			end }
		end,
	}
	--: is(chat, chats.Chat)

	-- edited: what came up so far of edits, which stand before the messages, as the newest are first.
	local function list(from, edited, told)
		--: is(from, Optional(String))
		--: is(edited, Map(String, Event))
		--: is(told, results.ResultCallback(results.ListPage(Message)))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		check(steps, told, function()
			past(steps, from, nil, told, function(events, more)
				local all = {}
				--: is(all, List(Message))
				each(#events, function(i, go_on)
					local event = events[i]
					if not event then return go_on() end
					local replaced = replaced_by(event)
					if replaced then
						if not edited[replaced] or edited[replaced].sender ~= event.sender then edited[replaced] = event end
						return go_on()
					end
					local by, new = edited[event.event_id], nil
					--: is(new, Optional(Map(String, Json)))
					if by and by.sender == event.sender then
						local _, content = replaced_by(by)
						new = content
					end
					said(steps, event, new or event.content, told, function(message)
						all[#all + 1] = message
						go_on()
					end)
				end, function() told(results.success_with_list_page(all, more and function(next_) return list(more, edited, next_) end or nil)) end)
			end)
		end)
		return steps.operation
	end
	chat.list_messages = function(told) return list(nil, {}, told) end
	chat.find_one = function(key, told)
		local steps = results.create_operation_sequence()
		check(steps, told, function()
			fetch(steps, key, told, function(event)
				if not event or event.type ~= "m.room.message" or replaced_by(event) then return told(results.success(nil)) end
				-- The newest first.
				steps.set_current_operation(matrix.getRelatingEventsWithRelType(connection, { roomId = room, eventId = key, relType = "m.replace", from = nil, to = nil, limit = PART, dir = nil, recurse = nil }, outcomes.create_response_callback(false, told, function(answer)
					--: is(answer, matrix.GetRelatingEventsWithRelType_result)
					local new = nil
					--: is(new, Optional(Map(String, Json)))
					for _, one in ipairs(answer.chunk) do
						if not new and one.sender == event.sender then new = schema.fields_from_json(one.content["m.new_content"]) end
					end
					said(steps, event, new or event.content, told, function(message) told(results.success(message)) end)
				end)))
			end)
		end)
		return steps.operation
	end
	return chat
end
