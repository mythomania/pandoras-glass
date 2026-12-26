-- Google's own descriptions (https://developers.google.com/discovery/v1/reference/apis): JSON Schema of draft 3, and where each
-- argument goes. https://www.googleapis.com/discovery/v1/apis lists them.
--
--   discovery.read(document) -> { about, routes, base, keys }, or nil and why not. keys: for openapi.sign; its one key, "oauth2", is an
--     access token. document is changed: its references are rewritten as JSON Schema has them since
-- What is uploaded as a file goes to other places, which are not read: only the record that comes with it can be sent.
local json = require("web.json")
local openapi = require("net.openapi")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local types = require("net.types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: Read = { about = services.Service, routes = routes.Routes, base = String, keys = Map(String, openapi.Key) }

local fields_of, items_of, text_of, sorted = schema.fields, schema.items, schema.text, schema.sorted
local NONE = {}
--: is(NONE, Fields)
local EFFECTS = { GET = "none", HEAD = "none", PUT = "once", DELETE = "once", POST = "each", PATCH = "each" }
--: is(EFFECTS, Map(String, OneOf("none", "once", "each", "unknown")))

local function repeated(of)
	--: is(of, types.Type)
	return { is = "list", of = of }
end
--: is_function(repeated, { types.Type }, { types.Type })

-- { "$ref": "File" } means a schema by its id, and "any" nothing at all. Draft 3 has "required" in each property.
local function modernize(value)
	--: is(value, Json)
	local items, own = items_of(value), fields_of(value)
	for _, one in ipairs(items or {}) do modernize(one) end
	if not own then return end
	local ref = text_of(own["$ref"])
	if ref and ref:sub(1, 1) ~= "#" then own["$ref"] = "#/schemas/" .. ref end
	if own.type == "any" then own.type = nil end
	if own.required == true or own.required == false then own.required = nil end
	for _, name in ipairs(sorted(own)) do
		local one = own[name]
		if one ~= nil then modernize(one) end
	end
end
--: is_function(modernize, { Json }, {})

function M.read(document)
	--: is(document, Json)
	local top = fields_of(document)
	if not top or not text_of(top.discoveryVersion) then return nil, "no discovery document" end
	modernize(top.schemas or false)
	local gaps, operations, list = {}, {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation)); is(list, routes.Routes)
	local reader = schema.reader(document, gaps)

	local function add(id, own)
		--: is(id, String)
		--: is(own, Fields)
		local fields, places = {}, {}
		--: is(fields, List(types.Field)); is(places, List(routes.Place))
		for _, group in ipairs({ fields_of(own.parameters) or NONE, fields_of(top.parameters) or NONE }) do
			for _, name in ipairs(sorted(group)) do
				local parameter = fields_of(group[name]) or NONE
				local type_ = reader.type(group[name] or false, id .. " " .. name)
				local own_type = parameter.repeated == true and repeated(type_) or type_
				fields[#fields + 1] = { name = name, type = own_type, is_required = parameter.required == true, about = text_of(parameter.description), usual = parameter.default }
				local is_path = parameter.location == "path"
				places[#places + 1] = { field = name, name = name, is = is_path and "path" or "query", style = is_path and "simple" or "form", is_exploded = not is_path }
				parameter.required = nil
			end
		end
		local method = text_of(own.httpMethod) or "GET"
		local path = (text_of(own.path) or ""):gsub("{%+([^}]*)}", "{%1+}")
		local route = { method = method, path = path, places = places, answers = {}, keys = {}, headers = {} }
		--: is(route, routes.Route)
		if own.request ~= nil then
			local type_ = reader.type(own.request or false, id .. " request")
			fields[#fields + 1] = { name = "body", type = type_, is_required = true }
			route.body = { field = "body", media = "application/json", type = type_ }
		end
		local gives = { is = "null" }
		--: is(gives, types.Type)
		if own.response ~= nil then gives = reader.type(own.response or false, id .. " response") end
		-- With alt=media, the content itself comes.
		route.answers = { { status = "2XX", media = "application/json", type = gives, headers = {} } }
		if own.supportsMediaDownload == true then
			route.answers[2] = { status = "2XX", media = "*/*", type = { is = "bytes" }, headers = {} }
			gives = { is = "either", types = { gives, { is = "bytes" } } }
		end
		if items_of(own.scopes) then route.keys = { { "oauth2" } } end
		if own.supportsMediaUpload == true then gaps[#gaps + 1] = { place = id, what = "a file can be uploaded with it, which isn't read" } end
		local parameters = fields_of(own.parameters) or NONE
		if parameters.pageToken ~= nil then route.paging = { given = "pageToken", found = "nextPageToken" } end
		list[id] = route
		operations[#operations + 1] = { name = id, about = text_of(own.description) or "", takes = { is = "record", fields = fields, others = nil }, gives = gives, effect = EFFECTS[method] or "unknown",
			is_in_parts = own.supportsMediaDownload == true, is_old = own.deprecated == true }
	end
	local function collect(own)
		--: is(own, Fields)
		local methods, resources = fields_of(own.methods) or NONE, fields_of(own.resources) or NONE
		for _, name in ipairs(sorted(methods)) do
			local one = fields_of(methods[name]) or NONE
			add(text_of(one.id) or name, one)
		end
		for _, name in ipairs(sorted(resources)) do collect(fields_of(resources[name]) or NONE) end
	end
	--: is_function(collect, { Fields }, {})
	collect(top)
	reader.finish()
	return { about = { name = text_of(top.title) or text_of(top.name) or "", about = text_of(top.description) or "", operations = operations, names = reader.names, gaps = gaps }, routes = list,
		base = (text_of(top.rootUrl) or "") .. (text_of(top.servicePath) or ""), keys = { oauth2 = { name = "oauth2", is = "bearer", called = "", about = "an access token" } } }
end
--: is_function(M.read, { Json }, { Optional(Read), Optional(String) })

return M
