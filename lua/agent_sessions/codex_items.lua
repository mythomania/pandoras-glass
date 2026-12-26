-- What a session of Codex consists of, its "items": as its app server tells them ("commandExecution", "aggregatedOutput"), and as its files have them ("CommandExecution",
-- "aggregated_output"), read alike. The names are those of the app server's own description, 0.172.0; those in the files aren't described, and are what that version wrote.
--
--   codex_items.entry(known, id, item, find_session) -> an Entry, or nil for one that has nothing in it. find_session(thread_id) -> the Session of one that was delegated to, or nil
--   codex_items.doing(item, find_session) -> a session.Doing, or nil for what isn't an action
--   codex_items.of_call(name, arguments, directory) -> the same for a call that no item tells of. arguments: the text that the model wrote
--   codex_items.files_of_patch(text) -> what apply_patch does with this text
--   codex_items.delegated(item) -> the thread ids that it delegated to
--   codex_items.directory(text) -> one that is written as "file://…", too
--   codex_items.kind(item) -> such as "commandexecution", for both
local json = require("web.json")
local known_ones = require("agent_sessions.known")
local patches = require("agent_sessions.patches")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields

local fields_of, items_of, text_of, number_of = schema.fields, schema.items, schema.text, schema.number
local NONE = {} --: is(NONE, Fields)

function M.kind(item)
	--: is(item, Fields)
	return ((text_of(item.type) or ""):lower():gsub("_", ""))
end
--: is_function(M.kind, { Fields }, { String })

local function either(item, one, other)
	--: is(item, Fields)
	--: is(one, String)
	--: is(other, String)
	local value = item[one]
	if value == nil then return item[other] end
	return value
end
--: is_function(either, { Fields, String, String }, { Optional(Json) })

function M.directory(text)
	--: is(text, Optional(String))
	if not text or not text:find("^file://") then return text end
	return (text:gsub("^file://", ""):gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end
--: is_function(M.directory, { Optional(String) }, { Optional(String) })

local function texts_in(value)
	--: is(value, Optional(Json))
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(items_of(value) or {}) do
		local own = fields_of(one)
		if type(one) == "string" then all[#all + 1] = one
		elseif own then all[#all + 1] = text_of(own.text) or "[" .. (text_of(own.type) or "something") .. (own.path ~= nil and " " .. (text_of(own.path) or "") or "") .. "]" end
	end
	return table.concat(all, "\n")
end
--: is_function(texts_in, { Optional(Json) }, { String })

local function add_change(all, path, change)
	--: is(all, List(sessions.FileChange))
	--: is(path, String)
	--: is(change, Fields)
	local kind = fields_of(change.kind)
	local what = kind and text_of(kind.type) or text_of(change.type) or ""
	local diff = text_of(change.diff) or text_of(change.unified_diff) or ""
	local moved = text_of(kind and kind.move_path or change.move_path)
	if what == "add" then all[#all + 1] = { is = "written", path = path, content = text_of(change.content) or diff }
	elseif what == "delete" then all[#all + 1] = { is = "removed", path = path }
	else
		if diff ~= "" then all[#all + 1] = { is = "edited", path = path, parts = patches.parts_of_text(diff) } end
		if moved then all[#all + 1] = { is = "moved", path = path, to_path = moved } end
	end
end
--: is_function(add_change, { List(sessions.FileChange), String, Fields }, {})

local function files_in(changes)
	--: is(changes, Optional(Json))
	local all = {}
	--: is(all, List(sessions.FileChange))
	for _, one in ipairs(items_of(changes) or {}) do
		local own = fields_of(one) or NONE
		add_change(all, text_of(own.path) or "", own)
	end
	local by_path = fields_of(changes) or NONE
	for _, path in ipairs(schema.sorted(by_path)) do add_change(all, path, fields_of(by_path[path]) or NONE) end
	return all
end
--: is_function(files_in, { Optional(Json) }, { List(sessions.FileChange) })

-- A command as a shell would take it, so that what is one word is seen to be one.
local function in_words(value)
	--: is(value, Optional(Json))
	local whole = text_of(value)
	if whole then return whole end
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(items_of(value) or {}) do
		local word = text_of(one) or ""
		all[#all + 1] = word:find("^[%w_@%%+=:,./%-]+$") and word or "'" .. word:gsub("'", "'\\''") .. "'"
	end
	return table.concat(all, " ")
end
--: is_function(in_words, { Optional(Json) }, { String })

-- What it's called in the item, and what it was given.
local OTHERS = { mcptoolcall = "tool", dynamictoolcall = "tool", websearch = "query", imageview = "path", imagegeneration = "revisedPrompt", sleep = "durationMs", collabagenttoolcall = "tool", subagentactivity = "kind", functioncalloutput = "name" }
--: is(OTHERS, Map(String, String))

function M.delegated(item)
	--: is(item, Fields)
	local all = {}
	--: is(all, List(String))
	if M.kind(item) ~= "collabagenttoolcall" then return all end
	for _, one in ipairs(items_of(either(item, "receiverThreadIds", "receiver_thread_ids")) or {}) do all[#all + 1] = text_of(one) end
	return all
end
--: is_function(M.delegated, { Fields }, { List(String) })

function M.doing(item, find_session)
	--: is(item, Fields)
	--: is(find_session, Function({ String }, { Optional(sessions.Session) }))
	local kind = M.kind(item)
	if kind == "commandexecution" then return { is = "runs", command = in_words(item.command), directory = M.directory(text_of(item.cwd)) } end
	if kind == "filechange" then return { is = "changes", files = files_in(item.changes) } end
	local tool = text_of(item.tool) or ""
	if kind == "collabagenttoolcall" and tool:lower():gsub("_", "") == "spawnagent" then
		local to = M.delegated(item)[1]
		return { is = "delegates", task = text_of(item.prompt) or "", session = to and find_session(to) }
	end
	if not OTHERS[kind] then return nil end
	local given = {} --: is(given, Fields)
	for name, value in pairs(item) do
		if name ~= "id" and name ~= "type" and name ~= "status" and name ~= "result" and name ~= "error" and not name:find("[aA]t_?[mM]s$") then given[name] = value end
	end
	local server = text_of(item.server) or text_of(item.namespace)
	return { is = "other", name = tool ~= "" and (server and server .. "." or "") .. tool or text_of(item.type) or kind, given = json.write(item.arguments or { is = "object", fields = given }) }
end
--: is_function(M.doing, { Fields, Function({ String }, { Optional(sessions.Session) }) }, { Optional(sessions.Doing) })

local HOW = { inprogress = "running", completed = "done", failed = "failed", declined = "refused", interrupted = "stopped" }
--: is(HOW, Map(String, sessions.How))

function M.entry(known, id, item, find_session)
	--: is(known, known_ones.Known)
	--: is(id, known_ones.Id)
	--: is(item, Fields)
	--: is(find_session, Function({ String }, { Optional(sessions.Session) }))
	local kind, text = M.kind(item), text_of(item.text)
	if kind == "usermessage" then return known.text(id, "person", texts_in(item.content)) end
	if kind == "agentmessage" or kind == "plan" then
		local whole = text or texts_in(item.content)
		return whole ~= "" and known.text(id, "agent", whole) or nil
	end
	if kind == "reasoning" then
		local summary = texts_in(either(item, "summary", "summary_text"))
		if summary == "" then summary = texts_in(either(item, "content", "raw_content")) end
		return summary ~= "" and known.thought(id, summary) or nil
	end
	if kind == "contextcompaction" then return known.notice(id, "What was said before was summed up for the agent", false) end
	local does = M.doing(item, find_session)
	if not does then return known.unknown(id, text_of(item.type) or "", json.write({ is = "object", fields = item })) end
	local status = (text_of(item.status) or ""):lower():gsub("_", "")
	local how = HOW[status] or (status == "" and "done" or "unknown")
	local code = number_of(either(item, "exitCode", "exit_code"))
	if code and code ~= 0 and how == "done" then how = "failed" end
	local result = text_of(either(item, "aggregatedOutput", "aggregated_output")) or text_of(item.stdout)
	local failure, answer = fields_of(item.error), item.result
	if failure then result = text_of(failure.message) or json.write({ is = "object", fields = failure })
	elseif not result and (fields_of(answer) or items_of(answer)) then result = json.write(answer or "") end
	return known.action(id, does, how, result)
end
--: is_function(M.entry, { known_ones.Known, known_ones.Id, Fields, Function({ String }, { Optional(sessions.Session) }) }, { Optional(sessions.Entry) })

-- https://github.com/openai/codex, codex-rs/apply-patch/apply_patch_tool_instructions.md
function M.files_of_patch(text)
	--: is(text, String)
	local all, path, lines, adds = {}, nil, {}, false
	--: is(all, List(sessions.FileChange)); is(path, Optional(String)); is(lines, List(String))
	local function finish()
		local own = path
		if not own then return end
		if adds then
			local parts = patches.parts(lines)[1]
			all[#all + 1] = { is = "written", path = own, content = parts and parts.new_text or "" }
		elseif #lines > 0 then all[#all + 1] = { is = "edited", path = own, parts = patches.parts(lines) } end
		path, lines, adds = nil, {}, false
	end
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local what, name = line:match("^%*%*%* (%u%l+ %l*):? ?(.*)$")
		local added, changed, removed, moved = line:match("^%*%*%* Add File: (.*)$"), line:match("^%*%*%* Update File: (.*)$"), line:match("^%*%*%* Delete File: (.*)$"), line:match("^%*%*%* Move to: (.*)$")
		if added or changed or removed then finish() end
		if added then path, adds = added, true
		elseif changed then path = changed
		elseif removed then all[#all + 1] = { is = "removed", path = removed }
		elseif moved then all[#all + 1] = { is = "moved", path = path or "", to_path = moved }
		elseif line:find("^%*%*%* End Patch") then finish()
		elseif not what and not name and path then lines[#lines + 1] = line end
	end
	finish()
	return all
end
--: is_function(M.files_of_patch, { String }, { List(sessions.FileChange) })

function M.of_call(name, arguments, directory)
	--: is(name, String)
	--: is(arguments, String)
	--: is(directory, Optional(String))
	if name == "apply_patch" then
		local own = fields_of((json.read(arguments, 200)))
		return { is = "changes", files = M.files_of_patch(own and text_of(own.input) or arguments) }
	end
	local own = fields_of((json.read(arguments, 200))) or NONE
	local command = own.command or own.cmd
	if (name == "shell" or name == "shell_command" or name == "exec_command" or name == "container.exec") and command ~= nil then return { is = "runs", command = in_words(command), directory = text_of(own.workdir) or directory } end
	if name == "spawn_agent" then return { is = "delegates", task = text_of(own.message) or "" } end
	return { is = "other", name = name, given = arguments }
end
--: is_function(M.of_call, { String, String, Optional(String) }, { sessions.Doing })

return M
