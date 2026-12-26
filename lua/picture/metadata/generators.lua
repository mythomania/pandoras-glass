-- What programs that generate images write about how they did it, as named texts: in PNG, in EXIF, or in the lowest bits of the pixels. Another program is another entry in `programs`.
--
--   read(fields, taken) -> what is shown of it (metadata.entries), or nil if no program here writes such fields. taken: gets the names of the fields that are shown
--   fields_in(text) -> the fields that a JSON object of texts has, or those of a text that sd-webui writes; nil: it's neither
local entries = require("picture.metadata.entries")
local json = require("web.json")
local words = require("picture.metadata.words")

local M = {}

--: local Json = json.Json
--: local Entry = entries.Entry
--: Fields = Map(String, String)
--: Program = { label = String, read = Function({ Fields, Set(String) }, { Optional(List(Entry)) }) }

local function record(value)
	--: is(value, Optional(Json))
	return type(value) == "table" and value.is == "object" and value.fields or nil
end
--: is_function(record, { Optional(Json) }, { Optional(Map(String, Json)) })
local function items(value)
	--: is(value, Optional(Json))
	return type(value) == "table" and value.is == "list" and value.items or {}
end
--: is_function(items, { Optional(Json) }, { List(Json) })
local function text(value)
	--: is(value, Optional(Json))
	if type(value) == "string" then return value end
	if type(value) == "number" then return json.number(value) end
	return nil
end
--: is_function(text, { Optional(Json) }, { Optional(String) })
local function string_of(value)
	--: is(value, Optional(Json))
	return type(value) == "string" and value or nil
end
--: is_function(string_of, { Optional(Json) }, { Optional(String) })

-- sd-webui (AUTOMATIC1111, Forge, and others that write the same): infotext_utils.py ---------------------------------

-- "Steps: 20, Sampler: Euler a, Lora hashes: "a: 1, b: 2"", after the last line break
local function settings_of(line)
	--: is(line, String)
	local out, at = {}, 1 --: is(out, List(Entry))
	while at <= #line do
		local name, after = line:match("^%s*(%w[%w _%-/%.%(%)]*):%s*()", at)
		if type(name) ~= "string" or type(after) ~= "number" then return nil end
		local value, stop = nil, nil --: is(value, Optional(String)); is(stop, Optional(Number))
		if line:sub(after, after) == '"' then
			local quote = after + 1
			while true do
				quote = line:find('["\\]', quote) or #line + 1
				if line:sub(quote, quote) ~= "\\" then break end
				quote = quote + 2
			end
			local source = line:sub(after, quote)
			value, stop = string_of((json.read(source))) or source, quote + 1
		else
			stop = line:find(",", after, true) or #line + 1
			value = line:sub(after, stop - 1):gsub("%s+$", "")
		end
		entries.add(out, name, value)
		at = (line:match("^%s*,()", stop) or line:match("^%s*()$", stop) or #line + 1)
	end
	return #out > 0 and out or nil
end
--: is_function(settings_of, { String }, { Optional(List(Entry)) })

local function read_webui(fields, taken)
	--: is(fields, Fields); is(taken, Set(String))
	local all = fields.parameters
	if not all then return nil end
	taken.parameters = true
	-- Some programs write JSON there.
	local source = all:find("^%s*{") and entries.json_of(all)
	if source then return { entries.source("Settings", source) } end
	local before, last = all:match("^(.*)\n([^\n]*Steps: [^\n]*)%s*$")
	if not before or not last then
		before, last = "", all
		if not all:find("^%s*Steps: ") then before, last = all, "" end
	end
	local settings = settings_of(last)
	if not settings and last ~= "" then before = before == "" and last or before .. "\n" .. last end
	local whole = "\n" .. before
	local at, after = whole:find("\nNegative prompt:%s*")
	local out = {} --: is(out, List(Entry))
	entries.add(out, "Prompt", (whole:sub(2, (at or #whole + 1) - 1):gsub("%s+$", "")))
	if after then entries.add(out, "Negative prompt", (whole:sub(after + 1):gsub("%s+$", ""))) end
	if settings then out[#out + 1] = entries.group("Settings", settings) end
	entries.add(out, "Original text", all)
	return out
end
--: is_function(read_webui, { Fields, Set(String) }, { Optional(List(Entry)) })

-- NovelAI --------------------------------------------------------------------------------------------------------------

local NOVELAI = { { "seed", "Seed" }, { "steps", "Steps" }, { "scale", "Guidance" }, { "cfg_rescale", "Guidance rescale" }, { "sampler", "Sampler" }, { "noise_schedule", "Noise schedule" }, { "strength", "Strength" }, { "noise", "Noise" } }

local function read_novelai(fields, taken)
	--: is(fields, Fields); is(taken, Set(String))
	local comment = fields.Comment
	if fields.Software ~= "NovelAI" or not comment then return nil end
	local own, why = json.read(entries.exact(comment))
	local p = record(own)
	if not p then error("the settings aren't valid JSON (" .. (why or "") .. ")", 0) end
	local function captions(name)
		--: is(name, String)
		local prompt = record(p[name])
		local caption = record(prompt and prompt.caption)
		return caption and string_of(caption.base_caption), items(caption and caption.char_captions)
	end
	--: is_function(captions, { String }, { Optional(String), List(Json) })
	local positive, characters = captions("v4_prompt")
	local negative, others = captions("v4_negative_prompt")
	local out, settings = {}, {} --: is(out, List(Entry)); is(settings, List(Entry))
	entries.add(out, "Prompt", positive or string_of(p.prompt) or fields.Description)
	entries.add(out, "Negative prompt", negative or string_of(p.uc))
	-- The two lists belong together by their order.
	for i, one in ipairs(characters) do
		local character, about = {}, record(one) --: is(character, List(Entry))
		local other = record(others[i])
		entries.add(character, "Prompt", about and string_of(about.char_caption))
		entries.add(character, "Negative prompt", other and string_of(other.char_caption))
		local center = record(items(about and about.centers)[1])
		local x, y = text(center and center.x), text(center and center.y)
		if x and y then entries.add(character, "Position", x .. ", " .. y) end
		out[#out + 1] = entries.group("Character " .. i, character)
	end
	entries.add(settings, "Model", fields.Source)
	for _, one in ipairs(NOVELAI) do entries.add(settings, one[2] or "", text(p[one[1] or ""])) end
	local w, h = text(p.width), text(p.height)
	if w and h then entries.add(settings, "Size", w .. " × " .. h) end
	entries.add(settings, "Generation time", fields["Generation time"])
	out[#out + 1] = entries.group("Settings", settings)
	out[#out + 1] = entries.source("All settings", comment)
	for _, name in ipairs({ "Software", "Comment", "Description", "Source", "Generation time" }) do taken[name] = true end
	return out
end
--: is_function(read_novelai, { Fields, Set(String) }, { Optional(List(Entry)) })

-- ComfyUI --------------------------------------------------------------------------------------------------------------
--
-- "prompt" is what was run: { [id] = { class_type, inputs } }, where an input that comes from another node is a list { id, number of its output }. "workflow" is the graph as it was on the screen.

local FOLLOWED = 30

--: Node = { class = String, inputs = Map(String, Json) }

local function node_of(nodes, id)
	--: is(nodes, Map(String, Json)); is(id, Optional(String))
	local one = id and record(nodes[id])
	local inputs, class = record(one and one.inputs), string_of(one and one.class_type)
	return inputs and class and { class = class, inputs = inputs } or nil
end
--: is_function(node_of, { Map(String, Json), Optional(String) }, { Optional(Node) })

-- The prompt that leads to this input, along the nodes between.
local function prompt_at(nodes, value, name, depth)
	--: is(nodes, Map(String, Json)); is(value, Optional(Json)); is(name, String); is(depth, Number)
	if type(value) == "string" then return value end
	local node = depth < FOLLOWED and node_of(nodes, text(items(value)[1])) or nil
	if not node then return nil end
	local texts = {} --: is(texts, List(String))
	for _, input in ipairs({ "text", "text_g", "text_l", "clip_l", "t5xxl", "prompt", "string", "value", "wildcard_text" }) do
		local own = node.inputs[input]
		local found = own ~= nil and prompt_at(nodes, own, name, depth + 1) or nil
		-- The two parts of SDXL's prompt are often the same.
		if found and found ~= "" and texts[#texts] ~= found then texts[#texts + 1] = found end
	end
	if #texts > 0 then return table.concat(texts, "\n") end
	for _, input in ipairs({ name, "conditioning", "conditioning_1", "conditioning_to", "guider", "samples" }) do
		local own = node.inputs[input]
		local found = own ~= nil and prompt_at(nodes, own, name, depth + 1) or nil
		if found then return found end
	end
	return nil
end
--: is_function(prompt_at, { Map(String, Json), Optional(Json), String, Number }, { Optional(String) })

-- From the graph alone: the first value of a node that is directly connected.
local function prompt_in_graph(graph, name)
	--: is(graph, Map(String, Json)); is(name, String)
	local nodes, from = {}, {} --: is(nodes, Map(String, Map(String, Json))); is(from, Map(String, String))
	for _, one in ipairs(items(graph.nodes)) do
		local node = record(one)
		local id = node and text(node.id)
		if node and id then nodes[id] = node end
	end
	for _, one in ipairs(items(graph.links)) do
		local link = items(one)
		local id, node = text(link[1]), text(link[2])
		if id and node then from[id] = node end
	end
	for _, node in pairs(nodes) do
		if (string_of(node.type) or ""):find("Sampler", 1, true) then
			for _, one in ipairs(items(node.inputs)) do
				local input = record(one)
				local link = input and input.name == name and text(input.link) or nil
				local other = nodes[from[link or ""] or ""]
				if other and (string_of(other.type) or ""):lower():find("clip", 1, true) then return string_of(items(other.widgets_values)[1]) end
			end
		end
	end
	return nil
end
--: is_function(prompt_in_graph, { Map(String, Json), String }, { Optional(String) })

local MODELS = { { "ckpt_name", "Model" }, { "unet_name", "Model" }, { "lora_name", "LoRA" }, { "ipadapter_file", "IP-Adapter" }, { "vae_name", "VAE" } }
local SAMPLING = { { "seed", "Seed" }, { "noise_seed", "Seed" }, { "steps", "Steps" }, { "cfg", "Guidance" }, { "sampler_name", "Sampler" }, { "scheduler", "Scheduler" }, { "denoise", "Denoising strength" } }

local function read_comfyui(fields, taken)
	--: is(fields, Fields); is(taken, Set(String))
	local prompt, workflow = fields.prompt, fields.workflow
	local run, graph = prompt and entries.json_of(prompt) or nil, workflow and entries.json_of(workflow) or nil
	local nodes, drawn = record(run and (json.read(entries.exact(run)))), record(graph and (json.read(graph)))
	-- "prompt" alone can be another program's.
	local is_run = false
	for id in pairs(nodes or {}) do is_run = is_run or nodes ~= nil and node_of(nodes, id) ~= nil end
	if not is_run and not drawn then return nil end
	local out, settings, ids = {}, {}, {} --: is(out, List(Entry)); is(settings, List(Entry)); is(ids, List(String))
	for id in pairs(nodes or {}) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b) return (tonumber(a) or math.huge) < (tonumber(b) or math.huge) or tonumber(a) == tonumber(b) and a < b end)
	local positive, negative = nil, nil --: is(positive, Optional(String)); is(negative, Optional(String))
	for _, pair in ipairs(MODELS) do
		local names = {} --: is(names, List(String))
		for _, id in ipairs(ids) do
			local node = nodes and node_of(nodes, id)
			local name = node and string_of(node.inputs[pair[1] or ""])
			if name then names[#names + 1] = name end
		end
		entries.add(settings, pair[2] or "", table.concat(names, ", "))
	end
	local is_sampled = false
	for _, id in ipairs(ids) do
		local node = nodes and node_of(nodes, id)
		if not nodes or not node or not (node.inputs.positive ~= nil or node.inputs.guider ~= nil or node.class:find("Guider", 1, true)) then continue end
		-- An image that is refined has several samplers, usually with the same prompt.
		positive = positive or prompt_at(nodes, node.inputs.positive or node.inputs.guider or node.inputs.conditioning, "positive", 0)
		negative = negative or prompt_at(nodes, node.inputs.negative or node.inputs.guider, "negative", 0)
	end
	for _, id in ipairs(ids) do
		local node = nodes and node_of(nodes, id)
		if not node or is_sampled or node.inputs.steps == nil then continue end
		is_sampled = true
		for _, pair in ipairs(SAMPLING) do entries.add(settings, pair[2] or "", text(node.inputs[pair[1] or ""])) end
	end
	if drawn then
		positive = positive or prompt_in_graph(drawn, "positive")
		negative = negative or prompt_in_graph(drawn, "negative")
	end
	entries.add(out, "Prompt", positive)
	entries.add(out, "Negative prompt", negative)
	if #settings > 0 then out[#out + 1] = entries.group("Settings", settings) end
	if run then out[#out + 1], taken.prompt = entries.source("Nodes that were run", run), true end
	if graph then out[#out + 1], taken.workflow = entries.source("Workflow", graph), true end
	return out
end
--: is_function(read_comfyui, { Fields, Set(String) }, { Optional(List(Entry)) })

-- In the order in which they are asked. NovelAI's fields have usual names, and are told by "Software".
local programs = {
	{ label = "Stable Diffusion WebUI", read = read_webui },
	{ label = "NovelAI", read = read_novelai },
	{ label = "ComfyUI", read = read_comfyui },
} --: is(programs, List(Program))

function M.read(fields, taken)
	--: is(fields, Fields); is(taken, Set(String))
	for _, one in ipairs(programs) do
		local out = one.read(fields, taken)
		if out then
			table.insert(out, 1, entries.text("Program", one.label))
			return out
		end
	end
	return nil
end
--: is_function(M.read, { Fields, Set(String) }, { Optional(List(Entry)) })

function M.fields_in(said)
	--: is(said, String)
	local own = said:find("^%s*{") and record((json.read(entries.json_of(said) or "null"))) or nil
	if not own then return said:find("Steps: %d") and { parameters = said } or nil end
	local out = {} --: is(out, Fields)
	for name, value in pairs(own) do
		if type(value) == "string" then out[name] = value elseif type(value) == "table" then out[name] = json.write(value) end
	end
	return out
end
--: is_function(M.fields_in, { String }, { Optional(Fields) })

-- Character cards (V1, V2: chara_card_v2; V3: chara_card_v3) ------------------------------------------------------------

local CARD = { { "name", "Name" }, { "nickname", "Nickname" }, { "description", "Description" }, { "personality", "Personality" }, { "scenario", "Scenario" }, { "first_mes", "First message" }, { "alternate_greetings", "Alternate greetings" }, { "mes_example", "Example messages" }, { "system_prompt", "System prompt" }, { "post_history_instructions", "Post-history instructions" },
	{ "creator", "Creator" }, { "creator_notes", "Creator's notes" }, { "character_version", "Character version" }, { "tags", "Tags" }, { "character_book", "Lorebook" }, { "extensions", "Extensions" } }

-- content: what the text stands for in Base64
function M.card(content)
	--: is(content, String)
	local source = entries.json_of(content)
	local all = record(source and (json.read(source)))
	if not all then error("the character card isn't valid JSON", 0) end
	local data, out, known = record(all.data) or all, {}, { spec = true, spec_version = true, data = true } --: is(out, List(Entry)); is(known, Set(String))
	entries.add(out, "Format", (string_of(all.spec) or "Version 1"):gsub("^chara_card_v(%d)$", "Version %1") .. "")
	local function add(name, label)
		--: is(name, String); is(label, String)
		local value = data[name]
		known[name] = true
		if value == nil or value == "" then return end
		if type(value) == "table" then
			if value.is == "list" and #value.items == 0 or value.is == "object" and next(value.fields) == nil or value.is == "null" then return end
			out[#out + 1] = entries.source(label, json.write(value))
		else out[#out + 1] = entries.source(label, json.write(value)) end
	end
	for _, pair in ipairs(CARD) do add(pair[1] or "", pair[2] or "") end
	local rest = {} --: is(rest, List(String))
	for name in pairs(data) do if not known[name] then rest[#rest + 1] = name end end
	table.sort(rest)
	for _, name in ipairs(rest) do add(name, words.split(name)) end
	return out
end
--: is_function(M.card, { String }, { List(Entry) })

return M
