-- butlerd: itch.io's butler as a service for programs, which keeps and runs the games of somebody's itch.io (https://docs.itch.zone/butlerd). JSON-RPC over TCP, as its
-- own description has it (data/net/butlerd.json).
--
--   butlerd.read(document) -> a Service (net.service), with what a program asks of it. document: Json
--   butlerd.connect(tools, reach, service_description, options) -> a Connection. reach: the address that it says when it starts. options: { secret, answer, hear }
--     secret: what it says besides, without which it answers nobody
--     answer(name, arguments) -> the value, or nil: what it asks in between, such as whether a license is accepted
--     hear(name, arguments): what it says in between
--     All calls go over one stream, so what is asked and said in between isn't told to belong to one of them.
local json = require("web.json")
local connections = require("net.rpc_connection")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: Options = { secret = String, answer = Function({ String, schema.Fields }, { Optional(Json) }), hear = Function({ String, schema.Fields }, {}) }

local SIMPLE = { string = { discriminator = "text" }, number = { discriminator = "number", is_integer = false }, boolean = { discriminator = "boolean" }, any = { discriminator = "anything", why = "" }, RFCDate = { discriminator = "text", format = "date-time" },
	-- Named in it, but not described.
	Cursor = { discriminator = "text" } }
--: is(SIMPLE, Map(String, types.Type))

local function type_of(text)
	--: is(text, String)
	--: returns(types.Type)
	local inner = text:match("^(.*)%[%]$")
	if inner then return { discriminator = "list", element_type = type_of(inner) } end
	local value = text:match("^{ %[key: string%]: (.*) }$")
	if value then return { discriminator = "record", fields = {}, additional_fields_type = type_of(value) } end
	return SIMPLE[text] or { discriminator = "named", name = text }
end

-- is_asked: what is missing in what it says is "" or 0, and left out by some of its versions.
local function record_of(value, is_asked)
	--: is(value, Optional(Json))
	--: is(is_asked, Boolean)
	--: returns(types.Record)
	local own = schema.fields(value)
	local all = {}
	--: is(all, List(types.Field))
	for _, one in ipairs(own and schema.items(own.fields) or {}) do
		local field = schema.fields(one)
		local name, kind = field and schema.text(field.name), field and schema.text(field.type)
		if field and name and kind then all[#all + 1] = { name = name, data_type = type_of(kind), is_required = is_asked and field.optional ~= true } end
	end
	return { discriminator = "record", fields = all, additional_fields_type = { discriminator = "anything", why = "" } }
end

function M.read(document)
	--: is(document, Json)
	--: returns(services.Service)
	local all = schema.fields(document)
	if not all then error("this isn't butlerd's description", 0) end
	local names, operations = {}, {}
	--: is(names, types.Names); is(operations, List(services.Operation))
	for _, one in ipairs(schema.items(all.structTypes) or {}) do
		local own = schema.fields(one)
		local name = own and schema.text(own.name)
		if name then names[name] = record_of(one, false) end
	end
	for _, one in ipairs(schema.items(all.enumTypes) or {}) do
		local own = schema.fields(one)
		local name = own and schema.text(own.name)
		local is_number = false
		for _, each in ipairs(own and schema.items(own.values) or {}) do
			local value = schema.fields(each)
			if value and type(value.value) == "number" then is_number = true end
		end
		-- Which values there are grows with each version.
		if name then names[name] = is_number and { discriminator = "number", is_integer = true } or { discriminator = "text" } end
	end
	for _, one in ipairs(schema.items(all.requests) or {}) do
		local own = schema.fields(one)
		local name = own and schema.text(own.method)
		if own and name and own.caller == "client" then
			operations[#operations + 1] = { name = name, about = schema.text(own.doc) or "", takes = record_of(own.params, true), gives = record_of(own.result, false), effect = name:find("^Fetch%.") and "none" or "each", is_in_parts = false, is_old = false }
		end
	end
	return { name = "butlerd", description = "", operations = operations, names = names, gaps = {} }
end

function M.connect(tools, reach, service_description, options)
	--: is(tools, connections.Tools)
	--: is(reach, streams.Connector)
	--: is(service_description, services.Service)
	--: is(options, Options)
	--: returns(services.Connection)
	return connections.connect(tools, reach, service_description, { answer = options.answer, hear = options.hear, lost = function() end, begin = function(peer, done)
		peer.ask("Meta.Authenticate", { secret = options.secret }, function(_, failure) done(failure and "it doesn't take the secret") end)
	end })
end

return M
