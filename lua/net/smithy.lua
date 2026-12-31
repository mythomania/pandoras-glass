-- Services that are described in Smithy 2.0 (its JSON AST), as AWS publishes all of its own at
-- https://github.com/aws/api-models-aws. That of S3 is also what other stores that are compatible with it take.
--
--   smithy.read(document) -> { service_description, routes, signs_as, failure }, or nil and why not. The first three go into net.routes, and the last
--     into its options
--     signs_as: the name of the service for net.sigv4, or nil
--
-- Read: restJson1, restXml, awsJson1_0, awsJson1_1, awsQuery and ec2Query. A blob is bytes where it's a body of its own, and Base64 anywhere
-- else. A time is what the protocol makes of it: a number of seconds since 1970 in JSON, else a text. Not read: rpcv2Cbor,
-- event streams, and the rules for which host is asked: the caller knows that.
local http = require("net.http")
local json = require("web.json")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local types = require("net.service_types")
local xml = require("net.xml")
local xml_values = require("net.xml_values")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.Type
--: Read = { service_description = services.Service, routes = routes.Routes, signs_as = Optional(String), failure = Function({ http.ResponseHead, String }, { Optional(services.CallOutcome) }) }

local fields_of, items_of, text_of, sorted = schema.fields, schema.items, schema.text, schema.sorted
local NONE = {}
--: is(NONE, Fields)

-- In the order in which they are taken if there are several.
local PROTOCOLS = { "aws.protocols#restJson1", "aws.protocols#restXml", "aws.protocols#awsJson1_1", "aws.protocols#awsJson1_0", "aws.protocols#awsQuery", "aws.protocols#ec2Query" }

local WORD = { ["smithy.api#String"] = "string", ["smithy.api#Blob"] = "blob", ["smithy.api#Boolean"] = "boolean", ["smithy.api#PrimitiveBoolean"] = "boolean",
	["smithy.api#Integer"] = "integer", ["smithy.api#PrimitiveInteger"] = "integer", ["smithy.api#Long"] = "long", ["smithy.api#PrimitiveLong"] = "long",
	["smithy.api#Short"] = "integer", ["smithy.api#Byte"] = "integer", ["smithy.api#Float"] = "float", ["smithy.api#PrimitiveFloat"] = "float", ["smithy.api#Double"] = "double",
	["smithy.api#PrimitiveDouble"] = "double", ["smithy.api#Timestamp"] = "timestamp", ["smithy.api#Document"] = "document", ["smithy.api#Unit"] = "structure",
	["smithy.api#BigInteger"] = "bigInteger", ["smithy.api#BigDecimal"] = "bigDecimal" }
--: is(WORD, Map(String, String))

local BYTES = { discriminator = "bytes" }
--: is(BYTES, Type)
local function time(format)
	--: is(format, String)
	--: returns(Type)
	return { discriminator = "text", format = format }
end
local function any_fields(others)
	--: is(others, Type)
	--: returns(Type)
	return { discriminator = "record", fields = {}, additional_fields_type = others }
end

local function plain(text)
	--: is(text, Optional(String))
	--: returns(String)
	return ((text or ""):gsub("<[^>]*>", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

function M.read(document)
	--: is(document, Json)
	--: returns(Optional(Read), Optional(String))
	local shapes = fields_of((fields_of(document) or NONE).shapes)
	if not shapes then return nil, "no shapes" end
	local service_id, service = "", NONE
	for id, one in pairs(shapes) do
		local own = fields_of(one) or NONE
		if own.type == "service" then service_id, service = id, own end
	end
	if service == NONE then return nil, "no service" end
	local function traits(value)
		--: is(value, Fields)
		--: returns(Fields)
		return fields_of(value.traits) or NONE
	end
	local function target(value)
		--: is(value, Optional(Json))
		--: returns(String)
		return text_of((fields_of(value) or NONE).target) or ""
	end
	local function short(id)
		--: is(id, String)
		--: returns(String)
		return id:match("#(.*)$") or id
	end
	local own_traits = traits(service)
	local chosen = nil
	--: is(chosen, Optional(String))
	for _, each in ipairs(PROTOCOLS) do if not chosen and own_traits[each] ~= nil then chosen = each:match("#(.*)$") end end
	if not chosen then return nil, "none of its protocols is known" end
	local protocol = chosen
	local is_rest, is_xml, is_query = protocol:find("^rest") ~= nil, protocol == "restXml", protocol:find("Query") ~= nil
	local writes_xml = is_xml or is_query
	local gaps, names = {}, {}
	--: is(gaps, List(schema.Gap)); is(names, types.Names)

	local waiting, is_named = {}, {}
	--: is(waiting, List(String)); is(is_named, Set(String))
	local function type_of(id, member)
		--: is(id, String)
		--: is(member, Fields)
		--: returns(Type)
		local shape = fields_of(shapes[id]) or NONE
		local kind = text_of(shape.type) or WORD[id] or "?"
		if kind == "structure" or kind == "union" or kind == "list" or kind == "set" or kind == "map" or kind == "enum" then
			local name = short(id)
			if not is_named[name] then
				is_named[name] = true
				waiting[#waiting + 1] = id
			end
			return { discriminator = "named", name = name }
		end
		local limits = fields_of(traits(member)["smithy.api#length"] or traits(shape)["smithy.api#length"]) or NONE
		local range = fields_of(traits(member)["smithy.api#range"] or traits(shape)["smithy.api#range"]) or NONE
		if kind == "string" then
			local choices = nil
			--: is(choices, Optional(List(String)))
			local list = items_of(traits(shape)["smithy.api#enum"])
			if list then
				local found = {}
				--: is(found, List(String))
				for _, one in ipairs(list) do found[#found + 1] = text_of((fields_of(one) or NONE).value) end
				choices = found
			end
			return { discriminator = "text", choices = choices, pattern = text_of(traits(shape)["smithy.api#pattern"]), min_length = schema.number(limits.min), max_length = schema.number(limits.max) }
		elseif kind == "blob" then return { discriminator = "text", format = "base64" }
		elseif kind == "boolean" then return { discriminator = "boolean" }
		elseif kind == "integer" or kind == "long" or kind == "short" or kind == "byte" or kind == "bigInteger" or kind == "intEnum" then
			return { discriminator = "number", is_integer = true, format = kind == "long" and "int64" or nil, min_value = schema.number(range.min), max_value = schema.number(range.max) }
		elseif kind == "float" or kind == "double" or kind == "bigDecimal" then return { discriminator = "number", is_integer = false, min_value = schema.number(range.min), max_value = schema.number(range.max) }
		elseif kind == "timestamp" then
			local format = text_of(traits(member)["smithy.api#timestampFormat"] or traits(shape)["smithy.api#timestampFormat"])
			if format == "epoch-seconds" or not format and not writes_xml then return { discriminator = "number", is_integer = false, format = "epoch-seconds" } end
			return { discriminator = "text", format = format or "date-time" }
		elseif kind == "document" then return types.anything("a document") end
		gaps[#gaps + 1] = { place = short(id), what = "an unknown kind: " .. kind }
		return types.anything("an unknown kind: " .. kind)
	end

	-- The fields of a structure. What its members are called on the way is only of use in XML; JSON's jsonName is taken as the name itself.
	local function record_of(id)
		--: is(id, String)
		--: returns(List(types.Field))
		local shape = fields_of(shapes[id]) or NONE
		local own = {}
		--: is(own, List(types.Field))
		local members = fields_of(shape.members) or NONE
		for _, name in ipairs(sorted(members)) do
			local member = fields_of(members[name]) or NONE
			local marks = traits(member)
			local field = { name = protocol == "restJson1" and text_of(marks["smithy.api#jsonName"]) or name, data_type = type_of(target(members[name]), member), is_required = marks["smithy.api#required"] ~= nil,
				description = plain(text_of(marks["smithy.api#documentation"])), default_value = marks["smithy.api#default"] }
			--: is(field, types.Field)
			if writes_xml then
				local inner = fields_of(shapes[target(members[name])]) or NONE
				local item = inner.member and text_of(traits(fields_of(inner.member) or NONE)["smithy.api#xmlName"]) or "member"
				local space = fields_of(marks["smithy.api#xmlNamespace"])
				local called = text_of(marks["smithy.api#xmlName"]) or name
				local prefix = called:match("^(.-):")
				-- "xsi:type", where the only prefix that is declared is the one it's used with.
				local own_space = prefix and (prefix == "xsi" and "http://www.w3.org/2001/XMLSchema-instance") or nil
				field.xml = { name = called:gsub("^.*:", ""), space = own_space or space and not space.prefix and text_of(space.uri) or nil, item = item, is_attribute = marks["smithy.api#xmlAttribute"] ~= nil,
					is_flat = marks["smithy.api#xmlFlattened"] ~= nil or protocol == "ec2Query" and marks["smithy.api#xmlFlattened"] ~= nil }
			end
			own[#own + 1] = field
		end
		return own
	end

	local function finish_names()
		while #waiting > 0 do
			local id = table.remove(waiting) or ""
			local shape = fields_of(shapes[id]) or NONE
			local kind, name = text_of(shape.type), short(id)
			if kind == "list" or kind == "set" then names[name] = { discriminator = "list", element_type = type_of(target(shape.member), fields_of(shape.member) or NONE) }
			elseif kind == "map" then
				local of = type_of(target(shape.value), fields_of(shape.value) or NONE)
				if writes_xml then
					local key_name = text_of(traits(fields_of(shape.key) or NONE)["smithy.api#xmlName"]) or "key"
					local value_name = text_of(traits(fields_of(shape.value) or NONE)["smithy.api#xmlName"]) or "value"
					-- XML has no records with free names, but a list of entries.
					names[name] = { discriminator = "list", element_type = { discriminator = "record", fields = { { name = key_name, data_type = types.text(), is_required = true }, { name = value_name, data_type = of, is_required = true } } } }
				else names[name] = { discriminator = "record", fields = {}, additional_fields_type = of } end
			elseif kind == "enum" then
				local choices = {}
				--: is(choices, List(String))
				local members = fields_of(shape.members) or NONE
				for _, one in ipairs(sorted(members)) do choices[#choices + 1] = text_of(traits(fields_of(members[one]) or NONE)["smithy.api#enumValue"]) or one end
				-- What a service adds later is no mistake in an answer, but only the ones here can be known.
				names[name] = { discriminator = "text", choices = choices }
			else names[name] = { discriminator = "record", fields = record_of(id), additional_fields_type = types.anything("a newer version can have more") } end
		end
	end

	-- Of the service itself and of its resources, which can have others.
	local found, seen = {}, {}
	--: is(found, List(String)); is(seen, Set(String))
	local function collect(own)
		--: is(own, Fields)
		--: returns()
		for _, key in ipairs({ "operations", "collectionOperations" }) do
			for _, one in ipairs(items_of(own[key]) or {}) do found[#found + 1] = target(one) end
		end
		for _, key in ipairs({ "create", "put", "read", "update", "delete", "list" }) do
			if own[key] ~= nil then found[#found + 1] = target(own[key]) end
		end
		for _, one in ipairs(items_of(own.resources) or {}) do
			local id = target(one)
			if not seen[id] then
				seen[id] = true
				collect(fields_of(shapes[id]) or NONE)
			end
		end
	end
	collect(service)
	table.sort(found)

	local space = text_of((fields_of(own_traits["smithy.api#xmlNamespace"]) or NONE).uri) or ""
	local version = text_of(service.version) or ""
	local service_paging = fields_of(own_traits["smithy.api#paginated"]) or NONE
	local operations, list, taken = {}, {}, {}
	--: is(operations, List(services.Operation)); is(list, routes.Routes); is(taken, Set(String))
	for _, id in ipairs(found) do
		local name = short(id)
		if taken[name] then continue end
		taken[name] = true
		local shape = fields_of(shapes[id]) or NONE
		local marks = traits(shape)
		local input_id, output_id = target(shape.input), target(shape.output)
		local takes, gives_fields = record_of(input_id), record_of(output_id)
		local route = { method = "POST", path = "/", places = {}, answers = {}, keys = { {} }, headers = {} }
		--: is(route, routes.Route)
		local all_keys = {}
		--: is(all_keys, List(String))
		if (fields_of(marks["aws.protocols#httpChecksum"]) or NONE).requestChecksumRequired == true then all_keys[1] = "checksum" end
		route.keys = { all_keys }
		local gives = { discriminator = "record", fields = gives_fields, additional_fields_type = types.anything("a newer version can have more") }
		--: is(gives, Type)
		local reply = { status = "2XX", media = writes_xml and "text/xml" or "application/json", type = gives, headers = {} }
		--: is(reply, routes.Reply)
		local is_in_parts = false
		local input_members, output_members = fields_of((fields_of(shapes[input_id]) or NONE).members) or NONE, fields_of((fields_of(shapes[output_id]) or NONE).members) or NONE
		local function is_blob(member)
			--: is(member, Fields)
			--: returns(Boolean)
			local of = target({ discriminator = "object", fields = member })
			local kind = text_of((fields_of(shapes[of]) or NONE).type) or WORD[of]
			return kind == "blob"
		end
		if is_rest then
			local where = fields_of(marks["smithy.api#http"]) or NONE
			local uri = text_of(where.uri) or "/"
			route.method, route.path = text_of(where.method) or "POST", uri
			local payload = nil
			--: is(payload, Optional(types.Field))
			local in_body = {}
			--: is(in_body, List(types.Field))
			for _, field in ipairs(takes) do
				local member, member_name = NONE, field.name
				for _, one in ipairs(sorted(input_members)) do
					local each = fields_of(input_members[one]) or NONE
					if one == field.name or text_of(traits(each)["smithy.api#jsonName"]) == field.name then member, member_name = each, one end
				end
				local how = traits(member)
				local function place(kind, called)
					--: is(kind, OneOf("path", "query", "header", "cookie", "headers"))
					--: is(called, String)
					--: returns()
					route.places[#route.places + 1] = { field = field.name, name = called, discriminator = kind, style = kind == "query" and "form" or "simple", is_exploded = kind == "query" }
				end
				local query, header, prefix = text_of(how["smithy.api#httpQuery"]), text_of(how["smithy.api#httpHeader"]), text_of(how["smithy.api#httpPrefixHeaders"])
				local is_time = text_of((fields_of(shapes[target({ discriminator = "object", fields = member })]) or NONE).type) == "timestamp" or target({ discriminator = "object", fields = member }) == "smithy.api#Timestamp"
				if is_time and (header or query or how["smithy.api#httpLabel"] ~= nil) and how["smithy.api#timestampFormat"] == nil then
					field.data_type = time(header and "http-date" or "date-time")
				end
				if how["smithy.api#httpLabel"] ~= nil then place("path", member_name)
				elseif query then place("query", query)
				elseif header then place("header", header)
				elseif prefix then
					place("headers", prefix)
					-- A map, whatever the bodies are written in.
					field.data_type = any_fields(types.text())
				elseif how["smithy.api#httpQueryParams"] ~= nil then
					place("query", field.name)
					field.data_type = any_fields(types.anything("a text or a list of texts"))
				elseif how["smithy.api#httpPayload"] ~= nil then
					payload = field
					if is_blob(member) then field.data_type = BYTES end
				else in_body[#in_body + 1] = field end
			end
			if payload then
				local own = payload.data_type
				local kind = types.as_record(types.flat(own, names)) or own.discriminator == "named"
				local called = payload.xml and payload.xml.name or payload.name
				local shape_id = target(input_members[payload.name])
				local shape_name = text_of(traits(fields_of(shapes[shape_id]) or NONE)["smithy.api#xmlName"])
				route.body = { field = payload.name, media = not kind and "application/octet-stream" or is_xml and "application/xml" or "application/json", type = own,
					xml = { name = text_of(traits(fields_of(input_members[payload.name]) or NONE)["smithy.api#xmlName"]) or shape_name or called, space = space } }
			elseif #in_body > 0 then
				route.body = { media = is_xml and "application/xml" or "application/json", type = { discriminator = "record", fields = in_body, additional_fields_type = nil },
					xml = { name = text_of(traits(fields_of(shapes[input_id]) or NONE)["smithy.api#xmlName"]) or short(input_id), space = space } }
			end
			for _, field in ipairs(gives_fields) do
				for _, one in ipairs(sorted(output_members)) do
					local member = fields_of(output_members[one]) or NONE
					local how = traits(member)
					if one ~= field.name and text_of(how["smithy.api#jsonName"]) ~= field.name then continue end
					local header, prefix = text_of(how["smithy.api#httpHeader"]), text_of(how["smithy.api#httpPrefixHeaders"])
					if header then
						reply.headers[#reply.headers + 1] = { field = field.name, name = header, discriminator = "header", style = "simple", is_exploded = false }
						local is_time = field.data_type.discriminator == "number" and field.data_type.format == "epoch-seconds"
						if is_time then field.data_type = time("http-date") end
					elseif prefix then
						reply.headers[#reply.headers + 1] = { field = field.name, name = prefix, discriminator = "headers", style = "simple", is_exploded = false }
						field.data_type = any_fields(types.text())
					elseif how["smithy.api#httpPayload"] ~= nil then
						reply.field = field.name
						if is_blob(member) then
							field.data_type = BYTES
							is_in_parts = true
						end
						-- The body is that field, and not the whole record.
						reply.type = field.data_type
					end
				end
			end
		elseif is_query then
			local is_ec2 = protocol == "ec2Query"
			route.body = { media = "application/x-www-form-urlencoded", type = { discriminator = "record", fields = takes, additional_fields_type = nil }, write = function(value)
				local parts = { "Action=" .. http.percent_encode(name), "Version=" .. http.percent_encode(version) }
				--: is(parts, List(String))
				local function add(before, one, type_)
					--: is(before, String)
					--: is(one, Json)
					--: is(type_, Type)
					--: returns()
					local own = types.flat(type_, names)
					local record, listed = types.as_record(own), types.as_list(own)
					local fields, items = fields_of(one), items_of(one)
					if fields then
						for _, key in ipairs(sorted(fields)) do
							local field = record and types.field(record, key)
							local marked = field and field.xml
							local called = marked and marked.name or key
							if is_ec2 then called = called:sub(1, 1):upper() .. called:sub(2) end
							local where = before == "" and called or before .. "." .. called
							local item = fields[key]
							if item ~= nil then
								local is_list = items_of(item) ~= nil
								if is_list and not is_ec2 and not (marked and marked.is_flat) then where = where .. "." .. (marked and marked.item or "member") end
								add(where, item, field and field.data_type or types.anything(""))
							end
						end
					elseif items then
						for i, item in ipairs(items) do add(before .. "." .. i, item, listed and listed.element_type or types.anything("")) end
					else parts[#parts + 1] = http.percent_encode(before) .. "=" .. http.percent_encode(xml_values.word(one)) end
				end
				add("", value, { discriminator = "record", fields = takes, additional_fields_type = nil })
				return table.concat(parts, "&")
			end }
			if not is_ec2 then reply.inside = name .. "Result" end
		else
			route.headers = { { "X-Amz-Target", short(service_id) .. "." .. name } }
			route.body = { media = "application/x-amz-json-" .. (protocol:gsub("^awsJson", ""):gsub("_", ".")), type = { discriminator = "record", fields = takes, additional_fields_type = nil }, write = json.serialize }
		end
		-- The payload is the answer's body, but what the operation gives is the whole record.
		route.answers = { reply }
		local paging = fields_of(marks["smithy.api#paginated"])
		if paging then
			local given, taken_from = text_of(paging.inputToken or service_paging.inputToken), text_of(paging.outputToken or service_paging.outputToken)
			if given and taken_from then route.paging = { given = given, found = taken_from } end
		end
		list[name] = route
		local method_effect = route.method == "GET" and "none" or route.method == "HEAD" and "none" or route.method == "PUT" and "once" or route.method == "DELETE" and "once" or "unknown"
		operations[#operations + 1] = { name = name, about = plain(text_of(marks["smithy.api#documentation"])), takes = { discriminator = "record", fields = takes, additional_fields_type = nil }, gives = gives,
			effect = marks["smithy.api#readonly"] ~= nil and "none" or marks["smithy.api#idempotent"] ~= nil and "once" or is_rest and method_effect or "unknown",
			is_in_parts = is_in_parts, is_old = marks["smithy.api#deprecated"] ~= nil }
	end
	finish_names()

	-- Those that it says are over by themselves, such as too many requests.
	local is_passing = {}
	--: is(is_passing, Set(String))
	for id, one in pairs(shapes) do
		if traits(fields_of(one) or NONE)["smithy.api#retryable"] ~= nil then is_passing[short(id)] = true end
	end

	local function failure(head, body)
		--: is(head, http.ResponseHead)
		--: is(body, String)
		--: returns(Optional(services.CallOutcome))
		local code, why = head.headers["x-amzn-errortype"], ""
		local value = { discriminator = "null" }
		--: is(value, Json)
		if body:find("^%s*<") then
			local element = xml.read(body)
			if element then
				value = xml_values.free(element)
				-- <Error>, <ErrorResponse><Error> or <Response><Errors><Error>.
				local errors = xml.child(element, "Errors") or element
				local own = xml.child(errors, "Error") or element
				local said, text = xml.child(own, "Code"), xml.child(own, "Message")
				if said then code = xml.text(said) end
				if text then why = xml.text(text) end
			end
		else
			local read = json.parse(body, 64)
			local fields = fields_of(read)
			if fields and read ~= nil then
				value = read
				code = code or text_of(fields.__type) or text_of(fields.code)
				why = text_of(fields.message) or text_of(fields.Message) or ""
			end
		end
		if not code then return nil end
		-- "namespace#Code:http://..."
		local name = code:gsub(":.*", ""):gsub("^.*#", "")
		if is_passing[name] then return { discriminator = "not now", error_message = name .. ": " .. why, after_ms = nil } end
		return { discriminator = "refused", code = name, error_message = why, value = value }
	end
	local title = text_of(own_traits["smithy.api#title"])
	return { service_description = { name = title or short(service_id), description = plain(text_of(own_traits["smithy.api#documentation"])), operations = operations, names = names, gaps = gaps }, routes = list,
		signs_as = text_of((fields_of(own_traits["aws.auth#sigv4"]) or NONE).name), failure = failure }
end

return M
