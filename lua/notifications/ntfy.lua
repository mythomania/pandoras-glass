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
local schema = require("net.schema")
local streams = require("net.streams")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.Decoder }) }
--: extends(Tools, results.Tools)
--: extends(Tools, http.Tools)
--: Topic = { path = String, name = String, token = Optional(String) }
--: Fail = Function({ results.Trouble }, {})

local PRIORITIES = { low = 2, normal = 3, critical = 5 }
--: is(PRIORITIES, Map(String, Number))
-- The server says something every 45 s, "keepalive".
local SILENT_MS = 120000
local AGAIN_MS = 2000
-- What a server takes of a text; more would become a file (bytes).
local MOST_TEXT = 4096

local function headers_of(topic)
	--: is(topic, Topic)
	local headers, token = {}, topic.token
	--: is(headers, List(http.Header))
	if token then headers[1] = { "Authorization", "Bearer " .. token } end
	return headers
end
local function target_of(topic, rest)
	--: is(topic, Topic)
	--: is(rest, String)
	return topic.path .. "/" .. http.escape(topic.name) .. rest
end

local function why_not(status, body)
	--: is(status, Number)
	--: is(body, String)
	local fields = schema.fields((json.read(body)))
	return schema.text(fields and fields.error) or ("the server says %d"):format(status)
end

-- next(the answer's object)
local function send(tools, reach, topic, steps, method, target, body, fail, next_)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(topic, Topic)
	--: is(steps, results.Steps)
	--: is(method, String)
	--: is(target, String)
	--: is(body, String)
	--: is(fail, Fail)
	--: is(next_, Function({ schema.Fields }, {}))
	local status, pieces, is_over = 0, {}, false
	--: is(pieces, List(String))
	local stop = http.ask(tools, reach, { method = method, target = target, headers = headers_of(topic), body = body, silent_ms = nil }, { head = function(head) status = head.status end,
		body = function(piece) pieces[#pieces + 1] = piece end, sent = nil, ended = function(ending)
			if is_over then return end
			is_over = true
			if ending.is == "unreachable" then return fail({ is = "not now", why = ending.why, again_in_ms = nil }) end
			if ending.is ~= "whole" then return fail({ is = "unclear", why = ending.why }) end
			local text = table.concat(pieces)
			if status == 429 or status == 503 then return fail({ is = "not now", why = why_not(status, text), again_in_ms = nil }) end
			if status ~= 200 then return fail(results.failed(why_not(status, text))) end
			next_(schema.fields((json.read(text))) or {})
		end })
	steps.now({ stop = function()
		if is_over then return end
		is_over = true
		stop()
		fail({ is = "unclear", why = "it was stopped on the way" })
	end })
end

function M.notifier(tools, reach, topic)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(topic, Topic)
	return { find_abilities = function(told)
		--: is(told, results.Told(notifiers.Abilities))
		local own = { has_answers = false, says_what_became_of_it = false } --: is(own, notifiers.Abilities)
		return results.later(tools, told, results.done(own))
	end, show = function(notification, told)
		--: is(notification, notifiers.Notification)
		--: is(told, results.Told(notifiers.Reaction))
		if #notification.text > MOST_TEXT then return results.later(tools, told, results.failed(("the text is longer than %d bytes"):format(MOST_TEXT))) end
		local steps = results.steps()
		-- There is no message without a text, but there is one without a title.
		local is_short = notification.text == ""
		local fields = { topic = topic.name, message = is_short and notification.title or notification.text, priority = PRIORITIES[notification.urgency] or 3 }
		--: is(fields, schema.Fields)
		if not is_short then fields.title = notification.title end
		send(tools, reach, topic, steps, "POST", topic.path .. "/", json.write({ is = "object", fields = fields }), told, function(answer)
			local id = schema.text(answer.id) or ""
			local reaction = { is = "handed on", take_back = function(done)
				local own = results.steps()
				send(tools, reach, topic, own, "DELETE", target_of(topic, "/" .. http.escape(id)), "", done, function() done(results.nothing) end)
				return own.running
			end } --: is(reaction, notifiers.HandedOn)
			told({ is = "done", value = reaction })
		end)
		return steps.running
	end }
end
--: is_function(M.notifier, { Tools, streams.Reach, Topic }, { notifiers.Notifier })

function M.notices(tools, reach, topic)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(topic, Topic)
	-- By which one the server knows it.
	local ids = weak_map() --: is(ids, Map(notices.Notice, String))
	return { follow = function(follower)
		--: is(follower, results.Follower(notices.Happening))
		local steady, is_stopped, last, has_been = results.steady(follower), false, nil, false
		--: is(last, Optional(String))
		local known = {} --: is(known, Map(String, notices.Notice))
		local stop = function() end
		--: is(stop, Function({}, {}))
		local function heard(line)
			--: is(line, String)
			local fields = schema.fields((json.read(line)))
			if not fields then return end
			local event, id = schema.text(fields.event), schema.text(fields.id)
			if not event or not id then return end
			if event == "open" then
				-- It gives what was sent since `last`, if it still has that.
				steady.started({ can_have_missed_some = has_been and last == nil })
				has_been = true
				return
			end
			if event ~= "message" and event ~= "message_delete" and event ~= "message_clear" then return end
			last = id
			local which = schema.text(fields.sequence_id) or id
			local before = known[which]
			if event ~= "message" then
				if not before then return end
				known[which] = nil
				if event == "message_delete" then return steady.heard({ is = "taken back", notice = before }) end
				return steady.heard({ is = "seen elsewhere", notice = before })
			end
			local priority = schema.number(fields.priority) or 3
			local title, message = schema.text(fields.title), schema.text(fields.message) or ""
			local notice = { sender_name = topic.name, title = title or message, text = title and message or "", urgency = priority < 3 and "low" or priority > 4 and "critical" or "normal", answers = {},
				sent_at_unix_seconds = schema.number(fields.time) or tools.unix_time(), choose = nil, dismiss = function(told)
					local steps = results.steps()
					send(tools, reach, topic, steps, "PUT", target_of(topic, "/" .. http.escape(which) .. "/clear"), "", told, function() told(results.nothing) end)
					return steps.running
				end, is_same_as = function(other) return ids[other] == which end }
			--: is(notice, notices.Notice)
			ids[notice], known[which] = which, notice
			if before then steady.heard({ is = "changed", notice = notice }) else steady.heard({ is = "came", notice = notice }) end
		end
		local again = function() end
		again = function()
			if is_stopped then return end
			local status, rest = 0, ""
			local own_stop = http.ask(tools, reach, { method = "GET", target = target_of(topic, "/json" .. (last and "?since=" .. http.escape(last) or "")), headers = headers_of(topic), body = "", silent_ms = SILENT_MS }, {
				head = function(head) status = head.status end, sent = nil, body = function(piece)
					rest = rest .. piece
					if status ~= 200 then return end
					while not is_stopped do
						local line, after = rest:match("^([^\n]*)\n(.*)$")
						if not line or not after then return end
						rest = after
						heard(line)
					end
				end, ended = function(ending)
					if is_stopped then return end
					steady.interrupted(status ~= 200 and status ~= 0 and why_not(status, rest) or ending.why)
					tools.wake(again, tools.now_ms() + AGAIN_MS)
				end })
			stop = function() own_stop() end
		end
		tools.wake(again, tools.now_ms())
		return { stop = function()
			is_stopped = true
			tools.wake(again, nil)
			stop()
		end }
	end }
end
--: is_function(M.notices, { Tools, streams.Reach, Topic }, { notices.Notices })

return M
