-- A stand-in for the services of Anthropic and OpenAI, as a program of its own, so that Claude Code and Codex can run with it in a network that has nothing else:
--
--   bin/luajit tests/made_up_models.lua PORT FILE
--
-- FILE: gets each question as a line: its path and its body. The answers are made as the documentation of both says (platform.claude.com/docs/en/api/messages-streaming,
-- developers.openai.com/api/reference/resources/responses/streaming-events). What the "model" does is what the last message of the person says:
--   please run `COMMAND`    please write `FILE` `CONTENT`    please change `FILE` `OLD LINE` `NEW LINE`    please ask `QUESTION` `CHOICE` `CHOICE`    please delegate `WHAT TO SAY`    please be slow
--   please think    please break: the service refuses the question    all else: "Hello, you."
-- Once it's told what became of something, it says "It said: " and that.
local root = arg[0]:match("^(.*)/tests/[^/]*$") or "."
local sandbox = dofile(root .. "/lua/sandbox.lua")
local library = sandbox.modules(root .. "/lua/")
local modules = sandbox.modules(root .. "/tests/", library)
local support = modules.load(root .. "/tests/support.lua")({ root = root, ffi = require("ffi"), jit_off = jit.off, jit_flush = jit.flush, clock = os.clock, collectgarbage = collectgarbage, library = library.require, compile = loadstring,
	architecture = ({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch], read = function(path)
		local file = io.open(path, "rb")
		local bytes = file and file:read("*a")
		if file then file:close() end
		return bytes
	end })
local json = library.require("web.json")
local port, log = tonumber(arg[1]), assert(io.open(arg[2], "ab"))
local sockets = support.connections(function(text) error(text, 0) end)
local world = { c = support.libc, memory = support.memory, sockets = sockets, tools = { now_ms = support.now_ms, wake = sockets.wake }, at_close = function() end }

-- Values of web.json from ordinary tables. NONE: an empty list.
local NULL, NONE = { is = "null" }, { is = "list", items = {} }
local function made(value)
	if type(value) ~= "table" or value.is then return value end
	local all = {}
	for key, one in pairs(value) do all[key] = made(one) end
	if value[1] ~= nil then return { is = "list", items = all } end
	return { is = "object", fields = all }
end
local function text_of(value) return json.write(made(value)) end
local function plain(value)
	if type(value) ~= "table" then return value end
	if value.is == "null" then return nil end
	local all = {}
	for key, one in pairs(value.fields or value.items or {}) do all[key] = plain(one) end
	return all
end
local count = 0
local function id(of)
	count = count + 1
	return ("%s_%d_%04d"):format(of, support.now_ms() % 1e9, count)
end

local function wanted(text)
	local does, rest = text:match("please (%l+)(.*)")
	local todo = { does = does or "greet" }
	for one in (rest or ""):gmatch("`([^`]*)`") do todo[#todo + 1] = one end
	return todo
end

-- Whoever writes the events of one answer: event(name, fields), and `all` of them.
local function events()
	local own = { all = {} }
	function own.event(name, fields)
		fields.type = name
		own.all[#own.all + 1] = "event: " .. name .. "\ndata: " .. text_of(fields) .. "\n\n"
	end
	return own
end

local function anthropic(body)
	local last
	for _, message in ipairs(body.messages) do if message.role == "user" then last = message end end
	local said, result = "", nil
	for _, block in ipairs(type(last.content) == "table" and last.content or { { type = "text", text = last.content } }) do
		if block.type == "text" and not block.text:find("^<system%-reminder>") then said = said .. block.text
		elseif block.type == "tool_result" then
			local content = block.content
			if type(content) == "table" then content = content[1] and content[1].text end
			result = (block.is_error and "error: " or "") .. (content or "")
		end
	end
	local own, index = events(), -1
	local event = own.event
	local function block(start, deltas)
		index = index + 1
		event("content_block_start", { index = index, content_block = start })
		for _, delta in ipairs(deltas) do event("content_block_delta", { index = index, delta = delta }) end
		event("content_block_stop", { index = index })
	end
	local function say(text)
		local parts = {}
		for part in text:gmatch("%s*%S+") do parts[#parts + 1] = { type = "text_delta", text = part } end
		block({ type = "text", text = "" }, parts)
	end
	event("message_start", { message = { id = id("msg"), type = "message", role = "assistant", model = body.model, content = NONE, stop_reason = NULL, stop_sequence = NULL, usage = { input_tokens = 100, output_tokens = 1, cache_read_input_tokens = 20, cache_creation_input_tokens = 0 } } })
	local todo, reason, how = result and { does = "tell" } or wanted(said), "end_turn", nil
	-- OpenCode has other names.
	local names = {}
	for _, tool in ipairs(body.tools or {}) do names[tool.name:lower()] = tool.name end
	names.bash, names.agent = names.bash or names.shell, names.agent or names.task or names.subagent
	local THEIRS = { file_path = "path", old_string = "oldString", new_string = "newString", subagent_type = "agent" }
	local function use(name, input)
		reason = "tool_use"
		name = names[name:lower()] or name
		if names.subagent then
			local own = {}
			for key, value in pairs(input) do own[THEIRS[key] or key] = value end
			own.run_in_background, own.agent = nil, own.agent and "general"
			input = own
		end
		block({ type = "tool_use", id = id("toolu"), name = name, input = {} }, { { type = "input_json_delta", partial_json = text_of(input) } })
	end
	if not body.tools or not body.tools[1] then say("A title")
	elseif todo.does == "tell" then say("It said: " .. result)
	elseif todo.does == "run" then
		say("I'll run it.")
		use("Bash", { command = todo[1], description = "Runs it" })
	elseif todo.does == "write" then use("Write", { file_path = todo[1], content = todo[2] })
	elseif todo.does == "change" then use("Edit", { file_path = todo[1], old_string = todo[2], new_string = todo[3] })
	elseif todo.does == "ask" then use("AskUserQuestion", { questions = { { question = todo[1], header = "Question", multiSelect = false, options = { { label = todo[2], description = "The first" }, { label = todo[3], description = "The second" } } } } })
	elseif todo.does == "delegate" then use("Agent", { description = "A small task", prompt = todo[1], subagent_type = "general-purpose", run_in_background = false })
	elseif todo.does == "think" then
		block({ type = "thinking", thinking = "", signature = "" }, { { type = "thinking_delta", thinking = "Let me see." }, { type = "signature_delta", signature = "c2lnbmVk" } })
		say("I've thought.")
	elseif todo.does == "be" then
		say(("Slowly on. "):rep(2000))
		how = { per_ms = 2 }
	else say("Hello, you.") end
	event("message_delta", { delta = { stop_reason = reason, stop_sequence = NULL }, usage = { input_tokens = 100, cache_read_input_tokens = 20, output_tokens = 12 } })
	event("message_stop", {})
	return table.concat(own.all), how
end

local function openai(body)
	local said, result = "", nil
	for i = #body.input, 1, -1 do
		local item = body.input[i]
		if item.type == "function_call_output" or item.type == "custom_tool_call_output" then
			local output = item.output
			if type(output) == "table" then output = output[1] and output[1].text end
			result = output or ""
			break
		end
		if item.role == "user" then
			for _, block in ipairs(item.content) do said = said .. (block.text or "") end
			break
		end
	end
	local own, items, number, response = events(), {}, 0, id("resp")
	local function event(name, fields)
		fields.sequence_number = number
		number = number + 1
		own.event(name, fields)
	end
	local function item(value, deltas)
		local at = #items
		items[at + 1] = value
		local begun = {}
		for key, one in pairs(value) do begun[key] = one end
		-- A text comes in its pieces.
		if deltas then begun.content, begun.status = NONE, "in_progress" end
		event("response.output_item.added", { output_index = at, item = begun })
		for _, delta in ipairs(deltas or {}) do event("response.output_text.delta", { item_id = value.id, output_index = at, content_index = 0, delta = delta }) end
		event("response.output_item.done", { output_index = at, item = value })
	end
	local function say(text)
		local parts = {}
		for part in text:gmatch("%s*%S+") do parts[#parts + 1] = part end
		item({ type = "message", id = id("msg"), role = "assistant", status = "completed", content = { { type = "output_text", text = text, annotations = NONE } } }, parts)
	end
	event("response.created", { response = { id = response, object = "response", status = "in_progress", output = NONE } })
	local has, spaces = {}, {}
	for _, tool in ipairs(body.tools or {}) do
		has[tool.name or tool.type] = tool.type
		for _, inner in ipairs(tool.tools or {}) do spaces[inner.name] = tool.name end
	end
	local todo, how = result and { does = "tell" } or wanted(said), nil
	local function use(name, input) item({ type = "function_call", id = id("fc"), call_id = id("call"), name = name, namespace = spaces[name], arguments = text_of(input), status = "completed" }) end
	local shell, word = has.exec_command and "exec_command" or "shell_command", has.exec_command and "cmd" or "command"
	if todo.does == "tell" then say("It said: " .. result)
	elseif todo.does == "run" then
		say("I'll run it.")
		use(shell, { [word] = todo[1], sandbox_permissions = "require_escalated", justification = "It has to be run" })
	elseif todo.does == "write" or todo.does == "change" then
		local patch = "*** Begin Patch\n" .. (todo.does == "write" and "*** Add File: " .. todo[1] .. "\n+" .. todo[2]:gsub("\n", "\n+") or "*** Update File: " .. todo[1] .. "\n@@\n-" .. todo[2] .. "\n+" .. todo[3]) .. "\n*** End Patch"
		if has.apply_patch == "custom" then item({ type = "custom_tool_call", id = id("ctc"), call_id = id("call"), name = "apply_patch", input = patch, status = "completed" })
		else use(shell, { [word] = "apply_patch <<'EOF'\n" .. patch .. "\nEOF" }) end
	elseif todo.does == "ask" then use("request_user_input", { questions = { { id = "which", header = "Question", question = todo[1], options = { { label = todo[2], description = "The first" }, { label = todo[3], description = "The second" } } } } })
	elseif todo.does == "delegate" then use("spawn_agent", { message = todo[1] })
	elseif todo.does == "think" then
		item({ type = "reasoning", id = id("rs"), summary = { { type = "summary_text", text = "Let me see." } }, encrypted_content = "c2VhbGVk" })
		say("I've thought.")
	elseif todo.does == "be" then
		say(("Slowly on. "):rep(2000))
		how = { per_ms = 2 }
	else say("Hello, you.") end
	event("response.completed", { response = { id = response, object = "response", status = "completed", output = items, usage = { input_tokens = 120, input_tokens_details = { cached_tokens = 20 }, output_tokens = 12, output_tokens_details = { reasoning_tokens = 0 }, total_tokens = 132 } } })
	return table.concat(own.all), how
end

local JSON, STREAM = { ["Content-Type"] = "application/json" }, { ["Content-Type"] = "text/event-stream" }
modules.require("made_up_site")(world, function(request)
	log:write(request.method, " ", request.target, " ", request.body, "\n")
	log:flush()
	local path = request.target:match("^[^?]*")
	local make = path == "/v1/messages" and anthropic or path == "/v1/responses" and openai
	if request.method ~= "POST" or not make then return 404, JSON, '{"type":"error","error":{"type":"not_found_error","message":"there is no such thing here"}}' end
	if request.body:find("please break", 1, true) then return 400, JSON, '{"type":"error","error":{"type":"invalid_request_error","message":"made up trouble"}}' end
	local text, how = make(plain(assert(json.read(request.body, 200))))
	return 200, STREAM, text, how
end, port)
while true do sockets.wait(1000) end
