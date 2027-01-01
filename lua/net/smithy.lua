-- Reads services described in Smithy 2.0 (JSON AST) into a service (net.service) and its routes. AWS publishes the models of its services
-- at https://github.com/aws/api-models-aws. Stores that are compatible with S3 accept the requests of its model, too.
--
-- Supported protocols: restJson1, restXml, awsJson1_0, awsJson1_1, awsQuery and ec2Query. A blob is transferred as bytes if it is the whole
-- body, otherwise as Base64. A timestamp has the format that the protocol prescribes: seconds since 1970 in JSON, otherwise a text. Not
-- supported: rpcv2Cbor, event streams and endpoint rules, so the caller has to know the host.
local http = require("net.http")
local json = require("web.json")
local routes = require("net.routes")
local schema = require("net.json_schema")
local services = require("net.service")
local types = require("net.service_types")
local xml = require("net.xml")
local xml_values = require("net.xml_values")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.DataType
--: SmithyService = { service_description = services.Service, routes = routes.Routes, signing_service = Optional(String), outcome_from_error_response = Function({ http.ResponseHead, String }, { Optional(services.CallOutcome) }) }

local fields_of, items_of, text_of, sorted = schema.fields_from_json, schema.items_from_json, schema.text_from_json, schema.list_sorted_names
local NO_FIELDS = {}
--: is(NO_FIELDS, Fields)

-- The first one that the service supports is used.
local PROTOCOLS_BY_PREFERENCE = { "aws.protocols#restJson1", "aws.protocols#restXml", "aws.protocols#awsJson1_1", "aws.protocols#awsJson1_0", "aws.protocols#awsQuery", "aws.protocols#ec2Query" }

local PRELUDE_SHAPE_TYPES = { ["smithy.api#String"] = "string", ["smithy.api#Blob"] = "blob", ["smithy.api#Boolean"] = "boolean", ["smithy.api#PrimitiveBoolean"] = "boolean",
	["smithy.api#Integer"] = "integer", ["smithy.api#PrimitiveInteger"] = "integer", ["smithy.api#Long"] = "long", ["smithy.api#PrimitiveLong"] = "long",
	["smithy.api#Short"] = "integer", ["smithy.api#Byte"] = "integer", ["smithy.api#Float"] = "float", ["smithy.api#PrimitiveFloat"] = "float", ["smithy.api#Double"] = "double",
	["smithy.api#PrimitiveDouble"] = "double", ["smithy.api#Timestamp"] = "timestamp", ["smithy.api#Document"] = "document", ["smithy.api#Unit"] = "structure",
	["smithy.api#BigInteger"] = "bigInteger", ["smithy.api#BigDecimal"] = "bigDecimal" }
--: is(PRELUDE_SHAPE_TYPES, Map(String, String))

local BYTES_TYPE = { discriminator = "bytes" }
--: is(BYTES_TYPE, Type)
local function create_timestamp_type(format)
	--: is(format, String)
	--: returns(Type)
	return { discriminator = "text", format = format }
end
local function create_map_type(value_type)
	--: is(value_type, Type)
	--: returns(Type)
	return { discriminator = "record", fields = {}, additional_fields_type = value_type }
end

local function plain_text_from_html(html)
	--: is(html, Optional(String))
	--: returns(String)
	return ((html or ""):gsub("<[^>]*>", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Returns nil and an error message if the model can't be read. signing_service: The name of the service for net.sigv4, or nil if the
-- service doesn't use it. outcome_from_error_response: For the options of routes.connect().
function M.service_from_model(document)
	--: is(document, Json)
	--: returns(Optional(SmithyService), Optional(String))
	local shapes = fields_of((fields_of(document) or NO_FIELDS).shapes)
	if not shapes then return nil, "no shapes" end
	local service_id, service_shape = "", NO_FIELDS
	for id, shape in pairs(shapes) do
		local shape_fields = fields_of(shape) or NO_FIELDS
		if shape_fields.type == "service" then service_id, service_shape = id, shape_fields end
	end
	if service_shape == NO_FIELDS then return nil, "no service" end
	local function get_traits(value)
		--: is(value, Fields)
		--: returns(Fields)
		return fields_of(value.traits) or NO_FIELDS
	end
	local function get_target(value)
		--: is(value, Optional(Json))
		--: returns(String)
		return text_of((fields_of(value) or NO_FIELDS).target) or ""
	end
	local function get_shape_name(shape_id)
		--: is(shape_id, String)
		--: returns(String)
		return shape_id:match("#(.*)$") or shape_id
	end
	local service_traits = get_traits(service_shape)
	local known_protocol = nil
	--: is(known_protocol, Optional(String))
	for _, protocol_id in ipairs(PROTOCOLS_BY_PREFERENCE) do if not known_protocol and service_traits[protocol_id] ~= nil then known_protocol = protocol_id:match("#(.*)$") end end
	if not known_protocol then return nil, "none of its protocols is known" end
	local protocol = known_protocol
	local is_rest, is_xml, is_query = protocol:find("^rest") ~= nil, protocol == "restXml", protocol:find("Query") ~= nil
	local writes_xml = is_xml or is_query
	local gaps, names = {}, {}
	--: is(gaps, List(schema.Gap)); is(names, types.NamedTypes)

	local pending_shape_ids, has_named_type = {}, {}
	--: is(pending_shape_ids, List(String)); is(has_named_type, Set(String))
	local function type_from_shape(shape_id, member)
		--: is(shape_id, String)
		--: is(member, Fields)
		--: returns(Type)
		local shape = fields_of(shapes[shape_id]) or NO_FIELDS
		local shape_type = text_of(shape.type) or PRELUDE_SHAPE_TYPES[shape_id] or "?"
		if shape_type == "structure" or shape_type == "union" or shape_type == "list" or shape_type == "set" or shape_type == "map" or shape_type == "enum" then
			local name = get_shape_name(shape_id)
			if not has_named_type[name] then
				has_named_type[name] = true
				pending_shape_ids[#pending_shape_ids + 1] = shape_id
			end
			return { discriminator = "named", name = name }
		end
		local length_trait = fields_of(get_traits(member)["smithy.api#length"] or get_traits(shape)["smithy.api#length"]) or NO_FIELDS
		local range_trait = fields_of(get_traits(member)["smithy.api#range"] or get_traits(shape)["smithy.api#range"]) or NO_FIELDS
		if shape_type == "string" then
			local choices = nil
			--: is(choices, Optional(List(String)))
			local enum_values = items_of(get_traits(shape)["smithy.api#enum"])
			if enum_values then
				local choice_texts = {}
				--: is(choice_texts, List(String))
				for _, enum_value in ipairs(enum_values) do choice_texts[#choice_texts + 1] = text_of((fields_of(enum_value) or NO_FIELDS).value) end
				choices = choice_texts
			end
			return { discriminator = "text", choices = choices, pattern = text_of(get_traits(shape)["smithy.api#pattern"]), min_length = schema.number_from_json(length_trait.min), max_length = schema.number_from_json(length_trait.max) }
		elseif shape_type == "blob" then return { discriminator = "text", format = "base64" }
		elseif shape_type == "boolean" then return { discriminator = "boolean" }
		elseif shape_type == "integer" or shape_type == "long" or shape_type == "short" or shape_type == "byte" or shape_type == "bigInteger" or shape_type == "intEnum" then
			return { discriminator = "number", is_integer = true, format = shape_type == "long" and "int64" or nil, min_value = schema.number_from_json(range_trait.min), max_value = schema.number_from_json(range_trait.max) }
		elseif shape_type == "float" or shape_type == "double" or shape_type == "bigDecimal" then return { discriminator = "number", is_integer = false, min_value = schema.number_from_json(range_trait.min), max_value = schema.number_from_json(range_trait.max) }
		elseif shape_type == "timestamp" then
			local format = text_of(get_traits(member)["smithy.api#timestampFormat"] or get_traits(shape)["smithy.api#timestampFormat"])
			if format == "epoch-seconds" or not format and not writes_xml then return { discriminator = "number", is_integer = false, format = "epoch-seconds" } end
			return { discriminator = "text", format = format or "date-time" }
		elseif shape_type == "document" then return types.create_any_type("a document") end
		gaps[#gaps + 1] = { schema_path = get_shape_name(shape_id), problem = "an unknown kind: " .. shape_type }
		return types.create_any_type("an unknown kind: " .. shape_type)
	end

	-- Returns the fields of a structure. The names of its members in XML are kept separately. jsonName replaces the name itself.
	local function read_structure_fields(structure_id)
		--: is(structure_id, String)
		--: returns(List(types.Field))
		local shape = fields_of(shapes[structure_id]) or NO_FIELDS
		local fields = {}
		--: is(fields, List(types.Field))
		local members = fields_of(shape.members) or NO_FIELDS
		for _, name in ipairs(sorted(members)) do
			local member = fields_of(members[name]) or NO_FIELDS
			local member_traits = get_traits(member)
			local field = { name = protocol == "restJson1" and text_of(member_traits["smithy.api#jsonName"]) or name, data_type = type_from_shape(get_target(members[name]), member), is_required = member_traits["smithy.api#required"] ~= nil,
				description = plain_text_from_html(text_of(member_traits["smithy.api#documentation"])), default_value = member_traits["smithy.api#default"] }
			--: is(field, types.Field)
			if writes_xml then
				local target_shape = fields_of(shapes[get_target(members[name])]) or NO_FIELDS
				local item_name = target_shape.member and text_of(get_traits(fields_of(target_shape.member) or NO_FIELDS)["smithy.api#xmlName"]) or "member"
				local namespace_trait = fields_of(member_traits["smithy.api#xmlNamespace"])
				local xml_name = text_of(member_traits["smithy.api#xmlName"]) or name
				local prefix = xml_name:match("^(.-):")
				-- The only declared prefix is the one that the name uses, as in "xsi:type".
				local prefix_namespace = prefix and (prefix == "xsi" and "http://www.w3.org/2001/XMLSchema-instance") or nil
				field.xml_mapping = { name = xml_name:gsub("^.*:", ""), xml_namespace = prefix_namespace or namespace_trait and not namespace_trait.prefix and text_of(namespace_trait.uri) or nil, item_name = item_name, is_attribute = member_traits["smithy.api#xmlAttribute"] ~= nil,
					is_flattened = member_traits["smithy.api#xmlFlattened"] ~= nil or protocol == "ec2Query" and member_traits["smithy.api#xmlFlattened"] ~= nil }
			end
			fields[#fields + 1] = field
		end
		return fields
	end

	local function read_pending_shapes()
		while #pending_shape_ids > 0 do
			local shape_id = table.remove(pending_shape_ids) or ""
			local shape = fields_of(shapes[shape_id]) or NO_FIELDS
			local shape_type, name = text_of(shape.type), get_shape_name(shape_id)
			if shape_type == "list" or shape_type == "set" then names[name] = { discriminator = "list", element_type = type_from_shape(get_target(shape.member), fields_of(shape.member) or NO_FIELDS) }
			elseif shape_type == "map" then
				local value_type = type_from_shape(get_target(shape.value), fields_of(shape.value) or NO_FIELDS)
				if writes_xml then
					local key_name = text_of(get_traits(fields_of(shape.key) or NO_FIELDS)["smithy.api#xmlName"]) or "key"
					local value_name = text_of(get_traits(fields_of(shape.value) or NO_FIELDS)["smithy.api#xmlName"]) or "value"
					-- A map is written in XML as a list of entries.
					names[name] = { discriminator = "list", element_type = { discriminator = "record", fields = { { name = key_name, data_type = types.create_text_type(), is_required = true }, { name = value_name, data_type = value_type, is_required = true } } } }
				else names[name] = { discriminator = "record", fields = {}, additional_fields_type = value_type } end
			elseif shape_type == "enum" then
				local choices = {}
				--: is(choices, List(String))
				local members = fields_of(shape.members) or NO_FIELDS
				for _, member_name in ipairs(sorted(members)) do choices[#choices + 1] = text_of(get_traits(fields_of(members[member_name]) or NO_FIELDS)["smithy.api#enumValue"]) or member_name end
				-- A newer service can return more members of the union. Only the ones declared here have a type.
				names[name] = { discriminator = "text", choices = choices }
			else names[name] = { discriminator = "record", fields = read_structure_fields(shape_id), additional_fields_type = types.create_any_type("a newer version can have more") } end
		end
	end

	-- Collects the operations of the service and of its resources, which can contain further resources.
	local operation_ids, seen_resources = {}, {}
	--: is(operation_ids, List(String)); is(seen_resources, Set(String))
	local function collect_operation_ids(resource)
		--: is(resource, Fields)
		--: returns()
		for _, key in ipairs({ "operations", "collectionOperations" }) do
			for _, operation_reference in ipairs(items_of(resource[key]) or {}) do operation_ids[#operation_ids + 1] = get_target(operation_reference) end
		end
		for _, key in ipairs({ "create", "put", "read", "update", "delete", "list" }) do
			if resource[key] ~= nil then operation_ids[#operation_ids + 1] = get_target(resource[key]) end
		end
		for _, resource_reference in ipairs(items_of(resource.resources) or {}) do
			local resource_id = get_target(resource_reference)
			if not seen_resources[resource_id] then
				seen_resources[resource_id] = true
				collect_operation_ids(fields_of(shapes[resource_id]) or NO_FIELDS)
			end
		end
	end
	collect_operation_ids(service_shape)
	table.sort(operation_ids)

	local namespace = text_of((fields_of(service_traits["smithy.api#xmlNamespace"]) or NO_FIELDS).uri) or ""
	local version = text_of(service_shape.version) or ""
	local service_pagination = fields_of(service_traits["smithy.api#paginated"]) or NO_FIELDS
	local operations, routes_by_operation, used_operation_names = {}, {}, {}
	--: is(operations, List(services.Operation)); is(routes_by_operation, routes.Routes); is(used_operation_names, Set(String))
	for _, operation_id in ipairs(operation_ids) do
		local name = get_shape_name(operation_id)
		if used_operation_names[name] then continue end
		used_operation_names[name] = true
		local shape = fields_of(shapes[operation_id]) or NO_FIELDS
		local operation_traits = get_traits(shape)
		local input_id, output_id = get_target(shape.input), get_target(shape.output)
		local argument_fields, result_fields = read_structure_fields(input_id), read_structure_fields(output_id)
		local route = { method = "POST", path_template = "/", parameter_locations = {}, response_descriptions = {}, security_requirements = { {} }, headers = {} }
		--: is(route, routes.Route)
		local required_schemes = {}
		--: is(required_schemes, List(String))
		if (fields_of(operation_traits["aws.protocols#httpChecksum"]) or NO_FIELDS).requestChecksumRequired == true then required_schemes[1] = "checksum" end
		route.security_requirements = { required_schemes }
		local result_type = { discriminator = "record", fields = result_fields, additional_fields_type = types.create_any_type("a newer version can have more") }
		--: is(result_type, Type)
		local response_description = { status = "2XX", media_type = writes_xml and "text/xml" or "application/json", data_type = result_type, header_locations = {} }
		--: is(response_description, routes.ResponseDescription)
		local has_partial_results = false
		local input_members, output_members = fields_of((fields_of(shapes[input_id]) or NO_FIELDS).members) or NO_FIELDS, fields_of((fields_of(shapes[output_id]) or NO_FIELDS).members) or NO_FIELDS
		local function is_blob(member)
			--: is(member, Fields)
			--: returns(Boolean)
			local target_id = get_target({ discriminator = "object", fields = member })
			local target_type = text_of((fields_of(shapes[target_id]) or NO_FIELDS).type) or PRELUDE_SHAPE_TYPES[target_id]
			return target_type == "blob"
		end
		if is_rest then
			local http_trait = fields_of(operation_traits["smithy.api#http"]) or NO_FIELDS
			local uri = text_of(http_trait.uri) or "/"
			route.method, route.path_template = text_of(http_trait.method) or "POST", uri
			local payload_field = nil
			--: is(payload_field, Optional(types.Field))
			local body_fields = {}
			--: is(body_fields, List(types.Field))
			for _, field in ipairs(argument_fields) do
				local member, member_name = NO_FIELDS, field.name
				for _, input_member_name in ipairs(sorted(input_members)) do
					local input_member = fields_of(input_members[input_member_name]) or NO_FIELDS
					if input_member_name == field.name or text_of(get_traits(input_member)["smithy.api#jsonName"]) == field.name then member, member_name = input_member, input_member_name end
				end
				local member_traits = get_traits(member)
				local function add_parameter_location(parameter_kind, parameter_name)
					--: is(parameter_kind, OneOf("path", "query", "header", "cookie", "headers"))
					--: is(parameter_name, String)
					--: returns()
					route.parameter_locations[#route.parameter_locations + 1] = { argument_name = field.name, parameter_name = parameter_name, discriminator = parameter_kind, style = parameter_kind == "query" and "form" or "simple", is_exploded = parameter_kind == "query" }
				end
				local query_name, header_name, header_prefix = text_of(member_traits["smithy.api#httpQuery"]), text_of(member_traits["smithy.api#httpHeader"]), text_of(member_traits["smithy.api#httpPrefixHeaders"])
				local is_timestamp = text_of((fields_of(shapes[get_target({ discriminator = "object", fields = member })]) or NO_FIELDS).type) == "timestamp" or get_target({ discriminator = "object", fields = member }) == "smithy.api#Timestamp"
				if is_timestamp and (header_name or query_name or member_traits["smithy.api#httpLabel"] ~= nil) and member_traits["smithy.api#timestampFormat"] == nil then
					field.data_type = create_timestamp_type(header_name and "http-date" or "date-time")
				end
				if member_traits["smithy.api#httpLabel"] ~= nil then add_parameter_location("path", member_name)
				elseif query_name then add_parameter_location("query", query_name)
				elseif header_name then add_parameter_location("header", header_name)
				elseif header_prefix then
					add_parameter_location("headers", header_prefix)
					-- A map of texts, whatever the format of the body is.
					field.data_type = create_map_type(types.create_text_type())
				elseif member_traits["smithy.api#httpQueryParams"] ~= nil then
					add_parameter_location("query", field.name)
					field.data_type = create_map_type(types.create_any_type("a text or a list of texts"))
				elseif member_traits["smithy.api#httpPayload"] ~= nil then
					payload_field = field
					if is_blob(member) then field.data_type = BYTES_TYPE end
				else body_fields[#body_fields + 1] = field end
			end
			if payload_field then
				local payload_type = payload_field.data_type
				local is_structured = types.as_record(types.flatten_type(payload_type, names)) or payload_type.discriminator == "named"
				local payload_name = payload_field.xml_mapping and payload_field.xml_mapping.name or payload_field.name
				local shape_id = get_target(input_members[payload_field.name])
				local shape_name = text_of(get_traits(fields_of(shapes[shape_id]) or NO_FIELDS)["smithy.api#xmlName"])
				route.request_body = { argument_name = payload_field.name, media_type = not is_structured and "application/octet-stream" or is_xml and "application/xml" or "application/json", data_type = payload_type,
					xml_name = { name = text_of(get_traits(fields_of(input_members[payload_field.name]) or NO_FIELDS)["smithy.api#xmlName"]) or shape_name or payload_name, space = namespace } }
			elseif #body_fields > 0 then
				route.request_body = { media_type = is_xml and "application/xml" or "application/json", data_type = { discriminator = "record", fields = body_fields, additional_fields_type = nil },
					xml_name = { name = text_of(get_traits(fields_of(shapes[input_id]) or NO_FIELDS)["smithy.api#xmlName"]) or get_shape_name(input_id), space = namespace } }
			end
			for _, field in ipairs(result_fields) do
				for _, output_member_name in ipairs(sorted(output_members)) do
					local member = fields_of(output_members[output_member_name]) or NO_FIELDS
					local member_traits = get_traits(member)
					if output_member_name ~= field.name and text_of(member_traits["smithy.api#jsonName"]) ~= field.name then continue end
					local header_name, header_prefix = text_of(member_traits["smithy.api#httpHeader"]), text_of(member_traits["smithy.api#httpPrefixHeaders"])
					if header_name then
						response_description.header_locations[#response_description.header_locations + 1] = { argument_name = field.name, parameter_name = header_name, discriminator = "header", style = "simple", is_exploded = false }
						local is_timestamp = field.data_type.discriminator == "number" and field.data_type.format == "epoch-seconds"
						if is_timestamp then field.data_type = create_timestamp_type("http-date") end
					elseif header_prefix then
						response_description.header_locations[#response_description.header_locations + 1] = { argument_name = field.name, parameter_name = header_prefix, discriminator = "headers", style = "simple", is_exploded = false }
						field.data_type = create_map_type(types.create_text_type())
					elseif member_traits["smithy.api#httpPayload"] ~= nil then
						response_description.body_field_name = field.name
						if is_blob(member) then
							field.data_type = BYTES_TYPE
							has_partial_results = true
						end
						-- The body is this field instead of the whole record.
						response_description.data_type = field.data_type
					end
				end
			end
		elseif is_query then
			local is_ec2 = protocol == "ec2Query"
			route.request_body = { media_type = "application/x-www-form-urlencoded", data_type = { discriminator = "record", fields = argument_fields, additional_fields_type = nil }, encode_body = function(value)
				local parts = { "Action=" .. http.percent_encode(name), "Version=" .. http.percent_encode(version) }
				--: is(parts, List(String))
				local function add_parameter(key_prefix, argument, data_type)
					--: is(key_prefix, String)
					--: is(argument, Json)
					--: is(data_type, Type)
					--: returns()
					local flattened_type = types.flatten_type(data_type, names)
					local record_type, list_type = types.as_record(flattened_type), types.as_list(flattened_type)
					local fields, items = fields_of(argument), items_of(argument)
					if fields then
						for _, key in ipairs(sorted(fields)) do
							local field = record_type and types.find_field(record_type, key)
							local xml_mapping = field and field.xml_mapping
							local parameter_name = xml_mapping and xml_mapping.name or key
							if is_ec2 then parameter_name = parameter_name:sub(1, 1):upper() .. parameter_name:sub(2) end
							local parameter_key = key_prefix == "" and parameter_name or key_prefix .. "." .. parameter_name
							local field_value = fields[key]
							if field_value ~= nil then
								local is_list = items_of(field_value) ~= nil
								if is_list and not is_ec2 and not (xml_mapping and xml_mapping.is_flattened) then parameter_key = parameter_key .. "." .. (xml_mapping and xml_mapping.item_name or "member") end
								add_parameter(parameter_key, field_value, field and field.data_type or types.create_any_type(""))
							end
						end
					elseif items then
						for i, item in ipairs(items) do add_parameter(key_prefix .. "." .. i, item, list_type and list_type.element_type or types.create_any_type("")) end
					else parts[#parts + 1] = http.percent_encode(key_prefix) .. "=" .. http.percent_encode(xml_values.text_from_value(argument)) end
				end
				add_parameter("", value, { discriminator = "record", fields = argument_fields, additional_fields_type = nil })
				return table.concat(parts, "&")
			end }
			if not is_ec2 then response_description.wrapper_element_name = name .. "Result" end
		else
			route.headers = { { "X-Amz-Target", get_shape_name(service_id) .. "." .. name } }
			route.request_body = { media_type = "application/x-amz-json-" .. (protocol:gsub("^awsJson", ""):gsub("_", ".")), data_type = { discriminator = "record", fields = argument_fields, additional_fields_type = nil }, encode_body = json.serialize }
		end
		-- The body of the response is only the payload, but the result of the operation is the whole record.
		route.response_descriptions = { response_description }
		local pagination_trait = fields_of(operation_traits["smithy.api#paginated"])
		if pagination_trait then
			local input_token, output_token = text_of(pagination_trait.inputToken or service_pagination.inputToken), text_of(pagination_trait.outputToken or service_pagination.outputToken)
			if input_token and output_token then route.pagination = { request_argument_name = input_token, response_field_path = output_token } end
		end
		routes_by_operation[name] = route
		local method_effect = route.method == "GET" and "read_only" or route.method == "HEAD" and "read_only" or route.method == "PUT" and "idempotent" or route.method == "DELETE" and "idempotent" or "unknown"
		operations[#operations + 1] = { name = name, documentation = plain_text_from_html(text_of(operation_traits["smithy.api#documentation"])), argument_data_type = { discriminator = "record", fields = argument_fields, additional_fields_type = nil }, result_data_type = result_type,
			effect = operation_traits["smithy.api#readonly"] ~= nil and "read_only" or operation_traits["smithy.api#idempotent"] ~= nil and "idempotent" or is_rest and method_effect or "unknown",
			has_partial_results = has_partial_results, is_deprecated = operation_traits["smithy.api#deprecated"] ~= nil }
	end
	read_pending_shapes()

	-- Errors that the model marks as temporary, such as too many requests.
	local is_retryable = {}
	--: is(is_retryable, Set(String))
	for id, shape in pairs(shapes) do
		if get_traits(fields_of(shape) or NO_FIELDS)["smithy.api#retryable"] ~= nil then is_retryable[get_shape_name(id)] = true end
	end

	local function outcome_from_error_response(response_head, body)
		--: is(response_head, http.ResponseHead)
		--: is(body, String)
		--: returns(Optional(services.CallOutcome))
		local code, error_message = response_head.headers["x-amzn-errortype"], ""
		local value = { discriminator = "null" }
		--: is(value, Json)
		if body:find("^%s*<") then
			local element = xml.parse(body)
			if element then
				value = xml_values.value_from_untyped_element(element)
				-- <Error>, <ErrorResponse><Error> or <Response><Errors><Error>.
				local errors = xml.find_child_element(element, "Errors") or element
				local error_element = xml.find_child_element(errors, "Error") or element
				local code_element, message_element = xml.find_child_element(error_element, "Code"), xml.find_child_element(error_element, "Message")
				if code_element then code = xml.get_text_content(code_element) end
				if message_element then error_message = xml.get_text_content(message_element) end
			end
		else
			local parsed_body = json.parse(body, 64)
			local fields = fields_of(parsed_body)
			if fields and parsed_body ~= nil then
				value = parsed_body
				code = code or text_of(fields.__type) or text_of(fields.code)
				error_message = text_of(fields.message) or text_of(fields.Message) or ""
			end
		end
		if not code then return nil end
		-- Such as "namespace#Code:http://...".
		local error_code = code:gsub(":.*", ""):gsub("^.*#", "")
		if is_retryable[error_code] then return { discriminator = "not now", error_message = error_code .. ": " .. error_message, retry_after_ms = nil } end
		return { discriminator = "refused", code = error_code, error_message = error_message, value = value }
	end
	local title = text_of(service_traits["smithy.api#title"])
	return { service_description = { name = title or get_shape_name(service_id), description = plain_text_from_html(text_of(service_traits["smithy.api#documentation"])), operations = operations, named_types = names, gaps = gaps }, routes = routes_by_operation,
		signing_service = text_of((fields_of(service_traits["aws.auth#sigv4"]) or NO_FIELDS).name), outcome_from_error_response = outcome_from_error_response }
end

return M
