-- Reads Google's API discovery documents (https://developers.google.com/discovery/v1/reference/apis) into a service (net.service) and its
-- routes. They consist of JSON Schema draft 3 and the locations of the arguments. https://www.googleapis.com/discovery/v1/apis lists the
-- documents.
--
-- Media uploads have separate URLs that aren't read. Only the metadata of an upload can be sent.
local json = require("web.json")
local openapi = require("net.openapi")
local routes = require("net.routes")
local schema = require("net.json_schema")
local services = require("net.service")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: DiscoveryService = { service_description = services.Service, routes = routes.Routes, base_url = String, security_schemes = Map(String, openapi.SecurityScheme) }

local fields_of, items_of, text_of, sorted = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.list_sorted_names
local NO_FIELDS = {}
--: is(NO_FIELDS, Fields)
local EFFECT_BY_METHOD = { GET = "read_only", HEAD = "read_only", PUT = "idempotent", DELETE = "idempotent", POST = "non_idempotent", PATCH = "non_idempotent" }
--: is(EFFECT_BY_METHOD, Map(String, OneOf("read_only", "idempotent", "non_idempotent", "unknown")))

local function create_list_type(element_type)
	--: is(element_type, types.DataType)
	--: returns(types.DataType)
	return { discriminator = "list", element_type = element_type }
end

-- Rewrites a schema in place to the syntax of newer drafts: "$ref" has the id of a schema instead of a pointer, and the type "any" means no
-- restriction.
local function update_schema_syntax(value)
	--: is(value, Json)
	--: returns()
	local items, fields = items_of(value), fields_of(value)
	for _, item in ipairs(items or {}) do update_schema_syntax(item) end
	if not fields then return end
	local reference = text_of(fields["$ref"])
	if reference and reference:sub(1, 1) ~= "#" then fields["$ref"] = "#/schemas/" .. reference end
	if fields.type == "any" then fields.type = nil end
	if fields.required == true or fields.required == false then fields.required = nil end
	for _, name in ipairs(sorted(fields)) do
		local field_value = fields[name]
		if field_value ~= nil then update_schema_syntax(field_value) end
	end
end

-- Returns nil and an error message if the document can't be read. Changes the document: It rewrites the references to the syntax of newer
-- drafts. security_schemes is for openapi.create_request_signer(); its only scheme, "oauth2", takes an access token.
function M.service_from_document(document)
	--: is(document, Json)
	--: returns(Optional(DiscoveryService), Optional(String))
	local document_fields = fields_of(document)
	if not document_fields or not text_of(document_fields.discoveryVersion) then return nil, "no discovery document" end
	update_schema_syntax(document_fields.schemas or false)
	local gaps, operations, routes_by_operation = {}, {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation)); is(routes_by_operation, routes.Routes)
	local reader = schema.create_type_reader(document, gaps)

	local function add_operation(operation_name, method_fields)
		--: is(operation_name, String)
		--: is(method_fields, Fields)
		--: returns()
		local fields, parameter_locations = {}, {}
		--: is(fields, List(types.Field)); is(parameter_locations, List(routes.ParameterLocation))
		for _, parameters in ipairs({ fields_of(method_fields.parameters) or NO_FIELDS, fields_of(document_fields.parameters) or NO_FIELDS }) do
			for _, name in ipairs(sorted(parameters)) do
				local parameter = fields_of(parameters[name]) or NO_FIELDS
				local element_type = reader.read_type(parameters[name] or false, operation_name .. " " .. name)
				local data_type = parameter.repeated == true and create_list_type(element_type) or element_type
				fields[#fields + 1] = { name = name, data_type = data_type, is_required = parameter.required == true, description = text_of(parameter.description), default_value = parameter.default }
				local is_path = parameter.location == "path"
				parameter_locations[#parameter_locations + 1] = { argument_name = name, parameter_name = name, discriminator = is_path and "path" or "query", style = is_path and "simple" or "form", is_exploded = not is_path }
			end
		end
		local method = text_of(method_fields.httpMethod) or "GET"
		local path = (text_of(method_fields.path) or ""):gsub("{%+([^}]*)}", "{%1+}")
		local route = { method = method, path_template = path, parameter_locations = parameter_locations, response_descriptions = {}, security_requirements = {}, headers = {} }
		--: is(route, routes.Route)
		if method_fields.request ~= nil then
			local body_type = reader.read_type(method_fields.request or false, operation_name .. " request")
			fields[#fields + 1] = { name = "body", data_type = body_type, is_required = true }
			route.request_body = { argument_name = "body", media_type = "application/json", data_type = body_type }
		end
		local result_type = { discriminator = "null" }
		--: is(result_type, types.DataType)
		if method_fields.response ~= nil then result_type = reader.read_type(method_fields.response or false, operation_name .. " response") end
		-- With the parameter alt=media, the response is the content of the file.
		route.response_descriptions = { { status = "2XX", media_type = "application/json", data_type = result_type, header_locations = {} } }
		if method_fields.supportsMediaDownload == true then
			route.response_descriptions[2] = { status = "2XX", media_type = "*/*", data_type = { discriminator = "bytes" }, header_locations = {} }
			result_type = { discriminator = "any_of", member_types = { result_type, { discriminator = "bytes" } } }
		end
		if items_of(method_fields.scopes) then route.security_requirements = { { "oauth2" } } end
		if method_fields.supportsMediaUpload == true then gaps[#gaps + 1] = { schema_path = operation_name, problem = "a file can be uploaded with it, which isn't read" } end
		local method_parameters = fields_of(method_fields.parameters) or NO_FIELDS
		if method_parameters.pageToken ~= nil then route.pagination = { request_argument_name = "pageToken", response_field_path = "nextPageToken" } end
		routes_by_operation[operation_name] = route
		operations[#operations + 1] = { name = operation_name, documentation = text_of(method_fields.description) or "", argument_data_type = { discriminator = "record", fields = fields, additional_fields_type = nil }, result_data_type = result_type, effect = EFFECT_BY_METHOD[method] or "unknown",
			has_partial_results = method_fields.supportsMediaDownload == true, is_deprecated = method_fields.deprecated == true }
	end
	local function collect_operations(resource)
		--: is(resource, Fields)
		--: returns()
		local methods, resources = fields_of(resource.methods) or NO_FIELDS, fields_of(resource.resources) or NO_FIELDS
		for _, name in ipairs(sorted(methods)) do
			local method = fields_of(methods[name]) or NO_FIELDS
			add_operation(text_of(method.id) or name, method)
		end
		for _, name in ipairs(sorted(resources)) do collect_operations(fields_of(resources[name]) or NO_FIELDS) end
	end
	collect_operations(document_fields)
	reader.read_referenced_types()
	return { service_description = { name = text_of(document_fields.title) or text_of(document_fields.name) or "", description = text_of(document_fields.description) or "", operations = operations, named_types = reader.referenced_types, gaps = gaps }, routes = routes_by_operation,
		base_url = (text_of(document_fields.rootUrl) or "") .. (text_of(document_fields.servicePath) or ""), security_schemes = { oauth2 = { name = "oauth2", discriminator = "bearer", parameter_name = "", scheme_description = "an access token" } } }
end

return M
