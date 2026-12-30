-- Codex's app server, which its own apps use (https://developers.openai.com/codex/app-server): JSON-RPC over the lines of `codex app-server`, without saying "jsonrpc".
--
--   codex.read(document) -> a Service (net.service). document: data/net/codex.json
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json

function M.read(document)
	--: is(document, Json)
	--: returns(services.Service)
	local all = schema.fields(document)
	local definitions = all and schema.fields(all.definitions)
	if not all or not definitions then error("this isn't the description of Codex's app server", 0) end
	local gaps, operations = {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation))
	local reader = schema.reader(document, gaps)
	for _, one in ipairs(schema.items(all.requests) or {}) do
		local own = schema.fields(one)
		local name, takes, gives = own and schema.text(own.method), own and schema.text(own.takes), own and schema.text(own.gives)
		local record = takes and reader.read_type(definitions[takes] or false, takes)
		if name and gives and record and record.discriminator == "record" then
			operations[#operations + 1] = { name = name, about = "", takes = record, gives = reader.read_type(definitions[gives] or false, gives), effect = "each", is_in_parts = false, is_old = false }
		else error("a request of Codex that can't be read", 0) end
	end
	reader.finish()
	return { name = "codex", description = "", operations = operations, names = reader.names, gaps = gaps }
end

return M
