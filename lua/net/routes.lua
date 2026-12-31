-- Services whose operations are requests over HTTP: OpenAPI, Google's discovery documents and AWS's models all come down to this.
-- They say where each argument goes and what the answers are; this makes the request and reads the answer.
--
--   routes.connect(tools, reach, service_description, list, options) -> a Connection (net.service)
--     tools: net.http's, with now_unix_seconds. service_description: a Service. list: a Route for each of its operations, by name
--     options: { base, sign, headers, silent_ms, failure }: base: what every path begins with, "" for nothing. headers: sent with every request, such as
--       { "User-Agent", ... }. sign(request, keys) -> the request to send instead, or nil and why there is none: it adds what proves who
--       is asking, and is the only one who knows it. keys: which kinds of proof the operation takes, each a list of names that are all needed
--       silent_ms: net.http's. failure(head, body): what an answer that isn't 2xx means, if the service has its own way to say it; nil: as usual
--   routes.request(route, arguments, names, base) -> a Request (net.http). An error if it can't be written
--   Route: { method, path, places, body, answers, keys, headers }. path: with "{name}" for a parameter, "{name+}" for one that keeps its "/"
--   Place: { field, name, is, style, is_exploded, media }: is: "path", "query", "header", "cookie", or "headers": a record whose
--     fields are headers that begin with `name`. style: as in OpenAPI 3.1, section 4.8.12.4. media: how the value itself is written, if not by a style
--   Body: { field, media, type, xml, write }: field: the argument that is the body; nil: all arguments that have no place, together. xml: the name
--     of its element. write(value) -> the text, if none of the usual ways fits
--   Reply: { status, media, type, field, headers, inside }: status: "200", "2XX" or "default". field, headers: if the answer is a record of its own,
--     where in it the body and the headers go. inside: the XML element that has it, if it isn't the outermost
local http = require("net.http")
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")
local xml = require("net.xml")
local xml_values = require("net.xml_values")

local M = {}

--: local Json = json.Json
--: Place = { field = String, name = String, discriminator = OneOf("path", "query", "header", "cookie", "headers"), style = String, is_exploded = Boolean, media = Optional(String) }
--: XmlName = { name = String, space = String }
--: Body = { field = Optional(String), media = String, type = types.Type, xml = Optional(XmlName), write = Optional(Function({ Json }, { String })) }
--: Reply = { status = String, media = String, type = types.Type, field = Optional(String), headers = List(Place), inside = Optional(String) }
--: Route = { method = String, path = String, places = List(Place), body = Optional(Body), answers = List(Reply), keys = List(List(String)), headers = List(http.HeaderField), paging = Optional(Paging) }
-- What an answer has in `found` is `given` in the next request. A "." leads into a record.
--: Paging = { given = String, found = String }
--: Routes = Map(String, Route)
--: Sign = Function({ http.ClientRequest, List(List(String)) }, { Optional(http.ClientRequest), Optional(String) })
--: Options = { base = String, sign = Optional(Sign), headers = List(http.HeaderField), failure = Optional(Function({ http.ResponseHead, String }, { Optional(services.CallOutcome) })), silent_ms = Optional(Number) }
--: HttpServiceDependencies = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.ContentDecoder }) }
--: extends(HttpServiceDependencies, http.HttpClientDependencies)

-- What is kept of an answer that nobody hears in parts (bytes).
local MOST = 256 * 1024 * 1024
-- What may be in a path or a query as it is (RFC 3986): "!$&'()*+,;=:@" could, but not every server knows.
local KEPT_IN_PATH = "/"

local word, sorted = xml_values.word, schema.sorted

local function is_json(media)
	--: is(media, String)
	--: returns(Boolean)
	return media:find("^application/json") ~= nil or media:find("[+/]json$") ~= nil or media:find("[+/]json;") ~= nil
end
local function is_xml(media)
	--: is(media, String)
	--: returns(Boolean)
	return media:find("[+/]xml$") ~= nil or media:find("[+/]xml;") ~= nil
end
local function is_stream(media)
	--: is(media, String)
	--: returns(Boolean)
	return media:find("^text/event%-stream") ~= nil or media:find("ndjson") ~= nil or media:find("jsonl") ~= nil or media:find("json%-seq") ~= nil or media:find("stream%+json") ~= nil
end
M.is_stream = is_stream

-- A parameter as its style writes it: a list of { name, value }, already escaped. For all but "form" and the like only one, whose name is "".
local function styled(place, value)
	--: is(place, Place)
	--: is(value, Json)
	--: returns(List(http.HeaderField))
	local function escape(text)
		--: is(text, String)
		--: returns(String)
		return place.discriminator == "header" and text or http.percent_encode(text)
	end
	local style, name = place.style, http.percent_encode(place.name, "[]$")
	local media = place.media
	if media then
		local text = is_json(media) and json.serialize(value) or word(value)
		return { { name, escape(text) } }
	end
	local items, fields = schema.items(value), schema.fields(value)
	local separator = ","
	if style == "spaceDelimited" then separator = "%20" elseif style == "pipeDelimited" then separator = "%7C" elseif style == "tabDelimited" then separator = "%09" end
	local pairs_of = {}
	--: is(pairs_of, List(http.HeaderField))
	local is_form = style == "form" or separator ~= "," or style == "deepObject"
	if items then
		local parts = {}
		--: is(parts, List(String))
		for _, item in ipairs(items) do
			parts[#parts + 1] = escape(word(item))
			pairs_of[#pairs_of + 1] = { name, escape(word(item)) }
		end
		if is_form and place.is_exploded or style == "deepObject" then return pairs_of end
		if style == "label" then return { { "", "." .. table.concat(parts, place.is_exploded and "." or ",") } } end
		if style == "matrix" then
			if place.is_exploded then
				for i, part in ipairs(parts) do parts[i] = ";" .. name .. "=" .. part end
				return { { "", table.concat(parts) } }
			end
			return { { "", ";" .. name .. "=" .. table.concat(parts, ",") } }
		end
		return { { name, table.concat(parts, separator) } }
	elseif fields then
		local parts, joined = {}, {}
		--: is(parts, List(String)); is(joined, List(String))
		local function deep(before, inner)
			--: is(before, String)
			--: is(inner, Json)
			--: returns()
			local own, list = schema.fields(inner), schema.items(inner)
			if own then for _, key in ipairs(sorted(own)) do deep(before .. "[" .. http.percent_encode(key) .. "]", own[key] or false) end
			elseif list then for _, one in ipairs(list) do pairs_of[#pairs_of + 1] = { before, escape(word(one)) } end
			else pairs_of[#pairs_of + 1] = { before, escape(word(inner)) } end
		end
		if style == "deepObject" then
			deep(name, value)
			return pairs_of
		end
		for _, key in ipairs(sorted(fields)) do
			local said = escape(word(fields[key] or false))
			parts[#parts + 1] = escape(key) parts[#parts + 1] = said
			joined[#joined + 1] = escape(key) .. "=" .. said
			pairs_of[#pairs_of + 1] = { http.percent_encode(key, "[]$"), said }
		end
		if is_form and place.is_exploded then return pairs_of end
		if style == "label" then return { { "", "." .. (place.is_exploded and table.concat(joined, ".") or table.concat(parts, ",")) } } end
		if style == "matrix" then return { { "", place.is_exploded and ";" .. table.concat(joined, ";") or ";" .. name .. "=" .. table.concat(parts, ",") } } end
		return { { name, place.is_exploded and table.concat(joined, ",") or table.concat(parts, separator) } }
	end
	local text = escape(word(value))
	if style == "label" then text = "." .. text elseif style == "matrix" then text = ";" .. name .. "=" .. text end
	return { { name, text } }
end

-- A form's parts can hold anything but their own boundary, which has to be one that is in none of them.
local function multipart(value, record, names)
	--: is(value, Json)
	--: is(record, Optional(types.Record))
	--: is(names, types.Names)
	--: returns(String, String)
	local parts = {}
	--: is(parts, List(String))
	local fields = schema.fields(value) or error("a form is a record", 0)
	for _, name in ipairs(sorted(fields)) do
		local field = record and types.field(record, name)
		local own = field and types.flat(field.data_type, names) or types.anything("")
		local list = types.as_list(own)
		local item = fields[name]
		if item == nil then continue end
		local is_file = own.discriminator == "bytes"
		if list then is_file = types.flat(list.element_type, names).discriminator == "bytes" end
		for _, one in ipairs(list and schema.items(item) or { item }) do
			local quoted = name:gsub('["\r\n]', "_")
			local head = 'Content-Disposition: form-data; name="' .. quoted .. '"'
			if is_file then head = head .. '; filename="' .. quoted .. '"\r\nContent-Type: application/octet-stream'
			elseif type(one) == "table" then head = head .. "\r\nContent-Type: application/json" end
			parts[#parts + 1] = head .. "\r\n\r\n" .. word(one)
		end
	end
	local whole = table.concat(parts)
	local boundary, count = "part", 0
	while whole:find(boundary .. count, 1, true) do count = count + 1 end
	boundary = boundary .. count
	return "--" .. boundary .. "\r\n" .. table.concat(parts, "\r\n--" .. boundary .. "\r\n") .. "\r\n--" .. boundary .. "--\r\n", boundary
end

function M.request(route, arguments, names, base)
	--: is(route, Route)
	--: is(arguments, services.Arguments)
	--: is(names, types.Names)
	--: is(base, String)
	--: returns(http.ClientRequest)
	local path, query, headers, cookies, is_placed = route.path, {}, {}, {}, {}
	--: is(query, List(String)); is(headers, List(http.HeaderField)); is(cookies, List(String)); is(is_placed, Set(String))
	for _, header in ipairs(route.headers) do headers[#headers + 1] = header end
	for _, place in ipairs(route.places) do
		is_placed[place.field] = true
		local value = arguments[place.field]
		if value == nil then
			if place.discriminator == "path" then error(place.field .. " is missing", 0) end
			continue
		end
		if place.discriminator == "headers" then
			local fields = schema.fields(value) or arguments
			for _, name in ipairs(sorted(fields)) do headers[#headers + 1] = { place.name .. name, word(fields[name] or "") } end
			continue
		end
		local written = styled(place, value)
		if place.discriminator == "path" then
			local first = written[1]
			local text = first and first[2] or ""
			-- An empty one would be another path.
			if text == "" then error(place.field .. " is empty", 0) end
			local whole = "{" .. place.name .. "}"
			local at = path:find(whole, 1, true)
			if not at then
				whole = "{" .. place.name .. "+}"
				at = path:find(whole, 1, true)
				text = http.percent_encode(word(value), KEPT_IN_PATH)
			end
			-- As something of its own, "." and ".." would lead elsewhere.
			if text == "." or text == ".." then text = text:gsub("%.", "%%2E") end
			while at do
				path = path:sub(1, at - 1) .. text .. path:sub(at + #whole)
				at = path:find(whole, at + #text, true)
			end
		elseif place.discriminator == "query" then
			for _, one in ipairs(written) do query[#query + 1] = one[1] .. "=" .. one[2] end
		elseif place.discriminator == "header" then
			for _, one in ipairs(written) do headers[#headers + 1] = { place.name, one[2] } end
		else
			for _, one in ipairs(written) do cookies[#cookies + 1] = one[1] .. "=" .. one[2] end
		end
	end
	if #cookies > 0 then headers[#headers + 1] = { "Cookie", table.concat(cookies, "; ") } end
	local text, body = "", route.body
	if body then
		local value = nil
		--: is(value, Optional(Json))
		if body.field then value = arguments[body.field]
		else
			local rest = {}
			--: is(rest, services.Arguments)
			for name, each in pairs(arguments) do
				if not is_placed[name] then rest[name] = each end
			end
			value = { discriminator = "object", fields = rest }
		end
		if value ~= nil then
			local media, own = body.media, types.flat(body.type, names)
			local own_way = body.write
			if own_way then text = own_way(value)
			elseif is_json(media) then text = json.serialize(value)
			elseif media:find("^application/x%-www%-form%-urlencoded") then
				local parts = {}
				--: is(parts, List(String))
				local place = { field = "", name = "", discriminator = "query", style = "form", is_exploded = true, media = nil }
				--: is(place, Place)
				local fields = schema.fields(value) or error("a form is a record", 0)
				for _, name in ipairs(sorted(fields)) do
					place.name = name
					place.style = schema.fields(fields[name]) and "deepObject" or "form"
					for _, one in ipairs(styled(place, fields[name] or false)) do parts[#parts + 1] = one[1] .. "=" .. one[2] end
				end
				text = table.concat(parts, "&")
			elseif media:find("^multipart/") then
				local boundary
				text, boundary = multipart(value, types.as_record(own), names)
				media = "multipart/form-data; boundary=" .. boundary
			elseif is_xml(media) then
				local called = body.xml or { name = body.type.discriminator == "named" and body.type.name or "root", space = "" }
				text = type(value) == "string" and own.discriminator ~= "record" and value or xml.write(xml_values.write(value, body.type, names, called.name, called.space))
			else text = word(value) end
			local is_said = false
			for _, header in ipairs(headers) do if header[1]:lower() == "content-type" then is_said = true end end
			if not is_said then headers[#headers + 1] = { "Content-Type", media } end
		end
	end
	-- What follows a "#" is never sent (RFC 9110, section 4.2.5). Some descriptions tell operations with the same path apart by it.
	local target = base .. path:gsub("#.*", "")
	if target:sub(1, 1) ~= "/" then target = "/" .. target end
	if #query > 0 then target = target .. (target:find("?", 1, true) and "&" or "?") .. table.concat(query, "&") end
	return { method = route.method, target = target, headers = headers, body = text }
end

local function reply_for(route, status, media)
	--: is(route, Route)
	--: is(status, Number)
	--: is(media, String)
	--: returns(Optional(Reply))
	local own = media:match("^[^;%s]*") or media
	local best, points = nil, 0
	--: is(best, Optional(Reply))
	for _, each in ipairs(route.answers) do
		local score = each.status == ("%d"):format(status) and 8 or each.status:upper() == ("%dXX"):format(math.floor(status / 100)) and 4 or each.status == "default" and 2 or 0
		if score > 0 and each.media:lower():match("^[^;%s]*") == own:lower() then score = score + 1 end
		if score > points then best, points = each, score end
	end
	return best
end

-- The body as a value, and what is odd about it.
local function read_body(text, media, reply, names)
	--: is(text, String)
	--: is(media, String)
	--: is(reply, Optional(Reply))
	--: is(names, types.Names)
	--: returns(Json, List(String))
	local notes = {}
	--: is(notes, List(String))
	local own = reply and reply.type or types.anything("the description has no such answer")
	local nothing = { discriminator = "null" }
	--: is(nothing, Json)
	-- What is only carried stays as it is, whatever is in it: a file can be JSON as well.
	if types.flat(own, names).discriminator == "bytes" then return text, notes end
	if text == "" then return nothing, notes end
	if not reply then notes[#notes + 1] = "the description has no such answer" end
	local result = text
	--: is(result, Json)
	if is_json(media) then
		local value, why = json.parse(text, 256)
		if value == nil then return text, { "not JSON, though it says so: " .. (why or "") } end
		result = value
	elseif is_xml(media) then
		local element, why = xml.read(text)
		if not element then return text, { "not XML, though it says so: " .. (why or "") } end
		local inside = reply and reply.inside
		result = xml_values.read(inside and xml.child(element, inside) or element, own, names)
	elseif media:find("^application/x%-www%-form%-urlencoded") then
		local fields = {}
		--: is(fields, services.Arguments)
		for key, value in text:gmatch("([^&=]+)=?([^&]*)") do fields[http.percent_decode((key:gsub("+", " ")))] = http.percent_decode((value:gsub("+", " "))) end
		result = { discriminator = "object", fields = fields }
	end
	if reply then
		for _, problem in ipairs(types.validate_value(result, own, names)) do notes[#notes + 1] = problem end
	end
	return result, notes
end

-- What one item of a stream is, as JSON if it is some.
local function item_of(text)
	--: is(text, String)
	--: returns(Json)
	local value = json.parse(text, 256)
	if value == nil then return text end
	return value
end

-- Takes a body apart that has an end only when the service wants one. push(data): emit(value, name, id) for each whole item.
--: Emit = Function({ Json, Optional(String), Optional(String) }, {})
function M.items(media, emit)
	--: is(media, String)
	--: is(emit, Emit)
	--: returns(Function({ String }, {}))
	local rest = ""
	if not media:find("^text/event%-stream") then
		return function(data)
			--: is(data, String)
			rest = rest .. data
			while true do
				local line, at = rest:match("^\30?([^\n]*)\n()")
				if not line or not at then return end
				rest = rest:sub(at)
				if line:find("%S") then emit(item_of(line)) end
			end
		end
	end
	-- The HTML Standard, section 9.2.6.
	local lines, name, id = {}, nil, nil
	--: is(lines, List(String)); is(name, Optional(String)); is(id, Optional(String))
	return function(data)
		--: is(data, String)
		rest = rest .. data
		while true do
			local line, at = rest:match("^([^\r\n]*)\r?\n()")
			if not line or not at then return end
			rest = rest:sub(at)
			if line == "" then
				if #lines > 0 then emit(item_of(table.concat(lines, "\n")), name, id) end
				lines, name = {}, nil
			else
				local field, value = line:match("^([^:]*):? ?(.*)$")
				if field == "data" then lines[#lines + 1] = value or "" elseif field == "event" then name = value elseif field == "id" then id = value end
			end
		end
	end
end

-- "/items?page=2" as arguments, for the parameters of the route that it changes.
local function arguments_of(target, route, before)
	--: is(target, String)
	--: is(route, Route)
	--: is(before, services.Arguments)
	--: returns(services.Arguments)
	local result = {}
	--: is(result, services.Arguments)
	for name, value in pairs(before) do result[name] = value end
	for key, value in (target:match("%?([^#]*)") or ""):gmatch("([^&=]+)=?([^&]*)") do
		key, value = http.percent_decode(key), http.percent_decode((value:gsub("+", " ")))
		for _, place in ipairs(route.places) do
			if place.discriminator == "query" and place.name == key and schema.items(result[place.field]) == nil then
				result[place.field] = type(before[place.field]) == "number" and tonumber(value) or tonumber(value) and before[place.field] == nil and tonumber(value) or value
			end
		end
	end
	return result
end

function M.connect(tools, reach, service_description, list, options)
	--: is(tools, HttpServiceDependencies)
	--: is(reach, streams.Connector)
	--: is(service_description, services.Service)
	--: is(list, Routes)
	--: is(options, Options)
	--: returns(services.Connection)
	local names = service_description.names

	local function call(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		--: returns(services.Call)
		local is_over, was_sent = false, false
		local stop_request = nil
		--: is(stop_request, Optional(Function({}, { Boolean })))
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if is_over then return end
			is_over = true
			hearing.on_ended(outcome)
		end
		local handle = { cancel = function()
			if is_over then return end
			if stop_request then was_sent = stop_request() end
			finish({ discriminator = "stopped", was_sent = was_sent })
		end }
		--: is(handle, services.Call)
		-- Told of only once the caller has the Call.
		local function later(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns(services.Call)
			tools.schedule(function() finish(outcome) end, tools.now_ms())
			return handle
		end
		local route = list[name]
		local problems = services.check_arguments(service_description, name, arguments)
		if problems or not route then return later({ discriminator = "wrong", problems = problems or { "there is no " .. name } }) end
		local worked, request_or_why = pcall(function() return M.request(route, arguments, names, options.base) end)
		if not worked then return later({ discriminator = "wrong", problems = { request_or_why } }) end
		local request = request_or_why
		request.idle_timeout_ms = options.silent_ms
		for _, header in ipairs(options.headers) do request.headers[#request.headers + 1] = header end
		local has_accept = false
		for _, header in ipairs(request.headers) do if header[1]:lower() == "accept" then has_accept = true end end
		if not has_accept then
			local wanted, is_there = {}, {}
			--: is(wanted, List(String)); is(is_there, Set(String))
			for _, reply in ipairs(route.answers) do
				if reply.media ~= "" and not is_there[reply.media] then wanted[#wanted + 1] = reply.media is_there[reply.media] = true end
			end
			local accept = { "Accept", #wanted > 0 and table.concat(wanted, ", ") or "*/*" }
			--: is(accept, http.HeaderField)
			request.headers[#request.headers + 1] = accept
		end
		if options.sign then
			local signed, why = options.sign(request, route.keys)
			if not signed then return later({ discriminator = "wrong", problems = { why or "it can't be signed" } }) end
			request = signed
		end
		local head, parts, size, items, collected = nil, {}, 0, nil, {}
		--: is(head, Optional(http.ResponseHead)); is(parts, List(String)); is(items, Optional(Function({ String }, {}))); is(collected, List(Json))
		local is_success, is_carried, media, on_part = false, false, "", hearing.on_partial_result
		stop_request = http.send_request(tools, reach, request, {
			on_upload_progress = function(done, all) if hearing.progress then hearing.progress(done, all) end end,
			on_head = function(got)
				head = got
				is_success = got.status >= 200 and got.status < 300
				media = got.headers["content-type"] or ""
				local reply = reply_for(route, got.status, media)
				is_carried = reply ~= nil and types.flat(reply.type, names).discriminator == "bytes"
				if is_success and is_stream(media) and not is_carried then
					items = M.items(media, function(value)
						if on_part then on_part(value) else collected[#collected + 1] = value end
					end)
				end
			end,
			on_body_bytes = function(piece)
				if is_over then return end
				size = size + #piece
				if is_success and hearing.progress then hearing.progress(size, tonumber((head and head.headers["content-length"]) or "")) end
				if items then return items(piece) end
				local is_plain = is_carried or not is_json(media) and not is_xml(media)
				if is_success and is_plain and on_part then return on_part(piece) end
				if size > MOST then
					if stop_request then stop_request() end
					return finish({ discriminator = "broken", error_message = "an answer larger than " .. MOST .. " bytes" })
				end
				parts[#parts + 1] = piece
			end,
			on_ended = function(ending)
				if is_over then return end
				if ending.discriminator == "unreachable" then return finish({ discriminator = "not now", error_message = ending.error_message }) end
				if ending.discriminator == "invalid" then return finish({ discriminator = "broken", error_message = ending.error_message }) end
				local got = head
				if ending.discriminator == "interrupted" or not got then return finish({ discriminator = "unclear", error_message = ending.error_message }) end
				local status, headers = got.status, got.headers
				if items then return finish({ discriminator = "answer", value = { discriminator = "list", items = collected }, notes = {} }) end
				local reply = reply_for(route, status, media)
				local value, notes = read_body(table.concat(parts), media, reply, names)
				if is_success then
					-- An answer that is more than a body.
					if reply and (reply.field or #reply.headers > 0) then
						local fields = {}
						--: is(fields, services.Arguments)
						-- Where the body is one of the fields, the type of the whole is the operation's.
						local own = services.operation(service_description, name)
						local typed = types.as_record(types.flat(reply.type, names)) or own and types.as_record(types.flat(own.gives, names))
						if reply.field then fields[reply.field] = value else for key, one in pairs(schema.fields(value) or {}) do fields[key] = one end end
						for _, place in ipairs(reply.headers) do
							local said = headers[place.name:lower()]
							if place.discriminator == "headers" then
								local found = {}
								--: is(found, services.Arguments)
								for key, one in pairs(headers) do
									if key:sub(1, #place.name) == place.name:lower() then found[key:sub(#place.name + 1)] = one end
								end
								fields[place.field] = { discriminator = "object", fields = found }
							elseif said then
								local field = typed and types.field(typed, place.field)
								fields[place.field] = field and xml_values.read_word(said, types.flat(field.data_type, names)) or said
							end
						end
						local whole = { discriminator = "object", fields = fields }
						--: is(whole, Json)
						value = whole
					end
					local following, paging = http.parse_link_header(headers.link or "").next, route.paging
					if paging then
						local token = value
						--: is(token, Optional(Json))
						for part in paging.found:gmatch("[^%.]+") do
							--: is(part, String)
							token = (schema.fields(token) or {})[part]
						end
						local is_there = token ~= nil and token ~= "" and (type(token) ~= "table" or token.discriminator ~= "null")
						if is_there and token ~= nil then
							local more = {}
							--: is(more, services.Arguments)
							for key, one in pairs(arguments) do more[key] = one end
							more[paging.given] = token
							return finish({ discriminator = "answer", value = value, notes = notes, more = more })
						end
					end
					return finish({ discriminator = "answer", value = value, notes = notes, more = following and arguments_of(following, route, arguments) or nil })
				end
				if status == 429 or status == 503 or status == 408 or status == 425 then
					return finish({ discriminator = "not now", error_message = status .. " " .. got.reason, after_ms = http.retry_after_ms_from_headers(headers, tools.now_unix_seconds()) })
				end
				if options.failure then
					local own = options.failure(got, table.concat(parts))
					if own then return finish(own) end
				end
				-- Something in between didn't get an answer from the service itself.
				if status == 502 or status == 504 then return finish({ discriminator = "unclear", error_message = status .. " " .. got.reason }) end
				local reason = got.reason
				local said = schema.fields(value)
				for _, key in ipairs({ "message", "detail", "title", "error_description", "error" }) do
					local text = said and schema.text(said[key])
					if text then reason = text break end
				end
				if headers.location then reason = reason .. " (it's at " .. headers.location .. ")" end
				finish({ discriminator = "refused", code = tostring(status), error_message = reason, value = value })
			end,
		})
		return handle
	end
	return { service_description = service_description, call = call }
end

return M
