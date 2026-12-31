-- Reduces the description of a service to some operations and the types that they need, without documentation:
--
--   bin/luajit lua/net/from_specifications/select_operations.lua KIND FILE OPERATION ... > data/net/NAME.json
--     KIND: openapi (as JSON), smithy, butlerd or codex. OPERATION: The operationId or the name in the description.
--
-- The complete descriptions are large: 3 MB for S3 and 2 MB for Matrix. The result has the same format, except for codex. The licenses are
-- in licenses/. Sources:
--   data/net/s3.json: https://github.com/aws/api-models-aws, models/s3/service/2006-03-01
--   data/net/matrix.json: https://spec.matrix.org, client-server API v1.11
--   data/net/butlerd.json: https://github.com/itchio/butler, butlerd/generous/spec/butlerd.json
--   data/net/mailpit.json: The response of Mailpit 1.33.1 at /api/v1/swagger.json
--   data/net/codex.json: https://github.com/openai/codex, codex_app_server_protocol.v2.schemas.json from `codex app-server
--   generate-json-schema` of version 0.172.0
local root = arg[0]:match("^(.*)lua/net/from_specifications/[^/]*$")
local json = dofile(root .. "lua/sandbox.lua").modules(root .. "lua/").require("web.json")
local kind, input_path = arg[1], arg[2]
local was_found_by_operation = {}
for i = 3, #arg do was_found_by_operation[arg[i]] = false end
local input_file = assert(io.open(input_path, "rb"))
local document = assert(json.parse(input_file:read("*a"), 400))
input_file:close()

local function create_object(fields) return { discriminator = "object", fields = fields } end

-- Returns the values of all names in the queue and of the names that they refer to. visit_references(value, callback): Calls callback(name)
-- for each reference in the value.
local function collect_reachable(queue, get_value, visit_references)
	local value_by_name, position = {}, 1
	while queue[position] do
		local name = queue[position]
		if not value_by_name[name] then
			value_by_name[name] = assert(get_value(name), "there is no " .. name)
			visit_references(value_by_name[name], function(more) queue[#queue + 1] = more end)
		end
		position = position + 1
	end
	return value_by_name
end
local function visit_texts(value, callback)
	if type(value) ~= "table" then return end
	for key, inner_value in pairs(value.fields or value.items or {}) do
		if type(inner_value) == "string" then callback(key, inner_value) else visit_texts(inner_value, callback) end
	end
end

local DOCUMENTATION_FIELDS = { description = true, summary = true, example = true, examples = true, externalDocs = true }
-- has_free_names: The field names are chosen by the author of the description, so a field called "description" isn't documentation.
local function remove_documentation(value, has_free_names)
	if type(value) ~= "table" then return value end
	if value.discriminator == "list" then
		local items = {}
		for i, item in ipairs(value.items) do items[i] = remove_documentation(item, false) end
		return { discriminator = "list", items = items }
	end
	if value.discriminator ~= "object" then return value end
	local fields = {}
	for name, field_value in pairs(value.fields) do
		if has_free_names or not (DOCUMENTATION_FIELDS[name] or name:find("^x%-")) then fields[name] = remove_documentation(field_value, not has_free_names and (name == "properties" or name == "responses" or name == "headers" or name == "default")) end
	end
	return create_object(fields)
end

local SELECTORS = {}

function SELECTORS.smithy()
	local shapes = document.fields.shapes.fields
	local function get_local_name(id) return id:match("#(.*)$") end
	for id, shape in pairs(shapes) do
		if shape.fields.type == "service" then
			local operations = {}
			for _, operation_reference in ipairs(shape.fields.operations.items) do
				if was_found_by_operation[get_local_name(operation_reference.fields.target)] ~= nil then
					was_found_by_operation[get_local_name(operation_reference.fields.target)] = true
					operations[#operations + 1] = operation_reference
				end
			end
			shape.fields.operations = { discriminator = "list", items = operations }
			shape.fields.resources = nil
		end
		local function remove_documentation_traits(traits)
			for name in pairs(traits.fields) do
				if name == "smithy.api#documentation" or name == "smithy.api#examples" or name:find("^smithy%.rules#") or name:find("^smithy%.waiters#") or name:find("^smithy%.test#") then traits.fields[name] = nil end
			end
		end
		if shape.fields.traits then remove_documentation_traits(shape.fields.traits) end
		for _, member in pairs(shape.fields.members and shape.fields.members.fields or {}) do
			if member.fields.traits then remove_documentation_traits(member.fields.traits) end
		end
	end
	local queue = {}
	for id, shape in pairs(shapes) do
		if shape.fields.type == "service" then queue[#queue + 1] = id end
	end
	document.fields.shapes = create_object(collect_reachable(queue, function(id) return shapes[id] end, function(shape, more)
		visit_texts(shape, function(key, text)
			if key == "target" and shapes[text] then more(text) end
		end)
	end))
end

function SELECTORS.openapi()
	local paths = {}
	for path_template, path_item in pairs(document.fields.paths.fields) do
		local selected_methods, has_selected = {}, false
		for method, operation in pairs(path_item.fields) do
			local operation_id = type(operation) == "table" and operation.fields and operation.fields.operationId
			if not operation_id then selected_methods[method] = operation
			elseif was_found_by_operation[operation_id] ~= nil then
				was_found_by_operation[operation_id], has_selected = true, true
				selected_methods[method] = operation
			end
		end
		if has_selected then paths[path_template] = create_object(selected_methods) end
	end
	document.fields.paths = create_object(paths)
	local info = document.fields.info
	document = remove_documentation(document, false)
	document.fields.info = create_object({ title = info.fields.title, version = info.fields.version, license = info.fields.license })
	document.fields.tags, document.fields.servers = nil, nil
	-- Returns the value at a JSON pointer such as "#/components/schemas/Thing".
	local function resolve_pointer(pointer, root_value)
		local value = root_value
		for step in pointer:sub(3):gmatch("[^/]+") do value = value and value.fields and value.fields[(step:gsub("~1", "/"):gsub("~0", "~"))] end
		return value
	end
	local queue = {}
	local function visit_schema_references(value, callback)
		visit_texts(value, function(key, text)
			if key == "$ref" then callback(text) end
		end)
	end
	visit_schema_references(document.fields.paths, function(pointer) queue[#queue + 1] = pointer end)
	local value_by_pointer = collect_reachable(queue, function(pointer) return resolve_pointer(pointer, document) end, visit_schema_references)
	local security_schemes = document.fields.components and document.fields.components.fields.securitySchemes
	document.fields.components, document.fields.definitions, document.fields.responses, document.fields.parameters = nil, nil, nil, nil
	if security_schemes then document.fields.components = create_object({ securitySchemes = security_schemes }) end
	for pointer, value in pairs(value_by_pointer) do
		local steps, container = {}, document
		for step in pointer:sub(3):gmatch("[^/]+") do steps[#steps + 1] = step end
		for i = 1, #steps - 1 do
			container.fields[steps[i]] = container.fields[steps[i]] or create_object({})
			container = container.fields[steps[i]]
		end
		container.fields[steps[#steps]] = value
	end
end

function SELECTORS.butlerd()
	local type_by_name = {}
	for _, list_name in ipairs({ "structTypes", "enumTypes" }) do for _, type_description in ipairs(document.fields[list_name].items) do type_by_name[type_description.fields.name] = { list = list_name, value = type_description } end end
	local queue = {}
	local function visit_type_references(value, callback)
		visit_texts(value, function(key, text)
			for name in key == "type" and text:gmatch("[%w]+") or function() end do if type_by_name[name] then callback(name) end end
		end)
	end
	for _, list_name in ipairs({ "requests", "notifications" }) do
		local selected_messages = {}
		for _, message_description in ipairs(document.fields[list_name].items) do
			if was_found_by_operation[message_description.fields.method] ~= nil then
				was_found_by_operation[message_description.fields.method] = true
				selected_messages[#selected_messages + 1] = message_description
				visit_type_references(message_description, function(name) queue[#queue + 1] = name end)
			end
		end
		document.fields[list_name] = { discriminator = "list", items = selected_messages }
	end
	local value_by_name = collect_reachable(queue, function(name) return type_by_name[name].value end, visit_type_references)
	for _, list_name in ipairs({ "structTypes", "enumTypes" }) do
		local selected_types = {}
		for _, type_description in ipairs(document.fields[list_name].items) do if value_by_name[type_description.fields.name] then selected_types[#selected_types + 1] = type_description end end
		document.fields[list_name] = { discriminator = "list", items = selected_types }
	end
	local function remove_documentation_fields(value)
		if type(value) ~= "table" then return end
		if value.fields then value.fields.doc = nil end
		for _, inner_value in pairs(value.fields or value.items or {}) do remove_documentation_fields(inner_value) end
	end
	remove_documentation_fields(document)
end

-- The types of a method have a common prefix: ThreadStartParams, ThreadStartResponse. ThreadItem is left without a type, because each
-- version adds new kinds of items; the reader has to handle unknown ones.
function SELECTORS.codex()
	local definitions, requests, queue = document.fields.definitions.fields, {}, {}
	for _, request_schema in ipairs(definitions.ClientRequest.fields.oneOf.items) do
		local properties = request_schema.fields.properties.fields
		local method_name, parameters_pointer = properties.method.fields.enum.items[1], properties.params.fields["$ref"]
		if was_found_by_operation[method_name] ~= nil then
			was_found_by_operation[method_name] = true
			local name_prefix = parameters_pointer:match("([^/]+)Params$")
			requests[#requests + 1] = create_object({ method = method_name, takes = name_prefix .. "Params", gives = name_prefix .. "Response" })
			queue[#queue + 1], queue[#queue + 2] = name_prefix .. "Params", name_prefix .. "Response"
		end
	end
	definitions.ThreadItem = create_object({})
	local value_by_name = collect_reachable(queue, function(name) return definitions[name] and remove_documentation(definitions[name], false) end, function(value, more)
		visit_texts(value, function(key, text) if key == "$ref" then more(text:match("[^/]+$")) end end)
	end)
	document = create_object({ requests = { discriminator = "list", items = requests }, definitions = create_object(value_by_name) })
end

assert(SELECTORS[kind], "openapi, smithy, butlerd or codex?")()
for operation_name, was_found in pairs(was_found_by_operation) do assert(was_found, "there is no operation " .. operation_name) end
io.write(json.serialize(document), "\n")
