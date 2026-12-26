-- Codex's app server, which its own apps use (https://developers.openai.com/codex/app-server): JSON-RPC over the lines of `codex app-server`, without saying "jsonrpc".
--
--   codex.read(document) -> a Service (net.service). document: data/net/codex.json
--   codex.connect(tools, reach, about, options) -> a Connection. reach: starts it. options: { version, answer_slowly, hear, lost }: as net.rpc_connection has them. version: of this
--     program, which the service of the model is told, too
local connections = require("net.rpc_connection")
local json = require("web.json")
local rpc = require("net.rpc")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")

local M = {}

--: local Json = json.Json
--: Options = { version = String, answer_slowly = Function({ rpc.SlowQuestion }, { Boolean }), hear = Function({ String, schema.Fields }, {}), lost = Function({ String }, {}) }

function M.read(document)
	--: is(document, Json)
	local all = schema.fields(document)
	local definitions = all and schema.fields(all.definitions)
	if not all or not definitions then error("this isn't the description of Codex's app server", 0) end
	local gaps, operations = {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation))
	local reader = schema.reader(document, gaps)
	for _, one in ipairs(schema.items(all.requests) or {}) do
		local own = schema.fields(one)
		local name, takes, gives = own and schema.text(own.method), own and schema.text(own.takes), own and schema.text(own.gives)
		local record = takes and reader.type(definitions[takes] or false, takes)
		if name and gives and record and record.is == "record" then
			operations[#operations + 1] = { name = name, about = "", takes = record, gives = reader.type(definitions[gives] or false, gives), effect = "each", is_in_parts = false, is_old = false }
		else error("a request of Codex that can't be read", 0) end
	end
	reader.finish()
	return { name = "codex", about = "", operations = operations, names = reader.names, gaps = gaps }
end
--: is_function(M.read, { Json }, { services.Service })

function M.connect(tools, reach, about, options)
	--: is(tools, connections.Tools)
	--: is(reach, streams.Reach)
	--: is(about, services.Service)
	--: is(options, Options)
	return connections.connect(tools, reach, about, { hear = options.hear, lost = options.lost, answer_slowly = options.answer_slowly, answer = function() return nil end, begin = function(peer, done)
		local client = { is = "object", fields = { name = "everything", version = options.version } } --: is(client, Json)
		peer.ask("initialize", { clientInfo = client }, function(value, failure)
			if value == nil then return done(failure and failure.message or "it ended") end
			peer.note("initialized", {})
			done(nil)
		end)
	end })
end
--: is_function(M.connect, { connections.Tools, streams.Reach, services.Service, Options }, { services.Connection })

return M
