-- Reads the metadata that image generation programs write as named texts: in PNG, in EXIF, or in the lowest bits of the pixels. To support
-- another program, add an entry to `programs`.
local metadata_entries = require("image.metadata.entries")
local json = require("web.json")
local tag_labels = require("image.metadata.tag_labels")

local M = {}

--: local Json = json.Json
--: local Entry = metadata_entries.MetadataEntry
--: TextFields = Map(String, String)
-- entries: For the user. prompts: The positive prompts, without empty ones: first that of the whole image, then those of the characters.
--: GeneratorMetadata = { entries = List(Entry), prompts = List(String), model_name = Optional(String) }
--: GeneratorProgram = { label = String, read = Function({ TextFields, Set(String) }, { Optional(GeneratorMetadata) }) }

-- Adds the entry for a positive prompt, and the prompt itself, unless it's empty.
local function add_prompt(prompts, entries, prompt)
	--: is(prompts, List(String)); is(entries, List(Entry)); is(prompt, Optional(String))
	--: returns()
	if not prompt or prompt == "" then return end
	metadata_entries.add_text(entries, "Prompt", prompt)
	prompts[#prompts + 1] = prompt
end

local function get_object_fields(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	return type(value) == "table" and value.discriminator == "object" and value.fields or nil
end
local function get_list_items(value)
	--: is(value, Optional(Json))
	--: returns(List(Json))
	return type(value) == "table" and value.discriminator == "list" and value.items or {}
end
local function text_from_json_value(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	if type(value) == "string" then return value end
	if type(value) == "number" then return json.serialize_number(value) end
	return nil
end
local function get_string(value)
	--: is(value, Optional(Json))
	--: returns(Optional(String))
	return type(value) == "string" and value or nil
end

-- sd-webui (AUTOMATIC1111, Forge, and others with the same format): infotext_utils.py ---------------------------------

-- Parses the last line, such as: Steps: 20, Sampler: Euler a, Lora hashes: "a: 1, b: 2"
local function parse_settings(line)
	--: is(line, String)
	--: returns(Optional(List(Entry)))
	local settings, position = {}, 1 --: is(settings, List(Entry))
	while position <= #line do
		local name, value_position = line:match("^%s*(%w[%w _%-/%.%(%)]*):%s*()", position)
		if type(name) ~= "string" or type(value_position) ~= "number" then return nil end
		local value, end_position = nil, nil --: is(value, Optional(String)); is(end_position, Optional(Number))
		if line:sub(value_position, value_position) == '"' then
			local quote_position = value_position + 1
			while true do
				quote_position = line:find('["\\]', quote_position) or #line + 1
				if line:sub(quote_position, quote_position) ~= "\\" then break end
				quote_position = quote_position + 2
			end
			local json_text = line:sub(value_position, quote_position)
			value, end_position = get_string((json.parse(json_text))) or json_text, quote_position + 1
		else
			end_position = line:find(",", value_position, true) or #line + 1
			value = line:sub(value_position, end_position - 1):gsub("%s+$", "")
		end
		metadata_entries.add_text(settings, name, value)
		position = (line:match("^%s*,()", end_position) or line:match("^%s*()$", end_position) or #line + 1)
	end
	return #settings > 0 and settings or nil
end

local function read_webui(fields, shown_names)
	--: is(fields, TextFields); is(shown_names, Set(String))
	--: returns(Optional(GeneratorMetadata))
	local parameters = fields.parameters
	if not parameters then return nil end
	shown_names.parameters = true
	-- Some programs write JSON in this field.
	local json_text = parameters:find("^%s*{") and metadata_entries.json_from_text(parameters)
	if json_text then return { entries = { metadata_entries.create_json_entry("Settings", json_text) }, prompts = {}, model_name = nil } end
	local prompts, settings_line = parameters:match("^(.*)\n([^\n]*Steps: [^\n]*)%s*$")
	if not prompts or not settings_line then
		prompts, settings_line = "", parameters
		if not parameters:find("^%s*Steps: ") then prompts, settings_line = parameters, "" end
	end
	local settings = parse_settings(settings_line)
	if not settings and settings_line ~= "" then prompts = prompts == "" and settings_line or prompts .. "\n" .. settings_line end
	local prompts_after_line_break = "\n" .. prompts
	local negative_position, negative_text_position = prompts_after_line_break:find("\nNegative prompt:%s*")
	local entries, positive_prompts = {}, {} --: is(entries, List(Entry)); is(positive_prompts, List(String))
	add_prompt(positive_prompts, entries, (prompts_after_line_break:sub(2, (negative_position or #prompts_after_line_break + 1) - 1):gsub("%s+$", "")))
	if negative_text_position then metadata_entries.add_text(entries, "Negative prompt", (prompts_after_line_break:sub(negative_text_position + 1):gsub("%s+$", ""))) end
	if settings then entries[#entries + 1] = metadata_entries.create_group_entry("Settings", settings) end
	metadata_entries.add_text(entries, "Original text", parameters)
	return { entries = entries, prompts = positive_prompts, model_name = settings and metadata_entries.find_text(settings, "Model") or nil }
end

-- NovelAI --------------------------------------------------------------------------------------------------------------

local NOVELAI_SETTINGS = { { "seed", "Seed" }, { "steps", "Steps" }, { "scale", "Guidance" }, { "cfg_rescale", "Guidance rescale" }, { "sampler", "Sampler" }, { "noise_schedule", "Noise schedule" }, { "strength", "Strength" }, { "noise", "Noise" } }

local function read_novelai(fields, shown_names)
	--: is(fields, TextFields); is(shown_names, Set(String))
	--: returns(Optional(GeneratorMetadata))
	local comment = fields.Comment
	if fields.Software ~= "NovelAI" or not comment then return nil end
	local parsed_comment, error_message = json.parse(metadata_entries.quote_long_integers(comment))
	local parameters = get_object_fields(parsed_comment)
	if not parameters then error("the settings aren't valid JSON (" .. (error_message or "") .. ")", 0) end
	local function get_captions(name)
		--: is(name, String)
		--: returns(Optional(String), List(Json))
		local prompt = get_object_fields(parameters[name])
		local caption = get_object_fields(prompt and prompt.caption)
		return caption and get_string(caption.base_caption), get_list_items(caption and caption.char_captions)
	end
	local positive, positive_characters = get_captions("v4_prompt")
	local negative, negative_characters = get_captions("v4_negative_prompt")
	local entries, settings, prompts = {}, {}, {} --: is(entries, List(Entry)); is(settings, List(Entry)); is(prompts, List(String))
	add_prompt(prompts, entries, positive or get_string(parameters.prompt) or fields.Description)
	metadata_entries.add_text(entries, "Negative prompt", negative or get_string(parameters.uc))
	-- The two lists have the same order.
	for i, character_json in ipairs(positive_characters) do
		local character_entries, positive_character = {}, get_object_fields(character_json) --: is(character_entries, List(Entry))
		local negative_character = get_object_fields(negative_characters[i])
		add_prompt(prompts, character_entries, positive_character and get_string(positive_character.char_caption))
		metadata_entries.add_text(character_entries, "Negative prompt", negative_character and get_string(negative_character.char_caption))
		local center = get_object_fields(get_list_items(positive_character and positive_character.centers)[1])
		local x, y = text_from_json_value(center and center.x), text_from_json_value(center and center.y)
		if x and y then metadata_entries.add_text(character_entries, "Position", x .. ", " .. y) end
		entries[#entries + 1] = metadata_entries.create_group_entry("Character " .. i, character_entries)
	end
	metadata_entries.add_text(settings, "Model", fields.Source)
	for _, setting in ipairs(NOVELAI_SETTINGS) do metadata_entries.add_text(settings, setting[2] or "", text_from_json_value(parameters[setting[1] or ""])) end
	local w, h = text_from_json_value(parameters.width), text_from_json_value(parameters.height)
	if w and h then metadata_entries.add_text(settings, "Size", w .. " × " .. h) end
	metadata_entries.add_text(settings, "Generation time", fields["Generation time"])
	entries[#entries + 1] = metadata_entries.create_group_entry("Settings", settings)
	entries[#entries + 1] = metadata_entries.create_json_entry("All settings", comment)
	for _, name in ipairs({ "Software", "Comment", "Description", "Source", "Generation time" }) do shown_names[name] = true end
	return { entries = entries, prompts = prompts, model_name = fields.Source }
end

-- ComfyUI --------------------------------------------------------------------------------------------------------------
--
-- "prompt" is what was run: { [id] = { class_type, inputs } }. An input that comes from another node is a list { id, output index }.
-- "workflow" is the graph as it was on the screen.

local MAX_FOLLOWED_NODES = 30

--: ComfyuiNode = { node_class = String, node_inputs = Map(String, Json) }

local function get_node(nodes, id)
	--: is(nodes, Map(String, Json)); is(id, Optional(String))
	--: returns(Optional(ComfyuiNode))
	local node_fields = id and get_object_fields(nodes[id])
	local inputs, class = get_object_fields(node_fields and node_fields.inputs), get_string(node_fields and node_fields.class_type)
	return inputs and class and { node_class = class, node_inputs = inputs } or nil
end

-- Returns the prompt that reaches this input through any nodes in between.
local function find_prompt_from_input(nodes, value, name, depth)
	--: is(nodes, Map(String, Json)); is(value, Optional(Json)); is(name, String); is(depth, Number)
	--: returns(Optional(String))
	if type(value) == "string" then return value end
	local node = depth < MAX_FOLLOWED_NODES and get_node(nodes, text_from_json_value(get_list_items(value)[1])) or nil
	if not node then return nil end
	local texts = {} --: is(texts, List(String))
	for _, input in ipairs({ "text", "text_g", "text_l", "clip_l", "t5xxl", "prompt", "string", "value", "wildcard_text" }) do
		local input_value = node.node_inputs[input]
		local input_text = input_value ~= nil and find_prompt_from_input(nodes, input_value, name, depth + 1) or nil
		-- The two parts of an SDXL prompt are often the same.
		if input_text and input_text ~= "" and texts[#texts] ~= input_text then texts[#texts + 1] = input_text end
	end
	if #texts > 0 then return table.concat(texts, "\n") end
	for _, input in ipairs({ name, "conditioning", "conditioning_1", "conditioning_to", "guider", "samples" }) do
		local input_value = node.node_inputs[input]
		local input_text = input_value ~= nil and find_prompt_from_input(nodes, input_value, name, depth + 1) or nil
		if input_text then return input_text end
	end
	return nil
end

-- Finds the prompt from the graph alone: the first value of a node that is directly connected.
local function find_prompt_in_graph(graph, name)
	--: is(graph, Map(String, Json)); is(name, String)
	--: returns(Optional(String))
	local nodes, source_nodes_by_link = {}, {} --: is(nodes, Map(String, Map(String, Json))); is(source_nodes_by_link, Map(String, String))
	for _, node_json in ipairs(get_list_items(graph.nodes)) do
		local node = get_object_fields(node_json)
		local id = node and text_from_json_value(node.id)
		if node and id then nodes[id] = node end
	end
	for _, link_json in ipairs(get_list_items(graph.links)) do
		local link = get_list_items(link_json)
		local id, node = text_from_json_value(link[1]), text_from_json_value(link[2])
		if id and node then source_nodes_by_link[id] = node end
	end
	for _, node in pairs(nodes) do
		if (get_string(node.type) or ""):find("Sampler", 1, true) then
			for _, input_json in ipairs(get_list_items(node.inputs)) do
				local input = get_object_fields(input_json)
				local link = input and input.name == name and text_from_json_value(input.link) or nil
				local source_node = nodes[source_nodes_by_link[link or ""] or ""]
				if source_node and (get_string(source_node.type) or ""):lower():find("clip", 1, true) then return get_string(get_list_items(source_node.widgets_values)[1]) end
			end
		end
	end
	return nil
end

local MODEL_INPUTS = { { "ckpt_name", "Model" }, { "unet_name", "Model" }, { "lora_name", "LoRA" }, { "ipadapter_file", "IP-Adapter" }, { "vae_name", "VAE" } }
local SAMPLING_INPUTS = { { "seed", "Seed" }, { "noise_seed", "Seed" }, { "steps", "Steps" }, { "cfg", "Guidance" }, { "sampler_name", "Sampler" }, { "scheduler", "Scheduler" }, { "denoise", "Denoising strength" } }

local function read_comfyui(fields, shown_names)
	--: is(fields, TextFields); is(shown_names, Set(String))
	--: returns(Optional(GeneratorMetadata))
	local prompt, workflow = fields.prompt, fields.workflow
	local prompt_json, workflow_json = prompt and metadata_entries.json_from_text(prompt) or nil, workflow and metadata_entries.json_from_text(workflow) or nil
	local nodes, graph = get_object_fields(prompt_json and (json.parse(metadata_entries.quote_long_integers(prompt_json)))), get_object_fields(workflow_json and (json.parse(workflow_json)))
	-- A field "prompt" alone can be from another program.
	local has_nodes = false
	for id in pairs(nodes or {}) do has_nodes = has_nodes or nodes ~= nil and get_node(nodes, id) ~= nil end
	if not has_nodes and not graph then return nil end
	local entries, settings, ids, prompts = {}, {}, {}, {} --: is(entries, List(Entry)); is(settings, List(Entry)); is(ids, List(String)); is(prompts, List(String))
	for id in pairs(nodes or {}) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b) return (tonumber(a) or math.huge) < (tonumber(b) or math.huge) or tonumber(a) == tonumber(b) and a < b end)
	local positive, negative = nil, nil --: is(positive, Optional(String)); is(negative, Optional(String))
	for _, pair in ipairs(MODEL_INPUTS) do
		local names = {} --: is(names, List(String))
		for _, id in ipairs(ids) do
			local node = nodes and get_node(nodes, id)
			local name = node and get_string(node.node_inputs[pair[1] or ""])
			if name then names[#names + 1] = name end
		end
		metadata_entries.add_text(settings, pair[2] or "", table.concat(names, ", "))
	end
	local is_sampled = false
	for _, id in ipairs(ids) do
		local node = nodes and get_node(nodes, id)
		if not nodes or not node or not (node.node_inputs.positive ~= nil or node.node_inputs.guider ~= nil or node.node_class:find("Guider", 1, true)) then continue end
		-- A refined image has several samplers, usually with the same prompt.
		positive = positive or find_prompt_from_input(nodes, node.node_inputs.positive or node.node_inputs.guider or node.node_inputs.conditioning, "positive", 0)
		negative = negative or find_prompt_from_input(nodes, node.node_inputs.negative or node.node_inputs.guider, "negative", 0)
	end
	for _, id in ipairs(ids) do
		local node = nodes and get_node(nodes, id)
		if not node or is_sampled or node.node_inputs.steps == nil then continue end
		is_sampled = true
		for _, pair in ipairs(SAMPLING_INPUTS) do metadata_entries.add_text(settings, pair[2] or "", text_from_json_value(node.node_inputs[pair[1] or ""])) end
	end
	if graph then
		positive = positive or find_prompt_in_graph(graph, "positive")
		negative = negative or find_prompt_in_graph(graph, "negative")
	end
	add_prompt(prompts, entries, positive)
	metadata_entries.add_text(entries, "Negative prompt", negative)
	if #settings > 0 then entries[#entries + 1] = metadata_entries.create_group_entry("Settings", settings) end
	if prompt_json then entries[#entries + 1], shown_names.prompt = metadata_entries.create_json_entry("Nodes that were run", prompt_json), true end
	if workflow_json then entries[#entries + 1], shown_names.workflow = metadata_entries.create_json_entry("Workflow", workflow_json), true end
	return { entries = entries, prompts = prompts, model_name = metadata_entries.find_text(settings, "Model") }
end

-- The first one that recognizes the fields is used. NovelAI's fields have common names, and are recognized by the field "Software".
local programs = {
	{ label = "Stable Diffusion WebUI", read = read_webui },
	{ label = "NovelAI", read = read_novelai },
	{ label = "ComfyUI", read = read_comfyui },
} --: is(programs, List(GeneratorProgram))

-- read_generator_metadata(fields, shown_names): Returns nil if no known program writes such fields. Adds the names
-- of the fields that the entries include to shown_names.
function M.read_generator_metadata(fields, shown_names)
	--: is(fields, TextFields); is(shown_names, Set(String))
	--: returns(Optional(GeneratorMetadata))
	for _, program in ipairs(programs) do
		local generator_metadata = program.read(fields, shown_names)
		if generator_metadata then
			table.insert(generator_metadata.entries, 1, metadata_entries.create_text_entry("Program", program.label))
			return generator_metadata
		end
	end
	return nil
end

-- fields_from_text(text): Returns the fields of a JSON object, or of a text in the format of sd-webui. Returns nil if the text is neither.
function M.fields_from_text(text)
	--: is(text, String)
	--: returns(Optional(TextFields))
	local object_fields = text:find("^%s*{") and get_object_fields((json.parse(metadata_entries.json_from_text(text) or "null"))) or nil
	if not object_fields then return text:find("Steps: %d") and { parameters = text } or nil end
	local fields = {} --: is(fields, TextFields)
	for name, value in pairs(object_fields) do
		if type(value) == "string" then fields[name] = value elseif type(value) == "table" then fields[name] = json.serialize(value) end
	end
	return fields
end

-- Character cards (V1, V2: chara_card_v2; V3: chara_card_v3) ------------------------------------------------------------

local CARD_FIELDS = { { "name", "Name" }, { "nickname", "Nickname" }, { "description", "Description" }, { "personality", "Personality" }, { "scenario", "Scenario" }, { "first_mes", "First message" }, { "alternate_greetings", "Alternate greetings" }, { "mes_example", "Example messages" }, { "system_prompt", "System prompt" }, { "post_history_instructions", "Post-history instructions" },
	{ "creator", "Creator" }, { "creator_notes", "Creator's notes" }, { "character_version", "Character version" }, { "tags", "Tags" }, { "character_book", "Lorebook" }, { "extensions", "Extensions" } }

-- entries_from_character_card(card_json): Returns the entries for the user. Raises an error if the JSON is invalid.
function M.entries_from_character_card(card_json)
	--: is(card_json, String)
	--: returns(List(Entry))
	local json_text = metadata_entries.json_from_text(card_json)
	local card = get_object_fields(json_text and (json.parse(json_text)))
	if not card then error("the character card isn't valid JSON", 0) end
	local data, entries, handled_names = get_object_fields(card.data) or card, {}, { spec = true, spec_version = true, data = true } --: is(entries, List(Entry)); is(handled_names, Set(String))
	metadata_entries.add_text(entries, "Format", (get_string(card.spec) or "Version 1"):gsub("^chara_card_v(%d)$", "Version %1") .. "")
	local function add_field(name, label)
		--: is(name, String); is(label, String)
		--: returns()
		local value = data[name]
		handled_names[name] = true
		if value == nil or value == "" then return end
		if type(value) == "table" then
			if value.discriminator == "list" and #value.items == 0 or value.discriminator == "object" and next(value.fields) == nil or value.discriminator == "null" then return end
			entries[#entries + 1] = metadata_entries.create_json_entry(label, json.serialize(value))
		else entries[#entries + 1] = metadata_entries.create_json_entry(label, json.serialize(value)) end
	end
	for _, pair in ipairs(CARD_FIELDS) do add_field(pair[1] or "", pair[2] or "") end
	local other_names = {} --: is(other_names, List(String))
	for name in pairs(data) do if not handled_names[name] then other_names[#other_names + 1] = name end end
	table.sort(other_names)
	for _, name in ipairs(other_names) do add_field(name, tag_labels.label_from_tag_name(name)) end
	return entries
end

return M
