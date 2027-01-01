-- butlerd, the daemon of itch.io's command-line tool butler, which installs and launches games (https://docs.itch.zone/butlerd). It speaks
-- JSON-RPC over TCP.
local json = require("web.json")
local json_rpc_connection = require("net.json_rpc_connection")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
-- secret: butlerd prints it together with its address when it starts, and doesn't answer anybody without it. answer_request: For requests
-- such as whether the user accepts a license. Returns nil for an unknown one. on_notification: All calls share a connection, so nothing
-- tells which call a notification or request belongs to.
--: ButlerdOptions = { secret = String, answer_request = Function({ String, schema.Fields }, { Optional(Json) }), on_notification = Function({ String, schema.Fields }, {}) }

local BUILTIN_TYPES = { string = { discriminator = "text" }, number = { discriminator = "number", is_integer = false }, boolean = { discriminator = "boolean" }, any = { discriminator = "any", reason = "" }, RFCDate = { discriminator = "text", format = "date-time" },
	-- The description uses this type but doesn't define it.
	Cursor = { discriminator = "text" } }
--: is(BUILTIN_TYPES, Map(String, types.DataType))

local function type_from_text(text)
	--: is(text, String)
	--: returns(types.DataType)
	local element_text = text:match("^(.*)%[%]$")
	if element_text then return { discriminator = "list", element_type = type_from_text(element_text) } end
	local value_text = text:match("^{ %[key: string%]: (.*) }$")
	if value_text then return { discriminator = "record", fields = {}, additional_fields_type = type_from_text(value_text) } end
	return BUILTIN_TYPES[text] or { discriminator = "named", name = text }
end

-- is_argument: Whether the type is for arguments. In results, no field counts as required, because some versions of butlerd leave out
-- fields that are "" or 0.
local function record_type_from_struct(value, is_argument)
	--: is(value, Optional(Json))
	--: is(is_argument, Boolean)
	--: returns(types.RecordDataType)
	local struct_fields = schema.fields_from_json(value)
	local fields = {}
	--: is(fields, List(types.Field))
	for _, struct_field in ipairs(struct_fields and schema.items_from_json(struct_fields.fields) or {}) do
		local field = schema.fields_from_json(struct_field)
		local name, type_text = field and schema.text_from_json(field.name), field and schema.text_from_json(field.type)
		if field and name and type_text then fields[#fields + 1] = { name = name, data_type = type_from_text(type_text), is_required = is_argument and field.optional ~= true } end
	end
	return { discriminator = "record", fields = fields, additional_fields_type = { discriminator = "any", reason = "" } }
end

-- document: data/net/butlerd.json. Contains only the requests that a client sends.
function M.service_from_description(document)
	--: is(document, Json)
	--: returns(services.Service)
	local top_fields = schema.fields_from_json(document)
	if not top_fields then error("this isn't butlerd's description", 0) end
	local names, operations = {}, {}
	--: is(names, types.NamedTypes); is(operations, List(services.Operation))
	for _, struct_type in ipairs(schema.items_from_json(top_fields.structTypes) or {}) do
		local type_fields = schema.fields_from_json(struct_type)
		local name = type_fields and schema.text_from_json(type_fields.name)
		if name then names[name] = record_type_from_struct(struct_type, false) end
	end
	for _, enum_type in ipairs(schema.items_from_json(top_fields.enumTypes) or {}) do
		local type_fields = schema.fields_from_json(enum_type)
		local name = type_fields and schema.text_from_json(type_fields.name)
		local has_numbers = false
		for _, enum_value in ipairs(type_fields and schema.items_from_json(type_fields.values) or {}) do
			local value_fields = schema.fields_from_json(enum_value)
			if value_fields and type(value_fields.value) == "number" then has_numbers = true end
		end
		-- Each version can add values, so they aren't checked.
		if name then names[name] = has_numbers and { discriminator = "number", is_integer = true } or { discriminator = "text" } end
	end
	for _, request in ipairs(schema.items_from_json(top_fields.requests) or {}) do
		local request_fields = schema.fields_from_json(request)
		local name = request_fields and schema.text_from_json(request_fields.method)
		if request_fields and name and request_fields.caller == "client" then
			operations[#operations + 1] = { name = name, documentation = schema.text_from_json(request_fields.doc) or "", argument_data_type = record_type_from_struct(request_fields.params, true), result_data_type = record_type_from_struct(request_fields.result, false), effect = name:find("^Fetch%.") and "read_only" or "non_idempotent", has_partial_results = false, is_deprecated = false }
		end
	end
	return { name = "butlerd", description = "", operations = operations, named_types = names, gaps = {} }
end

-- connector: Leads to the address that butlerd prints when it starts.
function M.connect(event_loop, connector, service_description, options)
	--: is(event_loop, results.EventLoop)
	--: is(connector, streams.Connector)
	--: is(service_description, services.Service)
	--: is(options, ButlerdOptions)
	--: returns(services.Connection)
	return json_rpc_connection.connect(event_loop, connector, service_description, { answer_request = options.answer_request, on_notification = options.on_notification, on_disconnected = function() end, initialize_session = function(peer, callback)
		peer.call("Meta.Authenticate", { secret = options.secret }, function(_, error_object) callback(error_object and "it doesn't take the secret") end)
	end })
end

return M
