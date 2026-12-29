-- What an agent says about one session while it works, or while it shows a saved one (session/update of the Agent Client Protocol, version 1), as what a running.Live has.
--
--   acp_updates.new(live, known, session_id, uses) -> AcpUpdates
--     uses: drop_updates(numbers, stand_in_text), may_lose_update(number, count_bytes): talking.ProgramTalk's. What came in pieces is kept as one message once it's whole
--       is_said_now(): false while a saved session is shown, as nobody says when that was
--   AcpUpdates: hear_update(update, message) -> whether it belongs to what the agent was told, and not to the session in general
--     person_says(text, message) -> the Entry of what a client told it. Agents that say it once more aren't told of twice
--     finish_writing(): whatever comes next is something else. finish_tools(how): what is still running came to that
--     tool_so_far(update) -> all that is known of the tool, with this. was_refused(tool_id): somebody refused it
--     hear_mode(answer, message): what a session's beginning says about how much the agent asks for
local acp_items = require("agent_sessions.acp_items")
local json = require("web.json")
local kept_programs = require("kept_programs.kept_program")
local known_ones = require("agent_sessions.known")
local rpc_talking = require("kept_programs.rpc_talking")
local running = require("agent_sessions.running")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")

local M = {}

--: local Fields = schema.Fields
--: local KeptMessage = kept_programs.KeptMessage
--: UpdateUses = { drop_updates = Function({ List(Number), Optional(String) }, {}), may_lose_update = Function({ Number, Number }, {}), is_said_now = Function({}, { Boolean }) }
--: AcpUpdates = { hear_update = Function({ Fields, KeptMessage }, { Boolean }), person_says = Function({ String, KeptMessage }, { sessions.Entry }), finish_writing = Function({}, {}), finish_tools = Function({ sessions.How }, {}), tool_so_far = Function({ Fields }, { Fields }), was_refused = Function({ String }, {}), hear_mode = Function({ Fields, KeptMessage }, {}) }
-- A text or thought that isn't whole yet. is_all_text: then one message can say the same
-- joined_count: how many of the texts are in such a message already. chunk_numbers, is_all_text: of the ones after them
--: WrittenSoFar = { chunk_kind = String, chunk_message_id = Optional(String), chunk_id = known_ones.Id, chunk_texts = List(String), chunk_bytes = Number, chunk_numbers = List(Number), is_all_text = Boolean, joined_count = Number }
-- tool_numbers: of the messages about it that one could say, after the first, which stays where it is among the others.
--: ToolSoFar = { tool_fields = Fields, tool_entry_id = known_ones.Id, tool_numbers = List(Number), tool_how = sessions.How }

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE = {} --: is(NONE, Fields)
-- So many pieces of a text are kept one by one, as each takes much more room than what it says.
local MOST_CHUNKS = 200
-- So many updates of a running tool are kept, as each can have all that it wrote so far.
local MOST_UPDATES = 20
-- A longer text becomes several entries, so that none that never ends is held in memory.
local LONGEST = 262144
-- What says nothing about the conversation.
local QUIET = { available_commands_update = true, session_info_update = true, compaction_summary_chunk = true, usage_update = true }
--: is(QUIET, Set(String))
local HOW = { pending = "running", in_progress = "running", completed = "done", failed = "failed" }
--: is(HOW, Map(String, sessions.How))

local function is_there(value)
	--: is(value, Optional(json.Json))
	return value ~= nil and not (type(value) == "table" and value.is == "null")
end
--: is_function(is_there, { Optional(json.Json) }, { Boolean })

function M.new(live, known, session_id, uses)
	--: is(live, running.Live); is(known, known_ones.Known); is(session_id, String); is(uses, UpdateUses)
	local writing, tools, refused, plan_id, plan_number, mode, said_last = nil, {}, {}, nil, nil, nil, nil
	--: is(refused, Set(String))
	--: is(writing, Optional(WrittenSoFar)); is(tools, Map(String, ToolSoFar)); is(plan_id, Optional(known_ones.Id)); is(plan_number, Optional(Number)); is(mode, Optional(String)); is(said_last, Optional(String))

	local function id_of(message, what)
		--: is(message, KeptMessage); is(what, String)
		-- The first message that it began with, also once others are kept as one.
		return { session = session_id, id = ("%s %d"):format(what, message.stands_from), at_unix_seconds = uses.is_said_now() and message.told_at_unix_seconds or nil }
	end
	--: is_function(id_of, { KeptMessage, String }, { known_ones.Id })
	local function lose(message) uses.may_lose_update(message.message_number, #message.message_text) end
	--: is_function(lose, { KeptMessage }, {})
	local function stand_in(numbers, update)
		--: is(numbers, List(Number)); is(update, Fields)
		if #numbers < 2 then return end
		uses.drop_updates(numbers, rpc_talking.note("session/update", { sessionId = session_id, update = { is = "object", fields = update } }))
	end
	--: is_function(stand_in, { List(Number), Fields }, {})

	-- What was written since the last time, in one message. Each has messages of its own, so nothing is there twice if one of them can't be.
	local function join_chunks(own)
		--: is(own, WrittenSoFar)
		local first = own.joined_count + 1
		if own.is_all_text then stand_in(own.chunk_numbers, { sessionUpdate = own.chunk_kind, messageId = own.chunk_message_id, content = { is = "object", fields = { type = "text", text = table.concat(own.chunk_texts, "", first) } } }) end
		own.joined_count, own.chunk_numbers, own.is_all_text = #own.chunk_texts, {}, true
	end
	--: is_function(join_chunks, { WrittenSoFar }, {})
	local function finish_writing()
		local own = writing
		if not own then return end
		writing = nil
		join_chunks(own)
		local text, by_person = table.concat(own.chunk_texts), own.chunk_kind == "user_message_chunk"
		if text == "" then return end
		if by_person and text == said_last then
			said_last = nil
			return
		end
		live.add(own.chunk_kind == "agent_thought_chunk" and known.thought(own.chunk_id, text) or known.text(own.chunk_id, by_person and "person" or "agent", text))
	end

	local function hear_chunk(kind, update, message)
		--: is(kind, String); is(update, Fields); is(message, KeptMessage)
		local content, message_id = fields_of(update.content) or NONE, text_of(update.messageId)
		local own = writing
		if own and (own.chunk_kind ~= kind or own.chunk_message_id ~= message_id or own.chunk_bytes > LONGEST) then
			finish_writing()
			own = nil
		end
		if not own then
			own = { chunk_kind = kind, chunk_message_id = message_id, chunk_id = id_of(message, "message"), chunk_texts = {}, chunk_bytes = 0, chunk_numbers = {}, is_all_text = true, joined_count = 0 } --: is(own, WrittenSoFar)
			writing = own
		end
		local text = acp_items.text_of(content)
		own.chunk_texts[#own.chunk_texts + 1], own.chunk_bytes = text, own.chunk_bytes + #text
		own.chunk_numbers[#own.chunk_numbers + 1] = message.message_number
		if not acp_items.is_text(content) then own.is_all_text = false end
		lose(message)
		if #own.chunk_numbers >= MOST_CHUNKS then join_chunks(own) end
		if kind ~= "user_message_chunk" and text ~= "" then live.writing(kind == "agent_thought_chunk", text) end
	end
	--: is_function(hear_chunk, { String, Fields, KeptMessage }, {})

	local function merged(before, update)
		--: is(before, Fields); is(update, Fields)
		local all = {} --: is(all, Fields)
		for name, value in pairs(before) do all[name] = value end
		-- What is null or left out stays as it was.
		for name, value in pairs(update) do if is_there(value) then all[name] = value end end
		return all
	end
	--: is_function(merged, { Fields, Fields }, { Fields })
	local function entry_of(own)
		--: is(own, ToolSoFar)
		return known.action(own.tool_entry_id, acp_items.doing(own.tool_fields), own.tool_how, own.tool_how ~= "running" and acp_items.result(own.tool_fields) or nil)
	end
	--: is_function(entry_of, { ToolSoFar }, { sessions.Entry })

	local function hear_tool(update, message)
		--: is(update, Fields); is(message, KeptMessage)
		local id = text_of(update.toolCallId) or ""
		local before = tools[id]
		local all, numbers = merged(before and before.tool_fields or NONE, update), {}
		--: is(numbers, List(Number))
		all.sessionUpdate = "tool_call_update"
		local how = HOW[text_of(all.status) or "pending"] or "unknown"
		if how == "failed" and refused[id] then how = "refused" end
		if before then
			for i, one in ipairs(before.tool_numbers) do numbers[i] = one end
			numbers[#numbers + 1] = message.message_number
		end
		lose(message)
		-- Something can still follow what is done.
		if how ~= "running" or #numbers >= MOST_UPDATES then
			stand_in(numbers, all)
			if before then numbers = { message.message_number } end
		end
		local own = { tool_fields = all, tool_entry_id = before and before.tool_entry_id or id_of(message, "tool"), tool_numbers = numbers, tool_how = how } --: is(own, ToolSoFar)
		tools[id] = own
		if before then live.change(entry_of(own)) else live.add(entry_of(own)) end
	end
	--: is_function(hear_tool, { Fields, KeptMessage }, {})

	-- Newer agents have it among the options of the session.
	local function hear_mode(said, message)
		--: is(said, Fields); is(message, KeptMessage)
		local modes = fields_of(said.modes)
		local now = text_of(said.currentModeId) or modes and text_of(modes.currentModeId) or nil
		for _, one in ipairs(modes and items_of(modes.availableModes) or {}) do
			local own = fields_of(one) or NONE
			if own.id == now then now = text_of(own.name) or now end
		end
		for _, one in ipairs(items_of(said.configOptions) or {}) do
			local own = fields_of(one) or NONE
			if own.category == "mode" then now = text_of(own.currentValue) or now end
		end
		if not now or now == mode then return end
		mode = now
		live.add(known.notice(id_of(message, "mode"), "The agent works in its mode “" .. now .. "”, which decides what it asks for", false))
	end
	--: is_function(hear_mode, { Fields, KeptMessage }, {})

	local function hear_update(update, message)
		--: is(update, Fields); is(message, KeptMessage)
		local kind, number = text_of(update.sessionUpdate) or "", message.message_number
		if QUIET[kind] then
			uses.drop_updates({ number }, nil)
			return false
		end
		if kind == "agent_message_chunk" or kind == "agent_thought_chunk" or kind == "user_message_chunk" then
			hear_chunk(kind, update, message)
			return kind ~= "user_message_chunk"
		end
		if kind == "tool_call_update" and tools[text_of(update.toolCallId) or ""] then
			hear_tool(update, message)
			return true
		end
		if kind == "current_mode_update" or kind == "config_option_update" then
			hear_mode(update, message)
			lose(message)
			return false
		end
		finish_writing()
		if kind == "tool_call" or kind == "tool_call_update" then
			hear_tool(update, message)
			return true
		end
		if kind == "plan" then
			local first, before = plan_id, plan_number
			local id = first or id_of(message, "plan")
			local entry = known.unknown(id, "plan", json.write(update.entries or ""))
			plan_id, plan_number = id, first and number
			if first then live.change(entry) else live.add(entry) end
			-- Each says all of it. The first stays where it is among the others.
			if before then uses.drop_updates({ before }, nil) end
			lose(message)
			return true
		end
		if kind == "notice" then
			local more = text_of(update.description)
			live.add(known.notice(id_of(message, "notice"), (text_of(update.title) or "") .. (more and "\n" .. more or ""), update.severity ~= "info"))
			lose(message)
			return false
		end
		if kind == "compaction_update" then
			if update.status == "completed" then live.add(known.notice(id_of(message, "notice"), "What was said before was summed up for the agent", false))
			elseif update.status == "failed" then live.add(known.notice(id_of(message, "notice"), "What was said before couldn't be summed up for the agent: " .. (text_of(update.error) or "it didn't say why"), true)) end
			lose(message)
			return true
		end
		live.add(known.unknown(id_of(message, "update"), kind, json.write({ is = "object", fields = update })))
		lose(message)
		return true
	end
	--: is_function(hear_update, { Fields, KeptMessage }, { Boolean })

	return { hear_update = hear_update, finish_writing = finish_writing, hear_mode = hear_mode, person_says = function(text, message)
		finish_writing()
		said_last, plan_id, plan_number = text, nil, nil
		local entry = known.text(id_of(message, "message"), "person", text)
		live.add(entry)
		return entry
	end, finish_tools = function(how)
		finish_writing()
		for id, one in pairs(tools) do
			if one.tool_how == "running" then live.change(entry_of({ tool_fields = one.tool_fields, tool_entry_id = one.tool_entry_id, tool_numbers = {}, tool_how = refused[id] and "refused" or how })) end
		end
		tools, refused = {}, {}
	end, tool_so_far = function(update)
		local own = tools[text_of(update.toolCallId) or ""]
		return own and merged(own.tool_fields, update) or update
	end, was_refused = function(tool_id) refused[tool_id] = true end }
end
--: is_function(M.new, { running.Live, known_ones.Known, String, UpdateUses }, { AcpUpdates })

return M
