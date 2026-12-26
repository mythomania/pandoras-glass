-- Reads ComfyUI's workflows and prompts as a graph (docs/metadata.md).
--
--   comfyui.kind_of(doc, inside) -> "placed" for a workflow or a subgraph in one, "unplaced" for a prompt, which has no positions, or nil. By its first entries, so also for large files
--   comfyui.read(text) -> a graphs.graph Found, or nil and why not. text: JSON of what kind_of recognized, where NaN is allowed, as Python writes it
--
-- The formats: https://docs.comfy.org/specs/workflow_json, versions 0.4 (links are lists) and 1 (links are objects), as they are also in subgraphs. A prompt is what the server is asked to run:
-- { [id] = { class_type, inputs = { [name] = value or { id, number of the output } }, _meta = { title } } }.
local entries = require("picture.metadata.entries")
local graphs = require("graphs.graph")
local json = require("web.json")
local language = require("data.language")

local M = {}

--: local Json = json.Json
--: local FoundNode = graphs.FoundNode
--: local FoundLink = graphs.FoundLink
--: local FoundGroup = graphs.FoundGroup
--: local Port = graphs.Port
--: local Value = graphs.Value
--: Fields = Map(String, Json)

-- How many entries of a record, and of those the first ones of a prompt, are looked at to recognize it.
local FIRST, SOME = 100, 3
-- The bodies of nodes that are bypassed are tinted with this, as in ComfyUI.
local BYPASSED = 0xffff00ff
local MUTED_MODE, BYPASSED_MODE = 2, 4
-- What the interface adds after a seed without naming it.
local AFTER_SEED = { fixed = true, increment = true, decrement = true, randomize = true } --: is(AFTER_SEED, Set(String))

local function kind_of(doc, inside)
	--: is(doc, language.Doc); is(inside, language.Inside)
	if inside.kind ~= "record" then return nil end
	local nodes, has_links, prompts = nil, false, 0 --: is(nodes, Optional(language.Entry))
	for i = 1, math.min(FIRST, inside.count) do
		local one = inside.entry(i)
		if not one then break end
		if one.name == "nodes" and one.kind == "list" then nodes = one end
		if one.name == "links" and one.kind == "list" then has_links = true end
		if i > SOME or one.kind ~= "record" then continue end
		local within, has_class, has_inputs = doc.inside(one.value_from, one.key), false, false
		for j = 1, math.min(FIRST, within.count) do
			local each = within.entry(j)
			if each and each.name == "class_type" and each.kind == "text" then has_class = true end
			if each and each.name == "inputs" and each.kind == "record" then has_inputs = true end
		end
		if has_class and has_inputs then prompts = prompts + 1 end
	end
	if inside.count > 0 and prompts == math.min(SOME, inside.count) then return "unplaced" end
	if not nodes or not has_links then return nil end
	local first = doc.inside(nodes.value_from, nodes.key).entry(1)
	if not first then return "placed" end
	if first.kind ~= "record" then return nil end
	local within = doc.inside(first.value_from, first.key)
	for i = 1, math.min(FIRST, within.count) do
		local one = within.entry(i)
		if one and one.name == "type" and one.kind == "text" then return "placed" end
	end
	return nil
end
--: is_function(kind_of, { language.Doc, language.Inside }, { Optional(OneOf("placed", "unplaced")) })

local NONE = {} --: is(NONE, Fields)
local EMPTY = {} --: is(EMPTY, List(Json))

local function fields_of(value)
	--: is(value, Optional(Json))
	return type(value) == "table" and value.is == "object" and value.fields or NONE
end
--: is_function(fields_of, { Optional(Json) }, { Fields })
local function items_of(value)
	--: is(value, Optional(Json))
	return type(value) == "table" and value.is == "list" and value.items or EMPTY
end
--: is_function(items_of, { Optional(Json) }, { List(Json) })
local function number_of(value)
	--: is(value, Optional(Json))
	return type(value) == "number" and value or nil
end
--: is_function(number_of, { Optional(Json) }, { Optional(Number) })
local function text_of(value)
	--: is(value, Optional(Json))
	return type(value) == "string" and value ~= "" and value or nil
end
--: is_function(text_of, { Optional(Json) }, { Optional(String) })

-- IDs are numbers, or texts such as "5:12" in subgraphs that were unpacked.
local function id_of(value)
	--: is(value, Optional(Json))
	return type(value) == "number" and ("%.14g"):format(value) or type(value) == "string" and value or nil
end
--: is_function(id_of, { Optional(Json) }, { Optional(String) })

-- A type is a name, a number, or a list of the choices.
local function type_of(value)
	--: is(value, Optional(Json))
	if type(value) == "table" then return value.is == "list" and "COMBO" or nil end
	return id_of(value)
end
--: is_function(type_of, { Optional(Json) }, { Optional(String) })

-- The numbers of a position, a size or a box: a list, or { "0": …, "1": … } from older versions.
local function numbers_of(value)
	--: is(value, Optional(Json))
	local items, fields, out = items_of(value), fields_of(value), {} --: is(out, List(Number))
	for i = 1, 4 do
		local one = number_of(items[i]) or number_of(fields[tostring(i - 1)])
		if not one then break end
		out[i] = one
	end
	return out
end
--: is_function(numbers_of, { Optional(Json) }, { List(Number) })

-- "#rgb" or "#rrggbb"
local function color_of(value)
	--: is(value, Optional(Json))
	if type(value) ~= "string" then return nil end
	local digits = value:match("^#(%x+)$")
	if digits and #digits == 3 then digits = digits:gsub("%x", "%0%0") end
	local color = digits and #digits == 6 and tonumber(digits, 16)
	return color and 0xff000000 + color or nil
end
--: is_function(color_of, { Optional(Json) }, { Optional(Number) })

local function shown(value)
	--: is(value, Json)
	if type(value) == "string" then return value end
	if type(value) == "table" and value.is == "null" then return "" end
	return json.write(value)
end
--: is_function(shown, { Json }, { String })

-- The names of values that are a list: those of the inputs that stand for them, in the same order, if there are as many.
local function name_values(values, names)
	--: is(values, List(Value)); is(names, List(String))
	local out, at = {}, 1 --: is(out, List(String))
	for i, value in ipairs(values) do
		local before = out[i - 1] or ""
		if AFTER_SEED[value.text] and before:find("seed", 1, true) and names[at] ~= "control_after_generate" then out[i] = "control_after_generate"
		else
			local name = names[at]
			if not name then return end
			out[i], at = name, at + 1
		end
	end
	if at <= #names then return end
	for i, value in ipairs(values) do value.name = out[i] end
end
--: is_function(name_values, { List(Value), List(String) }, {})

local function values_of(value, names)
	--: is(value, Optional(Json)); is(names, List(String))
	local out = {} --: is(out, List(Value))
	if type(value) == "table" and value.is == "object" then
		for _, name in ipairs(value.order or {}) do
			local one = value.fields[name]
			-- How videos were shown, not a setting.
			if one ~= nil and name ~= "videopreview" then out[#out + 1] = { name = name, text = shown(one) } end
		end
	else
		for i, one in ipairs(items_of(value)) do out[i] = { name = nil, text = shown(one) } end
		name_values(out, names)
	end
	return out
end
--: is_function(values_of, { Optional(Json), List(String) }, { List(Value) })

-- names: of the subgraphs, by ID, which are the types of the nodes that stand for them.
local function node_of(value, index, names)
	--: is(value, Json); is(index, Number); is(names, Map(String, String))
	local own = fields_of(value)
	local place, size, mode, kind = numbers_of(own.pos), numbers_of(own.size), number_of(own.mode), text_of(own.type) or "Node"
	local listed = {} --: is(listed, List(String))
	for _, each in ipairs(items_of(own.inputs)) do
		local name = text_of(fields_of(fields_of(each).widget).name)
		if name then listed[#listed + 1] = name end
	end
	local values = values_of(own.widgets_values, listed)
	local inputs, outputs, index_of = {}, {}, {} --: is(inputs, List(Port)); is(outputs, List(Port)); is(index_of, Map(String, Number))
	for i, each in ipairs(values) do if each.name then index_of[each.name] = i end end
	for i, each in ipairs(items_of(own.inputs)) do
		local input = fields_of(each)
		local name = text_of(fields_of(input.widget).name)
		inputs[i] = { name = text_of(input.label) or text_of(input.name) or "", type = type_of(input.type), value = name and (index_of[name] or #values + 1) or nil }
	end
	for i, each in ipairs(items_of(own.outputs)) do
		local output = fields_of(each)
		outputs[i] = { name = text_of(output.label) or text_of(output.name) or "", type = type_of(output.type), value = nil }
	end
	return { id = id_of(own.id) or "no ID " .. index, title = text_of(own.title) or names[kind] or kind, type = names[kind] or kind, x = place[1], y = place[2], w = size[1], h = size[2], is_collapsed = fields_of(own.flags).collapsed == true,
		state = mode == MUTED_MODE and "Muted" or mode == BYPASSED_MODE and "Bypassed" or nil, is_pale = mode == MUTED_MODE or mode == BYPASSED_MODE, tint = mode == BYPASSED_MODE and BYPASSED or nil,
		color = color_of(own.color), ground = color_of(own.bgcolor), inputs = inputs, outputs = outputs, values = values }
end
--: is_function(node_of, { Json, Number, Map(String, String) }, { FoundNode })

-- Where the links from outside arrive in a subgraph, or leave it.
local function edge_of(value, ports, id, title)
	--: is(value, Optional(Json)); is(ports, Optional(Json)); is(id, String); is(title, String)
	local place, all = numbers_of(fields_of(value).bounding), {} --: is(all, List(Port))
	for i, each in ipairs(items_of(ports)) do
		local port = fields_of(each)
		all[i] = { name = text_of(port.label) or text_of(port.name) or "", type = type_of(port.type), value = nil }
	end
	local is_input = title == "Inputs"
	return { id = id_of(fields_of(value).id) or id, title = title, type = title, x = place[1], y = place[2], w = place[3], h = nil, is_collapsed = false, state = nil, is_pale = false, tint = nil, color = nil, ground = nil,
		inputs = is_input and {} or all, outputs = is_input and all or {}, values = {} }
end
--: is_function(edge_of, { Optional(Json), Optional(Json), String, String }, { FoundNode })

local function workflow_of(own)
	--: is(own, Fields)
	local nodes, links, groups, names = {}, {}, {}, {} --: is(nodes, List(FoundNode)); is(links, List(FoundLink)); is(groups, List(FoundGroup)); is(names, Map(String, String))
	for _, each in ipairs(items_of(fields_of(own.definitions).subgraphs)) do
		local id, name = text_of(fields_of(each).id), text_of(fields_of(each).name)
		if id and name then names[id] = name end
	end
	for i, each in ipairs(items_of(own.nodes)) do if fields_of(each) ~= NONE then nodes[#nodes + 1] = node_of(each, i, names) end end
	if own.inputNode ~= nil then nodes[#nodes + 1] = edge_of(own.inputNode, own.inputs, "-10", "Inputs") end
	if own.outputNode ~= nil then nodes[#nodes + 1] = edge_of(own.outputNode, own.outputs, "-20", "Outputs") end
	for _, each in ipairs(items_of(own.links)) do
		local items, fields = items_of(each), fields_of(each)
		local from, to = id_of(items[2] or fields.origin_id), id_of(items[4] or fields.target_id)
		local from_port, to_port = number_of(items[3] or fields.origin_slot), number_of(items[5] or fields.target_slot)
		if from and to and from_port and to_port then links[#links + 1] = { from = from, from_port = from_port + 1, to = to, to_port = to_port + 1, type = type_of(items[6] or fields.type) } end
	end
	for _, each in ipairs(items_of(own.groups)) do
		local group = fields_of(each)
		local box = numbers_of(group.bounding)
		local x, y, w, h = box[1], box[2], box[3], box[4]
		if x and y and w and h then groups[#groups + 1] = { title = text_of(group.title) or "", x = x, y = y, w = w, h = h, color = color_of(group.color), size = number_of(group.font_size) } end
	end
	return { nodes = nodes, links = links, groups = groups }
end
--: is_function(workflow_of, { Fields }, { graphs.Found })

local function prompt_of(own, order)
	--: is(own, Fields); is(order, List(String))
	local nodes, links, by_id = {}, {}, {} --: is(nodes, List(FoundNode)); is(links, List(FoundLink)); is(by_id, Map(String, FoundNode))
	for _, id in ipairs(order) do
		local fields = fields_of(own[id])
		local kind, given = text_of(fields.class_type), fields.inputs
		if not kind then continue end
		local inputs, values = {}, {} --: is(inputs, List(Port)); is(values, List(Value))
		for _, name in ipairs(type(given) == "table" and given.is == "object" and given.order or {}) do
			local value = fields_of(given)[name]
			local items = items_of(value)
			local from, port = items[1], items[2]
			if #items == 2 and type(from) == "string" and type(port) == "number" and port >= 0 and port < 1000 and port % 1 == 0 then
				inputs[#inputs + 1] = { name = name, type = nil, value = nil }
				links[#links + 1] = { from = from, from_port = port + 1, to = id, to_port = #inputs, type = nil }
			elseif value ~= nil then values[#values + 1] = { name = name, text = shown(value) } end
		end
		local node = { id = id, title = text_of(fields_of(fields._meta).title) or kind, type = kind, x = nil, y = nil, w = nil, h = nil, is_collapsed = false, state = nil, is_pale = false, tint = nil, color = nil, ground = nil, inputs = inputs, outputs = {}, values = values } --: is(node, FoundNode)
		nodes[#nodes + 1], by_id[id] = node, node
	end
	-- Only the outputs that are used are known, and only by their numbers.
	for _, link in ipairs(links) do
		local from = by_id[link.from]
		if not from then continue end
		for i = #from.outputs + 1, link.from_port do
			local output = { name = "Output " .. i, type = nil, value = nil } --: is(output, Port)
			from.outputs[i] = output
		end
	end
	return { nodes = nodes, links = links, groups = {} }
end
--: is_function(prompt_of, { Fields, List(String) }, { graphs.Found })

function M.read(text)
	--: is(text, String)
	local source = entries.json_of(text)
	if not source then return nil, "it isn't valid JSON" end
	-- Seeds have more digits than a Number.
	local value, why = json.read_in_order(entries.exact(source), nil)
	if type(value) ~= "table" or value.is ~= "object" then return nil, why or "it isn't a graph" end
	if value.fields.nodes and value.fields.links then return workflow_of(value.fields), nil end
	return prompt_of(value.fields, value.order or {}), nil
end
--: is_function(M.read, { String }, { Optional(graphs.Found), Optional(String) })

M.kind_of = kind_of

return M
