-- ntfy, a server that hands notifications on to phones and browsers that follow a topic (https://ntfy.sh, or one's own).
--
--   ntfy.notifier(tools, reach, topic) -> a notifications.notifier.Notifier: whoever follows the topic is told
--   ntfy.notices(tools, reach, topic) -> the notifications.notices.Notices of a topic
--   reach: to the server (net.streams). topic: { path, name, token }: path: before the topic, "" for most. token: nil if the topic is open to all. Whoever knows the name of an open topic
--     can read it and write to it
--
-- Nobody says who has got it, so what is shown is "handed on". Answers aren't built: ntfy has buttons, which send a request to an address of one's own.
-- The server keeps what was sent for some hours, so nothing is missed by an interruption that is shorter than that.
local http = require("net.http")
local json = require("web.json")
local notices = require("notifications.notices")
local notifiers = require("notifications.notifier")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.ContentDecoder }) }
--: extends(Tools, results.EventLoop)
--: extends(Tools, http.HttpClientDependencies)
--: Topic = { path = String, name = String, token = Optional(String) }

local PRIORITIES = { low = 2, normal = 3, critical = 5 }
--: is(PRIORITIES, Map(String, Number))
-- The server says something every 45 s, "keepalive".
local SILENT_MS = 120000
local AGAIN_MS = 2000
-- What a server takes of a text; more would become a file (bytes).
local MOST_TEXT = 4096

local function headers_of(topic)
	--: is(topic, Topic)
	--: returns(List(http.HeaderField))
	local headers, token = {}, topic.token
	--: is(headers, List(http.HeaderField))
	if token then headers[1] = { "Authorization", "Bearer " .. token } end
	return headers
end
local function target_of(topic, rest)
	--: is(topic, Topic)
	--: is(rest, String)
	--: returns(String)
	return topic.path .. "/" .. http.percent_encode(topic.name) .. rest
end

local function why_not(status, body)
	--: is(status, Number)
	--: is(body, String)
	--: returns(String)
	local fields = schema.fields_from_json((json.parse(body)))
	return schema.text_from_json(fields and fields.error) or ("the server says %d"):format(status)
end

-- next(the answer's object)
local function send(tools, reach, topic, steps, method, target, body, fail, next_)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(topic, Topic)
	--: is(steps, results.OperationSequence)
	--: is(method, String)
	--: is(target, String)
	--: is(body, String)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ schema.Fields }, {}))
	--: returns()
	local status, pieces, is_over = 0, {}, false
	--: is(pieces, List(String))
	local stop = http.send_request(tools, reach, { method = method, target = target, headers = headers_of(topic), body = body, idle_timeout_ms = nil }, { on_head = function(head) status = head.status end,
		on_body_bytes = function(piece) pieces[#pieces + 1] = piece end, on_upload_progress = nil, on_ended = function(ending)
			if is_over then return end
			is_over = true
			if ending.discriminator == "unreachable" then return fail({ discriminator = "not now", error_message = ending.error_message, retry_after_ms = nil }) end
			if ending.discriminator ~= "complete" then return fail({ discriminator = "unclear", error_message = ending.error_message }) end
			local text = table.concat(pieces)
			if status == 429 or status == 503 then return fail({ discriminator = "not now", error_message = why_not(status, text), retry_after_ms = nil }) end
			if status ~= 200 then return fail(results.failed(why_not(status, text))) end
			next_(schema.fields_from_json((json.parse(text))) or {})
		end })
	steps.set_current_operation({ cancel = function()
		if is_over then return end
		is_over = true
		stop()
		fail({ discriminator = "unclear", error_message = "it was stopped on the way" })
	end })
end

function M.notifier(tools, reach, topic)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(topic, Topic)
	--: returns(notifiers.Notifier)
	return { find_abilities = function(told)
		--: is(told, results.ResultCallback(notifiers.Abilities))
		local own = { has_answers = false, says_what_became_of_it = false } --: is(own, notifiers.Abilities)
		return results.deliver_later(tools, told, results.success(own))
	end, show_notification = function(notification, told)
		--: is(notification, notifiers.Notification)
		--: is(told, results.ResultCallback(notifiers.Reaction))
		if #notification.text > MOST_TEXT then return results.deliver_later(tools, told, results.failed(("the text is longer than %d bytes"):format(MOST_TEXT))) end
		local steps = results.create_operation_sequence()
		-- There is no message without a text, but there is one without a title.
		local is_short = notification.text == ""
		local fields = { topic = topic.name, message = is_short and notification.title or notification.text, priority = PRIORITIES[notification.urgency] or 3 }
		--: is(fields, schema.Fields)
		if not is_short then fields.title = notification.title end
		send(tools, reach, topic, steps, "POST", topic.path .. "/", json.serialize({ discriminator = "object", fields = fields }), told, function(answer)
			local id = schema.text_from_json(answer.id) or ""
			local reaction = { discriminator = "handed on", withdraw_notification = function(done)
				local own = results.create_operation_sequence()
				send(tools, reach, topic, own, "DELETE", target_of(topic, "/" .. http.percent_encode(id)), "", done, function() done(results.success_without_value) end)
				return own.operation
			end } --: is(reaction, notifiers.HandedOn)
			told({ discriminator = "done", value = reaction })
		end)
		return steps.operation
	end }
end

function M.notices(tools, reach, topic)
	--: is(tools, Tools)
	--: is(reach, streams.Connector)
	--: is(topic, Topic)
	--: returns(notices.Notices)
	-- By which one the server knows it.
	local ids = weak_map() --: is(ids, Map(notices.Notice, String))
	return { follow = function(follower)
		--: is(follower, results.EventListener(notices.Happening))
		local steady, is_stopped, last, has_been = results.create_order_enforcing_listener(follower), false, nil, false
		--: is(last, Optional(String))
		local known = {} --: is(known, Map(String, notices.Notice))
		local stop = function() end
		--: is(stop, Function({}, {}))
		local function heard(line)
			--: is(line, String)
			--: returns()
			local fields = schema.fields_from_json((json.parse(line)))
			if not fields then return end
			local event, id = schema.text_from_json(fields.event), schema.text_from_json(fields.id)
			if not event or not id then return end
			if event == "open" then
				-- It gives what was sent since `last`, if it still has that.
				steady.on_started({ can_have_missed_events = has_been and last == nil })
				has_been = true
				return
			end
			if event ~= "message" and event ~= "message_delete" and event ~= "message_clear" then return end
			last = id
			local which = schema.text_from_json(fields.sequence_id) or id
			local before = known[which]
			if event ~= "message" then
				if not before then return end
				known[which] = nil
				if event == "message_delete" then return steady.on_event({ discriminator = "taken back", notice = before }) end
				return steady.on_event({ discriminator = "seen elsewhere", notice = before })
			end
			local priority = schema.number_from_json(fields.priority) or 3
			local title, message = schema.text_from_json(fields.title), schema.text_from_json(fields.message) or ""
			local notice = { sender_name = topic.name, title = title or message, text = title and message or "", urgency = priority < 3 and "low" or priority > 4 and "critical" or "normal", answers = {},
				sent_at_unix_seconds = schema.number_from_json(fields.time) or tools.now_unix_seconds(), choose = nil, dismiss = function(told)
					local steps = results.create_operation_sequence()
					send(tools, reach, topic, steps, "PUT", target_of(topic, "/" .. http.percent_encode(which) .. "/clear"), "", told, function() told(results.success_without_value) end)
					return steps.operation
				end, is_same_as = function(other) return ids[other] == which end }
			--: is(notice, notices.Notice)
			ids[notice], known[which] = which, notice
			if before then steady.on_event({ discriminator = "changed", notice = notice }) else steady.on_event({ discriminator = "came", notice = notice }) end
		end
		local again = function() end
		again = function()
			if is_stopped then return end
			local status, rest = 0, ""
			local own_stop = http.send_request(tools, reach, { method = "GET", target = target_of(topic, "/json" .. (last and "?since=" .. http.percent_encode(last) or "")), headers = headers_of(topic), body = "", idle_timeout_ms = SILENT_MS }, {
				on_head = function(head) status = head.status end, on_upload_progress = nil, on_body_bytes = function(piece)
					rest = rest .. piece
					if status ~= 200 then return end
					while not is_stopped do
						local line, after = rest:match("^([^\n]*)\n(.*)$")
						if not line or not after then return end
						rest = after
						heard(line)
					end
				end, on_ended = function(ending)
					if is_stopped then return end
					steady.on_interrupted(status ~= 200 and status ~= 0 and why_not(status, rest) or ending.error_message)
					tools.schedule(again, tools.now_ms() + AGAIN_MS)
				end })
			stop = function() own_stop() end
		end
		tools.schedule(again, tools.now_ms())
		return { cancel = function()
			is_stopped = true
			tools.schedule(again, nil)
			stop()
		end }
	end }
end

return M
