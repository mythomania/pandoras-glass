-- What an agent that speaks the Agent Client Protocol says without working: what it can do, and which sessions it has saved (session/list, session/load). A program of its own is started for that,
-- and ended once nobody has asked it anything for a while. It ends with this process, too.
--
--   acp_saved.new(tools, known, options, helper_program) -> AcpReading. options: agent_sessions.acp's. helper_program(): what to start
--   AcpReading: read_abilities(told)
--     saved_sessions: only for an agent with has_listing. The protocol doesn't say in which order it lists them. What one has said is only there with has_load: the program then loads it as if to go on with
--       it, but it's told nothing
local acp_abilities = require("agent_sessions.acp_abilities")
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
local times = require("services.times")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Running = results.Running
--: local AcpAbilities = acp_abilities.AcpAbilities
--: AcpOptions = { runs_among = kept_programs.KeptPrograms, works_in = String, random_bytes = Function({ Number }, { String }), program_environment = List(String), its_saved_sessions = Optional(sessions.SavedSessions), acp_program_path = String, acp_program_words = List(String), people_call_it = String, version_said = String }
--: extends(AcpOptions, kept.AgentBasics)
--: AcpReading = { read_abilities = Function({ results.Told(AcpAbilities) }, { Running }), saved_sessions = sessions.SavedSessions }
--: AcpLoading = { loading_live = running.Live, loading_updates = acp_updates.AcpUpdates }
-- One program. fails: those who wait for something of it
--: AcpHelper = { its_abilities = Optional(AcpAbilities), its_talk = Optional(rpc_talking.RpcTalk), its_loadings = Map(String, AcpLoading), fails = Set(Function({ results.Trouble }, {})), began_waiting = List(Function({ AcpHelper, AcpAbilities }, {})), leave_helper = Function({}, {}), used_count = Number }

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE = {} --: is(NONE, Fields)
local IDLE_MS, STARTING_MS = 60000, 60000
-- Of what it may keep of the messages, what is heard already.
local MOST_HEARD = 0.125

function M.new(tools, known, options, helper_program)
	--: is(tools, results.Tools); is(known, known_ones.Known); is(options, AcpOptions); is(helper_program, Function({}, { kept_programs.NewProgram }))
	local current = nil --: is(current, Optional(AcpHelper))

	local function end_helper(helper, trouble)
		--: is(helper, AcpHelper); is(trouble, results.Trouble)
		if current == helper then current = nil end
		local all = helper.fails
		helper.fails, helper.began_waiting = {}, {}
		for fail in pairs(all) do fail(trouble) end
		helper.leave_helper()
	end
	--: is_function(end_helper, { AcpHelper, results.Trouble }, {})
	local function end_if_idle(helper)
		--: is(helper, AcpHelper)
		local count = helper.used_count
		tools.wake(function() if current == helper and helper.used_count == count and next(helper.fails) == nil then end_helper(helper, { is = "stopped" }) end end, tools.now_ms() + IDLE_MS)
	end
	--: is_function(end_if_idle, { AcpHelper }, {})

	local function start_helper()
		local helper = { its_loadings = {}, fails = {}, began_waiting = {}, leave_helper = function() end, used_count = 0 } --: is(helper, AcpHelper)
		current = helper
		local refusals, has_introduced, heard, heard_bytes = {}, false, {}, 0
		--: is(refusals, List(String)); is(heard, List(Number))
		local function attach(program)
			--: is(program, kept_programs.KeptProgram)
			local talk = nil --: is(talk, Optional(rpc_talking.RpcTalk))
			local is_gone = false
			helper.leave_helper = function()
				if is_gone then return end
				is_gone = true
				kept.end_program(program, function() end)
			end
			-- What it has said is of no use to anybody else.
			local function was_heard(message)
				--: is(message, kept_programs.KeptMessage)
				heard[#heard + 1], heard_bytes = message.message_number, heard_bytes + #message.message_text
				if not talk or #heard < 100 and heard_bytes < program.most_kept_bytes * MOST_HEARD then return end
				talk.program_talk.drop_heard(heard, nil)
				heard, heard_bytes = {}, 0
			end
			--: is_function(was_heard, { kept_programs.KeptMessage }, {})
			talk = rpc_talking.new(tools, options.random_bytes, program, { said_request = function(request)
				if request.request_name == "initialize" then has_introduced = true end
				was_heard(request.request_message)
			end, said_note = function(_, _, message) was_heard(message) end, heard_answer = function(request, value, failure, message)
				--: is(failure, Optional(rpc.Failure))
				was_heard(message)
				if request.request_name ~= "initialize" then return end
				local abilities, why = nil, nil --: is(abilities, Optional(AcpAbilities)); is(why, Optional(String))
				if failure then why = failure.message else abilities, why = acp_abilities.of_answer(value) end
				if not abilities then return end_helper(helper, results.failed(why or "it didn't say what it can do")) end
				helper.its_abilities = abilities
				local all = helper.began_waiting
				helper.began_waiting = {}
				for _, one in ipairs(all) do one(helper, abilities) end
			end, heard_note = function(name, params, message)
				local loading = helper.its_loadings[text_of(params.sessionId) or ""]
				if name == "session/update" and loading then loading.loading_updates.hear_update(fields_of(params.update) or NONE, message) end
				was_heard(message)
			end, heard_question = function(question)
				refusals[#refusals + 1] = question.question_key
				was_heard(question.question_message)
			end, question_answered = function(key, message)
				if refusals[1] == key then table.remove(refusals, 1) end
				was_heard(message)
			end, heard_broken = was_heard, next_due = function(number)
				local refused = refusals[1]
				if refused then return rpc_talking.refusal(refused, -32601, "nobody is asked while saved sessions are read") end
				if not has_introduced then return rpc_talking.request(number, "initialize", acp_abilities.introduction(options.version_said)) end
				return nil
			end, heard_those_before = function() end, waits_in_vain = function() end, has_ended = function(ending)
				end_helper(helper, results.failed(kept.why_ended(ending)))
			end })
			helper.its_talk = talk
		end
		--: is_function(attach, { kept_programs.KeptProgram }, {})
		options.runs_among.start_program(helper_program(), function(result)
			if result.is ~= "done" then return end_helper(helper, result) end
			if current ~= helper then return kept.end_program(result.value, function() end) end
			attach(result.value)
		end)
		tools.wake(function() if not helper.its_abilities then end_helper(helper, { is = "not now", why = "it didn't answer in time" }) end end, tools.now_ms() + STARTING_MS)
		return helper
	end
	--: is_function(start_helper, {}, { AcpHelper })

	-- told is asked once, also if the program ends. use(helper, abilities, finish): once it's known what it can do
	local function with_helper(told, use)
		--: is(told, results.Told(T)); is(use, Function({ AcpHelper, AcpAbilities, results.Told(T) }, {}))
		local helper, is_over = current or start_helper(), false
		helper.used_count = helper.used_count + 1
		local fail
		local function finish(result)
			--: is(result, results.Result(T))
			if is_over then return end
			is_over = true
			helper.fails[fail] = nil
			end_if_idle(helper)
			told(result)
		end
		--: is(finish, results.Told(T))
		function fail(trouble)
			--: is(trouble, results.Trouble)
			finish(trouble)
		end
		--: is_function(fail, { results.Trouble }, {})
		helper.fails[fail] = true
		local function begin(own, abilities)
			--: is(own, AcpHelper); is(abilities, AcpAbilities)
			if not is_over then use(own, abilities, finish) end
		end
		--: is_function(begin, { AcpHelper, AcpAbilities }, {})
		local abilities = helper.its_abilities
		if abilities then tools.wake(function() begin(helper, abilities) end, tools.now_ms()) else helper.began_waiting[#helper.began_waiting + 1] = begin end
		return { stop = function() finish({ is = "stopped" }) end }
	end
	--: is_function(with_helper, { results.Told(T), Function({ AcpHelper, AcpAbilities, results.Told(T) }, {}) }, { Running })

	local function ask(helper, name, params, answered)
		--: is(helper, AcpHelper); is(name, String); is(params, Fields); is(answered, results.Told(Fields))
		local talk = helper.its_talk
		if not talk then return end
		local hear = function(value, failure)
			if failure then answered(results.failed(acp_abilities.why_failed(failure, helper.its_abilities))) else answered(results.done(fields_of(value) or NONE)) end
		end --: is(hear, rpc_talking.HeardAnswer)
		talk.ask_program(function() return name, params, "" end, function(result)
			if result.is == "done" then return end
			answered(result)
		end, hear)
	end
	--: is_function(ask, { AcpHelper, String, Fields, results.Told(Fields) }, {})

	local function list_saved_entries(id, directory, told)
		--: is(id, String); is(directory, String); is(told, results.Told(results.Part(sessions.Entry)))
		local steps = results.steps()
		local function hear(loaded)
			--: is(loaded, results.Result(sessions.Session))
			if loaded.is ~= "done" then return told(loaded) end
			steps.now(loaded.value.list_entries(told))
		end
		--: is(hear, results.Told(sessions.Session))
		steps.now(with_helper(hear, function(helper, abilities, finish)
			if not abilities.has_load then return finish(results.failed("the agent can't show what was said in it")) end
			if helper.its_loadings[id] then return finish({ is = "not now", why = "it's being read already" }) end
			local function no_talk(hear_it)
				--: is(hear_it, results.Told(R))
				return results.later(tools, hear_it, results.failed("it's only for reading"))
			end
			--: is_function(no_talk, { results.Told(R) }, { Running })
			local live = running.new({ tools = tools, known = known, id = id, about = { program_name = options.people_call_it, directory = directory }, talk = { hears_while_working = false, send_text = function(_, hear_it) return no_talk(hear_it) end, stop_working = function(hear_it) return no_talk(hear_it) end, end_session = function(hear_it) return no_talk(hear_it) end } })
			local loading = { loading_live = live, loading_updates = acp_updates.new(live, known, id, { drop_updates = function() end, may_lose_update = function() end, is_said_now = function() return false end }) } --: is(loading, AcpLoading)
			helper.its_loadings[id] = loading
			ask(helper, "session/load", { sessionId = id, cwd = directory, mcpServers = { is = "list", items = {} } }, function(result)
				helper.its_loadings[id] = nil
				if result.is ~= "done" then return finish(result) end
				loading.loading_updates.finish_tools("unknown")
				finish(results.done(sessions.only_reading(live.session)))
			end)
		end))
		return steps.running
	end
	--: is_function(list_saved_entries, { String, String, results.Told(results.Part(sessions.Entry)) }, { Running })

	local function list_from(cursor, told)
		--: is(cursor, Optional(String)); is(told, results.Told(results.Part(sessions.Session)))
		return with_helper(told, function(helper, _, finish)
			ask(helper, "session/list", { cursor = cursor }, function(result)
				if result.is ~= "done" then return finish(result) end
				local all, losses, more = {}, {}, text_of(result.value.nextCursor)
				--: is(all, List(sessions.Session)); is(losses, List(results.Loss))
				for _, one in ipairs(items_of(result.value.sessions) or {}) do
					local own = fields_of(one) or NONE
					local id, directory, stamp = text_of(own.sessionId), text_of(own.cwd), text_of(own.updatedAt)
					if id and directory then
						local session = { key = id, about = { program_name = options.people_call_it, title = text_of(own.title), directory = directory, changed_at_unix_seconds = stamp and times.seconds(stamp) }, list_entries = function(hear) return list_saved_entries(id, directory, hear) end } --: is(session, sessions.Session)
						known.session(id, session)
						all[#all + 1] = session
					else losses[#losses + 1] = { what = "a session", why = "the agent didn't say which it is and where" } end
				end
				finish(results.part(all, more and function(hear) return list_from(more, hear) end or nil, losses))
			end)
		end)
	end
	--: is_function(list_from, { Optional(String), results.Told(results.Part(sessions.Session)) }, { Running })

	return { read_abilities = function(told) return with_helper(told, function(_, abilities, finish) finish(results.done(abilities)) end) end, saved_sessions = {
		list_sessions = function(told) return list_from(nil, told) end,
		find_one = function(key, told)
			local steps = results.steps()
			local function look(result)
				--: is(result, results.Result(results.Part(sessions.Session)))
				if result.is ~= "done" then return told(result) end
				for _, one in ipairs(result.value.items) do if one.key == key then return told(results.done(one)) end end
				local more = result.value.list_more
				if more then steps.now(more(look)) else told(results.done(nil)) end
			end
			--: is(look, results.Told(results.Part(sessions.Session)))
			steps.now(list_from(nil, look))
			return steps.running
		end,
	} }
end
--: is_function(M.new, { results.Tools, known_ones.Known, AcpOptions, Function({}, { kept_programs.NewProgram }) }, { AcpReading })

return M
