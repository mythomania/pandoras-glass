-- What Claude Code writes, as lines of JSON: in the files of its sessions, and while it runs as a program for programs. No description of either is published, so this is by
-- hand: from the types of @anthropic-ai/claude-agent-sdk 0.3.358, what 2.1.355 wrote against a stand-in of its service, and normalize-chat-sessions' reading of older files.
--
--   claude_lines.new(known, session_id) -> read(line, find_session) -> a list of Pieces, for a line that is an "assistant" or "user", or in files a "system", and says nothing else
--     find_session(tool_id) -> the Session of what was delegated with it, or nil
--   Piece.is: "entry": entry. "begins": an Action, called tool_id. "ends": what became of it: files: what really changed, nil if it isn't said
--   claude_lines.doing(tool_name, input, directory, session) -> a session.Doing
--   claude_lines.finished(known, entry, ends) -> the Action after that
--   claude_lines.time(text) -> Unix seconds, or nil
local json = require("web.json")
local known_ones = require("agent_sessions.known")
local patches = require("agent_sessions.patches")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")
local times = require("services.times")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: Told = { is = "entry", entry = sessions.Entry }
--: Begins = { is = "begins", tool_id = String, entry = sessions.Entry }
--: Ends = { is = "ends", tool_id = String, how = sessions.How, result = String, files = Optional(List(sessions.FileChange)) }
--: Piece = OneOf(Told, Begins, Ends)

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE = {} --: is(NONE, Fields)
-- What it adds as if the person had said it.
local ADDED = { "^<system%-reminder>", "^<local%-command", "^<task%-notification>", "^<command%-", "^Caveat: The messages below", "^This session is being continued from a previous conversation" }
local INTERRUPTED = "^%[Request interrupted by user"
-- Of "system", what is only bookkeeping, or is told in another way, too.
local QUIET = { init = true, status = true, thinking_tokens = true, task_started = true, task_progress = true, task_updated = true, task_notification = true, session_state_changed = true, permission_denied = true,
	turn_duration = true, stop_hook_summary = true, hook_started = true, hook_progress = true, hook_response = true, files_persisted = true, commands_changed = true, local_command = true, away_summary = true }

function M.time(text)
	--: is(text, Optional(String))
	return text and times.seconds(text) or nil
end
--: is_function(M.time, { Optional(String) }, { Optional(Number) })

local function text_in(value)
	--: is(value, Optional(Json))
	local whole = text_of(value)
	if whole then return whole end
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(items_of(value) or {}) do
		local own = fields_of(one) or NONE
		all[#all + 1] = text_of(own.text) or "[" .. (text_of(own.type) or "something") .. "]"
	end
	return table.concat(all, "\n")
end
--: is_function(text_in, { Optional(Json) }, { String })

local function with_edits(path, edits)
	--: is(path, String)
	--: is(edits, List(Json))
	local parts = {}
	--: is(parts, List(sessions.Part))
	for _, one in ipairs(edits) do
		local own = fields_of(one) or NONE
		parts[#parts + 1] = { old_text = text_of(own.old_string) or "", new_text = text_of(own.new_string) or "" }
	end
	return { is = "changes", files = { { is = "edited", path = path, parts = parts } } }
end
--: is_function(with_edits, { String, List(Json) }, { sessions.Doing })

function M.doing(tool_name, input, directory, session)
	--: is(tool_name, String)
	--: is(input, Json)
	--: is(directory, Optional(String))
	--: is(session, Optional(sessions.Session))
	local own = fields_of(input) or NONE
	local path, command, content, task = text_of(own.file_path), text_of(own.command), text_of(own.content), text_of(own.prompt)
	if tool_name == "Bash" and command then return { is = "runs", command = command, directory = directory } end
	if tool_name == "Write" and path and content then return { is = "changes", files = { { is = "written", path = path, content = content } } } end
	if tool_name == "Edit" and path then return with_edits(path, { input }) end
	if tool_name == "MultiEdit" and path then return with_edits(path, items_of(own.edits) or {}) end
	-- It has had both names.
	if (tool_name == "Agent" or tool_name == "Task") and task then return { is = "delegates", task = task, session = session } end
	return { is = "other", name = tool_name, given = json.write(input) }
end
--: is_function(M.doing, { String, Json, Optional(String), Optional(sessions.Session) }, { sessions.Doing })

function M.finished(known, entry, ends)
	--: is(known, known_ones.Known)
	--: is(entry, sessions.Entry)
	--: is(ends, Ends)
	local id = known.entry_id(entry)
	if entry.is ~= "action" or not id then return entry end
	local files = ends.files
	local changed = { is = "changes", files = files or {} } --: is(changed, sessions.Doing)
	return known.action(id, files and entry.does.is == "changes" and ends.how == "done" and changed or entry.does, ends.how, ends.result)
end
--: is_function(M.finished, { known_ones.Known, sessions.Entry, Ends }, { sessions.Entry })

-- What a result says besides the text for the agent: only that has the change as it was made.
local function files_in(value)
	--: is(value, Optional(Json))
	local own = fields_of(value) or NONE
	local path, hunks, content = text_of(own.filePath), items_of(own.structuredPatch), text_of(own.content)
	if not path or not hunks then return nil end
	if #hunks == 0 then return content and { { is = "written", path = path, content = content } } or nil end
	local lines = {}
	--: is(lines, List(String))
	for _, one in ipairs(hunks) do
		lines[#lines + 1] = "@@"
		for _, line in ipairs(items_of((fields_of(one) or NONE).lines) or {}) do if type(line) == "string" then lines[#lines + 1] = line end end
	end
	return { { is = "edited", path = path, parts = patches.parts(lines) } }
end
--: is_function(files_in, { Optional(Json) }, { Optional(List(sessions.FileChange)) })

-- How the file and the program say it when somebody refused it.
local function was_refused(line)
	--: is(line, Fields)
	local decision = fields_of(line.permissionDecision)
	if decision then return decision.decision == "reject" end
	for _, one in ipairs(items_of(line.tool_result_meta) or {}) do
		local own = fields_of((fields_of(one) or NONE).permission_decision)
		if own and own.decision == "reject" then return true end
	end
	return false
end
--: is_function(was_refused, { Fields }, { Boolean })

function M.new(known, session_id)
	--: is(known, known_ones.Known)
	--: is(session_id, String)
	return function(line, find_session)
		--: is(line, Fields)
		--: is(find_session, Function({ String }, { Optional(sessions.Session) }))
		local all, kind = {}, text_of(line.type)
		--: is(all, List(Piece))
		local message = fields_of(line.message) or NONE
		local uuid, at = text_of(line.uuid) or "", M.time(text_of(line.timestamp))
		local function id(part, point)
			--: is(part, Number)
			--: is(point, Optional(String))
			return { session = session_id, id = uuid .. " " .. part, point = point, at_unix_seconds = at }
		end
		--: is_function(id, { Number, Optional(String) }, { known_ones.Id })
		local function tell(entry)
			--: is(entry, sessions.Entry)
			all[#all + 1] = { is = "entry", entry = entry }
		end
		--: is_function(tell, { sessions.Entry }, {})
		if kind == "system" then
			local what = text_of(line.subtype) or "system"
			if what == "compact_boundary" then tell(known.notice(id(1), "What was said before was summed up for the agent", false))
			elseif what == "api_error" then tell(known.notice(id(1), "The service failed: " .. json.write(line.error or ""), true))
			elseif not QUIET[what] then tell(known.unknown(id(1), what, json.write({ is = "object", fields = line }))) end
			return all
		end
		local content = message.content
		local whole = { is = "object", fields = { type = "text", text = content or "" } } --: is(whole, Json)
		local blocks = items_of(content) or { whole }
		for i, block in ipairs(blocks) do
			local own = fields_of(block) or NONE
			local what, text = text_of(own.type) or "", text_of(own.text)
			if kind == "assistant" then
				if text and (line.isApiErrorMessage == true or line.error ~= nil and message.model == "<synthetic>") then tell(known.notice(id(i), text, true))
				-- Written when there was nothing to say.
				elseif text and message.model == "<synthetic>" and text == "No response requested." then text = nil
				elseif what == "text" and text then
					-- Only the last block of a line, as one can only go on from whole lines.
					if text ~= "" then tell(known.text(id(i, i == #blocks and uuid ~= "" and uuid or nil), "agent", text)) end
				elseif what == "thinking" or what == "redacted_thinking" then
					local thought = text_of(own.thinking) or ""
					-- The service often sends only a signature.
					if thought ~= "" then tell(known.thought(id(i), thought)) end
				elseif what == "tool_use" then
					local tool_id, name = text_of(own.id) or "", text_of(own.name) or ""
					all[#all + 1] = { is = "begins", tool_id = tool_id, entry = known.action(id(i), M.doing(name, own.input or "", text_of(line.cwd), find_session(tool_id)), "running", nil) }
				else tell(known.unknown(id(i), what, json.write(block))) end
			elseif what == "text" and text then
				local is_added = line.isMeta == true or line.isSynthetic == true or line.isCompactSummary == true
				for _, pattern in ipairs(ADDED) do if text:find(pattern) then is_added = true end end
				if text:find(INTERRUPTED) then tell(known.notice(id(i), "It was stopped", false)) else tell(known.text(id(i), is_added and "program" or "person", text)) end
			elseif what == "tool_result" then
				local result = line.toolUseResult
				if result == nil then result = line.tool_use_result end
				local said = text_in(own.content)
				local how = "done" --: is(how, sessions.How)
				if own.is_error == true then
					how = "failed"
					if said:find(INTERRUPTED) or line.interruptedByCancel == true or (fields_of(result) or NONE).interrupted == true then how = "stopped"
					elseif was_refused(line) then how = "refused" end
				end
				all[#all + 1] = { is = "ends", tool_id = text_of(own.tool_use_id) or "", how = how, result = said, files = files_in(result) }
			else tell(known.unknown(id(i), what, json.write(block))) end
		end
		return all
	end
end
--: is_function(M.new, { known_ones.Known, String }, { Function({ Fields, Function({ String }, { Optional(sessions.Session) }) }, { List(Piece) }) })

return M
