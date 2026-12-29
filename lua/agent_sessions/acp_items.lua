-- What agents say through the Agent Client Protocol, version 1 (https://agentclientprotocol.com), as what a session.Session has.
--
--   acp_items.text_of(content) -> a ContentBlock as text. For what is none, only what it is: "[image]"
--   acp_items.is_text(content) -> whether it's nothing but text
--   acp_items.doing(tool) -> a session.Doing. tool: the fields of a ToolCall or ToolCallUpdate. It is "runs" only if the agent gave a command and nothing with it that isn't known here, as
--     somebody decides by it what to allow. Many agents say the command only in the title: then it's "other", with all that was said
--   acp_items.explained(tool) -> what the agent says beside that, for people, or nil
--   acp_items.result(tool) -> what came out of it, or nil
--   acp_items.edited(before, after) -> the parts that differ, by lines
local difference = require("text.difference")
local json = require("web.json")
local pieces = require("text.pieces")
local schema = require("net.schema")
local sessions = require("agent_sessions.session")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local NONE = {} --: is(NONE, Fields)
-- What can stand beside a command without changing what it does.
local HARMLESS = { command = true, cwd = true, workdir = true, description = true, timeout = true }
--: is(HARMLESS, Set(String))

function M.is_text(content)
	--: is(content, Fields)
	return content.type == "text" and type(content.text) == "string"
end
--: is_function(M.is_text, { Fields }, { Boolean })

function M.text_of(content)
	--: is(content, Fields)
	local kind = text_of(content.type) or "something"
	if kind == "text" then return text_of(content.text) or "" end
	if kind == "resource_link" then return "[" .. (text_of(content.uri) or text_of(content.name) or kind) .. "]" end
	local resource = fields_of(content.resource)
	if resource then return text_of(resource.text) or "[" .. (text_of(resource.uri) or kind) .. "]" end
	return "[" .. kind .. "]"
end
--: is_function(M.text_of, { Fields }, { String })

function M.edited(before, after)
	--: is(before, String); is(after, String)
	local work = difference.new(pieces.of(before), pieces.of(after), { ignores_space = false })
	while not work:step(4096) do end
	local parts = {}
	--: is(parts, List(sessions.Part))
	for i, one in ipairs(work.regions) do parts[i] = { old_text = before:sub(one.from_before + 1, one.to_before), new_text = after:sub(one.from_after + 1, one.to_after) } end
	return parts
end
--: is_function(M.edited, { String, String }, { List(sessions.Part) })

local function texts_in(tool)
	--: is(tool, Fields)
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(items_of(tool.content) or {}) do
		local own = fields_of(one) or NONE
		if own.type == "content" then all[#all + 1] = M.text_of(fields_of(own.content) or NONE)
		elseif own.type ~= "diff" then all[#all + 1] = "[" .. (text_of(own.type) or "something") .. "]" end
	end
	return table.concat(all, "\n")
end
--: is_function(texts_in, { Fields }, { String })

local function files_in(tool)
	--: is(tool, Fields)
	local files = {}
	--: is(files, List(sessions.FileChange))
	for _, one in ipairs(items_of(tool.content) or {}) do
		local own = fields_of(one) or NONE
		local path, before, after = text_of(own.path), text_of(own.oldText), text_of(own.newText)
		if own.type == "diff" and path and after then
			if before then files[#files + 1] = { is = "edited", path = path, parts = M.edited(before, after) } else files[#files + 1] = { is = "written", path = path, content = after } end
		end
	end
	return files
end
--: is_function(files_in, { Fields }, { List(sessions.FileChange) })

-- The command, and where it runs, if that's all that the agent says it gave to the tool.
local function command_in(tool)
	--: is(tool, Fields)
	local input = fields_of(tool.rawInput)
	local command = input and text_of(input.command)
	if tool.kind ~= "execute" or not input or not command then return nil, nil end
	for name in pairs(input) do if not HARMLESS[name] then return nil, nil end end
	return command, text_of(input.cwd) or text_of(input.workdir)
end
--: is_function(command_in, { Fields }, { Optional(String), Optional(String) })

function M.doing(tool)
	--: is(tool, Fields)
	local command, directory = command_in(tool)
	if command then return { is = "runs", command = command, directory = directory } end
	if tool.kind ~= "execute" then
		local files = files_in(tool)
		if #files > 0 then return { is = "changes", files = files } end
	end
	local given = {} --: is(given, Fields)
	for _, name in ipairs({ "title", "rawInput", "locations", "content" }) do given[name] = tool[name] end
	return { is = "other", name = text_of(tool.name) or text_of(tool.kind) or "something that the agent doesn't name", given = json.write({ is = "object", fields = given }) }
end
--: is_function(M.doing, { Fields }, { sessions.Doing })

function M.explained(tool)
	--: is(tool, Fields)
	local command = command_in(tool)
	local all, input = {}, fields_of(tool.rawInput) or NONE
	--: is(all, List(String))
	local described = command and text_of(input.description) or nil
	for _, one in ipairs({ text_of(tool.title) or "", described or "", texts_in(tool) }) do if one ~= "" and one ~= command then all[#all + 1] = one end end
	return #all > 0 and table.concat(all, "\n") or nil
end
--: is_function(M.explained, { Fields }, { Optional(String) })

function M.result(tool)
	--: is(tool, Fields)
	local text = texts_in(tool)
	if text ~= "" then return text end
	local raw = tool.rawOutput
	if raw == nil or type(raw) == "table" and raw.is == "null" then return nil end
	return text_of(raw) or json.write(raw)
end
--: is_function(M.result, { Fields }, { Optional(String) })

return M
