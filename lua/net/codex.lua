-- The app server of Codex, which its own apps use (https://developers.openai.com/codex/app-server): JSON-RPC in lines over the standard
-- streams of `codex app-server`, without the "jsonrpc" member.
local json = require("web.json")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json

-- document: data/net/codex.json. Raises an error if it isn't a description of the app server.
function M.service_from_description(document)
	--: is(document, Json)
	--: returns(services.Service)
	local top_fields = schema.fields_from_json(document)
	local definitions = top_fields and schema.fields_from_json(top_fields.definitions)
	if not top_fields or not definitions then error("this isn't the description of Codex's app server", 0) end
	local gaps, operations = {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation))
	local reader = schema.create_type_reader(document, gaps)
	for _, request in ipairs(schema.items_from_json(top_fields.requests) or {}) do
		local request_fields = schema.fields_from_json(request)
		local name, argument_type_name, result_type_name = request_fields and schema.text_from_json(request_fields.method), request_fields and schema.text_from_json(request_fields.takes), request_fields and schema.text_from_json(request_fields.gives)
		local argument_type = argument_type_name and reader.read_type(definitions[argument_type_name] or false, argument_type_name)
		if name and result_type_name and argument_type and argument_type.discriminator == "record" then
			operations[#operations + 1] = { name = name, documentation = "", argument_data_type = argument_type, result_data_type = reader.read_type(definitions[result_type_name] or false, result_type_name), effect = "non_idempotent", has_partial_results = false, is_deprecated = false }
		else error("a request of Codex that can't be read", 0) end
	end
	reader.read_referenced_types()
	return { name = "codex", description = "", operations = operations, named_types = reader.referenced_types, gaps = gaps }
end

return M
