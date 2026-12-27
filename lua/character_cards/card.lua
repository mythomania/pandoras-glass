-- Character cards, as chat programs exchange them: JSON, alone in a file or in a PNG's text chunk `ccv3` or `chara` as Base64.
-- Version 1 has six texts; version 2 (spec "chara_card_v2") and version 3 ("chara_card_v3") have them under `data`, with more.
--   https://github.com/malfoyslastname/character-card-spec-v2 (also describes version 1), https://github.com/kwaroran/character-card-spec-v3
--
--   card.read(bytes) -> a Card, or nil and why not. bytes: a PNG, or the JSON itself
--   card.json_in_png(bytes) -> the JSON of the card in a PNG, or nil and why not. `ccv3` comes before `chara`, as version 3 has it
--   card.of_json(text) -> a Card, or nil and why not
--   card.is_png(begins): whether a file that begins so is a PNG, which can hold a card behind its pixels
--   card.begins_json(begins): whether a file that begins so is a card as JSON: an object that names `spec` as "chara_card_v…", or, for version 1, `name` and one
--     of `personality`, `scenario`, `first_mes` and `mes_example`, among what the beginning shows. So a version 1 card whose description fills the beginning isn't told
--   card.exchanges(text) -> what `mes_example` holds: the conversations that <START> separates, each a list of messages. speaker: "char", "user", or nil for
--     what stands before the first "{{char}}:" or "{{user}}:" at the beginning of a line
--   card.words(text) -> how many words it has
--   Card: version: 1, 2 or 3. name. nickname: of version 3, what {{char}} stands for if it's there. texts: the long ones that are there, in the order they're read in
--     greetings, group_greetings: alternate_greetings and group_only_greetings. examples: mes_example
local hash = require("web.hash")
local json = require("web.json")

local M = {}

--: Text = { id = String, label = String, text = String }
--: Message = { speaker = Optional(OneOf("char", "user")), text = String }
--: Card = {
--:   version = Number,
--:   name = String,
--:   nickname = Optional(String),
--:   creator = Optional(String),
--:   character_version = Optional(String),
--:   tags = List(String),
--:   texts = List(Text),
--:   greetings = List(String),
--:   group_greetings = List(String),
--:   examples = String,
--: }

-- Bytes of a card's JSON: more is not a card that somebody wrote.
local MOST = 64 * 2 ^ 20
-- The labels are those of the metadata (picture.metadata.generators).
local BEFORE = { { "description", "Description" }, { "personality", "Personality" }, { "scenario", "Scenario" }, { "first_mes", "First message" } } --: is(BEFORE, List(List(String)))
local AFTER = { { "creator_notes", "Creator's notes" }, { "system_prompt", "System prompt" }, { "post_history_instructions", "Post-history instructions" } } --: is(AFTER, List(List(String)))
local V1 = { "name", "description", "personality", "scenario", "first_mes", "mes_example" }
local PNG = "\137PNG\r\n\26\n"

function M.is_png(begins)
	--: is(begins, String)
	return begins:sub(1, #PNG) == PNG
end
--: is_function(M.is_png, { String }, { Boolean })

function M.begins_json(begins)
	--: is(begins, String)
	if not begins:find("^\239?\187?\191?%s*{") then return false end
	if begins:find('"spec"%s*:%s*"chara_card_v%d"') then return true end
	if not begins:find('"name"%s*:%s*"') then return false end
	-- Not `description`, which many other files have beside a name.
	for i = 3, #V1 do if begins:find('"' .. (V1[i] or "") .. '"%s*:%s*"') then return true end end
	return false
end
--: is_function(M.begins_json, { String }, { Boolean })

function M.words(text)
	--: is(text, String)
	local _, count = text:gsub("%S+", "")
	return count
end
--: is_function(M.words, { String }, { Number })

local function fields_of(value)
	--: is(value, Optional(json.Json))
	return type(value) == "table" and value.is == "object" and value.fields or nil
end
--: is_function(fields_of, { Optional(json.Json) }, { Optional(Map(String, json.Json)) })

-- With LF where the card has CR LF or a lone CR, as cards written on other systems do.
local function text_of(value)
	--: is(value, Optional(json.Json))
	return type(value) == "string" and value ~= "" and (value:gsub("\r\n?", "\n")) or nil
end
--: is_function(text_of, { Optional(json.Json) }, { Optional(String) })

local function texts_of(value)
	--: is(value, Optional(json.Json))
	local out = {} --: is(out, List(String))
	for _, one in ipairs(type(value) == "table" and value.is == "list" and value.items or {}) do out[#out + 1] = text_of(one) end
	return out
end
--: is_function(texts_of, { Optional(json.Json) }, { List(String) })

function M.of_json(text)
	--: is(text, String)
	text = text:gsub("^\239\187\191", "")
	if #text > MOST then return nil, "the card is larger than " .. MOST / 2 ^ 20 .. " MB" end
	if not json.is_utf8(text) then return nil, "the card isn't UTF-8" end
	local all = fields_of((json.read(text)))
	if not all then return nil, "the card isn't a JSON object" end
	local spec = type(all.spec) == "string" and all.spec:match("^chara_card_v(%d)$")
	local version = tonumber(spec) or 1
	if not spec then for _, name in ipairs(V1) do if type(all[name]) ~= "string" then return nil, "no character card" end end end
	local data = spec and fields_of(all.data) or not spec and all or nil
	if not data then return nil, "the card has no data" end
	if type(data.name) ~= "string" then return nil, "the card has no name" end
	local texts = {} --: is(texts, List(Text))
	local function add(pairs_of)
		--: is(pairs_of, List(List(String)))
		for _, pair in ipairs(pairs_of) do
			local id, found = pair[1] or "", text_of(data[pair[1] or ""])
			if found then texts[#texts + 1] = { id = id, label = pair[2] or id, text = found } end
		end
	end
	--: is_function(add, { List(List(String)) }, {})
	add(BEFORE)
	add(AFTER)
	local name = data.name
	local card = { version = version, name = type(name) == "string" and name or "", nickname = text_of(data.nickname), creator = text_of(data.creator), character_version = text_of(data.character_version), tags = texts_of(data.tags), texts = texts,
		greetings = texts_of(data.alternate_greetings), group_greetings = texts_of(data.group_only_greetings), examples = text_of(data.mes_example) or "" } --: is(card, Card)
	return card, nil
end
--: is_function(M.of_json, { String }, { Optional(Card), Optional(String) })

function M.json_in_png(bytes)
	--: is(bytes, String)
	if not M.is_png(bytes) then return nil, "not a PNG file" end
	local found = {} --: is(found, Map(String, String))
	-- A chunk: its size in 4 bytes, its kind in 4, the data, and 4 bytes of a checksum (PNG, 5.3). picture.metadata.in_png walks them the same way, but
	-- comes with all that draws pictures, which a web page doesn't have.
	local at, is_cut = #PNG + 1, false
	while at + 11 <= #bytes do
		local a, b, c, d = bytes:byte(at, at + 3)
		local size, kind = (a or 0) * 2 ^ 24 + (b or 0) * 2 ^ 16 + (c or 0) * 2 ^ 8 + (d or 0), bytes:sub(at + 4, at + 7)
		if at + 11 + size > #bytes then
			is_cut = true
			break
		end
		if kind == "IEND" then break end
		-- The keyword is at most 79 bytes (PNG, 11.3.3), so the text of other chunks isn't copied.
		local keyword = (kind == "tEXt" or kind == "iTXt") and bytes:sub(at + 8, at + 8 + math.min(size, 80) - 1):match("^(%Z*)%z")
		if keyword and (keyword == "chara" or keyword == "ccv3") and not found[keyword] then
			local data = bytes:sub(at + 8 + #keyword + 1, at + 7 + size)
			-- iTXt: whether it's compressed and how, a language, a translated keyword, then the text. A compressed one isn't read: the specifications ask for tEXt.
			if kind == "iTXt" then data = data:match("^%z.%Z*%z%Z*%z(.*)$") end
			if data then found[keyword] = data end
		end
		at = at + 12 + size
	end
	local encoded = found.ccv3 or found.chara
	if not encoded then return nil, is_cut and "the file is truncated" or "no character card in this PNG" end
	return hash.from_base64(encoded), nil
end
--: is_function(M.json_in_png, { String }, { Optional(String), Optional(String) })

function M.read(bytes)
	--: is(bytes, String)
	if not M.is_png(bytes) then return M.of_json(bytes) end
	local text, why = M.json_in_png(bytes)
	if not text then return nil, why end
	return M.of_json(text)
end
--: is_function(M.read, { String }, { Optional(Card), Optional(String) })

local function trimmed(text)
	--: is(text, String)
	return text:match("^%s*(.-)%s*$") or ""
end
--: is_function(trimmed, { String }, { String })

function M.exchanges(text)
	--: is(text, String)
	local out = {} --: is(out, List(List(Message)))
	local at, low = 1, text:lower()
	local parts = {} --: is(parts, List(String))
	while true do
		local from, to = low:find("<start>", at, true)
		parts[#parts + 1] = text:sub(at, (from or #text + 1) - 1)
		if not from or not to then break end
		at = to + 1
	end
	for i, part in ipairs(parts) do
		local own = trimmed((part:gsub("<[Ee][Nn][Dd]>", "")))
		if own == "" and i == 1 then continue end
		local messages = {} --: is(messages, List(Message))
		local speaker, lines = nil, {} --: is(speaker, Optional(OneOf("char", "user"))); is(lines, List(String))
		local function finish()
			local said = trimmed(table.concat(lines, "\n"))
			if said ~= "" or speaker then messages[#messages + 1] = { speaker = speaker, text = said } end
			lines = {}
		end
		for line in (own .. "\n"):gmatch("(.-)\r?\n") do
			local who, rest = line:match("^{{(%a+)}}:%s?(.*)$")
			local role = who and who:lower()
			if role == "char" or role == "user" then
				finish()
				speaker, lines[1] = role == "char" and "char" or "user", rest
			else lines[#lines + 1] = line end
		end
		finish()
		out[#out + 1] = messages
	end
	return out
end
--: is_function(M.exchanges, { String }, { List(List(Message)) })

return M
