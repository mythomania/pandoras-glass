-- Services whose operations are requests over HTTP: OpenAPI, Google's discovery documents and AWS's models all come down to this.
-- They say where each argument goes and what the answers are; this makes the request and reads the answer.
--
--   routes.connect(tools, reach, about, list, options) -> a Connection (net.service)
--     tools: net.http's, with unix_time. about: a Service. list: a Route for each of its operations, by name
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
local types = require("net.types")
local xml = require("net.xml")
local xml_values = require("net.xml_values")

local M = {}

--: local Json = json.Json
--: Place = { field = String, name = String, is = OneOf("path", "query", "header", "cookie", "headers"), style = String, is_exploded = Boolean, media = Optional(String) }
--: XmlName = { name = String, space = String }
--: Body = { field = Optional(String), media = String, type = types.Type, xml = Optional(XmlName), write = Optional(Function({ Json }, { String })) }
--: Reply = { status = String, media = String, type = types.Type, field = Optional(String), headers = List(Place), inside = Optional(String) }
--: Route = { method = String, path = String, places = List(Place), body = Optional(Body), answers = List(Reply), keys = List(List(String)), headers = List(http.Header), paging = Optional(Paging) }
-- What an answer has in `found` is `given` in the next request. A "." leads into a record.
--: Paging = { given = String, found = String }
--: Routes = Map(String, Route)
--: Sign = Function({ http.Request, List(List(String)) }, { Optional(http.Request), Optional(String) })
--: Options = { base = String, sign = Optional(Sign), headers = List(http.Header), failure = Optional(Function({ http.Head, String }, { Optional(services.Outcome) })), silent_ms = Optional(Number) }
--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { http.Decoder }) }
--: extends(Tools, http.Tools)

-- What is kept of an answer that nobody hears in parts (bytes).
local MOST = 256 * 1024 * 1024
-- What may be in a path or a query as it is (RFC 3986): "!$&'()*+,;=:@" could, but not every server knows.
local KEPT_IN_PATH = "/"

local word, sorted = xml_values.word, schema.sorted

local function is_json(media)
	--: is(media, String)
	return media:find("^application/json") ~= nil or media:find("[+/]json$") ~= nil or media:find("[+/]json;") ~= nil
end
local function is_xml(media)
	--: is(media, String)
	return media:find("[+/]xml$") ~= nil or media:find("[+/]xml;") ~= nil
end
local function is_stream(media)
	--: is(media, String)
	return media:find("^text/event%-stream") ~= nil or media:find("ndjson") ~= nil or media:find("jsonl") ~= nil or media:find("json%-seq") ~= nil or media:find("stream%+json") ~= nil
end
M.is_stream = is_stream

-- A parameter as its style writes it: a list of { name, value }, already escaped. For all but "form" and the like only one, whose name is "".
local function styled(place, value)
	--: is(place, Place)
	--: is(value, Json)
	local function escape(text)
		--: is(text, String)
		return place.is == "header" and text or http.escape(text)
	end
	local style, name = place.style, http.escape(place.name, "[]$")
	local media = place.media
	if media then
		local text = is_json(media) and json.write(value) or word(value)
		return { { name, escape(text) } }
	end
	local items, fields = schema.items(value), schema.fields(value)
	local separator = ","
	if style == "spaceDelimited" then separator = "%20" elseif style == "pipeDelimited" then separator = "%7C" elseif style == "tabDelimited" then separator = "%09" end
	local pairs_of = {}
	--: is(pairs_of, List(http.Header))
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
			local own, list = schema.fields(inner), schema.items(inner)
			if own then for _, key in ipairs(sorted(own)) do deep(before .. "[" .. http.escape(key) .. "]", own[key] or false) end
			elseif list then for _, one in ipairs(list) do pairs_of[#pairs_of + 1] = { before, escape(word(one)) } end
			else pairs_of[#pairs_of + 1] = { before, escape(word(inner)) } end
		end
		--: is_function(deep, { String, Json }, {})
		if style == "deepObject" then
			deep(name, value)
			return pairs_of
		end
		for _, key in ipairs(sorted(fields)) do
			local said = escape(word(fields[key] or false))
			parts[#parts + 1] = escape(key) parts[#parts + 1] = said
			joined[#joined + 1] = escape(key) .. "=" .. said
			pairs_of[#pairs_of + 1] = { http.escape(key, "[]$"), said }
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
--: is_function(styled, { Place, Json }, { List(http.Header) })

-- A form's parts can hold anything but their own boundary, which has to be one that is in none of them.
local function multipart(value, record, names)
	--: is(value, Json)
	--: is(record, Optional(types.Record))
	--: is(names, types.Names)
	local parts = {}
	--: is(parts, List(String))
	local fields = schema.fields(value) or error("a form is a record", 0)
	for _, name in ipairs(sorted(fields)) do
		local field = record and types.field(record, name)
		local own = field and types.flat(field.type, names) or types.anything("")
		local list = types.as_list(own)
		local item = fields[name]
		if item == nil then continue end
		local is_file = own.is == "bytes"
		if list then is_file = types.flat(list.of, names).is == "bytes" end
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
--: is_function(multipart, { Json, Optional(types.Record), types.Names }, { String, String })

function M.request(route, arguments, names, base)
	--: is(route, Route)
	--: is(arguments, services.Arguments)
	--: is(names, types.Names)
	--: is(base, String)
	local path, query, headers, cookies, is_placed = route.path, {}, {}, {}, {}
	--: is(query, List(String)); is(headers, List(http.Header)); is(cookies, List(String)); is(is_placed, Set(String))
	for _, header in ipairs(route.headers) do headers[#headers + 1] = header end
	for _, place in ipairs(route.places) do
		is_placed[place.field] = true
		local value = arguments[place.field]
		if value == nil then
			if place.is == "path" then error(place.field .. " is missing", 0) end
			continue
		end
		if place.is == "headers" then
			local fields = schema.fields(value) or arguments
			for _, name in ipairs(sorted(fields)) do headers[#headers + 1] = { place.name .. name, word(fields[name] or "") } end
			continue
		end
		local written = styled(place, value)
		if place.is == "path" then
			local first = written[1]
			local text = first and first[2] or ""
			-- An empty one would be another path.
			if text == "" then error(place.field .. " is empty", 0) end
			local whole = "{" .. place.name .. "}"
			local at = path:find(whole, 1, true)
			if not at then
				whole = "{" .. place.name .. "+}"
				at = path:find(whole, 1, true)
				text = http.escape(word(value), KEPT_IN_PATH)
			end
			-- As something of its own, "." and ".." would lead elsewhere.
			if text == "." or text == ".." then text = text:gsub("%.", "%%2E") end
			while at do
				path = path:sub(1, at - 1) .. text .. path:sub(at + #whole)
				at = path:find(whole, at + #text, true)
			end
		elseif place.is == "query" then
			for _, one in ipairs(written) do query[#query + 1] = one[1] .. "=" .. one[2] end
		elseif place.is == "header" then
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
			value = { is = "object", fields = rest }
		end
		if value ~= nil then
			local media, own = body.media, types.flat(body.type, names)
			local own_way = body.write
			if own_way then text = own_way(value)
			elseif is_json(media) then text = json.write(value)
			elseif media:find("^application/x%-www%-form%-urlencoded") then
				local parts = {}
				--: is(parts, List(String))
				local place = { field = "", name = "", is = "query", style = "form", is_exploded = true, media = nil }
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
				local called = body.xml or { name = body.type.is == "named" and body.type.name or "root", space = "" }
				text = type(value) == "string" and own.is ~= "record" and value or xml.write(xml_values.write(value, body.type, names, called.name, called.space))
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
--: is_function(M.request, { Route, services.Arguments, types.Names, String }, { http.Request })

local function reply_for(route, status, media)
	--: is(route, Route)
	--: is(status, Number)
	--: is(media, String)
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
--: is_function(reply_for, { Route, Number, String }, { Optional(Reply) })

-- The body as a value, and what is odd about it.
local function read_body(text, media, reply, names)
	--: is(text, String)
	--: is(media, String)
	--: is(reply, Optional(Reply))
	--: is(names, types.Names)
	local notes = {}
	--: is(notes, List(String))
	local own = reply and reply.type or types.anything("the description has no such answer")
	local nothing = { is = "null" }
	--: is(nothing, Json)
	-- What is only carried stays as it is, whatever is in it: a file can be JSON as well.
	if types.flat(own, names).is == "bytes" then return text, notes end
	if text == "" then return nothing, notes end
	if not reply then notes[#notes + 1] = "the description has no such answer" end
	local result = text
	--: is(result, Json)
	if is_json(media) then
		local value, why = json.read(text, 256)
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
		for key, value in text:gmatch("([^&=]+)=?([^&]*)") do fields[http.unescape((key:gsub("+", " ")))] = http.unescape((value:gsub("+", " "))) end
		result = { is = "object", fields = fields }
	end
	if reply then
		for _, problem in ipairs(types.check(result, own, names)) do notes[#notes + 1] = problem end
	end
	return result, notes
end
--: is_function(read_body, { String, String, Optional(Reply), types.Names }, { Json, List(String) })

-- What one item of a stream is, as JSON if it is some.
local function item_of(text)
	--: is(text, String)
	local value = json.read(text, 256)
	if value == nil then return text end
	return value
end
--: is_function(item_of, { String }, { Json })

-- Takes a body apart that has an end only when the service wants one. push(data): emit(value, name, id) for each whole item.
--: Emit = Function({ Json, Optional(String), Optional(String) }, {})
function M.items(media, emit)
	--: is(media, String)
	--: is(emit, Emit)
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
--: is_function(M.items, { String, Emit }, { Function({ String }, {}) })

-- "/items?page=2" as arguments, for the parameters of the route that it changes.
local function arguments_of(target, route, before)
	--: is(target, String)
	--: is(route, Route)
	--: is(before, services.Arguments)
	local result = {}
	--: is(result, services.Arguments)
	for name, value in pairs(before) do result[name] = value end
	for key, value in (target:match("%?([^#]*)") or ""):gmatch("([^&=]+)=?([^&]*)") do
		key, value = http.unescape(key), http.unescape((value:gsub("+", " ")))
		for _, place in ipairs(route.places) do
			if place.is == "query" and place.name == key and schema.items(result[place.field]) == nil then
				result[place.field] = type(before[place.field]) == "number" and tonumber(value) or tonumber(value) and before[place.field] == nil and tonumber(value) or value
			end
		end
	end
	return result
end
--: is_function(arguments_of, { String, Route, services.Arguments }, { services.Arguments })

function M.connect(tools, reach, about, list, options)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(about, services.Service)
	--: is(list, Routes)
	--: is(options, Options)
	local names = about.names

	local function call(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		local is_over, was_sent = false, false
		local stop_request = nil
		--: is(stop_request, Optional(Function({}, { Boolean })))
		local function finish(outcome)
			--: is(outcome, services.Outcome)
			if is_over then return end
			is_over = true
			hearing.ended(outcome)
		end
		local handle = { stop = function()
			if is_over then return end
			if stop_request then was_sent = stop_request() end
			finish({ is = "stopped", was_sent = was_sent })
		end }
		--: is(handle, services.Call)
		-- Told of only once the caller has the Call.
		local function later(outcome)
			--: is(outcome, services.Outcome)
			tools.wake(function() finish(outcome) end, tools.now_ms())
			return handle
		end
		local route = list[name]
		local problems = services.checked(about, name, arguments)
		if problems or not route then return later({ is = "wrong", problems = problems or { "there is no " .. name } }) end
		local request, why = attempt(function() return M.request(route, arguments, names, options.base) end)
		if not request then return later({ is = "wrong", problems = { why or "" } }) end
		request.silent_ms = options.silent_ms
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
			--: is(accept, http.Header)
			request.headers[#request.headers + 1] = accept
		end
		if options.sign then
			request, why = options.sign(request, route.keys)
			if not request then return later({ is = "wrong", problems = { why or "it can't be signed" } }) end
		end
		local head, parts, size, items, collected = nil, {}, 0, nil, {}
		--: is(head, Optional(http.Head)); is(parts, List(String)); is(items, Optional(Function({ String }, {}))); is(collected, List(Json))
		local is_success, is_carried, media, on_part = false, false, "", hearing.part
		stop_request = http.ask(tools, reach, request, {
			sent = function(done, all) if hearing.progress then hearing.progress(done, all) end end,
			head = function(got)
				head = got
				is_success = got.status >= 200 and got.status < 300
				media = got.headers["content-type"] or ""
				local reply = reply_for(route, got.status, media)
				is_carried = reply ~= nil and types.flat(reply.type, names).is == "bytes"
				if is_success and is_stream(media) and not is_carried then
					items = M.items(media, function(value)
						if on_part then on_part(value) else collected[#collected + 1] = value end
					end)
				end
			end,
			body = function(piece)
				if is_over then return end
				size = size + #piece
				if is_success and hearing.progress then hearing.progress(size, tonumber((head and head.headers["content-length"]) or "")) end
				if items then return items(piece) end
				local is_plain = is_carried or not is_json(media) and not is_xml(media)
				if is_success and is_plain and on_part then return on_part(piece) end
				if size > MOST then
					if stop_request then stop_request() end
					return finish({ is = "broken", why = "an answer larger than " .. MOST .. " bytes" })
				end
				parts[#parts + 1] = piece
			end,
			ended = function(ending)
				if is_over then return end
				if ending.is == "unreachable" then return finish({ is = "not now", why = ending.why }) end
				if ending.is == "odd" then return finish({ is = "broken", why = ending.why }) end
				local got = head
				if ending.is == "cut" or not got then return finish({ is = "unclear", why = ending.why }) end
				local status, headers = got.status, got.headers
				if items then return finish({ is = "answer", value = { is = "list", items = collected }, notes = {} }) end
				local reply = reply_for(route, status, media)
				local value, notes = read_body(table.concat(parts), media, reply, names)
				if is_success then
					-- An answer that is more than a body.
					if reply and (reply.field or #reply.headers > 0) then
						local fields = {}
						--: is(fields, services.Arguments)
						-- Where the body is one of the fields, the type of the whole is the operation's.
						local own = services.operation(about, name)
						local typed = types.as_record(types.flat(reply.type, names)) or own and types.as_record(types.flat(own.gives, names))
						if reply.field then fields[reply.field] = value else for key, one in pairs(schema.fields(value) or {}) do fields[key] = one end end
						for _, place in ipairs(reply.headers) do
							local said = headers[place.name:lower()]
							if place.is == "headers" then
								local found = {}
								--: is(found, services.Arguments)
								for key, one in pairs(headers) do
									if key:sub(1, #place.name) == place.name:lower() then found[key:sub(#place.name + 1)] = one end
								end
								fields[place.field] = { is = "object", fields = found }
							elseif said then
								local field = typed and types.field(typed, place.field)
								fields[place.field] = field and xml_values.read_word(said, types.flat(field.type, names)) or said
							end
						end
						local whole = { is = "object", fields = fields }
						--: is(whole, Json)
						value = whole
					end
					local following, paging = http.links(headers.link or "").next, route.paging
					if paging then
						local token = value
						--: is(token, Optional(Json))
						for part in paging.found:gmatch("[^%.]+") do
							--: is(part, String)
							token = (schema.fields(token) or {})[part]
						end
						local is_there = token ~= nil and token ~= "" and (type(token) ~= "table" or token.is ~= "null")
						if is_there and token ~= nil then
							local more = {}
							--: is(more, services.Arguments)
							for key, one in pairs(arguments) do more[key] = one end
							more[paging.given] = token
							return finish({ is = "answer", value = value, notes = notes, more = more })
						end
					end
					return finish({ is = "answer", value = value, notes = notes, more = following and arguments_of(following, route, arguments) or nil })
				end
				if status == 429 or status == 503 or status == 408 or status == 425 then
					return finish({ is = "not now", why = status .. " " .. got.reason, after_ms = http.after_ms(headers, tools.unix_time()) })
				end
				if options.failure then
					local own = options.failure(got, table.concat(parts))
					if own then return finish(own) end
				end
				-- Something in between didn't get an answer from the service itself.
				if status == 502 or status == 504 then return finish({ is = "unclear", why = status .. " " .. got.reason }) end
				local reason = got.reason
				local said = schema.fields(value)
				for _, key in ipairs({ "message", "detail", "title", "error_description", "error" }) do
					local text = said and schema.text(said[key])
					if text then reason = text break end
				end
				if headers.location then reason = reason .. " (it's at " .. headers.location .. ")" end
				finish({ is = "refused", code = tostring(status), why = reason, value = value })
			end,
		})
		return handle
	end
	--: is_function(call, { String, services.Arguments, services.Hearing }, { services.Call })
	return { about = about, call = call }
end
--: is_function(M.connect, { Tools, streams.Reach, services.Service, Routes, Options }, { services.Connection })

return M
