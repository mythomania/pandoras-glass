-- The app server of Codex, which its own apps use (https://developers.openai.com/codex/app-server): JSON-RPC in lines over the standard
-- streams of `codex app-server`, without the "jsonrpc" member.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json

-- document: data/net/codex.json. Raises an error if it isn't a description of the app server.
function M.service_from_description(document)
	--: is(document, Json)
	--: returns(services.Service)
	local top_fields = schema.fields(document)
	local definitions = top_fields and schema.fields(top_fields.definitions)
	if not top_fields or not definitions then error("this isn't the description of Codex's app server", 0) end
	local gaps, operations = {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation))
	local reader = schema.reader(document, gaps)
	for _, request in ipairs(schema.items(top_fields.requests) or {}) do
		local request_fields = schema.fields(request)
		local name, argument_type_name, result_type_name = request_fields and schema.text(request_fields.method), request_fields and schema.text(request_fields.takes), request_fields and schema.text(request_fields.gives)
		local argument_type = argument_type_name and reader.read_type(definitions[argument_type_name] or false, argument_type_name)
		if name and result_type_name and argument_type and argument_type.discriminator == "record" then
			operations[#operations + 1] = { name = name, about = "", takes = argument_type, gives = reader.read_type(definitions[result_type_name] or false, result_type_name), effect = "each", is_in_parts = false, is_old = false }
		else error("a request of Codex that can't be read", 0) end
	end
	reader.finish()
	return { name = "codex", description = "", operations = operations, names = reader.names, gaps = gaps }
end

return M
