-- News of a site: Atom (RFC 4287, by its own schema), RSS (by one written by hand, data/net/rss.added.rnc) and JSON Feed. Each as it is, in its own words;
-- which one it is, the answer says.
--
--   feeds.formats({ text, ... }) -> Formats, from the texts of schemas in RELAX NG's compact form
--   feeds.read(formats, text) -> what it is ("Atom feed", "RSS rss", "JSON feed", ...), value, notes; or nil and why not
--   feeds.connect(tools, reach, formats, path, options) -> a Connection. "read" gives { is, feed, etag, modified }, and with the last etag or modified, only
--     { discriminator = "same" } if nothing has changed. follow asks every `every_ms`, as a site can't say by itself that there's something new; it tells "changed"
--     with "feed" and the answer. A feed's own "ttl" and the site's "Retry-After" make it longer
local json = require("web.json")
local http = require("net.http")
local rnc = require("net.rnc")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")
local xml = require("net.xml")
local xml_values = require("net.xml_values")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.Type
--: Formats = { starts = List(rnc.Start), problems = List(String) }
--: Options = { headers = List(http.HeaderField), every_ms = Number }

local NO_NAMES, NONE = {}, {}
--: is(NO_NAMES, types.Names); is(NONE, Fields)
local ATOM = "http://www.w3.org/2005/Atom"
local MINUTE = 60 * 1000
-- After this many failures in a row, the pauses don't get longer anymore.
local MOST_DOUBLINGS = 6

-- https://www.jsonfeed.org/version/1.1/ has no schema either.
local TEXT, AUTHORS = { discriminator = "text" }, nil
--: is(TEXT, Type)
local function record(required, optional)
	--: is(required, Map(String, Type))
	--: is(optional, Map(String, Type))
	--: returns(Type)
	local fields = {}
	--: is(fields, List(types.Field))
	for name, own in pairs(required) do fields[#fields + 1] = { name = name, data_type = own, is_required = true } end
	for name, own in pairs(optional) do fields[#fields + 1] = { name = name, data_type = own, is_required = false } end
	table.sort(fields, function(a, b) return a.name < b.name end)
	return { discriminator = "record", fields = fields, additional_fields_type = types.anything("extensions begin with _") }
end
local function list(of)
	--: is(of, Type)
	--: returns(Type)
	return { discriminator = "list", element_type = of }
end
local AMOUNT = { discriminator = "number", is_integer = false }
--: is(AMOUNT, Type)
AUTHORS = list(record({}, { name = TEXT, url = TEXT, avatar = TEXT }))
local JSON_FEED = record({ version = TEXT, title = TEXT, items = list(record({ id = TEXT }, { url = TEXT, external_url = TEXT, title = TEXT, content_html = TEXT, content_text = TEXT, summary = TEXT, image = TEXT,
	banner_image = TEXT, date_published = TEXT, date_modified = TEXT, authors = AUTHORS, tags = list(TEXT), language = TEXT,
	attachments = list(record({ url = TEXT, mime_type = TEXT }, { title = TEXT, size_in_bytes = AMOUNT, duration_in_seconds = AMOUNT })) })) },
	{ home_page_url = TEXT, feed_url = TEXT, description = TEXT, user_comment = TEXT, next_url = TEXT, icon = TEXT, favicon = TEXT, authors = AUTHORS, language = TEXT, expired = { discriminator = "boolean" }, hubs = list(types.anything("a hub")) })

function M.formats(texts)
	--: is(texts, List(String))
	--: returns(Formats)
	local starts, problems = {}, {}
	--: is(starts, List(rnc.Start)); is(problems, List(String))
	for _, text in ipairs(texts) do
		local own, wrong = rnc.read(text)
		for _, one in ipairs(own) do starts[#starts + 1] = one end
		for _, one in ipairs(wrong) do problems[#problems + 1] = one end
	end
	return { starts = starts, problems = problems }
end

-- Text within an element that has XHTML loses its marks if it's read as fields; so it stays what it was written as.
local function keep_markup(element)
	--: is(element, xml.Element)
	--: returns()
	local is_markup = element.space == ATOM and element.attributes.type == "xhtml"
	if is_markup then
		local parts = {}
		--: is(parts, List(String))
		for _, inner in ipairs(xml.children(element, nil, nil)) do parts[#parts + 1] = (xml.write(inner):gsub("^<%?.-%?>", "")) end
		element.nodes = { { discriminator = "text", text = table.concat(parts) } }
		return
	end
	for _, inner in ipairs(xml.children(element, nil, nil)) do keep_markup(inner) end
end

function M.read(formats, text)
	--: is(formats, Formats)
	--: is(text, String)
	--: returns(Optional(String), Optional(Json), List(String))
	text = text:gsub("^\239\187\191", ""):gsub("^%s+", "")
	if text:sub(1, 1) == "{" then
		local value, why = json.parse(text)
		local fields = value ~= nil and schema.fields(value) or NONE
		local version = fields.version
		if value == nil or type(version) ~= "string" or not version:find("jsonfeed.org", 1, true) then return nil, nil, { why or "it isn't a JSON Feed" } end
		return "JSON feed", value, types.validate_value(value, JSON_FEED, NO_NAMES)
	end
	local root, why = xml.read(text)
	if not root then return nil, nil, { why or "" } end
	keep_markup(root)
	for _, start in ipairs(formats.starts) do
		if start.name == root.name and start.space == root.space then
			local value = xml_values.read(root, start.type, NO_NAMES)
			return (start.space == ATOM and "Atom " or "RSS ") .. start.name, value, types.validate_value(value, start.type, NO_NAMES)
		end
	end
	return nil, nil, { "it's " .. root.name .. ", no feed" }
end

function M.connect(tools, reach, formats, path, options)
	--: is(tools, routes.HttpServiceDependencies)
	--: is(reach, streams.Connector)
	--: is(formats, Formats)
	--: is(path, String)
	--: is(options, Options)
	--: returns(services.Connection)
	local ANY = types.anything("one of the formats")
	local BYTES = { discriminator = "bytes" }
	--: is(BYTES, Type)
	local takes = { { name = "etag", data_type = TEXT, is_required = false }, { name = "modified", data_type = TEXT, is_required = false } }
	--: is(takes, List(types.Field))
	local either = {}
	--: is(either, List(Type))
	for _, start in ipairs(formats.starts) do either[#either + 1] = start.type end
	either[#either + 1] = JSON_FEED
	local gives = record({ is = TEXT }, { feed = { discriminator = "either", types = either }, etag = TEXT, modified = TEXT, ttl = AMOUNT })
	local service_description = { name = "feed", description = "", operations = { { name = "read", about = "", takes = { discriminator = "record", fields = takes, additional_fields_type = nil }, gives = gives, effect = "none", is_in_parts = false, is_old = false } }, names = {}, gaps = {} }
	--: is(service_description, services.Service)
	local inner = { name = "", description = "", operations = { { name = "read", about = "", takes = { discriminator = "record", fields = takes, additional_fields_type = nil }, gives = ANY, effect = "none", is_in_parts = false, is_old = false } }, names = {}, gaps = {} }
	--: is(inner, services.Service)
	local below = routes.connect(tools, reach, inner, { read = { method = "GET", path = path,
		places = { { field = "etag", name = "If-None-Match", discriminator = "header", style = "simple", is_exploded = false }, { field = "modified", name = "If-Modified-Since", discriminator = "header", style = "simple", is_exploded = false } },
		answers = { { status = "2XX", media = "*/*", type = BYTES, field = "body", headers = { { field = "etag", name = "ETag", discriminator = "header", style = "simple", is_exploded = false }, { field = "modified", name = "Last-Modified", discriminator = "header", style = "simple", is_exploded = false } } } },
		keys = {}, headers = { { "Accept", "application/atom+xml, application/rss+xml, application/feed+json, application/xml;q=0.9, */*;q=0.5" } } } },
		{ base = "", headers = options.headers, failure = function(head)
			if head.status ~= 304 then return nil end
			local same = { is = "same" }
			--: is(same, Fields)
			return { discriminator = "answer", value = { discriminator = "object", fields = same }, notes = {} }
		end })
	local function call(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		--: returns(services.Call)
		return below.call(name, arguments, { progress = hearing.progress, on_ended = function(outcome)
			if outcome.discriminator ~= "answer" then return hearing.on_ended(outcome) end
			local got = schema.fields(outcome.value) or NONE
			local body = got.body
			if type(body) ~= "string" then return hearing.on_ended(outcome) end
			local kind, value, notes = M.read(formats, body)
			if not kind or value == nil then return hearing.on_ended({ discriminator = "broken", error_message = notes[1] or "" }) end
			local channel = schema.fields((schema.fields(value) or NONE).channel) or NONE
			local fields = { is = kind, feed = value, etag = got.etag, modified = got.modified, ttl = channel.ttl }
			--: is(fields, Fields)
			hearing.on_ended({ discriminator = "answer", value = { discriminator = "object", fields = fields }, notes = notes })
		end })
	end
	return { service_description = service_description, call = call, follow = function(hear)
		local is_over, failures, last, is_away = false, 0, {}, false
		--: is(last, services.Arguments)
		local current = nil
		--: is(current, Optional(services.Call))
		local function ask()
			if is_over then return end
			current = call("read", last, { on_ended = function(outcome)
				if is_over then return end
				local pause = options.every_ms
				if outcome.discriminator == "answer" then
					failures = 0
					if is_away then hear({ discriminator = "there" }) end
					is_away = false
					local got = schema.fields(outcome.value) or NONE
					if got.is ~= "same" then
						-- A site that has neither of these would say every time that it has changed.
						last = { etag = got.etag, modified = got.etag == nil and got.modified or nil }
						hear({ discriminator = "changed", event_name = "feed", value = outcome.value })
					end
					local ttl = got.ttl
					if type(ttl) == "number" then pause = math.max(pause, ttl * MINUTE) end
				else
					failures = math.min(failures + 1, MOST_DOUBLINGS)
					pause = pause * 2 ^ failures
					local why = outcome.discriminator
					if outcome.discriminator == "not now" then
						why = outcome.error_message
						pause = math.max(pause, outcome.after_ms or 0)
					elseif outcome.discriminator == "refused" then why = outcome.error_message elseif outcome.discriminator == "broken" then why = outcome.error_message else why = outcome.discriminator end
					is_away = true
					hear({ discriminator = "away", error_message = why, again_ms = pause })
				end
				tools.schedule(ask, tools.now_ms() + pause)
			end })
		end
		tools.schedule(ask, tools.now_ms())
		return function()
			is_over = true
			local own = current
			if own then own.cancel() end
		end
	end }
end

return M
