-- Codex as a session.Agent, through its app server (net.codex).
--
--   codex(options) -> a session.Agent. options:
--     tools, known: agent_sessions.known's
--     connect(answer_slowly, hear, lost) -> net.codex's Connection to a new `codex app-server`: a session has one of its own, so ending it ends all that it started
--     directory: where it works, as an absolute path. model_name: nil: what its settings say
--
-- It begins in Codex's own sandbox, for reading only, and asks for all that needs more. The settings of whoever runs it can still have rules that allow commands beforehand.
-- What it asks in other ways, such as for an MCP server, is refused, and a notice says so.
local codex = require("services.codex")
local items = require("agent_sessions.codex_items")
local json = require("web.json")
local known_ones = require("agent_sessions.known")
local outcomes = require("services.outcomes")
local results = require("results")
local rpc = require("net.rpc")
local running = require("agent_sessions.running")
local schema = require("net.schema")
local services = require("net.service")
local sessions = require("agent_sessions.session")

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Running = results.Running
--: Connect = Function({ Function({ rpc.SlowQuestion }, { Boolean }), Function({ String, Fields }, {}), Function({ String }, {}) }, { services.Connection })
--: Options = { tools = results.Tools, known = known_ones.Known, connect = Connect, directory = String, model_name = Optional(String) }
-- The thread to go on with, or to begin another one with, up to the turn `up_to`.
--: From = { resumes = Optional(String), up_to = Optional(String), earlier = Optional(Function({ results.Told(results.Part(sessions.Entry)) }, { Running })), earlier_usage = Optional(sessions.Usage) }
-- turn: which one runs. entries: what was told of it, by the id of the item
--: Thread = { id = String, live = running.Live, turn = Optional(String), entries = Map(String, sessions.Entry), last = Optional(sessions.Entry) }
--: Sent = { told = results.Told(sessions.Entry), is_over = Boolean }
--: Early = { name = String, given = Fields }

local fields_of, items_of, text_of, number_of = schema.fields, schema.items, schema.text, schema.number
local NONE = {} --: is(NONE, Fields)
local STARTING_MS, ENDING_MS = 60000, 5000
local GONE = "the program has ended"

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })

return function(options)
	--: is(options, Options)
	local tools, known = options.tools, options.known
	local live_ones = {}
	--: is(live_ones, Map(String, Boolean))

	local function start(from, told)
		--: is(from, From)
		--: is(told, results.Told(sessions.Started))
		local resumes = from.resumes
		if resumes and not from.up_to and live_ones[resumes] then return results.later(tools, told, results.failed("it runs already")) end
		local threads, sent, used, main, is_told, count = {}, {}, {}, nil, false, 0
		--: is(threads, Map(String, Thread)); is(sent, Map(String, Sent)); is(used, Map(String, sessions.Usage)); is(main, Optional(Thread))
		local connection = nil
		--: is(connection, Optional(services.Connection))
		local early = {}
		--: is(early, List(Early))

		local function finish(result)
			--: is(result, results.Result(sessions.Started))
			if is_told then return end
			is_told = true
			told(result)
		end
		--: is_function(finish, { results.Result(sessions.Started) }, {})
		local function close()
			local own = connection
			if own and own.close then own.close() end
		end
		--: is_function(close, {}, {})

		local function find_usage(hear)
			--: is(hear, results.Told(sessions.Usage))
			local all, before = { input_tokens = 0, cached_input_tokens = 0, output_tokens = 0 }, from.earlier_usage
			--: is(all, sessions.Usage)
			for _, one in pairs(used) do
				all.input_tokens, all.cached_input_tokens, all.output_tokens = all.input_tokens + one.input_tokens, all.cached_input_tokens + one.cached_input_tokens, all.output_tokens + one.output_tokens
			end
			-- It goes on counting, but not for what was delegated before.
			if before and before.input_tokens > all.input_tokens then all = before end
			return results.later(tools, hear, results.done(all))
		end
		--: is_function(find_usage, { results.Told(sessions.Usage) }, { Running })

		local talk = { send_text = function(text, hear)
			--: is(hear, results.Told(sessions.Entry))
			local own, thread = connection, main
			if not own or not thread or thread.live.is_ended() then return results.later(tools, hear, results.failed("the session has ended")) end
			if not json.is_utf8(text) then return results.later(tools, hear, results.failed("the text isn't valid UTF-8")) end
			count = count + 1
			local steps, number = results.steps(), ("message %d"):format(count)
			local one = { told = hear, is_over = false } --: is(one, Sent)
			sent[number] = one
			local input = { object({ type = "text", text = text }) } --: is(input, List(Json))
			local function fail(outcome)
				--: is(outcome, services.Outcome)
				-- It's told once the message is there.
				if one.is_over or outcome.is == "answer" then return end
				one.is_over, sent[number] = true, nil
				hear(outcomes.trouble(outcome, true))
			end
			--: is_function(fail, { services.Outcome }, {})
			local function begin()
				steps.now(codex.turn_start(own, { threadId = thread.id, input = input, clientUserMessageId = number }, function(_, outcome) fail(outcome) end))
			end
			--: is_function(begin, {}, {})
			local turn = thread.turn
			if turn then
				steps.now(codex.turn_steer(own, { threadId = thread.id, input = input, expectedTurnId = turn, clientUserMessageId = number }, function(_, outcome)
					-- It ended in the meantime.
					local was_refused = outcome.is == "refused"
					if was_refused and thread.turn ~= turn then begin() else fail(outcome) end
				end))
			else begin() end
			return steps.running
		end, stop_working = function(hear)
			--: is(hear, results.Told(results.Nothing))
			local own, thread = connection, main
			if not own or not thread or thread.live.is_ended() then return results.later(tools, hear, results.nothing) end
			local turn = thread.turn
			if turn then codex.turn_interrupt(own, { threadId = thread.id, turnId = turn }, function() end) end
			return thread.live.wait_until_idle(hear)
		end, end_session = function(hear)
			--: is(hear, results.Told(results.Nothing))
			local own, thread = connection, main
			if not own or not thread or thread.live.is_ended() then return results.later(tools, hear, results.nothing) end
			local turn, is_over = thread.turn, false
			local function leave()
				if is_over then return end
				is_over = true
				close()
				hear(results.nothing)
			end
			if turn then codex.turn_interrupt(own, { threadId = thread.id, turnId = turn }, function() end) end
			thread.live.wait_until_idle(function() leave() end)
			tools.wake(leave, tools.now_ms() + ENDING_MS)
			return { stop = function() end }
		end } --: is(talk, sessions.Talk)

		local function add_thread(id, about, own_talk)
			--: is(id, String)
			--: is(about, sessions.About)
			--: is(own_talk, sessions.Talk)
			local is_main = own_talk == talk
			local thread = { id = id, entries = {}, live = running.new({ tools = tools, known = known, id = id, about = about, earlier = is_main and from.earlier or nil, find_usage = is_main and find_usage or function(hear)
				--: is(hear, results.Told(sessions.Usage))
				local none = { input_tokens = 0, cached_input_tokens = 0, output_tokens = 0 } --: is(none, sessions.Usage)
				return results.later(tools, hear, results.done(used[id] or none))
			end, talk = own_talk }) } --: is(thread, Thread)
			threads[id] = thread
			return thread
		end
		--: is_function(add_thread, { String, sessions.About, sessions.Talk }, { Thread })
		local function no_talk(hear)
			--: is(hear, results.Told(T))
			return results.later(tools, hear, results.failed("it only hears who delegated to it"))
		end
		--: is_function(no_talk, { results.Told(T) }, { Running })
		-- One that isn't known yet was delegated to.
		local function thread_of(id)
			--: is(id, String)
			local others = { send_text = function(_, hear) return no_talk(hear) end, stop_working = function(hear) return no_talk(hear) end, end_session = function(hear) return no_talk(hear) end } --: is(others, sessions.Talk)
			return threads[id] or add_thread(id, { program_name = "Codex", directory = options.directory }, others)
		end
		--: is_function(thread_of, { String }, { Thread })
		local function find_session(id)
			--: is(id, String)
			return sessions.only_reading(thread_of(id).live.session)
		end
		--: is_function(find_session, { String }, { Optional(sessions.Session) })

		local function hear_item(thread, item, is_done)
			--: is(thread, Thread)
			--: is(item, Fields)
			--: is(is_done, Boolean)
			local id, at = text_of(item.id) or "", number_of(item.startedAtMs)
			local place = { session = thread.id, id = id, at_unix_seconds = at and at / 1000 } --: is(place, known_ones.Id)
			-- Only what is done can change after it's there.
			if not is_done and not items.doing(item, find_session) then return end
			local entry = items.entry(known, place, item, find_session)
			if not entry then return end
			if thread.entries[id] then thread.live.change(entry) else thread.live.add(entry) end
			thread.entries[id], thread.last = entry, entry
			local number = text_of(item.clientId)
			local mine = number and sent[number]
			if number and mine and not mine.is_over then
				mine.is_over, sent[number] = true, nil
				mine.told(results.done(entry))
			end
		end
		--: is_function(hear_item, { Thread, Fields, Boolean }, {})

		local function hear_end_of_turn(thread, turn)
			--: is(thread, Thread)
			--: is(turn, Fields)
			local id, status = text_of(turn.id) or "", text_of(turn.status)
			local last = thread.last
			local text = last and last.is == "text" and last
			if status == "failed" then
				local why = fields_of(turn.error) or NONE
				thread.live.add(known.notice({ session = thread.id, id = "end " .. id }, text_of(why.message) or "It failed", true))
			elseif status == "interrupted" then thread.live.add(known.notice({ session = thread.id, id = "end " .. id }, "It was stopped", false))
			elseif text then thread.live.change(known.with_point(text, id)) end
			thread.turn, thread.last, thread.entries = nil, nil, {}
			thread.live.set_working(false)
		end
		--: is_function(hear_end_of_turn, { Thread, Fields }, {})

		local function hear(name, given)
			--: is(name, String)
			--: is(given, Fields)
			local id = text_of(given.threadId)
			if not id then return end
			-- The session itself is only known once its beginning was answered.
			if not main then
				local one = { name = name, given = given } --: is(one, Early)
				early[#early + 1] = one
				return
			end
			local thread = thread_of(id)
			if name == "turn/started" then
				thread.turn = text_of((fields_of(given.turn) or NONE).id)
				thread.live.set_working(true)
			elseif name == "turn/completed" then hear_end_of_turn(thread, fields_of(given.turn) or NONE)
			elseif name == "item/started" or name == "item/completed" then hear_item(thread, fields_of(given.item) or NONE, name == "item/completed")
			elseif name == "item/agentMessage/delta" or name == "item/plan/delta" then thread.live.writing(false, text_of(given.delta) or "")
			elseif name == "item/reasoning/summaryTextDelta" or name == "item/reasoning/textDelta" then thread.live.writing(true, text_of(given.delta) or "")
			elseif name == "serverRequest/resolved" then for _, one in pairs(threads) do one.live.settle(json.write(given.requestId or "")) end
			elseif name == "thread/tokenUsage/updated" then
				local all = fields_of((fields_of(given.tokenUsage) or NONE).total) or NONE
				used[id] = { input_tokens = number_of(all.inputTokens) or 0, cached_input_tokens = number_of(all.cachedInputTokens) or 0, output_tokens = number_of(all.outputTokens) or 0 }
			elseif name == "model/rerouted" then
				count = count + 1
				thread.live.add(known.notice({ session = id, id = ("notice %d"):format(count) }, "Another model answers: " .. (text_of(given.toModel) or "?"), false))
			end
		end
		--: is_function(hear, { String, Fields }, {})

		local function answer_slowly(question)
			--: is(question, rpc.SlowQuestion)
			local name, given, thread = question.method, question.params, main
			if not thread then return false end
			-- Whoever started the session is asked, also for what it delegated.
			local key, asks = json.write(question.id), thread_of(text_of(given.threadId) or thread.id)
			local why, who = text_of(given.reason), asks ~= thread and "a session that was delegated to" or nil
			local function say(value)
				--: is(value, Fields)
				if thread.live.is_ended() then return GONE end
				question.answer(object(value))
				return nil
			end
			--: is_function(say, { Fields }, { Optional(String) })
			if name == "item/commandExecution/requestApproval" or name == "item/fileChange/requestApproval" then
				local entry, command = asks.entries[text_of(given.itemId) or ""], text_of(given.command)
				local does = { is = "other", name = "something that Codex doesn't describe", given = json.write(object(given)) } --: is(does, sessions.Doing)
				if name == "item/fileChange/requestApproval" then
					local action = entry and entry.is == "action" and entry
					if action then does = action.does end
				elseif command and given.networkApprovalContext == nil and (given.kind == nil or given.kind == "command") then does = { is = "runs", command = command, directory = items.directory(text_of(given.cwd)) }
				else does = { is = "other", name = given.networkApprovalContext ~= nil and "use the network" or "more for a command", given = json.write(object(given)) } end
				local decisions, covers = items_of(given.availableDecisions), nil
				--: is(covers, Optional(String))
				for _, one in ipairs(decisions or {}) do if one == "acceptForSession" then covers = "the same command" end end
				if name == "item/fileChange/requestApproval" then covers = "changes to the same files" end
				thread.live.ask_permission(key, does, why, who, function(answer)
					local trouble = say({ decision = answer.is == "allow" and "accept" or answer.is == "allow alike" and "acceptForSession" or "decline" })
					-- It has no place for a reason, so that is said to it.
					local reason = answer.is == "refuse" and answer.why or ""
					if not trouble and reason ~= "" then talk.send_text(reason, function() end) end
					return trouble
				end, covers)
				return true
			end
			if name == "item/permissions/requestApproval" then
				local wanted = given.permissions or object({})
				thread.live.ask_permission(key, { is = "other", name = "more permissions", given = json.write(wanted) }, why, who, function(answer)
					if answer.is == "refuse" then return say({ permissions = object({}), scope = "turn" }) end
					return say({ permissions = wanted, scope = answer.is == "allow" and "turn" or "session" })
				end, "the same permissions")
				return true
			end
			if name == "item/tool/requestUserInput" then
				local questions, ids = {}, {}
				--: is(questions, List(sessions.Question)); is(ids, List(String))
				for i, one in ipairs(items_of(given.questions) or {}) do
					local own, choices = fields_of(one) or NONE, {}
					--: is(choices, List(sessions.Choice))
					for k, choice in ipairs(items_of(own.options) or {}) do
						local what = fields_of(choice) or NONE
						choices[k] = { text = text_of(what.label) or "", description = text_of(what.description) or "" }
					end
					questions[i], ids[i] = { text = text_of(own.question) or "", choices = choices, can_choose_several = false }, text_of(own.id) or ""
				end
				thread.live.ask_question(key, questions, function(answers)
					local by_id = {} --: is(by_id, Fields)
					for i, one in ipairs(answers) do
						local texts = {}
						--: is(texts, List(Json))
						for k, chosen in ipairs(one) do
							if not json.is_utf8(chosen.text) then return "the answer isn't valid UTF-8" end
							texts[k] = chosen.text
						end
						by_id[ids[i] or ""] = object({ answers = { is = "list", items = texts } })
					end
					return say({ answers = object(by_id) })
				end)
				return true
			end
			thread.live.add(known.notice({ session = thread.id, id = "question " .. key }, "The program asked something that isn't known here, and it was refused: " .. name .. " " .. json.write(object(given)), true))
			return false
		end
		--: is_function(answer_slowly, { rpc.SlowQuestion }, { Boolean })

		local own = options.connect(answer_slowly, hear, function(why)
			for id, one in pairs(threads) do
				live_ones[id] = nil
				one.live.end_it(why)
			end
			local all = sent
			sent = {}
			for _, one in pairs(all) do
				if not one.is_over then
					one.is_over = true
					one.told({ is = "unclear", why = "the program ended before it said whether it got that" })
				end
			end
			finish(results.failed(why))
		end)
		connection = own

		local function begun(outcome)
			--: is(outcome, services.Outcome)
			if is_told then return end
			local value = outcome.is == "answer" and fields_of(outcome.value) or NONE
			local thread = fields_of(value.thread) or NONE
			local id = text_of(thread.id)
			if not id then
				finish(outcomes.trouble(outcome, false))
				return close()
			end
			local started = number_of(thread.createdAt)
			local made = add_thread(id, { program_name = "Codex", title = text_of(thread.name), directory = text_of(value.cwd) or options.directory, model_name = text_of(value.model), started_at_unix_seconds = started }, talk)
			main, live_ones[id] = made, true
			local all = early
			early = {}
			for _, one in ipairs(all) do hear(one.name, one.given) end
			local both = { session = made.live.session, permissions = made.live.permissions } --: is(both, sessions.Started)
			finish(results.done(both))
		end
		--: is_function(begun, { services.Outcome }, {})
		local cwd, model, policy, up_to = options.directory, options.model_name, "on-request", from.up_to
		if resumes and up_to then
			codex.thread_fork(own, { threadId = resumes, lastTurnId = up_to, excludeTurns = true, cwd = cwd, model = model, approvalPolicy = policy, approvalsReviewer = "user", sandbox = "read-only" }, function(_, outcome) begun(outcome) end)
		elseif resumes then
			codex.thread_resume(own, { threadId = resumes, excludeTurns = true, cwd = cwd, model = model, approvalPolicy = policy, approvalsReviewer = "user", sandbox = "read-only" }, function(_, outcome) begun(outcome) end)
		else
			codex.thread_start(own, { cwd = cwd, model = model, approvalPolicy = policy, approvalsReviewer = "user", sandbox = "read-only" }, function(_, outcome) begun(outcome) end)
		end
		tools.wake(function()
			if is_told then return end
			finish({ is = "not now", why = "it didn't answer in time" })
			close()
		end, tools.now_ms() + STARTING_MS)
		return { stop = function()
			if is_told then return end
			finish({ is = "stopped" })
			close()
		end }
	end
	--: is_function(start, { From, results.Told(sessions.Started) }, { Running })

	return { start_session = function(told) return start({}, told) end, go_on = function(session, told)
		--: is(session, sessions.Session)
		local id = known.session_id(session)
		if not id then return results.later(tools, told, results.failed("this isn't a session of Codex")) end
		local steps = results.steps()
		steps.now(running.until_now(tools, session, function(listed)
			if listed.is ~= "done" then return told(listed) end
			steps.now(session.find_usage(function(used)
				if used.is ~= "done" then return told(used) end
				steps.now(start({ resumes = id, earlier = listed.value, earlier_usage = used.value }, told))
			end))
		end))
		return steps.running
	end, go_on_from = function(entry, told)
		--: is(entry, sessions.Entry)
		local id = known.entry_id(entry)
		local point = id and id.point
		local list_all = id and known.list_of(id.session)
		if not id or not point then return results.later(tools, told, results.failed("Codex can't go on from here")) end
		return start({ resumes = id.session, up_to = point, earlier = list_all and running.up_to(list_all, entry) }, told)
	end }
end
