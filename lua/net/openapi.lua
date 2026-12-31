-- Reads descriptions in OpenAPI 2.0 (Swagger), 3.0, 3.1 and 3.2 into a service (net.service) and its routes (net.routes), and authenticates
-- requests as the description demands.
local hash = require("web.hash")
local http = require("net.http")
local json = require("web.json")
local routes = require("net.routes")
local schema = require("net.json_schema")
local services = require("net.service")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Place = routes.ParameterLocation
--: ServerUrl = { url = String, server_description = String }
--: SecurityScheme = { name = String, discriminator = String, parameter_name = String, scheme_description = String }
--: OpenApiService = { service_description = services.Service, routes = routes.Routes, server_urls = List(ServerUrl), security_schemes = Map(String, SecurityScheme) }

local fields_of, items_of, text_of, sorted = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.list_sorted_names
local NO_FIELDS = {}
--: is(NO_FIELDS, Fields)

-- RFC 9110, section 9.2, and RFC 5789 for PATCH. OpenAPI 3.2 has the method QUERY.
local EFFECT_BY_METHOD = { get = "read_only", head = "read_only", options = "read_only", trace = "read_only", query = "read_only", put = "idempotent", delete = "idempotent", post = "non_idempotent", patch = "non_idempotent" }
--: is(EFFECT_BY_METHOD, Map(String, OneOf("read_only", "idempotent", "non_idempotent", "unknown")))
local DEFAULT_STYLES = { path = "simple", header = "simple", query = "form", cookie = "form" }
--: is(DEFAULT_STYLES, Map(String, String))
-- The values of collectionFormat in OpenAPI 2.0.
local STYLE_BY_COLLECTION_FORMAT = { csv = "simple", ssv = "spaceDelimited", tsv = "tabDelimited", pipes = "pipeDelimited", multi = "form" }
--: is(STYLE_BY_COLLECTION_FORMAT, Map(String, String))

local PARAMETER_KINDS = { path = "path", query = "query", header = "header", cookie = "cookie" }
--: is(PARAMETER_KINDS, Map(String, OneOf("path", "query", "header", "cookie")))

-- The preferred media types of a body, best first: those that lose the least and are the easiest to write.
local PREFERRED_MEDIA_TYPE_PATTERNS = { "^application/json", "[+/]json", "^application/x%-www%-form%-urlencoded", "^multipart/form%-data", "[+/]xml", "" }
local function find_preferred_media_type(content)
	--: is(content, Fields)
	--: returns(Optional(String))
	for _, pattern in ipairs(PREFERRED_MEDIA_TYPE_PATTERNS) do
		for _, media_type in ipairs(sorted(content)) do
			if media_type:find(pattern) then return media_type end
		end
	end
	return nil
end

function M.service_from_document(document)
	--: is(document, Json)
	--: returns(Optional(OpenApiService), Optional(String))
	local document_fields = fields_of(document)
	if not document_fields then return nil, "not a record" end
	local is_version_2 = text_of(document_fields.swagger) ~= nil or type(document_fields.swagger) == "number"
	if not is_version_2 and type(document_fields.openapi) ~= "string" and type(document_fields.openapi) ~= "number" then return nil, "it doesn't say that it's OpenAPI" end
	local gaps, operations, routes_by_operation, used_operation_names = {}, {}, {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation)); is(routes_by_operation, routes.Routes); is(used_operation_names, Set(String))
	local reader = schema.create_type_reader(document, gaps)
	local function add_gap(schema_path, problem)
		--: is(schema_path, String)
		--: is(problem, String)
		--: returns()
		gaps[#gaps + 1] = { schema_path = schema_path, problem = problem }
	end
	local components = fields_of(document_fields.components) or NO_FIELDS

	local function resolve_fields(value, schema_path)
		--: is(value, Optional(Json))
		--: is(schema_path, String)
		--: returns(Optional(Fields))
		if value == nil then return nil end
		local fields = fields_of(reader.resolve_reference(value))
		if not fields then add_gap(schema_path, "a reference that leads nowhere") end
		return fields
	end

	-- Returns the names of the security schemes that an operation accepts: a list of alternatives, each of which needs all of its schemes.
	local function read_security_requirements(value)
		--: is(value, Optional(Json))
		--: returns(List(List(String)))
		local result = {}
		--: is(result, List(List(String)))
		for _, requirement in ipairs(items_of(value) or {}) do result[#result + 1] = sorted(fields_of(requirement) or NO_FIELDS) end
		return result
	end

	-- The type of a body with this media type.
	local function read_media_type_schema(media_type, media_schema, schema_path)
		--: is(media_type, String)
		--: is(media_schema, Optional(Json))
		--: is(schema_path, String)
		--: returns(types.DataType)
		local schema_fields = fields_of(media_schema)
		-- OpenAPI 3.1, "Considerations for File Uploads" and "Media Type Object": A missing or empty schema stands for arbitrary bytes.
		if media_type == "application/octet-stream" and (media_schema == nil or schema_fields and next(schema_fields) == nil) then return { discriminator = "bytes" } end
		if media_schema == nil then return types.create_any_type("no schema") end
		return reader.read_type(media_schema, schema_path)
	end

	-- Returns the type of something that has a "content" or a "schema", or that is a schema itself, as in OpenAPI 2.0. Also returns the
	-- media type if it determines how the value is written.
	local function read_parameter_type(value, schema_path)
		--: is(value, Fields)
		--: is(schema_path, String)
		--: returns(types.DataType, Optional(String))
		local content = fields_of(value.content)
		if content then
			local media_type = find_preferred_media_type(content)
			local media_type_object = media_type and fields_of(content[media_type])
			if not media_type then return types.create_any_type("no schema"), media_type end
			return read_media_type_schema(media_type, media_type_object and media_type_object.schema, schema_path), media_type
		end
		if value.schema ~= nil then return reader.read_type(value.schema or false, schema_path), nil end
		if value.type ~= nil or value.enum ~= nil or value["$ref"] ~= nil then
			local schema_fields = {}
			--: is(schema_fields, Fields)
			-- At a parameter, "required" is a boolean and doesn't belong to the schema.
			for key, keyword_value in pairs(value) do if key ~= "required" then schema_fields[key] = keyword_value end end
			return reader.read_type({ discriminator = "object", fields = schema_fields }, schema_path), nil
		end
		add_gap(schema_path, "a parameter without a type")
		return types.create_any_type("no type is given"), nil
	end

	local paths = fields_of(document_fields.paths) or NO_FIELDS
	for _, path in ipairs(sorted(paths)) do
		if path:sub(1, 2) == "x-" then continue end
		local path_item = resolve_fields(paths[path], path) or NO_FIELDS
		local operation_by_method = {}
		--: is(operation_by_method, Map(String, Fields))
		for method in pairs(EFFECT_BY_METHOD) do operation_by_method[method] = fields_of(path_item[method]) end
		local methods = {}
		--: is(methods, List(String))
		for method in pairs(operation_by_method) do methods[#methods + 1] = method end
		table.sort(methods)
		for _, method in ipairs(methods) do
			local operation = operation_by_method[method] or NO_FIELDS
			local operation_name = text_of(operation.operationId) or method:upper() .. " " .. path
			if used_operation_names[operation_name] then
				add_gap(path, "two operations are called " .. operation_name)
				operation_name = method:upper() .. " " .. path
			end
			used_operation_names[operation_name] = true
			local schema_path = operation_name
			-- The parameters of the path apply unless the operation has the same parameter.
			local parameter_keys, parameter_by_key = {}, {}
			--: is(parameter_keys, List(String)); is(parameter_by_key, Map(String, Fields))
			for _, parameter_list in ipairs({ path_item.parameters or false, operation.parameters or false }) do
				for _, parameter_or_reference in ipairs(items_of(parameter_list) or {}) do
					local parameter = resolve_fields(parameter_or_reference, schema_path)
					if parameter then
						local key = (text_of(parameter["in"]) or "?") .. " " .. (text_of(parameter.name) or "?")
						if not parameter_by_key[key] then parameter_keys[#parameter_keys + 1] = key end
						parameter_by_key[key] = parameter
					end
				end
			end
			local argument_fields, parameter_locations, request_body, form_fields = {}, {}, nil, {}
			--: is(argument_fields, List(types.Field)); is(parameter_locations, List(Place)); is(request_body, Optional(routes.RequestBody)); is(form_fields, List(types.Field))
			local used_argument_names = {}
			--: is(used_argument_names, Set(String))
			local function create_unique_argument_name(argument_name, parameter_kind)
				--: is(argument_name, String)
				--: is(parameter_kind, String)
				--: returns(String)
				if used_argument_names[argument_name] then argument_name = argument_name .. " (" .. parameter_kind .. ")" end
				used_argument_names[argument_name] = true
				return argument_name
			end
			local consumed_media_types = items_of(operation.consumes) or items_of(document_fields.consumes) or {}
			for _, key in ipairs(parameter_keys) do
				local parameter = parameter_by_key[key] or NO_FIELDS
				local parameter_name, parameter_kind = text_of(parameter.name) or "?", text_of(parameter["in"]) or "?"
				local data_type, media_type = read_parameter_type(parameter, schema_path .. " " .. parameter_name)
				local field = { name = parameter_name, data_type = data_type, is_required = parameter.required == true or parameter_kind == "path", description = text_of(parameter.description), default_value = parameter.default }
				--: is(field, types.Field)
				local parameter_schema = fields_of(parameter.schema)
				if parameter_schema and field.default_value == nil then field.default_value = parameter_schema.default end
				local location_kind = PARAMETER_KINDS[parameter_kind]
				if parameter_kind == "body" then
					field.name = create_unique_argument_name("body", "body")
					argument_fields[#argument_fields + 1] = field
					request_body = { argument_name = field.name, media_type = find_preferred_media_type(NO_FIELDS) or text_of(consumed_media_types[1]) or "application/json", data_type = data_type }
					for _, content_type in ipairs(consumed_media_types) do
						if type(content_type) == "string" and content_type:find("json") then request_body.media_type = content_type break end
					end
				elseif parameter_kind == "formData" then form_fields[#form_fields + 1] = field
				elseif location_kind then
					-- These headers describe the body, which the description does elsewhere (section 4.8.12.1).
					local lowercase_name = parameter_name:lower()
					-- An Authorization parameter only counts if the operation has no security requirements. Otherwise the security schemes
					-- set the header.
					local needs_credentials = #read_security_requirements(operation.security or document_fields.security) > 0
					local is_set_by_body = lowercase_name == "content-type" and operation.requestBody ~= nil
					if location_kind == "header" and (lowercase_name == "accept" or is_set_by_body or needs_credentials and lowercase_name == "authorization") then continue end
					field.name = create_unique_argument_name(parameter_name, parameter_kind)
					argument_fields[#argument_fields + 1] = field
					local style = text_of(parameter.style) or STYLE_BY_COLLECTION_FORMAT[text_of(parameter.collectionFormat) or ""] or is_version_2 and "simple" or DEFAULT_STYLES[location_kind] or "form"
					local is_exploded = style == "form" and not is_version_2
					if type(parameter.explode) == "boolean" then is_exploded = parameter.explode == true end
					if parameter.collectionFormat == "multi" then is_exploded = true end
					parameter_locations[#parameter_locations + 1] = { argument_name = field.name, parameter_name = parameter_name, discriminator = location_kind, style = style, is_exploded = is_exploded, media_type = media_type }
				else add_gap(schema_path, "a parameter in " .. parameter_kind) end
			end
			-- Parameters that appear in the path without being described.
			for parameter_name in path:gmatch("{([^{}]+)}") do
				--: is(parameter_name, String)
				local is_described = false
				for _, location in ipairs(parameter_locations) do if location.discriminator == "path" and location.parameter_name == parameter_name then is_described = true end end
				if not is_described then
					add_gap(schema_path, "nothing describes {" .. parameter_name .. "} of the path")
					local field = { name = create_unique_argument_name(parameter_name, "path"), data_type = types.create_text_type(), is_required = true }
					--: is(field, types.Field)
					argument_fields[#argument_fields + 1] = field
					parameter_locations[#parameter_locations + 1] = { argument_name = field.name, parameter_name = parameter_name, discriminator = "path", style = "simple", is_exploded = false }
				end
			end
			if #form_fields > 0 then
				local form_type = { discriminator = "record", fields = form_fields, additional_fields_type = nil }
				--: is(form_type, types.DataType)
				local media_type = "application/x-www-form-urlencoded"
				for _, field in ipairs(form_fields) do
					local is_file = field.data_type.discriminator == "bytes"
					if is_file then media_type = "multipart/form-data" end
				end
				for _, consumed_media_type in ipairs(consumed_media_types) do if type(consumed_media_type) == "string" and consumed_media_type:find("^multipart/") then media_type = consumed_media_type end end
				local field = { name = create_unique_argument_name("body", "body"), data_type = form_type, is_required = false }
				--: is(field, types.Field)
				for _, form_field in ipairs(form_fields) do if form_field.is_required then field.is_required = true end end
				argument_fields[#argument_fields + 1] = field
				request_body = { argument_name = field.name, media_type = media_type, data_type = form_type }
			end
			local request = operation.requestBody ~= nil and resolve_fields(operation.requestBody, schema_path .. " body") or nil
			if request then
				local data_type, media_type = read_parameter_type(request, schema_path .. " body")
				local field = { name = create_unique_argument_name("body", "body"), data_type = data_type, is_required = request.required == true, description = text_of(request.description) }
				--: is(field, types.Field)
				argument_fields[#argument_fields + 1] = field
				request_body = { argument_name = field.name, media_type = media_type or "application/json", data_type = data_type }
			end

			local response_descriptions, result_type, has_partial_results = {}, nil, false
			--: is(response_descriptions, List(routes.ResponseDescription)); is(result_type, Optional(types.DataType))
			local responses = fields_of(operation.responses) or NO_FIELDS
			local produced_media_types = items_of(operation.produces) or items_of(document_fields.produces) or {}
			for _, status in ipairs(sorted(responses)) do
				if status:sub(1, 2) == "x-" then continue end
				local response = resolve_fields(responses[status], schema_path .. " " .. status) or NO_FIELDS
				local content = fields_of(response.content)
				local is_success = status:sub(1, 1) == "2"
				local function add_response_description(media_type, data_type)
					--: is(media_type, String)
					--: is(data_type, types.DataType)
					--: returns()
					response_descriptions[#response_descriptions + 1] = { status = status, media_type = media_type, data_type = data_type, header_locations = {} }
					if is_success and (not result_type or result_type.discriminator == "null") then result_type = data_type end
					local is_binary = data_type.discriminator == "bytes"
					if is_success and (routes.is_streaming_media_type(media_type) or is_binary) then has_partial_results = true end
				end
				if content then
					for _, media_type in ipairs(sorted(content)) do
						local media_type_object = fields_of(content[media_type]) or NO_FIELDS
						-- A JSON response can nevertheless be a file.
						add_response_description(media_type, read_media_type_schema(media_type, media_type_object.schema or media_type_object.itemSchema, schema_path .. " " .. status))
					end
				elseif response.schema ~= nil then
					local data_type = reader.read_type(response.schema or false, schema_path .. " " .. status)
					if #produced_media_types == 0 then add_response_description("application/json", data_type) end
					for _, media_type in ipairs(produced_media_types) do if type(media_type) == "string" then add_response_description(media_type, data_type) end end
				else add_response_description("", { discriminator = "null" }) end
			end
			if not result_type then
				for _, response_description in ipairs(response_descriptions) do if response_description.status == "default" then result_type = response_description.data_type end end
			end
			if not result_type then add_gap(schema_path, "it doesn't say what the answer is") end
			local summary_and_description = { text_of(operation.summary), text_of(operation.description) }
			local documentation = summary_and_description[1] and summary_and_description[2] and summary_and_description[1] ~= summary_and_description[2] and summary_and_description[1] .. "\n\n" .. summary_and_description[2] or summary_and_description[1] or summary_and_description[2] or ""
			operations[#operations + 1] = { name = operation_name, documentation = documentation, argument_data_type = { discriminator = "record", fields = argument_fields, additional_fields_type = nil }, result_data_type = result_type or types.create_any_type("no answer is described"),
				effect = EFFECT_BY_METHOD[method] or "unknown", has_partial_results = has_partial_results, is_deprecated = operation.deprecated == true }
			routes_by_operation[operation_name] = { method = method:upper(), path_template = path, parameter_locations = parameter_locations, request_body = request_body, response_descriptions = response_descriptions, security_requirements = read_security_requirements(operation.security or document_fields.security), headers = {} }
		end
	end
	reader.read_referenced_types()
	for _, route in pairs(routes_by_operation) do
		local request_body = route.request_body
		-- "*/*" leaves the format open. Bytes and texts are sent as they are, and anything else as JSON.
		if request_body and request_body.media_type:find("*", 1, true) then
			local discriminator = types.flatten_type(request_body.data_type, reader.referenced_types).discriminator
			request_body.media_type = (discriminator == "bytes" or discriminator == "text") and "application/octet-stream" or "application/json"
		end
	end

	local server_urls = {}
	--: is(server_urls, List(ServerUrl))
	if is_version_2 then
		local host = text_of(document_fields.host)
		local schemes = items_of(document_fields.schemes) or { "https" }
		for _, scheme in ipairs(schemes) do
			if type(scheme) == "string" then server_urls[#server_urls + 1] = { url = (host and scheme .. "://" .. host or "") .. (text_of(document_fields.basePath) or ""), server_description = "" } end
		end
	end
	for _, server_or_reference in ipairs(items_of(document_fields.servers) or {}) do
		local server = fields_of(server_or_reference) or NO_FIELDS
		local variables = fields_of(server.variables) or NO_FIELDS
		local url = (text_of(server.url) or "/"):gsub("{([^}]*)}", function(variable_name)
			--: is(variable_name, String)
			return text_of((fields_of(variables[variable_name]) or NO_FIELDS).default) or "{" .. variable_name .. "}"
		end)
		server_urls[#server_urls + 1] = { url = url, server_description = text_of(server.description) or "" }
	end

	local security_schemes = {}
	--: is(security_schemes, Map(String, SecurityScheme))
	local scheme_definitions = fields_of(is_version_2 and document_fields.securityDefinitions or components.securitySchemes) or NO_FIELDS
	for _, name in ipairs(sorted(scheme_definitions)) do
		local scheme_fields = resolve_fields(scheme_definitions[name], name) or NO_FIELDS
		local scheme_type, http_scheme = text_of(scheme_fields.type) or "?", (text_of(scheme_fields.scheme) or ""):lower()
		local discriminator = scheme_type
		if scheme_type == "apiKey" then discriminator = text_of(scheme_fields["in"]) or "?"
		elseif scheme_type == "basic" or scheme_type == "http" and http_scheme == "basic" then discriminator = "basic"
		elseif scheme_type == "http" and http_scheme == "bearer" or scheme_type == "oauth2" or scheme_type == "openIdConnect" then discriminator = "bearer" end
		if discriminator == scheme_type then add_gap(name, "a way to prove who is asking that isn't known here: " .. scheme_type .. " " .. http_scheme) end
		security_schemes[name] = { name = name, discriminator = discriminator, parameter_name = text_of(scheme_fields.name) or "", scheme_description = text_of(scheme_fields.description) or scheme_type }
	end
	local info = fields_of(document_fields.info) or NO_FIELDS
	return { service_description = { name = text_of(info.title) or "", description = text_of(info.description) or "", operations = operations, named_types = reader.referenced_types, gaps = gaps },
		routes = routes_by_operation, server_urls = server_urls, security_schemes = security_schemes }
end

function M.create_request_signer(security_schemes, secrets_by_scheme)
	--: is(security_schemes, Map(String, SecurityScheme))
	--: is(secrets_by_scheme, Map(String, String))
	--: returns(routes.SignRequest)
	return function(request, security_requirements)
		--: is(request, http.ClientRequest)
		--: is(security_requirements, List(List(String)))
		if #security_requirements == 0 then return request end
		local missing_name = ""
		for _, scheme_names in ipairs(security_requirements) do
			local first_missing_name = nil
			--: is(first_missing_name, Optional(String))
			for _, name in ipairs(scheme_names) do if not secrets_by_scheme[name] then first_missing_name = name end end
			if not first_missing_name then
				for _, name in ipairs(scheme_names) do
					local security_scheme, secret = security_schemes[name], secrets_by_scheme[name] or ""
					if not security_scheme then return nil, "nothing describes the key " .. name end
					local header = nil
					--: is(header, Optional(http.HeaderField))
					if security_scheme.discriminator == "header" then header = { security_scheme.parameter_name, secret }
					elseif security_scheme.discriminator == "cookie" then header = { "Cookie", security_scheme.parameter_name .. "=" .. secret }
					elseif security_scheme.discriminator == "query" then
						request.target = request.target .. (request.target:find("?", 1, true) and "&" or "?") .. http.percent_encode(security_scheme.parameter_name) .. "=" .. http.percent_encode(secret)
					elseif security_scheme.discriminator == "basic" then header = { "Authorization", "Basic " .. hash.base64_from_bytes(secret) }
					elseif security_scheme.discriminator == "bearer" then header = { "Authorization", "Bearer " .. secret }
					else return nil, "it isn't known here how to use the key " .. name end
					if header then request.headers[#request.headers + 1] = header end
				end
				return request
			end
			missing_name = first_missing_name
		end
		return nil, "the key " .. missing_name .. " is missing"
	end
end

return M
