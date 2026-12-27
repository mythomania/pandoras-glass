-- Chats as SillyTavern saves them: JSON Lines, the first line about the chat, each further line one message.
-- The fields are those that SillyTavern writes (its `saveChat`); the user's ~/git/silliest/src/slices/chatbot-tools/sillytavern.ts lists them.
--
--   sillytavern.begins(begins) -> whether a file that begins so is such a chat. Looks at the first three lines that aren't empty: each a JSON object, the first with
--     `chat_metadata`, or with `user_name` and `character_name`; the others with `name`, `mes` and a boolean `is_user`. A line that the beginning cuts off is only
--     searched for these names, as it can't be parsed
--   sillytavern.header(line) -> the Header of the first line, or nil
--   sillytavern.message(line) -> the Message of another line, or nil if it isn't one
--   sillytavern.front(header) -> the front matter of documents.chat_markdown, which says what {{char}} and {{user}} stand for
--   sillytavern.markdown(messages) -> them as that Markdown, without the front matter: who speaks and when, then what is said as it is written. Of a message with
--     alternatives (swipes), the chosen one is shown and the others are folded after it
local chat_markdown = require("documents.chat_markdown")
local json = require("web.json")

local M = {}

--: Header = {
--:   user = String,
--:   character = String,
--:   created = Optional(String),
--: }
-- chosen: which of `swipes` is `text`, counted from 1. sent: as the file has it, such as "June 3, 2026 9:15pm".
--: Message = {
--:   name = String,
--:   is_user = Boolean,
--:   is_system = Boolean,
--:   sent = Optional(String),
--:   text = String,
--:   swipes = List(String),
--:   chosen = Optional(Number),
--: }

local MOST_LINES = 3

local function fields_of(line)
	--: is(line, String)
	local value = json.read(line)
	return type(value) == "table" and value.is == "object" and value.fields or nil
end
--: is_function(fields_of, { String }, { Optional(Map(String, json.Json)) })

local function has_name(line, name)
	--: is(line, String); is(name, String)
	return line:find('"' .. name .. '"%s*:') ~= nil
end
--: is_function(has_name, { String, String }, { Boolean })

local function is_header(line, is_whole)
	--: is(line, String); is(is_whole, Boolean)
	if not is_whole then return line:find("^%s*{") ~= nil and (has_name(line, "chat_metadata") or has_name(line, "user_name") and has_name(line, "character_name")) end
	local all = fields_of(line)
	return all ~= nil and (all.chat_metadata ~= nil or type(all.user_name) == "string" and type(all.character_name) == "string")
end
--: is_function(is_header, { String, Boolean }, { Boolean })

local function is_message(line, is_whole)
	--: is(line, String); is(is_whole, Boolean)
	if not is_whole then return line:find("^%s*{") ~= nil and has_name(line, "name") and has_name(line, "mes") and line:find('"is_user"%s*:%s*[tf]') ~= nil end
	local all = fields_of(line)
	return all ~= nil and type(all.name) == "string" and type(all.mes) == "string" and type(all.is_user) == "boolean"
end
--: is_function(is_message, { String, Boolean }, { Boolean })

function M.begins(begins, most)
	--: is(begins, String); is(most, Optional(Number))
	-- Before anything is parsed: most files don't begin with a brace.
	if not begins:find("^\239?\187?\191?%s*{") then return false end
	local text, count = begins:gsub("^\239\187\191", ""), 0
	-- Fewer bytes than were asked for are the whole file.
	local is_all = #begins < (most or 4096)
	for line, ends in text:gmatch("([^\n]*)(\n?)") do
		if not line:find("%S") then
			if ends == "" then break end
			continue
		end
		local is_whole = ends ~= "" or is_all
		count = count + 1
		if count == 1 then
			if not is_header(line, is_whole) then return false end
		elseif not is_message(line, is_whole) then return false end
		if count == MOST_LINES or not is_whole then break end
	end
	-- A first line that is cut off is all that can be seen of the file.
	return count >= 2 or count == 1 and not is_all
end
--: is_function(M.begins, { String, Optional(Number) }, { Boolean })

local function text_of(value)
	--: is(value, Optional(json.Json))
	return type(value) == "string" and (value:gsub("\r\n?", "\n")) or nil
end
--: is_function(text_of, { Optional(json.Json) }, { Optional(String) })

function M.header(line)
	--: is(line, String)
	local all = fields_of(line)
	if not all then return nil end
	local out = { user = text_of(all.user_name) or "You", character = text_of(all.character_name) or "", created = text_of(all.create_date) } --: is(out, Header)
	return out
end
--: is_function(M.header, { String }, { Optional(Header) })

function M.message(line)
	--: is(line, String)
	local all = fields_of(line)
	local name, said = all and all.name, all and text_of(all.mes)
	if not all or type(name) ~= "string" or not said then return nil end
	local swipes, chosen = {}, nil --: is(swipes, List(String)); is(chosen, Optional(Number))
	local listed, id = all.swipes, all.swipe_id
	if type(listed) == "table" and listed.is == "list" then
		for _, one in ipairs(listed.items) do swipes[#swipes + 1] = text_of(one) or "" end
		if type(id) == "number" and swipes[id + 1] then chosen = id + 1 end
	else end
	local out = { name = name, is_user = all.is_user == true, is_system = all.is_system == true, sent = text_of(all.send_date), text = said, swipes = swipes, chosen = chosen } --: is(out, Message)
	return out
end
--: is_function(M.message, { String }, { Optional(Message) })

function M.front(header)
	--: is(header, Header)
	return chat_markdown.front({ names = { "title", "char", "user" }, by_name = { title = header.character, char = header.character, user = header.user } })
end
--: is_function(M.front, { Header }, { String })

local function words(text)
	--: is(text, String)
	local _, count = text:gsub("%S+", "")
	return count == 1 and "1 word" or count .. " words"
end
--: is_function(words, { String }, { String })

-- A code fence that the message leaves open would take all that follows into it.
local function closed(text)
	--: is(text, String)
	local fences = 0
	for _ in ("\n" .. text):gmatch("\n%s?%s?%s?```") do fences = fences + 1 end
	return fences % 2 == 1 and text .. "\n```" or text
end
--: is_function(closed, { String }, { String })

function M.markdown(messages)
	--: is(messages, List(Message))
	local out = {} --: is(out, List(String))
	for i, one in ipairs(messages) do
		if i > 1 then out[#out + 1] = "***" end
		local sent = one.sent
		out[#out + 1] = "**" .. chat_markdown.escaped(one.name) .. "**" .. (sent and sent ~= "" and " · " .. chat_markdown.escaped(sent) or "")
		if one.text ~= "" then out[#out + 1] = closed(one.text) end
		local chosen = one.chosen
		for at, other in ipairs(#one.swipes > 1 and one.swipes or {}) do
			if at ~= chosen then out[#out + 1] = chat_markdown.folded("Swipe " .. at .. " of " .. #one.swipes .. " · " .. words(other), closed(other)) end
		end
	end
	return table.concat(out, "\n\n")
end
--: is_function(M.markdown, { List(Message) }, { String })

return M
