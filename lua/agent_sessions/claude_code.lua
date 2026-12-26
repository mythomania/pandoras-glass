-- Claude Code as a session.Agent: runs `claude -p` with lines of JSON in both directions, as its SDK does (agent_sessions.claude_lines).
--
--   claude_code(options) -> a session.Agent. options:
--     tools, with random(count_bytes)
--     known: agent_sessions.known's
--     program: linux.commands' Program of claude. place: the directory where it works. environment: "NAME=value": it needs HOME, and a PATH with a shell
--     setting_sources: whose settings it reads. "project" and "local" come with the directory, can allow things beforehand and run programs, and nobody is asked whether the
--       directory is trusted. Without any, none of its MCP servers is started either
--     model_name: nil: what its settings say
--
-- What Claude Code allows itself without asking, such as reading files in its directory, isn't told as a request.
-- Its questions of other kinds, such as those of an MCP server, are refused, and a notice says so.
local claude = require("commands.made.claude")
local claude_lines = require("agent_sessions.claude_lines")
local commands = require("commands.running")
local json = require("web.json")
local known_ones = require("agent_sessions.known")
local places = require("commands.places")
local results = require("results")
local rpc = require("net.rpc")
local running = require("agent_sessions.running")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Running = results.Running
--: SettingSource = OneOf("user", "project", "local")
--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, known = known_ones.Known, program = commands.Program, place = places.Place, environment = List(String), setting_sources = List(SettingSource), model_name = Optional(String) }
-- resumes: the session to begin with, and up_to: the message until which. id: of the one that runs then
--: From = { id = String, resumes = Optional(String), up_to = Optional(String), earlier = Optional(Function({ results.Told(results.Part(sessions.Entry)) }, { results.Running })), earlier_usage = Optional(sessions.Usage) }
--: Sent = { text = String, told = results.Told(sessions.Entry), is_over = Boolean }

local fields_of, items_of, text_of, number_of = schema.fields, schema.items, schema.text, schema.number
local NONE = {} --: is(NONE, Fields)
local STARTING_MS, ENDING_MS = 60000, 5000
-- What it says for programs that show more than this, or that is told in another way, too.
local QUIET = {}
--: is(QUIET, Set(String))
for name in ("system command_lifecycle rate_limit_event tool_progress auth_status tool_use_summary prompt_suggestion keep_alive active_goal"):gmatch("%S+") do QUIET[name] = true end

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })
local function list(items)
	--: is(items, List(Json))
	return { is = "list", items = items }
end
--: is_function(list, { List(Json) }, { Json })

-- RFC 9562, version 4.
local function new_uuid(random)
	--: is(random, Function({ Number }, { String }))
	local hex = random(16):gsub(".", function(one)
		--: is(one, String)
		return ("%02x"):format(one:byte() or 0)
	end)
	local variant = (tonumber(hex:sub(17, 17), 16) or 0) % 4 + 1
	return ("%s-%s-4%s-%s%s-%s"):format(hex:sub(1, 8), hex:sub(9, 12), hex:sub(14, 16), ("89ab"):sub(variant, variant), hex:sub(18, 20), hex:sub(21, 32))
end
--: is_function(new_uuid, { Function({ Number }, { String }) }, { String })

-- What the program proposes to allow besides, but only until the session ends: it would write some of it into the settings. nil if there's something in it that isn't known.
local function alike(suggestions)
	--: is(suggestions, List(Json))
	local all, covers = {}, {}
	--: is(all, List(Json)); is(covers, List(String))
	for _, one in ipairs(suggestions) do
		local own = fields_of(one) or NONE
		local kind = own.type
		local copy = { destination = "session" } --: is(copy, Fields)
		for name, value in pairs(own) do if name ~= "destination" then copy[name] = value end end
		if kind == "addRules" and own.behavior == "allow" then
			for _, rule in ipairs(items_of(own.rules) or {}) do
				local what = fields_of(rule) or NONE
				local name, content = text_of(what.toolName), text_of(what.ruleContent)
				if not name then return nil, "" end
				covers[#covers + 1] = content and name .. ": " .. content or "all of " .. name
			end
		elseif kind == "setMode" and own.mode == "acceptEdits" then covers[#covers + 1] = "all changes to files in its directories"
		elseif kind == "addDirectories" then
			for _, directory in ipairs(items_of(own.directories) or {}) do covers[#covers + 1] = "files in " .. (text_of(directory) or "?") end
		else return nil, "" end
		all[#all + 1] = object(copy)
	end
	if #all == 0 then return nil, "" end
	return list(all), table.concat(covers, ", ")
end
--: is_function(alike, { List(Json) }, { Optional(Json), String })

local function questions_in(input)
	--: is(input, Json)
	local all = {}
	--: is(all, List(sessions.Question))
	for i, one in ipairs(items_of((fields_of(input) or NONE).questions) or {}) do
		local own, choices = fields_of(one) or NONE, {}
		--: is(choices, List(sessions.Choice))
		for k, choice in ipairs(items_of(own.options) or {}) do
			local what = fields_of(choice) or NONE
			choices[k] = { text = text_of(what.label) or "", description = text_of(what.description) or "" }
		end
		all[i] = { text = text_of(own.question) or "", choices = choices, can_choose_several = own.multiSelect == true }
	end
	return all
end
--: is_function(questions_in, { Json }, { List(sessions.Question) })

return function(options)
	--: is(options, Options)
	local tools, known = options.tools, options.known
	-- Those that run, by their id: two that write into one file would break it.
	local live_ones = {}
	--: is(live_ones, Map(String, Boolean))

	local function start(from, told)
		--: is(from, From)
		--: is(told, results.Told(sessions.Started))
		local id, count, is_told, is_stopping, was_asked_to_end, said = from.id, 0, false, false, false, ""
		if live_ones[id] then return results.later(tools, told, results.failed("it runs already")) end
		local run, live = nil, nil
		--: is(run, Optional(commands.Run)); is(live, Optional(running.Live))
		local asked, sent, actions, usage = {}, {}, {}, nil
		--: is(asked, Map(String, Function({ Optional(Json), Optional(String) }, {}))); is(sent, Map(String, Sent)); is(actions, Map(String, { entry = sessions.Entry, live = running.Live })); is(usage, Optional(sessions.Usage))
		-- Sessions that this one delegated to, by the id of the action.
		local delegated = {}
		--: is(delegated, Map(String, running.Live))

		local function write(message)
			--: is(message, Json)
			local own = run
			if own and not (live and live.is_ended()) then own:write(json.write(message) .. "\n") end
		end
		--: is_function(write, { Json }, {})
		local function ask(request, done)
			--: is(request, Fields)
			--: is(done, Function({ Optional(Json), Optional(String) }, {}))
			count = count + 1
			local number = ("%d"):format(count)
			asked[number] = done
			write(object({ type = "control_request", request_id = number, request = object(request) }))
		end
		--: is_function(ask, { Fields, Function({ Optional(Json), Optional(String) }, {}) }, {})
		local function finish(result)
			--: is(result, results.Result(sessions.Started))
			if is_told then return end
			is_told = true
			told(result)
		end
		--: is_function(finish, { results.Result(sessions.Started) }, {})
		local function reply(request_id, response)
			--: is(request_id, String)
			--: is(response, Fields)
			if not live or live.is_ended() then return "the program has ended" end
			write(object({ type = "control_response", response = object({ subtype = "success", request_id = request_id, response = object(response) }) }))
			return nil
		end
		--: is_function(reply, { String, Fields }, { Optional(String) })

		local function find_usage(hear)
			--: is(hear, results.Told(sessions.Usage))
			local now, old = usage, from.earlier_usage
			local none = { input_tokens = 0, cached_input_tokens = 0, output_tokens = 0 } --: is(none, sessions.Usage)
			-- It goes on counting where it left off, unless it was ended before it could save that.
			if now and old and now.input_tokens < old.input_tokens then
				local cost, older = now.estimated_us_dollars, old.estimated_us_dollars
				local both = { input_tokens = now.input_tokens + old.input_tokens, cached_input_tokens = now.cached_input_tokens + old.cached_input_tokens, output_tokens = now.output_tokens + old.output_tokens } --: is(both, sessions.Usage)
				if cost or older then both.estimated_us_dollars = (cost or 0) + (older or 0) end
				return results.later(tools, hear, results.done(both))
			end
			return results.later(tools, hear, results.done(now or old or none))
		end
		--: is_function(find_usage, { results.Told(sessions.Usage) }, { Running })

		local talk = { send_text = function(text, hear)
			--: is(hear, results.Told(sessions.Entry))
			local own = live
			if not own or own.is_ended() or was_asked_to_end then return results.later(tools, hear, results.failed("the session has ended")) end
			if not json.is_utf8(text) then return results.later(tools, hear, results.failed("the text isn't valid UTF-8")) end
			local uuid, one = new_uuid(tools.random), { text = text, told = hear, is_over = false } --: is(one, Sent)
			sent[uuid] = one
			write(object({ type = "user", message = object({ role = "user", content = text }), parent_tool_use_id = { is = "null" }, uuid = uuid }))
			return { stop = function()
				if one.is_over then return end
				ask({ subtype = "cancel_async_message", message_uuid = uuid }, function(answer)
					if one.is_over or not answer or (fields_of(answer) or NONE).cancelled ~= true then return end
					one.is_over, sent[uuid] = true, nil
					hear({ is = "stopped" })
				end)
			end }
		end, stop_working = function(hear)
			--: is(hear, results.Told(results.Nothing))
			local own = live
			if not own or own.is_ended() then return results.later(tools, hear, results.nothing) end
			is_stopping = true
			ask({ subtype = "interrupt" }, function() end)
			return own.wait_until_idle(hear)
		end, end_session = function(hear)
			--: is(hear, results.Told(results.Nothing))
			local own, process = live, run
			if not own or not process or own.is_ended() then return results.later(tools, hear, results.nothing) end
			if not was_asked_to_end then
				was_asked_to_end, is_stopping = true, true
				ask({ subtype = "interrupt" }, function() end)
				process:finish_input()
				tools.wake(function() if not own.is_ended() then process:stop() end end, tools.now_ms() + ENDING_MS)
			end
			local steps, is_heard = results.steps(), false
			steps.now(own.session.follow and own.session.follow({ started = function() end, interrupted = function() end, heard = function(happening)
				--: is(happening, sessions.Happening)
				local state = happening.is == "state" and happening.state
				if not state or state.is ~= "ended" or is_heard then return end
				is_heard = true
				hear(results.nothing)
			end }) or { stop = function() end })
			return { stop = function() end }
		end } --: is(talk, sessions.Talk)

		local about = { program_name = "Claude Code", directory = options.place.path, model_name = options.model_name } --: is(about, sessions.About)
		local own = running.new({ tools = tools, known = known, id = id, about = about, earlier = from.earlier, find_usage = find_usage, talk = talk })
		live, live_ones[id] = own, true
		local read = claude_lines.new(known, id)
		local readers = {}
		--: is(readers, Map(String, Function({ Fields, Function({ String }, { Optional(sessions.Session) }) }, { List(claude_lines.Piece) })))
		local function find_session(tool_id)
			--: is(tool_id, String)
			local one = delegated[tool_id]
			return one and sessions.only_reading(one.session)
		end
		--: is_function(find_session, { String }, { Optional(sessions.Session) })
		local function delegate(tool_id, title)
			--: is(tool_id, String)
			--: is(title, Optional(String))
			local side = id .. "/" .. tool_id
			readers[tool_id] = claude_lines.new(known, side)
			local talk_not = { send_text = function(_, hear) return results.later(tools, hear, results.failed("it only hears who delegated to it")) end, stop_working = function(hear) return results.later(tools, hear, results.failed("it only hears who delegated to it")) end,
				end_session = function(hear) return results.later(tools, hear, results.failed("it only hears who delegated to it")) end } --: is(talk_not, sessions.Talk)
			delegated[tool_id] = running.new({ tools = tools, known = known, id = side, about = { program_name = "Claude Code", title = title, directory = options.place.path }, find_usage = function(hear)
				--: is(hear, results.Told(sessions.Usage))
				return results.later(tools, hear, { is = "not now", why = "it's only known together with that of the whole session" })
			end, talk = talk_not })
		end
		--: is_function(delegate, { String, Optional(String) }, {})

		local function hear_message(message)
			--: is(message, Fields)
			local parent = text_of(message.parent_tool_use_id)
			local into, reader = parent and delegated[parent] or own, parent and readers[parent] or read
			if message.type == "assistant" then
				-- What is delegated can be read before the first of it is there.
				for _, block in ipairs(items_of((fields_of(message.message) or NONE).content) or {}) do
					local what = fields_of(block) or NONE
					local tool_id, input = text_of(what.id), fields_of(what.input)
					if what.type == "tool_use" and tool_id and (what.name == "Agent" or what.name == "Task") then delegate(tool_id, input and text_of(input.description)) end
				end
				if not parent then own.set_working(true) end
			end
			local uuid = text_of(message.uuid) or ""
			local mine = sent[uuid]
			for _, piece in ipairs(reader(message, find_session)) do
				if piece.is == "entry" then
					into.add(piece.entry)
					if mine and not mine.is_over then
						mine.is_over, sent[uuid] = true, nil
						own.set_working(true)
						mine.told(results.done(piece.entry))
					end
				elseif piece.is == "begins" then
					actions[piece.tool_id] = { entry = piece.entry, live = into }
					into.add(piece.entry)
				else
					local action, side = actions[piece.tool_id], delegated[piece.tool_id]
					actions[piece.tool_id] = nil
					if side then side.end_it("it's done") end
					if action then action.live.change(claude_lines.finished(known, action.entry, piece)) end
				end
			end
		end
		--: is_function(hear_message, { Fields }, {})

		local function hear_question(request_id, request)
			--: is(request_id, String)
			--: is(request, Fields)
			local what, name, input = text_of(request.subtype) or "", text_of(request.tool_name) or "", request.input or object({})
			if what ~= "can_use_tool" then
				write(object({ type = "control_response", response = object({ subtype = "error", request_id = request_id, error = "This can't be answered here" }) }))
				return own.add(known.notice({ session = id, id = "question " .. request_id }, "The program asked something that isn't known here, and it was refused: " .. json.write(object(request)), true))
			end
			local tool_id = text_of(request.tool_use_id) or ""
			if name == "AskUserQuestion" then
				local questions = questions_in(input)
				return own.ask_question(request_id, questions, function(answers)
					local given = {} --: is(given, Fields)
					for i, one in ipairs(answers) do
						local texts, question = {}, questions[i]
						--: is(texts, List(String))
						for k, chosen in ipairs(one) do
							if not json.is_utf8(chosen.text) then return "the answer isn't valid UTF-8" end
							texts[k] = chosen.text
						end
						-- Several are given as one text, as its own window does it.
						if question then given[question.text] = table.concat(texts, ", ") end
					end
					local with = {} --: is(with, Fields)
					for key, value in pairs(fields_of(input) or NONE) do with[key] = value end
					with.answers = object(given)
					return reply(request_id, { behavior = "allow", updatedInput = object(with) })
				end)
			end
			local more, covers = alike(items_of(request.permission_suggestions) or {})
			local who = nil --: is(who, Optional(String))
			if text_of(request.agent_id) then
				who = "a session that was delegated to"
				local action = actions[tool_id]
				if action and action.live ~= own then who = action.live.session.about.title or who end
			end
			own.ask_permission(request_id, claude_lines.doing(name, input, options.place.path, find_session(tool_id)), text_of(request.decision_reason) or text_of(request.description), who, function(answer)
				if answer.is == "refuse" then return reply(request_id, { behavior = "deny", message = answer.why ~= "" and answer.why or "The user refused this." }) end
				if answer.is == "allow alike" and more then return reply(request_id, { behavior = "allow", updatedInput = input, updatedPermissions = more }) end
				return reply(request_id, { behavior = "allow", updatedInput = input })
			end, more ~= nil and covers or nil)
		end
		--: is_function(hear_question, { String, Fields }, {})

		local function hear_end_of_turn(message)
			--: is(message, Fields)
			local all = { input_tokens = 0, cached_input_tokens = 0, output_tokens = 0, estimated_us_dollars = number_of(message.total_cost_usd) } --: is(all, sessions.Usage)
			for _, one in pairs(fields_of(message.modelUsage) or {}) do
				local of = fields_of(one) or NONE
				local cached = number_of(of.cacheReadInputTokens) or 0
				all.input_tokens = all.input_tokens + (number_of(of.inputTokens) or 0) + (number_of(of.cacheCreationInputTokens) or 0) + cached
				all.cached_input_tokens, all.output_tokens = all.cached_input_tokens + cached, all.output_tokens + (number_of(of.outputTokens) or 0)
			end
			usage = all
			local how = text_of(message.subtype) or ""
			-- A service that failed has said so before.
			if how ~= "success" and not is_stopping then own.add(known.notice({ session = id, id = "end " .. (text_of(message.uuid) or "") }, "It ended with: " .. how, true)) end
			is_stopping = was_asked_to_end
			own.set_working(false)
		end
		--: is_function(hear_end_of_turn, { Fields }, {})

		local function hear_line(line)
			--: is(line, String)
			local value = json.read(line, 200)
			local message = fields_of(value)
			local kind = message and text_of(message.type)
			if not message or not kind then
				count = count + 1
				return own.add(known.unknown({ session = id, id = ("line %d"):format(count) }, "a broken line", line))
			end
			if kind == "control_response" then
				local response = fields_of(message.response) or NONE
				local number = text_of(response.request_id) or ""
				local done = asked[number]
				asked[number] = nil
				if done then done(response.response or object({}), response.subtype == "error" and (text_of(response.error) or "it failed") or nil) end
			elseif kind == "control_request" then hear_question(text_of(message.request_id) or "", fields_of(message.request) or NONE)
			elseif kind == "control_cancel_request" then own.settle(text_of(message.request_id) or "")
			elseif kind == "result" then hear_end_of_turn(message)
			elseif kind == "stream_event" then
				local parent = text_of(message.parent_tool_use_id)
				local into = parent and delegated[parent] or own
				local event = fields_of(message.event) or NONE
				local delta = fields_of(event.delta) or NONE
				if event.type == "message_start" and not parent then own.set_working(true) end
				local text, thought = text_of(delta.text), text_of(delta.thinking)
				if text then into.writing(false, text) elseif thought and thought ~= "" then into.writing(true, thought) end
			elseif kind == "assistant" or kind == "user" or kind == "system" then hear_message(message)
			elseif not QUIET[kind] then
				count = count + 1
				own.add(known.unknown({ session = id, id = ("line %d"):format(count) }, kind, line))
			end
		end
		--: is_function(hear_line, { String }, {})

		local given = { claude.itself.print(), claude.itself.input_format("stream-json"), claude.itself.output_format("stream-json"), claude.itself.verbose(), claude.itself.permission_prompt_tool("stdio"), claude.itself.permission_mode("manual"),
			claude.itself.replay_user_messages(), claude.itself.include_partial_messages(), claude.itself.forward_subagent_text(), claude.itself.setting_sources(table.concat(options.setting_sources, ",")) }
		--: is(given, List(claude.OfClaude))
		if #options.setting_sources == 0 then given[#given + 1] = claude.itself.strict_mcp_config() end
		local model_name, resumes, up_to = options.model_name, from.resumes, from.up_to
		if model_name then given[#given + 1] = claude.itself.model(model_name) end
		if resumes then given[#given + 1] = claude.itself.resume(resumes) end
		if resumes and resumes ~= id then given[#given + 1] = claude.itself.fork_session() end
		if up_to then given[#given + 1] = claude.itself.resume_session_at(up_to) end
		if resumes ~= id then given[#given + 1] = claude.itself.session_id(id) end
		local push = rpc.lines(hear_line)
		local process, why, refusal = options.program:run(claude.itself.call(given), { directory = options.place, environment = options.environment, input = true }, { output = push, said = function(bytes)
			--: is(bytes, String)
			said = (said .. bytes):sub(-2000)
		end, ended = function()
			live_ones[id] = nil
			local reason = was_asked_to_end and "it was ended" or said:match("%S.*%S") or "the program ended"
			for _, side in pairs(delegated) do side.end_it(reason) end
			own.end_it(reason)
			local all = sent
			sent = {}
			for _, one in pairs(all) do
				if not one.is_over then
					one.is_over = true
					one.told({ is = "unclear", why = "the program ended before it said whether it got that" })
				end
			end
			finish(results.failed(reason))
		end })
		if not process then
			live_ones[id] = nil
			local reason = why or "it can't be started"
			return results.later(tools, told, refusal == "not_now" and { is = "not now", why = reason } or results.failed(reason))
		end
		run = process
		ask({ subtype = "initialize" }, function(_, problem)
			if problem then
				process:stop()
				return finish(results.failed(problem))
			end
			local both = { session = own.session, permissions = own.permissions } --: is(both, sessions.Started)
			finish(results.done(both))
		end)
		tools.wake(function()
			if is_told then return end
			process:stop()
			finish({ is = "not now", why = "it didn't answer in time" })
		end, tools.now_ms() + STARTING_MS)
		return { stop = function()
			if is_told then return end
			process:stop()
			finish({ is = "stopped" })
		end }
	end
	--: is_function(start, { From, results.Told(sessions.Started) }, { Running })

	-- One that was delegated has a "/" in it.
	local function is_own(id) return id:find("^[%x%-]+$") ~= nil end
	--: is_function(is_own, { String }, { Boolean })
	return { start_session = function(told) return start({ id = new_uuid(tools.random) }, told) end, go_on = function(session, told)
		--: is(session, sessions.Session)
		local id = known.session_id(session)
		if not id or not is_own(id) then return results.later(tools, told, results.failed("this isn't a session that Claude Code can go on with")) end
		local steps = results.steps()
		-- Both now, as the file goes on growing once it runs.
		steps.now(running.until_now(tools, session, function(listed)
			if listed.is ~= "done" then return told(listed) end
			steps.now(session.find_usage(function(used)
				if used.is ~= "done" then return told(used) end
				steps.now(start({ id = id, resumes = id, earlier = listed.value, earlier_usage = used.value }, told))
			end))
		end))
		return steps.running
	end, go_on_from = function(entry, told)
		--: is(entry, sessions.Entry)
		local id = known.entry_id(entry)
		local point = id and id.point
		local list_all = id and known.list_of(id.session)
		if not id or not point or not is_own(id.session) then return results.later(tools, told, results.failed("Claude Code can't go on from here")) end
		return start({ id = new_uuid(tools.random), resumes = id.session, up_to = point, earlier = list_all and running.up_to(list_all, entry) }, told)
	end }
end
