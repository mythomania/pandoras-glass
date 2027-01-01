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
local pieces = require("text.piece_tree")
local schema = require("net.json_schema")
local sessions = require("agent_sessions.session")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields

local fields_of, items_of, text_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json
local NONE = {} --: is(NONE, Fields)
-- What can stand beside a command without changing what it does.
local HARMLESS = { command = true, cwd = true, workdir = true, description = true, timeout = true }
--: is(HARMLESS, Set(String))

function M.is_text(content)
	--: is(content, Fields)
	--: returns(Boolean)
	return content.type == "text" and type(content.text) == "string"
end

function M.text_from_content_block(content)
	--: is(content, Fields)
	--: returns(String)
	local kind = text_of(content.type) or "something"
	if kind == "text" then return text_of(content.text) or "" end
	if kind == "resource_link" then return "[" .. (text_of(content.uri) or text_of(content.name) or kind) .. "]" end
	local resource = fields_of(content.resource)
	if resource then return text_of(resource.text) or "[" .. (text_of(resource.uri) or kind) .. "]" end
	return "[" .. kind .. "]"
end

function M.edited(before, after)
	--: is(before, String); is(after, String)
	--: returns(List(sessions.Part))
	local work = difference.new(pieces.from_text(before), pieces.from_text(after), { ignores_space = false })
	while not work:run_next_step(4096) do end
	local parts = {}
	--: is(parts, List(sessions.Part))
	for i, one in ipairs(work.regions) do parts[i] = { old_text = before:sub(one.before_start_byte + 1, one.before_end_byte), new_text = after:sub(one.after_start_byte + 1, one.after_end_byte) } end
	return parts
end

local function texts_in(tool)
	--: is(tool, Fields)
	--: returns(String)
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(items_of(tool.content) or {}) do
		local own = fields_of(one) or NONE
		if own.type == "content" then all[#all + 1] = M.text_from_content_block(fields_of(own.content) or NONE)
		elseif own.type ~= "diff" then all[#all + 1] = "[" .. (text_of(own.type) or "something") .. "]" end
	end
	return table.concat(all, "\n")
end

local function files_in(tool)
	--: is(tool, Fields)
	--: returns(List(sessions.FileChange))
	local files = {}
	--: is(files, List(sessions.FileChange))
	for _, one in ipairs(items_of(tool.content) or {}) do
		local own = fields_of(one) or NONE
		local path, before, after = text_of(own.path), text_of(own.oldText), text_of(own.newText)
		if own.type == "diff" and path and after then
			if before then files[#files + 1] = { discriminator = "edited", path = path, parts = M.edited(before, after) } else files[#files + 1] = { discriminator = "written", path = path, content = after } end
		end
	end
	return files
end

-- The command, and where it runs, if that's all that the agent says it gave to the tool.
local function command_in(tool)
	--: is(tool, Fields)
	--: returns(Optional(String), Optional(String))
	local input = fields_of(tool.rawInput)
	local command = input and text_of(input.command)
	if tool.kind ~= "execute" or not input or not command then return nil, nil end
	for name in pairs(input) do if not HARMLESS[name] then return nil, nil end end
	return command, text_of(input.cwd) or text_of(input.workdir)
end

function M.parse_tool_call(tool)
	--: is(tool, Fields)
	--: returns(sessions.Doing)
	local command, directory = command_in(tool)
	if command then return { discriminator = "runs", command = command, directory = directory } end
	if tool.kind ~= "execute" then
		local files = files_in(tool)
		if #files > 0 then return { discriminator = "changes", files = files } end
	end
	local given = {} --: is(given, Fields)
	for _, name in ipairs({ "title", "rawInput", "locations", "content" }) do given[name] = tool[name] end
	return { discriminator = "other", name = text_of(tool.name) or text_of(tool.kind) or "something that the agent doesn't name", given = json.serialize({ discriminator = "object", fields = given }) }
end

function M.explained(tool)
	--: is(tool, Fields)
	--: returns(Optional(String))
	local command = command_in(tool)
	local all, input = {}, fields_of(tool.rawInput) or NONE
	--: is(all, List(String))
	local described = command and text_of(input.description) or nil
	for _, one in ipairs({ text_of(tool.title) or "", described or "", texts_in(tool) }) do if one ~= "" and one ~= command then all[#all + 1] = one end end
	return #all > 0 and table.concat(all, "\n") or nil
end

function M.output_text_from_tool_call(tool)
	--: is(tool, Fields)
	--: returns(Optional(String))
	local text = texts_in(tool)
	if text ~= "" then return text end
	local raw = tool.rawOutput
	if raw == nil or type(raw) == "table" and raw.discriminator == "null" then return nil end
	return text_of(raw) or json.serialize(raw)
end

return M
