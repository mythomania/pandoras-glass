-- Any agent that speaks the Agent Client Protocol, version 1 (https://agentclientprotocol.com), over its standard input and output, as a session.Agent: such as `opencode acp`, `hermes acp` and
-- `gemini --acp`.
--
--   acp.open(tools, known, options, told) -> Running: an AcpAgent, once the program has said what it can do. known: agent_sessions.known's: the same one as for the agent's files, if those are
--     read too: then it goes on with sessions from there. options:
--     agent_sessions.kept's AgentBasics. Each session has a program of its own, so ending it ends all that it started. its_saved_sessions: only of use for an agent that has_resume and not has_load
--     acp_program_path, acp_program_words: what to start. people_call_it: no two agents have the same
--     version_said: of this program, which the agent is told
--   AcpAgent: acp_agent: without go_on if it can't go on with a session. It never has go_on_from, as version 1 doesn't have that. acp_saved_ones: nil if it doesn't list its sessions
--
-- The agent itself decides what it asks for, by its own settings: the protocol has no way to demand that it asks. A notice says in which of its modes it works, if it has any.
-- What it asks that isn't known here is refused, and a notice says so. How many tokens it took isn't in version 1, so its sessions have no find_usage.
-- What came in pieces is kept as one message once it's whole. The rest is kept until there's no more room.
local acp_abilities = require("agent_sessions.acp_abilities")
local acp_forms = require("agent_sessions.acp_forms")
local acp_items = require("agent_sessions.acp_items")
local acp_saved = require("agent_sessions.acp_saved")
local acp_updates = require("agent_sessions.acp_updates")
local json = require("web.json")
local kept = require("agent_sessions.kept")
local kept_programs = require("kept_programs.kept_program")
local known_ones = require("agent_sessions.known")
local results = require("results")
local rpc = require("net.rpc")
local rpc_talking = require("kept_programs.rpc_talking")
local running = require("agent_sessions.running")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")
local talking = require("kept_programs.talking")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Running = results.Running
--: local AcpAbilities = acp_abilities.AcpAbilities
--: local AcpOptions = acp_saved.AcpOptions
--: AcpAgent = { acp_agent = sessions.Agent, acp_saved_ones = Optional(sessions.SavedSessions) }
-- What one client told the agent, until it's known that the agent has it.
--: SentPrompt = { prompt_told = results.Told(sessions.Entry), prompt_is_settled = Boolean }
-- What the agent does with one text. has_it: whether it has said anything since
--: PromptTurn = { turn_entry = sessions.Entry, turn_message = kept_programs.KeptMessage, has_it = Boolean, is_cancelled = Boolean, turn_sent = Optional(SentPrompt), cancel_messages = List(kept_programs.KeptMessage) }
-- What is open. refusing: the ids of the options that refuse. asked_tool: the id of the tool that it's about. asks_permission: else it's another question
--: AcpQuestion = { asked_message = kept_programs.KeptMessage, asks_permission = Boolean, refusing = Set(String), asked_tool = String }
-- An answer that nobody has to think about.
--: DueAnswer = { due_key = String, due_text = String }
--: EarlyUpdate = { early_update = Fields, update_message = kept_programs.KeptMessage }

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE = {} --: is(NONE, Fields)
local MOST_JUNK, WAITS_FOR_IDLE_MS = 100, 5000
local NO_METHOD, CANCELLED = -32601, -32800
local BEGINNINGS = { ["session/new"] = true, ["session/load"] = true, ["session/resume"] = true }
--: is(BEGINNINGS, Set(String))
-- Why the agent stopped, where it isn't simply done.
local STOPPED_FOR = {
	max_tokens = "The answer was cut off, as it got too long",
	max_turn_requests = "It stopped, as it had asked its model too often for one text",
	refusal = "The agent refused to go on",
} --: is(STOPPED_FOR, Map(String, String))

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })
local nothing_heard = function() end --: is(nothing_heard, results.Told(results.Nothing))

function M.open(tools, known, options, told_agent)
	--: is(tools, results.Tools); is(known, known_ones.Known); is(options, AcpOptions); is(told_agent, results.Told(AcpAgent))
	local directory, title = options.works_in, options.people_call_it
	local kind = "acp " .. title
	-- The entries from before those that this process goes on with, by the id of the program.
	local earlier_of = {}
	--: is(earlier_of, Map(String, running.ListEntries))

	local function attach(program, told)
		--: is(program, kept_programs.KeptProgram); is(told, results.Told(kept.RunningSession))
		local note = fields_of((json.read(program.program_note))) or NONE
		local before, beginning = kept.earlier_in(note), kept.beginning(tools, program, told)
		local how_it_is, is_there, was_asked_to_end, lost_count = "runs", false, false, 0 --: is(how_it_is, kept.HowItIs)
		local has_introduced, has_begun, is_ready, abilities = false, false, false, nil --: is(abilities, Optional(AcpAbilities))
		local early, open, due, junk, delegated_to = {}, {}, {}, {}, {}
		--: is(delegated_to, Set(String))
		--: is(early, List(EarlyUpdate)); is(open, Map(String, AcpQuestion)); is(due, List(DueAnswer)); is(junk, List(Number))
		local session_id, live, updates, turn, last_entry = nil, nil, nil, nil, nil
		--: is(session_id, Optional(String)); is(live, Optional(running.Live)); is(updates, Optional(acp_updates.AcpUpdates)); is(turn, Optional(PromptTurn)); is(last_entry, Optional(sessions.Entry))
		local rpc_talk = nil --: is(rpc_talk, Optional(rpc_talking.RpcTalk))

		local function drop(numbers, stand_in)
			--: is(numbers, List(Number)); is(stand_in, Optional(String))
			if stand_in and rpc_talk then return rpc_talk.program_talk.drop_heard(numbers, stand_in) end
			for _, one in ipairs(numbers) do junk[#junk + 1] = one end
			if #junk < MOST_JUNK or not rpc_talk then return end
			rpc_talk.program_talk.drop_heard(junk, nil)
			junk = {}
		end
		--: is_function(drop, { List(Number), Optional(String) }, {})
		local function may_be_lost(message)
			--: is(message, kept_programs.KeptMessage)
			if rpc_talk then rpc_talk.program_talk.may_be_lost(message.message_number, #message.message_text) end
		end
		--: is_function(may_be_lost, { kept_programs.KeptMessage }, {})
		local function add_notice(what, message, text, is_trouble)
			--: is(what, String); is(message, kept_programs.KeptMessage); is(text, String); is(is_trouble, Boolean)
			if live and session_id then live.add(known.notice({ session = session_id, id = ("%s %d"):format(what, message.message_number), at_unix_seconds = message.told_at_unix_seconds }, text, is_trouble)) end
		end
		--: is_function(add_notice, { String, kept_programs.KeptMessage, String, Boolean }, {})

		local function settle(sent, result)
			--: is(sent, SentPrompt); is(result, results.Result(sessions.Entry))
			if sent.prompt_is_settled then return end
			sent.prompt_is_settled = true
			sent.prompt_told(result)
		end
		--: is_function(settle, { SentPrompt, results.Result(sessions.Entry) }, {})
		local function agent_has_it()
			local own = turn
			if not own or own.has_it then return end
			own.has_it = true
			local sent = own.turn_sent
			if sent then settle(sent, results.done(own.turn_entry)) end
		end
		--: is_function(agent_has_it, {}, {})

		local function will_answer(key, text) due[#due + 1] = { due_key = key, due_text = text } end
		--: is_function(will_answer, { String, String }, {})
		local function give_up(key, own)
			--: is(key, String); is(own, AcpQuestion)
			for _, one in ipairs(due) do if one.due_key == key then return end end
			will_answer(key, rpc_talking.reply(key, own.asks_permission and object({ outcome = object({ outcome = "cancelled" }) }) or object({ action = "cancel" })))
		end
		--: is_function(give_up, { String, AcpQuestion }, {})
		-- In the order in which they were asked, so that every client makes the same.
		local function give_up_all()
			local keys = {}
			--: is(keys, List(String))
			for key in pairs(open) do keys[#keys + 1] = key end
			table.sort(keys, function(a, b)
				local first, second = open[a], open[b]
				return first ~= nil and second ~= nil and first.asked_message.message_number < second.asked_message.message_number
			end)
			for _, key in ipairs(keys) do
				local own = open[key]
				if own then give_up(key, own) end
			end
		end
		--: is_function(give_up_all, {}, {})

		local function cancel(hear)
			--: is(hear, results.Told(results.Nothing))
			local talk = rpc_talk
			if not talk then return end
			talk.program_talk.say_message(function()
				local id, own = session_id, turn
				if not id or not own then return nil, "it doesn't work" end
				if own.is_cancelled then return nil, "it was stopped already" end
				return rpc_talking.note("session/cancel", { sessionId = id }), nil
			end, hear)
		end
		--: is_function(cancel, { results.Told(results.Nothing) }, {})

		local own_talk = { hears_while_working = false, send_text = function(text, hear)
			--: is(hear, results.Told(sessions.Entry))
			local talk, id = rpc_talk, session_id
			if not talk or not id or not live or live.is_ended() or was_asked_to_end then return results.later(tools, hear, results.failed("the session has ended")) end
			if not json.is_utf8(text) then return results.later(tools, hear, results.failed("the text isn't valid UTF-8")) end
			local sent, is_wanted, is_busy = { prompt_told = hear, prompt_is_settled = false }, true, false --: is(sent, SentPrompt)
			talk.ask_program(function()
				if not is_wanted then return nil, NONE, "" end
				is_busy = turn ~= nil
				if is_busy then return nil, NONE, "" end
				local content = { object({ type = "text", text = text }) } --: is(content, List(Json))
				return "session/prompt", { sessionId = id, prompt = { is = "list", items = content } }, ""
			end, function(result)
				if not is_wanted then return settle(sent, { is = "stopped" }) end
				if is_busy then return settle(sent, { is = "not now", why = "it's working, and hears nothing until it's done" }) end
				if result.is ~= "done" then return settle(sent, result) end
				-- If it isn't settled by now, the turn that runs is its own.
				local own = turn
				if sent.prompt_is_settled or not own then return end
				own.turn_sent = sent
				if own.has_it then settle(sent, results.done(own.turn_entry)) end
			end, function(_, failure)
				local entry = last_entry
				if failure or not entry then return settle(sent, results.failed(failure and acp_abilities.why_failed(failure, abilities) or "it isn't known whether the agent got it")) end
				settle(sent, results.done(entry))
			end)
			return { stop = function() is_wanted = false end }
		end, stop_working = function(hear)
			--: is(hear, results.Told(results.Nothing))
			local own = live
			if not own or own.is_ended() then return results.later(tools, hear, results.nothing) end
			cancel(nothing_heard)
			return own.wait_until_idle(hear)
		end, end_session = function(hear)
			--: is(hear, results.Told(results.Nothing))
			local own, is_over = live, false
			local function leave()
				if is_over then return end
				is_over = true
				kept.end_program(program, hear)
			end
			--: is_function(leave, {}, {})
			was_asked_to_end = true
			if own and turn and how_it_is == "runs" then
				cancel(nothing_heard)
				own.wait_until_idle(function() leave() end)
				tools.wake(leave, tools.now_ms() + WAITS_FOR_IDLE_MS)
			else leave() end
			return { stop = function() end }
		end } --: is(own_talk, sessions.Talk)

		local function hear_update(update, message)
			--: is(update, Fields); is(message, kept_programs.KeptMessage)
			if updates and updates.hear_update(update, message) then agent_has_it() end
		end
		--: is_function(hear_update, { Fields, kept_programs.KeptMessage }, {})

		local function begin_session(id, from_before)
			--: is(id, String); is(from_before, Optional(running.ListEntries))
			local own = running.new({ tools = tools, known = known, id = id, about = { program_name = title, title = text_of(note.title), directory = directory }, earlier = from_before, talk = own_talk })
			session_id, live = id, own
			updates = acp_updates.new(own, known, id, { drop_updates = drop, may_lose_update = function(number, count_bytes) if rpc_talk then rpc_talk.program_talk.may_be_lost(number, count_bytes) end end, is_said_now = function() return is_ready end })
		end
		--: is_function(begin_session, { String, Optional(running.ListEntries) }, {})

		local function begin_if_it_can()
			local own = live
			if not own or not is_ready or not is_there or beginning.was_told() then return end
			if lost_count > 0 then own.lose("the beginning of what was said since the session began to run", ("there was no more room for it (%d messages)"):format(lost_count)) end
			local both = { session = own.session, permissions = own.permissions } --: is(both, sessions.Started)
			beginning.has_now_begun(both, function() return how_it_is end)
		end
		--: is_function(begin_if_it_can, {}, {})

		local function hear_beginning(value, message)
			--: is(value, Fields); is(message, kept_programs.KeptMessage)
			if not session_id then
				local id = text_of(value.sessionId)
				if not id then return beginning.fail_to_begin(results.failed("the agent didn't say which session it began")) end
				begin_session(id, nil)
			end
			-- What a loaded session was still doing when it was saved, nobody says any more.
			if updates then updates.finish_tools("unknown") end
			is_ready = true
			if updates then updates.hear_mode(value, message) end
			local all = early
			early = {}
			for _, one in ipairs(all) do hear_update(one.early_update, one.update_message) end
			begin_if_it_can()
		end
		--: is_function(hear_beginning, { Fields, kept_programs.KeptMessage }, {})

		local function hear_end_of_turn(value, failure, message)
			--: is(value, Fields); is(failure, Optional(rpc.Failure)); is(message, kept_programs.KeptMessage)
			local own = turn
			if not own then return end
			local reason = text_of(value.stopReason) or "nothing"
			last_entry, turn = own.turn_entry, nil
			if updates then updates.finish_tools(reason == "cancelled" and "stopped" or "unknown") end
			if failure then add_notice("end", message, "It failed: " .. acp_abilities.why_failed(failure, abilities), true)
			elseif reason == "cancelled" then add_notice("end", message, "It was stopped", false)
			elseif reason ~= "end_turn" then add_notice("end", message, STOPPED_FOR[reason] or "It stopped, and says why in a way that isn't known here: " .. reason, true) end
			-- What it asked for that text is of no use to it any more.
			give_up_all()
			-- In this order, as a text without its end would seem to be worked on still.
			may_be_lost(own.turn_message)
			for _, one in ipairs(own.cancel_messages) do may_be_lost(one) end
			may_be_lost(message)
			if live then live.set_working(false) end
		end
		--: is_function(hear_end_of_turn, { Fields, Optional(rpc.Failure), kept_programs.KeptMessage }, {})

		local function ask_permission(key, given, message)
			--: is(key, String); is(given, Fields); is(message, kept_programs.KeptMessage)
			local own = live
			local all = updates
			if not own or not all then return end
			local update = fields_of(given.toolCall) or NONE
			local tool, ways, refusing, not_known, refuses_once = all.tool_so_far(update), {}, {}, {}, nil
			--: is(ways, List(running.WaySaid)); is(refusing, Set(String)); is(not_known, List(String)); is(refuses_once, Optional(String))
			local function choose(option, hear)
				--: is(option, String); is(hear, results.Told(results.Nothing))
				if rpc_talk then rpc_talk.answer_question(key, function() return object({ outcome = object({ outcome = "selected", optionId = option }) }), "" end, hear) end
			end
			--: is_function(choose, { String, results.Told(results.Nothing) }, {})
			for _, one in ipairs(items_of(given.options) or {}) do
				local about = fields_of(one) or NONE
				local option, does = text_of(about.optionId), text_of(about.kind)
				if option then
					local name = text_of(about.name) or option
					if does == "allow_once" or does == "allow_always" then ways[#ways + 1] = { way_allows = name, way_is_once = does == "allow_once", say_way = function(hear) choose(option, hear) end }
					elseif does == "reject_once" or does == "reject_always" then
						refusing[option] = true
						if does == "reject_once" then refuses_once = refuses_once or option end
					else not_known[#not_known + 1] = name end
				end
			end
			local why = acp_items.explained(tool) or ""
			if #not_known > 0 then why = why .. "\nThe agent also offers what isn't known here: " .. table.concat(not_known, ", ") end
			local refusal, session = refuses_once, text_of(given.sessionId)
			open[key] = { asked_message = message, asks_permission = true, refusing = refusing, asked_tool = text_of(update.toolCallId) or "" }
			own.ask_permission(key, { asks_to = acp_items.doing(tool), asks_because = why ~= "" and why or nil, asked_by = session ~= session_id and "a session that was delegated to" or nil, reason_is_heard = false, said_ways = ways, say_refusal = function(_, hear)
				-- If it can't be refused just this once, what it does is stopped, as nobody asked to refuse it for good.
				if refusal then choose(refusal, hear) else cancel(hear) end
			end })
		end
		--: is_function(ask_permission, { String, Fields, kept_programs.KeptMessage }, {})

		local function hear_question(question)
			--: is(question, rpc_talking.HeardQuestion)
			local name, key, message = question.question_name, question.question_key, question.question_message
			local own = live
			if own and name == "session/request_permission" then
				agent_has_it()
				ask_permission(key, question.question_params, message)
			else
				local form = own and name == "elicitation/create" and acp_forms.read(message.message_text)
				if own and form then
					agent_has_it()
					open[key] = { asked_message = message, asks_permission = false, refusing = {}, asked_tool = "" }
					local function say(make, hear)
						--: is(make, Function({}, { Optional(Json), String })); is(hear, results.Told(results.Nothing))
						if rpc_talk then rpc_talk.answer_question(key, make, hear) end
					end
					--: is_function(say, { Function({}, { Optional(Json), String }), results.Told(results.Nothing) }, {})
					own.ask_question(key, form.form_questions, function(answers, hear)
						local content, why = form.fill_form(answers)
						if not content then return hear(results.failed(why)) end
						say(function() return object({ action = "accept", content = object(content) }), "" end, hear)
					end, function(hear) say(function() return object({ action = "decline" }), "" end, hear) end)
				else
					will_answer(key, rpc_talking.refusal(key, NO_METHOD, "this can't be answered here"))
					add_notice("question", message, "The agent asked something that isn't known here, and it was refused: " .. name .. " " .. json.write(object(question.question_params)), true)
					may_be_lost(message)
				end
			end
			local asked = open[key]
			if asked and turn and turn.is_cancelled then give_up(key, asked) end
		end
		--: is_function(hear_question, { rpc_talking.HeardQuestion }, {})

		local function hear_answered(key, message)
			--: is(key, String); is(message, kept_programs.KeptMessage)
			local own = open[key]
			open[key] = nil
			for i, one in ipairs(due) do
				if one.due_key == key then
					table.remove(due, i)
					break
				end
			end
			if own then
				local said = fields_of((fields_of((json.read(message.message_text))) or NONE).result) or NONE
				local option = text_of((fields_of(said.outcome) or NONE).optionId)
				if option and own.refusing[option] then
					-- Only this says why the tool failed.
					if updates then updates.was_refused(own.asked_tool) end
					may_be_lost(own.asked_message)
					may_be_lost(message)
				else drop({ own.asked_message.message_number, message.message_number }, nil) end
			else may_be_lost(message) end
			if live then live.settle(key) end
		end
		--: is_function(hear_answered, { String, kept_programs.KeptMessage }, {})

		local function next_due(number)
			--: is(number, Number)
			local first = due[1]
			if first then return first.due_text end
			if not has_introduced then return rpc_talking.request(number, "initialize", acp_abilities.introduction(options.version_said)) end
			local can = abilities
			if not can or has_begun then return nil end
			local how = { cwd = directory, mcpServers = { is = "list", items = {} } } --: is(how, Fields)
			if not before then return rpc_talking.request(number, "session/new", how) end
			how.sessionId = before.began_with_session
			return rpc_talking.request(number, can.has_load and "session/load" or "session/resume", how)
		end
		--: is_function(next_due, { Number }, { Optional(String) })

		rpc_talk = rpc_talking.new(tools, options.random_bytes, program, { said_request = function(request)
			local name, message = request.request_name, request.request_message
			if name == "initialize" then has_introduced = true
			elseif BEGINNINGS[name] then
				has_begun = true
				local id = text_of(request.request_params.sessionId)
				-- What it loads, it says all anew.
				if id then begin_session(id, name == "session/resume" and before and (earlier_of[program.kept_id] or kept.earlier(tools, known, options.its_saved_sessions, id, before.last_entry_id)) or nil) end
			elseif name == "session/prompt" then
				local own, all, texts = live, updates, {}
				--: is(texts, List(String))
				for i, one in ipairs(items_of(request.request_params.prompt) or {}) do texts[i] = acp_items.text_of(fields_of(one) or NONE) end
				if not own or not all then return end
				turn = { turn_entry = all.person_says(table.concat(texts, "\n"), message), turn_message = message, has_it = false, is_cancelled = false, cancel_messages = {} }
				own.set_working(true)
			end
		end, said_note = function(name, _, message)
			local own = turn
			if name ~= "session/cancel" or not own then return may_be_lost(message) end
			own.is_cancelled = true
			own.cancel_messages[#own.cancel_messages + 1] = message
			-- "the Client MUST respond to all pending session/request_permission requests" then.
			give_up_all()
		end, heard_answer = function(request, value, failure, message)
			--: is(failure, Optional(rpc.Failure))
			local name = request.request_name
			if name == "initialize" then
				local can, why = nil, nil --: is(can, Optional(AcpAbilities)); is(why, Optional(String))
				if failure then why = failure.message else can, why = acp_abilities.of_answer(value) end
				if can and before and not can.has_load and not can.has_resume then can, why = nil, "the agent can't go on with a session" end
				if not can then return beginning.fail_to_begin(results.failed(why or "it didn't say what it can do")) end
				abilities = can
			elseif BEGINNINGS[name] then
				if failure then return beginning.fail_to_begin(results.failed(acp_abilities.why_failed(failure, abilities))) end
				hear_beginning(fields_of(value) or NONE, message)
			elseif name == "session/prompt" then hear_end_of_turn(fields_of(value) or NONE, failure, message) end
		end, heard_note = function(name, params, message)
			if name == "$/cancel_request" then
				local key = json.write(params.requestId or "")
				if open[key] then will_answer(key, rpc_talking.refusal(key, CANCELLED, "the agent doesn't ask it any more")) end
			elseif name == "session/update" then
				local id, update = text_of(params.sessionId), fields_of(params.update) or NONE
				if not live then
					early[#early + 1] = { early_update = update, update_message = message }
					return
				end
				if id == session_id then return hear_update(update, message) end
				if id and not delegated_to[id] then
					delegated_to[id] = true
					add_notice("delegated", message, "The agent has another session work for it. What that one says isn't shown here: " .. id, false)
					return may_be_lost(message)
				end
			end
			drop({ message.message_number }, nil)
		end, heard_question = hear_question, question_answered = hear_answered, heard_broken = function(message)
			if live and session_id then live.add(known.unknown({ session = session_id, id = ("line %d"):format(message.message_number) }, "a broken line", message.message_text)) end
			may_be_lost(message)
		end, next_due = next_due, heard_those_before = function(lost, is_ended)
			lost_count = lost
			if is_ended then return end
			is_there = true
			begin_if_it_can()
			beginning.wait_for_it()
		end, waits_in_vain = function()
			if live and session_id then live.add(known.notice({ session = session_id, id = "no room" }, "The agent has to wait, as there's no more room for what it says", true)) end
		end, has_ended = function(ending)
			how_it_is = ending and "ended" or "lost"
			local own = turn
			turn = nil
			-- What it had said by then is there, even if it isn't whole.
			if updates then updates.finish_tools("unknown") end
			if live then live.end_it(kept.why_ended(ending)) end
			local sent = own and own.turn_sent
			if sent then settle(sent, { is = "unclear", why = "the program ended before it said whether it got that" }) end
			is_there = ending ~= nil
			begin_if_it_can()
			beginning.ends_early(ending)
		end })
	end
	--: is(attach, kept.Attach)
	local running_ones = kept.new(tools, options.runs_among, kind, directory, attach)

	local function program_for(id, own_kind, note, lives_on)
		--: is(id, String); is(own_kind, String); is(note, Fields); is(lives_on, Boolean)
		return { kept_id = id, program_kind = own_kind, program_note = json.write_any(object(note)), runs_in_directory = directory, program_path = options.acp_program_path, program_words = options.acp_program_words, program_variables = options.program_environment, message_framing = "lines", lives_on = lives_on }
	end
	--: is_function(program_for, { String, String, Fields, Boolean }, { kept_programs.NewProgram })
	local reading = acp_saved.new(tools, known, options, function()
		local own_kind = kind .. ", for reading"
		return program_for(own_kind .. " " .. talking.random_name(options.random_bytes), own_kind, {}, false)
	end)

	local function start(before, listed, session_title, told)
		--: is(before, Optional(kept.FromBefore)); is(listed, Optional(running.ListEntries)); is(session_title, Optional(String)); is(told, results.Told(sessions.Started))
		local note = { title = session_title } --: is(note, Fields)
		if before then kept.note_earlier(note, before) end
		-- By the id of the session where it's known, so that two that go on with the same one at once start it once.
		local id = kind .. " " .. (before and before.began_with_session or "new " .. talking.random_name(options.random_bytes))
		earlier_of[id] = listed
		return running_ones.start_session_program(program_for(id, kind, note, true), told)
	end
	--: is_function(start, { Optional(kept.FromBefore), Optional(running.ListEntries), Optional(String), results.Told(sessions.Started) }, { Running })

	local function go_on(says_all_anew, session, told)
		--: is(says_all_anew, Boolean); is(session, sessions.Session); is(told, results.Told(sessions.Started))
		local id = known.session_id(session)
		if not id then return results.later(tools, told, results.failed("this isn't a session of " .. title)) end
		local steps = results.steps()
		steps.now(running_ones.end_or_find(id, function(found)
			if found.is ~= "done" then return told(found) end
			local there = found.value
			if there then return told(results.done(there)) end
			if says_all_anew then return steps.now(start({ began_with_session = id, last_entry_id = "" }, nil, session.about.title, told)) end
			steps.now(kept.until_now(tools, known, session, id, function(before, listed)
				if before.is ~= "done" then return told(before) end
				steps.now(start(before.value, listed, session.about.title, told))
			end))
		end))
		return steps.running
	end
	--: is_function(go_on, { Boolean, sessions.Session, results.Told(sessions.Started) }, { Running })

	return reading.read_abilities(function(result)
		if result.is ~= "done" then return told_agent(result) end
		local can = result.value
		local goes_on = nil --: is(goes_on, Optional(Function({ sessions.Session, results.Told(sessions.Started) }, { Running })))
		if can.has_load or can.has_resume then goes_on = function(session, told) return go_on(can.has_load, session, told) end end
		local own = { acp_agent = { start_session = function(told) return start(nil, nil, nil, told) end, list_running = function(told) return running_ones.list_kept(told) end, go_on = goes_on }, acp_saved_ones = can.has_listing and reading.saved_sessions or nil } --: is(own, AcpAgent)
		told_agent(results.done(own))
	end)
end
--: is_function(M.open, { results.Tools, known_ones.Known, AcpOptions, results.Told(AcpAgent) }, { Running })

return M
