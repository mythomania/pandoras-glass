-- OpenAPI 2.0 (Swagger), 3.0, 3.1 and 3.2 as a Service, and how to ask it (net.routes).
--
--   openapi.read(document) -> { service_description, routes, bases, keys }, or nil and why not. document: as web.json or net.yaml read it
--     service_description: a Service (net.service). Its operations are called as the document does (operationId), or else "GET /pets/{id}".
--       What takes both a "name" in the path and one in the query calls the second "name (query)". A body is the argument "body"
--     bases: where the service says it is: { url, about }, for whoever decides where to connect. Nothing connects there by itself
--     keys: how one can prove who is asking, by name: { name, is, place, called, about }. is: "header", "query", "cookie": the secret goes
--       there as it is. "basic", "bearer": in Authorization. Anything else can't be done here, and "about" says what it would be
--   openapi.sign(keys, secrets) -> a Sign for net.routes. secrets: by the names of keys; "user:password" for "basic"
local hash = require("web.hash")
local http = require("net.http")
local json = require("web.json")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Place = routes.Place
--: Base = { url = String, about = String }
--: Key = { name = String, discriminator = String, called = String, about = String }
--: Read = { service_description = services.Service, routes = routes.Routes, bases = List(Base), keys = Map(String, Key) }

local fields_of, items_of, text_of, sorted = schema.fields, schema.items, schema.text, schema.sorted
local NONE = {}
--: is(NONE, Fields)

-- RFC 9110, section 9.2, and RFC 5789 for PATCH. QUERY: RFC 9999's draft, in OpenAPI since 3.2.
local EFFECTS = { get = "none", head = "none", options = "none", trace = "none", query = "none", put = "once", delete = "once", post = "each", patch = "each" }
--: is(EFFECTS, Map(String, OneOf("none", "once", "each", "unknown")))
local STYLES = { path = "simple", header = "simple", query = "form", cookie = "form" }
--: is(STYLES, Map(String, String))
-- collectionFormat of 2.0.
local OLD_STYLES = { csv = "simple", ssv = "spaceDelimited", tsv = "tabDelimited", pipes = "pipeDelimited", multi = "form" }
--: is(OLD_STYLES, Map(String, String))

local PLACES = { path = "path", query = "query", header = "header", cookie = "cookie" }
--: is(PLACES, Map(String, OneOf("path", "query", "header", "cookie")))

-- Of several ways to write the same, the one that keeps the most and is the least work.
local PREFERRED = { "^application/json", "[+/]json", "^application/x%-www%-form%-urlencoded", "^multipart/form%-data", "[+/]xml", "" }
local function best_media(content)
	--: is(content, Fields)
	--: returns(Optional(String))
	for _, pattern in ipairs(PREFERRED) do
		for _, media in ipairs(sorted(content)) do
			if media:find(pattern) then return media end
		end
	end
	return nil
end

function M.read(document)
	--: is(document, Json)
	--: returns(Optional(Read), Optional(String))
	local top = fields_of(document)
	if not top then return nil, "not a record" end
	local is_old = text_of(top.swagger) ~= nil or type(top.swagger) == "number"
	if not is_old and type(top.openapi) ~= "string" and type(top.openapi) ~= "number" then return nil, "it doesn't say that it's OpenAPI" end
	local gaps, operations, list, taken = {}, {}, {}, {}
	--: is(gaps, List(schema.Gap)); is(operations, List(services.Operation)); is(list, routes.Routes); is(taken, Set(String))
	local reader = schema.reader(document, gaps)
	local function gap(place, what)
		--: is(place, String)
		--: is(what, String)
		--: returns()
		gaps[#gaps + 1] = { place = place, what = what }
	end
	local components = fields_of(top.components) or NONE

	local function follow(value, place)
		--: is(value, Optional(Json))
		--: is(place, String)
		--: returns(Optional(Fields))
		if value == nil then return nil end
		local own = fields_of(reader.follow(value))
		if not own then gap(place, "a reference that leads nowhere") end
		return own
	end

	-- Which of the document's keys a "security" wants: any one of these lists, all of its names.
	local function keys_of(value)
		--: is(value, Optional(Json))
		--: returns(List(List(String)))
		local result = {}
		--: is(result, List(List(String)))
		for _, one in ipairs(items_of(value) or {}) do result[#result + 1] = sorted(fields_of(one) or NONE) end
		return result
	end

	-- What is sent as this media type.
	local function type_as(media, wanted, place)
		--: is(media, String)
		--: is(wanted, Optional(Json))
		--: is(place, String)
		--: returns(types.Type)
		local own = fields_of(wanted)
		-- OpenAPI 3.1, "Considerations for File Uploads" and "Media Type Object": any bytes are described by no schema or an empty one.
		if media == "application/octet-stream" and (wanted == nil or own and next(own) == nil) then return { discriminator = "bytes" } end
		if wanted == nil then return types.anything("no schema") end
		return reader.read_type(wanted, place)
	end

	-- The type of what has a "content", a "schema" or, in 2.0, is a schema itself, and the media type if that says how it's written.
	local function type_of(value, place)
		--: is(value, Fields)
		--: is(place, String)
		--: returns(types.Type, Optional(String))
		local content = fields_of(value.content)
		if content then
			local media = best_media(content)
			local inner = media and fields_of(content[media])
			if not media then return types.anything("no schema"), media end
			return type_as(media, inner and inner.schema, place), media
		end
		if value.schema ~= nil then return reader.read_type(value.schema or false, place), nil end
		if value.type ~= nil or value.enum ~= nil or value["$ref"] ~= nil then
			local own = {}
			--: is(own, Fields)
			-- "required" is a boolean here, and says something else.
			for key, each in pairs(value) do if key ~= "required" then own[key] = each end end
			return reader.read_type({ discriminator = "object", fields = own }, place), nil
		end
		gap(place, "a parameter without a type")
		return types.anything("no type is given"), nil
	end

	local paths = fields_of(top.paths) or NONE
	for _, path in ipairs(sorted(paths)) do
		if path:sub(1, 2) == "x-" then continue end
		local item = follow(paths[path], path) or NONE
		local all = {}
		--: is(all, Map(String, Fields))
		for method in pairs(EFFECTS) do all[method] = fields_of(item[method]) end
		local methods = {}
		--: is(methods, List(String))
		for method in pairs(all) do methods[#methods + 1] = method end
		table.sort(methods)
		for _, method in ipairs(methods) do
			local own = all[method] or NONE
			local name = text_of(own.operationId) or method:upper() .. " " .. path
			if taken[name] then
				gap(path, "two operations are called " .. name)
				name = method:upper() .. " " .. path
			end
			taken[name] = true
			local place_name = name
			-- Those of the path hold unless the operation has the same.
			local order, by_key = {}, {}
			--: is(order, List(String)); is(by_key, Map(String, Fields))
			for _, source in ipairs({ item.parameters or false, own.parameters or false }) do
				for _, one in ipairs(items_of(source) or {}) do
					local parameter = follow(one, place_name)
					if parameter then
						local key = (text_of(parameter["in"]) or "?") .. " " .. (text_of(parameter.name) or "?")
						if not by_key[key] then order[#order + 1] = key end
						by_key[key] = parameter
					end
				end
			end
			local takes, places, body, form = {}, {}, nil, {}
			--: is(takes, List(types.Field)); is(places, List(Place)); is(body, Optional(routes.Body)); is(form, List(types.Field))
			local used = {}
			--: is(used, Set(String))
			local function free_name(wanted, kind)
				--: is(wanted, String)
				--: is(kind, String)
				--: returns(String)
				if used[wanted] then wanted = wanted .. " (" .. kind .. ")" end
				used[wanted] = true
				return wanted
			end
			local consumes = items_of(own.consumes) or items_of(top.consumes) or {}
			for _, key in ipairs(order) do
				local parameter = by_key[key] or NONE
				local called, where = text_of(parameter.name) or "?", text_of(parameter["in"]) or "?"
				local type_, media = type_of(parameter, place_name .. " " .. called)
				local field = { name = called, data_type = type_, is_required = parameter.required == true or where == "path", description = text_of(parameter.description), default_value = parameter.default }
				--: is(field, types.Field)
				local inner = fields_of(parameter.schema)
				if inner and field.default_value == nil then field.default_value = inner.default end
				local kind = PLACES[where]
				if where == "body" then
					field.name = free_name("body", "body")
					takes[#takes + 1] = field
					body = { field = field.name, media = best_media(NONE) or text_of(consumes[1]) or "application/json", type = type_ }
					for _, one in ipairs(consumes) do
						if type(one) == "string" and one:find("json") then body.media = one break end
					end
				elseif where == "formData" then form[#form + 1] = field
				elseif kind then
					-- These say how a body is written, which is said elsewhere (section 4.8.12.1).
					local lower = called:lower()
					-- Without any other way described, this one is all there is.
					local is_signed = #keys_of(own.security or top.security) > 0
					local is_said_by_body = lower == "content-type" and own.requestBody ~= nil
					if kind == "header" and (lower == "accept" or is_said_by_body or is_signed and lower == "authorization") then continue end
					field.name = free_name(called, where)
					takes[#takes + 1] = field
					local style = text_of(parameter.style) or OLD_STYLES[text_of(parameter.collectionFormat) or ""] or is_old and "simple" or STYLES[kind] or "form"
					local is_exploded = style == "form" and not is_old
					if type(parameter.explode) == "boolean" then is_exploded = parameter.explode == true end
					if parameter.collectionFormat == "multi" then is_exploded = true end
					places[#places + 1] = { field = field.name, name = called, discriminator = kind, style = style, is_exploded = is_exploded, media = media }
				else gap(place_name, "a parameter in " .. where) end
			end
			-- Parameters that only the path has.
			for called in path:gmatch("{([^{}]+)}") do
				--: is(called, String)
				local is_known = false
				for _, place in ipairs(places) do if place.discriminator == "path" and place.name == called then is_known = true end end
				if not is_known then
					gap(place_name, "nothing describes {" .. called .. "} of the path")
					local field = { name = free_name(called, "path"), data_type = types.text(), is_required = true }
					--: is(field, types.Field)
					takes[#takes + 1] = field
					places[#places + 1] = { field = field.name, name = called, discriminator = "path", style = "simple", is_exploded = false }
				end
			end
			if #form > 0 then
				local record = { discriminator = "record", fields = form, additional_fields_type = nil }
				--: is(record, types.Type)
				local media = "application/x-www-form-urlencoded"
				for _, field in ipairs(form) do
					local is_file = field.data_type.discriminator == "bytes"
					if is_file then media = "multipart/form-data" end
				end
				for _, one in ipairs(consumes) do if type(one) == "string" and one:find("^multipart/") then media = one end end
				local field = { name = free_name("body", "body"), data_type = record, is_required = false }
				--: is(field, types.Field)
				for _, one in ipairs(form) do if one.is_required then field.is_required = true end end
				takes[#takes + 1] = field
				body = { field = field.name, media = media, type = record }
			end
			local request = own.requestBody ~= nil and follow(own.requestBody, place_name .. " body") or nil
			if request then
				local type_, media = type_of(request, place_name .. " body")
				local field = { name = free_name("body", "body"), data_type = type_, is_required = request.required == true, description = text_of(request.description) }
				--: is(field, types.Field)
				takes[#takes + 1] = field
				body = { field = field.name, media = media or "application/json", type = type_ }
			end

			local answers, gives, is_in_parts = {}, nil, false
			--: is(answers, List(routes.Reply)); is(gives, Optional(types.Type))
			local responses = fields_of(own.responses) or NONE
			local produces = items_of(own.produces) or items_of(top.produces) or {}
			for _, status in ipairs(sorted(responses)) do
				if status:sub(1, 2) == "x-" then continue end
				local response = follow(responses[status], place_name .. " " .. status) or NONE
				local content = fields_of(response.content)
				local is_good = status:sub(1, 1) == "2"
				local function add(media, type_)
					--: is(media, String)
					--: is(type_, types.Type)
					--: returns()
					answers[#answers + 1] = { status = status, media = media, type = type_, headers = {} }
					if is_good and (not gives or gives.discriminator == "null") then gives = type_ end
					local is_bytes = type_.discriminator == "bytes"
					if is_good and (routes.is_stream(media) or is_bytes) then is_in_parts = true end
				end
				if content then
					for _, media in ipairs(sorted(content)) do
						local inner = fields_of(content[media]) or NONE
						-- What is JSON to its description can still be a file.
						add(media, type_as(media, inner.schema or inner.itemSchema, place_name .. " " .. status))
					end
				elseif response.schema ~= nil then
					local type_ = reader.read_type(response.schema or false, place_name .. " " .. status)
					if #produces == 0 then add("application/json", type_) end
					for _, media in ipairs(produces) do if type(media) == "string" then add(media, type_) end end
				else add("", { discriminator = "null" }) end
			end
			if not gives then
				for _, one in ipairs(answers) do if one.status == "default" then gives = one.type end end
			end
			if not gives then gap(place_name, "it doesn't say what the answer is") end
			local about = { text_of(own.summary), text_of(own.description) }
			local said = about[1] and about[2] and about[1] ~= about[2] and about[1] .. "\n\n" .. about[2] or about[1] or about[2] or ""
			operations[#operations + 1] = { name = name, about = said, takes = { discriminator = "record", fields = takes, additional_fields_type = nil }, gives = gives or types.anything("no answer is described"),
				effect = EFFECTS[method] or "unknown", is_in_parts = is_in_parts, is_old = own.deprecated == true }
			list[name] = { method = method:upper(), path = path, places = places, body = body, answers = answers, keys = keys_of(own.security or top.security), headers = {} }
		end
	end
	reader.finish()
	for _, route in pairs(list) do
		local body = route.body
		-- "*/*" leaves it open. What bytes and texts are is their own business; anything else is JSON everywhere else, too.
		if body and body.media:find("*", 1, true) then
			local kind = types.flat(body.type, reader.names).discriminator
			body.media = (kind == "bytes" or kind == "text") and "application/octet-stream" or "application/json"
		end
	end

	local bases = {}
	--: is(bases, List(Base))
	if is_old then
		local host = text_of(top.host)
		local schemes = items_of(top.schemes) or { "https" }
		for _, one in ipairs(schemes) do
			if type(one) == "string" then bases[#bases + 1] = { url = (host and one .. "://" .. host or "") .. (text_of(top.basePath) or ""), about = "" } end
		end
	end
	for _, one in ipairs(items_of(top.servers) or {}) do
		local server = fields_of(one) or NONE
		local variables = fields_of(server.variables) or NONE
		local url = (text_of(server.url) or "/"):gsub("{([^}]*)}", function(called)
			--: is(called, String)
			return text_of((fields_of(variables[called]) or NONE).default) or "{" .. called .. "}"
		end)
		bases[#bases + 1] = { url = url, about = text_of(server.description) or "" }
	end

	local keys = {}
	--: is(keys, Map(String, Key))
	local schemes = fields_of(is_old and top.securityDefinitions or components.securitySchemes) or NONE
	for _, name in ipairs(sorted(schemes)) do
		local own = follow(schemes[name], name) or NONE
		local kind, scheme = text_of(own.type) or "?", (text_of(own.scheme) or ""):lower()
		local is = kind
		if kind == "apiKey" then is = text_of(own["in"]) or "?"
		elseif kind == "basic" or kind == "http" and scheme == "basic" then is = "basic"
		elseif kind == "http" and scheme == "bearer" or kind == "oauth2" or kind == "openIdConnect" then is = "bearer" end
		if is == kind then gap(name, "a way to prove who is asking that isn't known here: " .. kind .. " " .. scheme) end
		keys[name] = { name = name, discriminator = is, called = text_of(own.name) or "", about = text_of(own.description) or kind }
	end
	local info = fields_of(top.info) or NONE
	return { service_description = { name = text_of(info.title) or "", description = text_of(info.description) or "", operations = operations, names = reader.names, gaps = gaps },
		routes = list, bases = bases, keys = keys }
end

function M.sign(keys, secrets)
	--: is(keys, Map(String, Key))
	--: is(secrets, Map(String, String))
	--: returns(routes.Sign)
	return function(request, wanted)
		--: is(request, http.ClientRequest)
		--: is(wanted, List(List(String)))
		if #wanted == 0 then return request end
		local missing = ""
		for _, all in ipairs(wanted) do
			local lacks = nil
			--: is(lacks, Optional(String))
			for _, name in ipairs(all) do if not secrets[name] then lacks = name end end
			if not lacks then
				for _, name in ipairs(all) do
					local key, secret = keys[name], secrets[name] or ""
					if not key then return nil, "nothing describes the key " .. name end
					local header = nil
					--: is(header, Optional(http.HeaderField))
					if key.discriminator == "header" then header = { key.called, secret }
					elseif key.discriminator == "cookie" then header = { "Cookie", key.called .. "=" .. secret }
					elseif key.discriminator == "query" then
						request.target = request.target .. (request.target:find("?", 1, true) and "&" or "?") .. http.percent_encode(key.called) .. "=" .. http.percent_encode(secret)
					elseif key.discriminator == "basic" then header = { "Authorization", "Basic " .. hash.base64_from_bytes(secret) }
					elseif key.discriminator == "bearer" then header = { "Authorization", "Bearer " .. secret }
					else return nil, "it isn't known here how to use the key " .. name end
					if header then request.headers[#request.headers + 1] = header end
				end
				return request
			end
			missing = lacks
		end
		return nil, "the key " .. missing .. " is missing"
	end
end

return M
