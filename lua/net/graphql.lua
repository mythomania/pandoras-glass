-- A client for GraphQL (specification of October 2021). Reads the operations of a service from the result of its introspection or from its
-- schema definition language (SDL).
--
-- Each field of Query, Mutation and Subscription is an operation. Each operation also has the argument "{}", a selection set in GraphQL
-- syntax without the outer braces, such as "id name owner { login }". Without it, the selection has all scalar fields, and records down to
-- selection_depth.
--
-- Subscriptions use server-sent events (graphql-sse, "distinct connections mode"). Services that only offer them over a WebSocket aren't
-- supported.
local http = require("net.http")
local results = require("results")
local json = require("web.json")
local routes = require("net.routes")
local schema = require("net.json_schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.DataType
-- argument_types: The types of the arguments in GraphQL syntax, by argument name.
--: RootField = { operation_type = String, root_field_name = String, argument_types = Map(String, String), result_type_name = String }
--: SelectableField = { String, String }
-- selectable_fields: For each type with fields, those that can be selected without arguments.
--: GraphqlService = { service_description = services.Service, root_fields = Map(String, RootField), selectable_fields = Map(String, List(SelectableField)), union_members = Map(String, List(String)) }
--: GraphqlOptions = { headers = List(http.HeaderField), selection_depth = Optional(Number) }

local DEFAULT_SELECTION_DEPTH = 2
local SUBSCRIPTION_IDLE_TIMEOUT_MS = 24 * 3600 * 1000
local SELECTION_ARGUMENT = "{}"

local fields_of, items_of, text_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json
local NO_FIELDS = {}
--: is(NO_FIELDS, Fields)

M.INTROSPECTION_QUERY = [[query { __schema { queryType { name } mutationType { name } subscriptionType { name } types { kind name description
fields(includeDeprecated: true) { name description isDeprecated args { ...value } type { ...type } } inputFields { ...value } enumValues(includeDeprecated: true) { name } possibleTypes { name } } } }
fragment value on __InputValue { name description defaultValue type { ...type } }
fragment type on __Type { kind name ofType { kind name ofType { kind name ofType { kind name ofType { kind name ofType { kind name ofType { kind name } } } } } } }]]

-- Formats an introspected type reference in GraphQL syntax.
local function format_type_reference(value)
	--: is(value, Optional(Json))
	--: returns(String)
	local fields = fields_of(value) or NO_FIELDS
	local type_kind = text_of(fields.kind)
	if type_kind == "NON_NULL" then return format_type_reference(fields.ofType) .. "!" end
	if type_kind == "LIST" then return "[" .. format_type_reference(fields.ofType) .. "]" end
	return text_of(fields.name) or "?"
end

local function create_nullable_type(data_type)
	--: is(data_type, Type)
	--: returns(Type)
	return { discriminator = "any_of", member_types = { data_type, { discriminator = "null" } } }
end

local function type_from_reference(value)
	--: is(value, Optional(Json))
	--: returns(Type)
	local fields = fields_of(value) or NO_FIELDS
	local type_kind = text_of(fields.kind)
	if type_kind == "NON_NULL" then
		local nullable_type = types.as_any_of(type_from_reference(fields.ofType))
		return nullable_type and nullable_type.member_types[1] or types.create_any_type("a type without a name")
	end
	if type_kind == "LIST" then return create_nullable_type({ discriminator = "list", element_type = type_from_reference(fields.ofType) }) end
	return create_nullable_type({ discriminator = "named", name = text_of(fields.name) or "?" })
end

local BUILTIN_SCALARS = { String = { discriminator = "text" }, ID = { discriminator = "any_of", member_types = { { discriminator = "text" }, { discriminator = "number", is_integer = true } } }, Boolean = { discriminator = "boolean" }, Float = { discriminator = "number", is_integer = false },
	-- Int has 32 bits, even if the server could handle more (section 3.5.1).
	Int = { discriminator = "number", is_integer = true, min_value = -2 ^ 31, max_value = 2 ^ 31 - 1 } }
--: is(BUILTIN_SCALARS, types.NamedTypes)

-- introspection_data: The "data" of the response to INTROSPECTION_QUERY. Returns nil and an error message if it has no schema.
function M.service_from_introspection(data)
	--: is(data, Json)
	--: returns(Optional(GraphqlService), Optional(String))
	local schema_fields = fields_of((fields_of(data) or NO_FIELDS).__schema)
	if not schema_fields then return nil, "no __schema" end
	local named_types, outputs, unions, gaps, type_by_name = {}, {}, {}, {}, {}
	--: is(named_types, types.NamedTypes); is(outputs, Map(String, List(SelectableField))); is(unions, Map(String, List(String)))
	--: is(gaps, List(schema.Gap)); is(type_by_name, Map(String, Fields))
	local function read_input_values(input_values)
		--: is(input_values, Optional(Json))
		--: returns(List(types.Field))
		local fields = {}
		--: is(fields, List(types.Field))
		for _, input_value in ipairs(items_of(input_values) or {}) do
			local input_fields = fields_of(input_value) or NO_FIELDS
			local data_type = type_from_reference(input_fields.type)
			local default_value = text_of(input_fields.defaultValue)
			fields[#fields + 1] = { name = text_of(input_fields.name) or "?", data_type = data_type, is_required = types.as_any_of(data_type) == nil and default_value == nil, description = text_of(input_fields.description), default_value = default_value }
		end
		return fields
	end
	for _, type_definition in ipairs(items_of(schema_fields.types) or {}) do
		local definition_fields = fields_of(type_definition) or NO_FIELDS
		local name, type_kind = text_of(definition_fields.name) or "?", text_of(definition_fields.kind)
		type_by_name[name] = definition_fields
		if name:sub(1, 2) == "__" then continue end
		if type_kind == "SCALAR" then
			named_types[name] = BUILTIN_SCALARS[name] or types.create_any_type("the scalar " .. name .. ", which only the server knows")
			if not BUILTIN_SCALARS[name] then gaps[#gaps + 1] = { schema_path = name, problem = "a scalar of its own" } end
		elseif type_kind == "ENUM" then
			local choices = {}
			--: is(choices, List(String))
			for _, enum_value in ipairs(items_of(definition_fields.enumValues) or {}) do choices[#choices + 1] = text_of((fields_of(enum_value) or NO_FIELDS).name) end
			named_types[name] = { discriminator = "text", choices = choices }
		elseif type_kind == "INPUT_OBJECT" then named_types[name] = { discriminator = "record", fields = read_input_values(definition_fields.inputFields), additional_fields_type = nil }
		elseif type_kind == "UNION" then
			local alternatives, member_names = {}, {}
			--: is(alternatives, List(Type)); is(member_names, List(String))
			for _, possible in ipairs(items_of(definition_fields.possibleTypes) or {}) do
				local member_name = text_of((fields_of(possible) or NO_FIELDS).name) or "?"
				alternatives[#alternatives + 1] = { discriminator = "named", name = member_name }
				member_names[#member_names + 1] = member_name
			end
			named_types[name] = { discriminator = "any_of", member_types = alternatives }
			unions[name] = member_names
		else
			-- No field is required, because a response only has the selected fields.
			local fields, selectable = {}, {}
			--: is(fields, List(types.Field)); is(selectable, List(SelectableField))
			for _, field_definition in ipairs(items_of(definition_fields.fields) or {}) do
				local field = fields_of(field_definition) or NO_FIELDS
				local field_name = text_of(field.name) or "?"
				fields[#fields + 1] = { name = field_name, data_type = type_from_reference(field.type), is_required = false, description = text_of(field.description) }
				local needs_no_arguments = true
				for _, argument in ipairs(items_of(field.args) or {}) do
					local argument_fields = fields_of(argument) or NO_FIELDS
					if format_type_reference(argument_fields.type):sub(-1) == "!" and text_of(argument_fields.defaultValue) == nil then needs_no_arguments = false end
				end
				if needs_no_arguments then selectable[#selectable + 1] = { field_name, format_type_reference(field.type) } end
			end
			named_types[name] = { discriminator = "record", fields = fields, additional_fields_type = types.create_any_type("") }
			outputs[name] = selectable
		end
	end
	local operations, root_fields = {}, {}
	--: is(operations, List(services.Operation)); is(root_fields, Map(String, RootField))
	for _, root in ipairs({ { "queryType", "query" }, { "mutationType", "mutation" }, { "subscriptionType", "subscription" } }) do
		local root_type_name = text_of((fields_of(schema_fields[root[1]]) or NO_FIELDS).name)
		local root_type = root_type_name and type_by_name[root_type_name]
		for _, field_definition in ipairs(root_type and items_of(root_type.fields) or {}) do
			local field = fields_of(field_definition) or NO_FIELDS
			local name = text_of(field.name) or "?"
			local argument_fields, argument_types = read_input_values(field.args), {}
			--: is(argument_types, Map(String, String))
			for _, argument in ipairs(items_of(field.args) or {}) do
				local input_fields = fields_of(argument) or NO_FIELDS
				argument_types[text_of(input_fields.name) or "?"] = format_type_reference(input_fields.type)
			end
			argument_fields[#argument_fields + 1] = { name = SELECTION_ARGUMENT, data_type = types.create_text_type(), is_required = false, description = "what of the answer is wanted, such as \"id name owner { login }\"" }
			-- Query, Mutation and Subscription can have fields of the same name.
			local operation_name = root_fields[name] and root[2] .. " " .. name or name
			root_fields[operation_name] = { operation_type = root[2], root_field_name = name, argument_types = argument_types, result_type_name = (format_type_reference(field.type):gsub("[%[%]!]", "")) }
			operations[#operations + 1] = { name = operation_name, documentation = text_of(field.description) or "", argument_data_type = { discriminator = "record", fields = argument_fields, additional_fields_type = nil }, result_data_type = type_from_reference(field.type),
				-- Queries have no side effects (section 6.2.1). Nothing describes what repeating a mutation does.
				effect = root[2] == "mutation" and "non_idempotent" or "read_only", has_partial_results = root[2] == "subscription", is_deprecated = field.isDeprecated == true }
		end
	end
	return { service_description = { name = "", description = "", operations = operations, named_types = named_types, gaps = gaps }, root_fields = root_fields, selectable_fields = outputs, union_members = unions }
end

-- Reads the SDL (section 3) by converting it to the result of an introspection. Returns nil and an error message with the line number if it
-- is invalid.
function M.service_from_sdl(sdl)
	--: is(sdl, String)
	--: returns(Optional(GraphqlService), Optional(String))
	local position, line = 1, 1
	local token, token_kind = "", ""
	local function advance()
		while true do
			local blank_start, blank_end = sdl:find("^[%s,\239\187\191]+", position)
			if blank_start and blank_end then
				local _, breaks = sdl:sub(blank_start, blank_end):gsub("\n", "")
				line, position = line + breaks, blank_end + 1
			end
			if sdl:sub(position, position) ~= "#" then break end
			position = sdl:find("\n", position, true) or #sdl + 1
		end
		if position > #sdl then token, token_kind = "", "end" return end
		if sdl:sub(position, position + 2) == '"""' then
			local end_position = position + 3
			while true do
				end_position = sdl:find('"""', end_position, true) or error("a text without an end", 0)
				if sdl:sub(end_position - 1, end_position - 1) ~= "\\" then break end
				end_position = end_position + 3
			end
			token, token_kind = sdl:sub(position + 3, end_position - 1):gsub('\\"""', '"""'):gsub("\n[ \t]+", "\n"):gsub("^%s+", ""):gsub("%s+$", ""), "text"
			local _, breaks = sdl:sub(position, end_position):gsub("\n", "")
			line, position = line + breaks, end_position + 3
			return
		end
		if sdl:sub(position, position) == '"' then
			local end_position = position + 1
			while sdl:sub(end_position, end_position) ~= '"' do
				if end_position > #sdl then error("a text without an end", 0) end
				end_position = end_position + (sdl:sub(end_position, end_position) == "\\" and 2 or 1)
			end
			local value = json.parse(sdl:sub(position, end_position))
			token, token_kind, position = type(value) == "string" and value or "", "text", end_position + 1
			return
		end
		local word = sdl:match("^[%a_][%w_]*", position) or sdl:match("^%-?%d[%w.+-]*", position)
		if word then token, token_kind = word, "word" else token, token_kind = sdl:match("^%.%.%.", position) or sdl:sub(position, position), "mark" end
		position = position + #token
	end
	local function expect_token(expected)
		--: is(expected, String)
		--: returns()
		if token ~= expected or token_kind == "text" then error("'" .. expected .. "' was expected, not '" .. token .. "'", 0) end
		advance()
	end
	local function skip_token(expected)
		--: is(expected, String)
		--: returns(Boolean)
		if token_kind ~= "text" and token == expected then advance() return true end
		return false
	end
	local function read_name()
		if token_kind ~= "word" then error("a name was expected, not '" .. token .. "'", 0) end
		local name = token
		advance()
		return name
	end
	local function create_object(fields)
		--: is(fields, Fields)
		--: returns(Json)
		return { discriminator = "object", fields = fields }
	end
	local function create_list(items)
		--: is(items, List(Json))
		--: returns(Json)
		return { discriminator = "list", items = items }
	end
	local kind_by_name = {}
	--: is(kind_by_name, Map(String, String))
	-- The kind of a named type is only known at the end. Until then it only matters that it is neither a list nor non-null.
	local function read_type()
		--: returns(Json)
		local type_reference
		--: is(type_reference, Optional(Json))
		if skip_token("[") then
			type_reference = create_object({ kind = "LIST", ofType = read_type() })
			expect_token("]")
		else type_reference = create_object({ kind = "NAMED", name = read_name() }) end
		if skip_token("!") then return create_object({ kind = "NON_NULL", ofType = type_reference or false }) end
		return type_reference or false
	end
	-- Returns the source text of a value of an argument or a default.
	local function read_value_text()
		local start = position - #token
		if token_kind == "text" then local quoted_text = json.serialize_text(token) advance() return quoted_text end
		local depth = 0
		repeat
			if token_kind == "end" then error("a value without an end", 0) end
			if token_kind == "mark" and (token == "[" or token == "{") then depth = depth + 1 elseif token_kind == "mark" and (token == "]" or token == "}") then depth = depth - 1 end
			local is_variable = token == "$"
			advance()
		until depth == 0 and not is_variable
		return (sdl:sub(start, position - 1 - #token):gsub("%s+$", ""))
	end
	local function skip_directives()
		local is_deprecated = false
		while skip_token("@") do
			if read_name() == "deprecated" then is_deprecated = true end
			if skip_token("(") then
				while not skip_token(")") do
					read_name()
					expect_token(":")
					read_value_text()
				end
			end
		end
		return is_deprecated
	end
	local function read_description()
		if token_kind ~= "text" then return "" end
		local description = token
		advance()
		return description
	end
	local function read_input_value_definitions(closing_token)
		--: is(closing_token, String)
		--: returns(List(Json))
		local items = {}
		--: is(items, List(Json))
		while not skip_token(closing_token) do
			local description = read_description()
			local name = read_name()
			expect_token(":")
			local fields = { name = name, description = description, type = read_type() }
			--: is(fields, Fields)
			if skip_token("=") then fields.defaultValue = read_value_text() end
			skip_directives()
			items[#items + 1] = create_object(fields)
		end
		return items
	end
	-- lists_by_type: The lists of each type definition. They are added to the definitions at the end.
	local type_names, definition_by_name, lists_by_type = {}, {}, {}
	--: is(type_names, List(String)); is(definition_by_name, Map(String, Fields)); is(lists_by_type, Map(String, Map(String, List(Json))))
	-- An extension adds to the lists of the type that it extends.
	local function append_items(name, key, items)
		--: is(name, String)
		--: is(key, String)
		--: is(items, List(Json))
		--: returns()
		local type_lists = lists_by_type[name]
		if not type_lists then
			lists_by_type[name] = { [key] = items }
			return
		end
		local earlier_items = type_lists[key]
		if not earlier_items then type_lists[key] = items return end
		for _, item in ipairs(items) do earlier_items[#earlier_items + 1] = item end
	end
	local root_type_names = { query = "Query", mutation = "Mutation", subscription = "Subscription" }
	--: is(root_type_names, Map(String, String))
	local KIND_BY_KEYWORD = { type = "OBJECT", interface = "INTERFACE", input = "INPUT_OBJECT", enum = "ENUM", union = "UNION", scalar = "SCALAR" }
	--: is(KIND_BY_KEYWORD, Map(String, String))
	local is_valid, error_message = pcall(function()
		advance()
		while token_kind ~= "end" do
			local description = read_description()
			skip_token("extend")
			local keyword = read_name()
			if keyword == "schema" then
				skip_directives()
				if skip_token("{") then
					while not skip_token("}") do
						local root = read_name()
						expect_token(":")
						root_type_names[root] = read_name()
					end
				end
			elseif keyword == "directive" then
				expect_token("@")
				read_name()
				if skip_token("(") then read_input_value_definitions(")") end
				skip_token("repeatable")
				expect_token("on")
				skip_token("|")
				read_name()
				while skip_token("|") do read_name() end
			else
				local type_kind = KIND_BY_KEYWORD[keyword] or error("unknown: " .. keyword, 0)
				local name = read_name()
				if not definition_by_name[name] then
					type_names[#type_names + 1] = name
					definition_by_name[name] = { kind = type_kind, name = name, description = description }
				end
				kind_by_name[name] = type_kind
				if skip_token("implements") then
					skip_token("&")
					read_name()
					while skip_token("&") or token_kind == "word" do read_name() end
				end
				skip_directives()
				if type_kind == "UNION" and skip_token("=") then
					local items = {}
					--: is(items, List(Json))
					skip_token("|")
					repeat items[#items + 1] = create_object({ name = read_name() }) until not skip_token("|")
					append_items(name, "possibleTypes", items)
				elseif type_kind ~= "SCALAR" and skip_token("{") then
					if type_kind == "INPUT_OBJECT" then append_items(name, "inputFields", read_input_value_definitions("}"))
					else
						local items = {}
						--: is(items, List(Json))
						while not skip_token("}") do
							local field_description = read_description()
							local field = { name = read_name(), description = field_description }
							--: is(field, Fields)
							if type_kind ~= "ENUM" then
								if skip_token("(") then field.args = create_list(read_input_value_definitions(")")) end
								expect_token(":")
								field.type = read_type()
							end
							field.isDeprecated = skip_directives()
							items[#items + 1] = create_object(field)
						end
						append_items(name, type_kind == "ENUM" and "enumValues" or "fields", items)
					end
				end
			end
		end
	end)
	if not is_valid then return nil, "line " .. line .. ": " .. error_message end
	for _, name in ipairs({ "String", "ID", "Boolean", "Float", "Int" }) do
		if not definition_by_name[name] then
			type_names[#type_names + 1] = name
			definition_by_name[name] = { kind = "SCALAR", name = name }
		end
	end
	for name, type_lists in pairs(lists_by_type) do
		local fields = definition_by_name[name]
		if fields then for key, items in pairs(type_lists) do fields[key] = create_list(items) end end
	end
	local items = {}
	--: is(items, List(Json))
	for _, name in ipairs(type_names) do items[#items + 1] = create_object(definition_by_name[name] or NO_FIELDS) end
	local schema_fields = { types = create_list(items) }
	--: is(schema_fields, Fields)
	for root, name in pairs(root_type_names) do
		if definition_by_name[name] then schema_fields[root .. "Type"] = create_object({ name = name }) end
	end
	return M.service_from_introspection(create_object({ __schema = create_object(schema_fields) }))
end

-- Returns the selection set that is used if the caller gives none, or "" for a type without fields.
-- type_by_selected_name: The types of the fields that other members of the union have already selected. Fields of the same name must have
-- the same type (section 5.3.2).
local function format_default_selection(graphql_service, name, depth, type_by_selected_name)
	--: is(graphql_service, GraphqlService)
	--: is(name, String)
	--: is(depth, Number)
	--: is(type_by_selected_name, Map(String, String))
	--: returns(String)
	local member_names, selectable = graphql_service.union_members[name], graphql_service.selectable_fields[name]
	if member_names then
		local parts = { "__typename" }
		--: is(parts, List(String))
		if depth > 0 then
			local types_by_member_field = {}
			--: is(types_by_member_field, Map(String, String))
			for _, member_name in ipairs(member_names) do parts[#parts + 1] = "... on " .. member_name .. format_default_selection(graphql_service, member_name, depth - 1, types_by_member_field) end
		end
		return " { " .. table.concat(parts, " ") .. " }"
	end
	if not selectable then return "" end
	local parts = {}
	--: is(parts, List(String))
	for _, field in ipairs(selectable) do
		local result_type_name, earlier_type = field[2]:gsub("[%[%]!]", ""), type_by_selected_name[field[1]]
		if earlier_type and earlier_type ~= field[2] then continue end
		type_by_selected_name[field[1]] = field[2]
		local has_fields = graphql_service.selectable_fields[result_type_name] or graphql_service.union_members[result_type_name]
		if not has_fields then parts[#parts + 1] = field[1]
		elseif depth > 0 then parts[#parts + 1] = field[1] .. format_default_selection(graphql_service, result_type_name, depth - 1, {}) end
	end
	if #parts == 0 then parts[1] = "__typename" end
	return " { " .. table.concat(parts, " ") .. " }"
end

-- Returns the document and its variables.
function M.create_request(graphql_service, name, arguments, selection_depth)
	--: is(graphql_service, GraphqlService)
	--: is(name, String)
	--: is(arguments, services.Arguments)
	--: is(selection_depth, Optional(Number))
	--: returns(String, Fields)
	local root_field = graphql_service.root_fields[name] or error("there is no " .. name, 0)
	local variables, variable_definitions, argument_uses = {}, {}, {}
	--: is(variables, Fields); is(variable_definitions, List(String)); is(argument_uses, List(String))
	for _, key in ipairs(schema.list_sorted_names(arguments)) do
		local argument_type = root_field.argument_types[key]
		if argument_type then
			variables[key] = arguments[key]
			variable_definitions[#variable_definitions + 1] = "$" .. key .. ": " .. argument_type
			argument_uses[#argument_uses + 1] = key .. ": $" .. key
		end
	end
	local requested_selection = text_of(arguments[SELECTION_ARGUMENT])
	local selection_text = requested_selection and " { " .. requested_selection .. " }" or format_default_selection(graphql_service, root_field.result_type_name, selection_depth or DEFAULT_SELECTION_DEPTH, {})
	return root_field.operation_type .. (#variable_definitions > 0 and " (" .. table.concat(variable_definitions, ", ") .. ")" or "") .. " { " .. root_field.root_field_name .. (#argument_uses > 0 and "(" .. table.concat(argument_uses, ", ") .. ")" or "") .. selection_text .. " }", variables
end

function M.connect(dependencies, connector, path, graphql_service, options)
	--: is(dependencies, routes.HttpServiceDependencies)
	--: is(connector, streams.Connector)
	--: is(path, String)
	--: is(graphql_service, GraphqlService)
	--: is(options, GraphqlOptions)
	--: returns(services.Connection)
	-- All operations use the same route, because the body says which one is called.
	local routes_by_type = {}
	--: is(routes_by_type, routes.Routes)
	local any_type = types.create_any_type("")
	local http_operations, inner_routes = {}, routes_by_type
	--: is(http_operations, List(services.Operation))
	for _, operation_type in ipairs({ "query", "subscription" }) do
		local media_type = operation_type == "query" and "application/json" or "text/event-stream"
		http_operations[#http_operations + 1] = { name = operation_type, documentation = "", argument_data_type = { discriminator = "record", fields = { { name = "body", data_type = any_type, is_required = true } } }, result_data_type = any_type, effect = "unknown", has_partial_results = operation_type ~= "query", is_deprecated = false }
		inner_routes[operation_type] = { method = "POST", path_template = path, parameter_locations = {}, request_body = { argument_name = "body", media_type = "application/json", data_type = any_type },
			response_descriptions = { { status = "200", media_type = media_type, data_type = any_type, header_locations = {} }, { status = "default", media_type = "application/json", data_type = any_type, header_locations = {} } }, security_requirements = {}, headers = {} }
	end
	local service_description = { name = "", description = "", operations = http_operations, named_types = {}, gaps = {} }
	--: is(service_description, services.Service)
	local request_connection = routes.connect(dependencies, connector, service_description, routes_by_type, { base_path = "", headers = options.headers })
	local subscription_connection = routes.connect(dependencies, connector, service_description, routes_by_type, { base_path = "", headers = options.headers, idle_timeout_ms = SUBSCRIPTION_IDLE_TIMEOUT_MS })

	local function call(name, arguments, handlers)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(handlers, services.CallHandlers)
		--: returns(results.Operation)
		local problems = services.check_arguments(graphql_service.service_description, name, arguments)
		local root_field, operation = graphql_service.root_fields[name], services.find_operation(graphql_service.service_description, name)
		if problems or not root_field or not operation then
			local has_ended = false
			local function finish(outcome)
				--: is(outcome, services.CallOutcome)
				--: returns()
				if not has_ended then has_ended = true handlers.on_ended(outcome) end
			end
			dependencies.schedule(function() finish({ discriminator = "wrong", problems = problems or {} }) end, dependencies.now_ms())
			return { cancel = function() finish({ discriminator = "stopped", was_sent = false }) end }
		end
		local text, variables = M.create_request(graphql_service, name, arguments, options.selection_depth)
		local body = { discriminator = "object", fields = { query = text, variables = { discriminator = "object", fields = variables } } }
		--: is(body, Json)
		-- Returns the result and the outcome of a response { data, errors }. Some fields can have failed although the others have data
		-- (section 7.1).
		local function outcome_from_response(value)
			--: is(value, Json)
			--: returns(Optional(Json), services.CallOutcome)
			local fields = fields_of(value) or NO_FIELDS
			local deviations = {}
			--: is(deviations, List(String))
			for _, error_value in ipairs(items_of(fields.errors) or {}) do
				local error_fields = fields_of(error_value) or NO_FIELDS
				local path_parts = {}
				--: is(path_parts, List(String))
				for _, part in ipairs(items_of(error_fields.path) or {}) do path_parts[#path_parts + 1] = type(part) == "table" and "?" or tostring(part) end
				deviations[#deviations + 1] = (#path_parts > 0 and table.concat(path_parts, ".") .. ": " or "") .. (text_of(error_fields.message) or "it failed")
			end
			local data = fields_of(fields.data)
			local result = data and data[root_field.root_field_name]
			local is_null = type(result) == "table" and result.discriminator == "null"
			if result == nil or #deviations > 0 and is_null then
				return nil, { discriminator = "refused", code = "errors", error_message = #deviations > 0 and table.concat(deviations, "; ") or "no data", value = value }
			end
			if #deviations == 0 then deviations = types.validate_value(result, operation.result_data_type, graphql_service.service_description.named_types) end
			return result, { discriminator = "answer", value = result, deviations = deviations }
		end
		local is_subscription, on_partial_result, collected_items = root_field.operation_type == "subscription", handlers.on_partial_result, {}
		--: is(collected_items, List(Json))
		return (is_subscription and subscription_connection or request_connection).call(is_subscription and "subscription" or "query", { body = body }, {
			on_progress = handlers.on_progress,
			on_partial_result = is_subscription and function(value)
				--: is(value, Json)
				local result = outcome_from_response(value)
				if result == nil then return end
				if on_partial_result then on_partial_result(result) else collected_items[#collected_items + 1] = result end
			end or nil,
			on_ended = function(outcome)
				if outcome.discriminator == "answer" then
					if is_subscription then return handlers.on_ended({ discriminator = "answer", value = { discriminator = "list", items = collected_items }, deviations = {} }) end
					local _, own_outcome = outcome_from_response(outcome.value)
					handlers.on_ended(own_outcome)
				elseif outcome.discriminator == "refused" and (fields_of(outcome.value) or NO_FIELDS).errors ~= nil then
					local _, own_outcome = outcome_from_response(outcome.value)
					handlers.on_ended(own_outcome)
				else handlers.on_ended(outcome) end
			end,
		})
	end
	return { service_description = graphql_service.service_description, call = call }
end

return M
