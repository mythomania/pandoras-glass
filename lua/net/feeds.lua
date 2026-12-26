-- News of a site: Atom (RFC 4287, by its own schema), RSS (by one written by hand, data/net/rss.added.rnc) and JSON Feed. Each as it is, in its own words;
-- which one it is, the answer says.
--
--   feeds.formats({ text, ... }) -> Formats, from the texts of schemas in RELAX NG's compact form
--   feeds.read(formats, text) -> what it is ("Atom feed", "RSS rss", "JSON feed", ...), value, notes; or nil and why not
--   feeds.connect(tools, reach, formats, path, options) -> a Connection. "read" gives { is, feed, etag, modified }, and with the last etag or modified, only
--     { is = "same" } if nothing has changed. follow asks every `every_ms`, as a site can't say by itself that there's something new; it tells "changed"
--     with "feed" and the answer. A feed's own "ttl" and the site's "Retry-After" make it longer
local json = require("web.json")
local http = require("net.http")
local rnc = require("net.rnc")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.types")
local xml = require("net.xml")
local xml_values = require("net.xml_values")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.Type
--: Formats = { starts = List(rnc.Start), problems = List(String) }
--: Options = { headers = List(http.Header), every_ms = Number }

local NO_NAMES, NONE = {}, {}
--: is(NO_NAMES, types.Names); is(NONE, Fields)
local ATOM = "http://www.w3.org/2005/Atom"
local MINUTE = 60 * 1000
-- After this many failures in a row, the pauses don't get longer anymore.
local MOST_DOUBLINGS = 6

-- https://www.jsonfeed.org/version/1.1/ has no schema either.
local TEXT, AUTHORS = { is = "text" }, nil
--: is(TEXT, Type)
local function record(required, optional)
	--: is(required, Map(String, Type))
	--: is(optional, Map(String, Type))
	local fields = {}
	--: is(fields, List(types.Field))
	for name, own in pairs(required) do fields[#fields + 1] = { name = name, type = own, is_required = true } end
	for name, own in pairs(optional) do fields[#fields + 1] = { name = name, type = own, is_required = false } end
	table.sort(fields, function(a, b) return a.name < b.name end)
	return { is = "record", fields = fields, others = types.anything("extensions begin with _") }
end
--: is_function(record, { Map(String, Type), Map(String, Type) }, { Type })
local function list(of)
	--: is(of, Type)
	return { is = "list", of = of }
end
--: is_function(list, { Type }, { Type })
local AMOUNT = { is = "number", is_whole = false }
--: is(AMOUNT, Type)
AUTHORS = list(record({}, { name = TEXT, url = TEXT, avatar = TEXT }))
local JSON_FEED = record({ version = TEXT, title = TEXT, items = list(record({ id = TEXT }, { url = TEXT, external_url = TEXT, title = TEXT, content_html = TEXT, content_text = TEXT, summary = TEXT, image = TEXT,
	banner_image = TEXT, date_published = TEXT, date_modified = TEXT, authors = AUTHORS, tags = list(TEXT), language = TEXT,
	attachments = list(record({ url = TEXT, mime_type = TEXT }, { title = TEXT, size_in_bytes = AMOUNT, duration_in_seconds = AMOUNT })) })) },
	{ home_page_url = TEXT, feed_url = TEXT, description = TEXT, user_comment = TEXT, next_url = TEXT, icon = TEXT, favicon = TEXT, authors = AUTHORS, language = TEXT, expired = { is = "boolean" }, hubs = list(types.anything("a hub")) })

function M.formats(texts)
	--: is(texts, List(String))
	local starts, problems = {}, {}
	--: is(starts, List(rnc.Start)); is(problems, List(String))
	for _, text in ipairs(texts) do
		local own, wrong = rnc.read(text)
		for _, one in ipairs(own) do starts[#starts + 1] = one end
		for _, one in ipairs(wrong) do problems[#problems + 1] = one end
	end
	return { starts = starts, problems = problems }
end
--: is_function(M.formats, { List(String) }, { Formats })

-- Text within an element that has XHTML loses its marks if it's read as fields; so it stays what it was written as.
local function keep_markup(element)
	--: is(element, xml.Element)
	local is_markup = element.space == ATOM and element.attributes.type == "xhtml"
	if is_markup then
		local parts = {}
		--: is(parts, List(String))
		for _, inner in ipairs(xml.children(element, nil, nil)) do parts[#parts + 1] = (xml.write(inner):gsub("^<%?.-%?>", "")) end
		element.nodes = { { is = "text", text = table.concat(parts) } }
		return
	end
	for _, inner in ipairs(xml.children(element, nil, nil)) do keep_markup(inner) end
end
--: is_function(keep_markup, { xml.Element }, {})

function M.read(formats, text)
	--: is(formats, Formats)
	--: is(text, String)
	text = text:gsub("^\239\187\191", ""):gsub("^%s+", "")
	if text:sub(1, 1) == "{" then
		local value, why = attempt(function() return json.read(text) end)
		local fields = value ~= nil and schema.fields(value) or NONE
		local version = fields.version
		if value == nil or type(version) ~= "string" or not version:find("jsonfeed.org", 1, true) then return nil, nil, { why or "it isn't a JSON Feed" } end
		return "JSON feed", value, types.check(value, JSON_FEED, NO_NAMES)
	end
	local root, why = xml.read(text)
	if not root then return nil, nil, { why or "" } end
	keep_markup(root)
	for _, start in ipairs(formats.starts) do
		if start.name == root.name and start.space == root.space then
			local value = xml_values.read(root, start.type, NO_NAMES)
			return (start.space == ATOM and "Atom " or "RSS ") .. start.name, value, types.check(value, start.type, NO_NAMES)
		end
	end
	return nil, nil, { "it's " .. root.name .. ", no feed" }
end
--: is_function(M.read, { Formats, String }, { Optional(String), Optional(Json), List(String) })

function M.connect(tools, reach, formats, path, options)
	--: is(tools, routes.Tools)
	--: is(reach, streams.Reach)
	--: is(formats, Formats)
	--: is(path, String)
	--: is(options, Options)
	local ANY = types.anything("one of the formats")
	local BYTES = { is = "bytes" }
	--: is(BYTES, Type)
	local takes = { { name = "etag", type = TEXT, is_required = false }, { name = "modified", type = TEXT, is_required = false } }
	--: is(takes, List(types.Field))
	local either = {}
	--: is(either, List(Type))
	for _, start in ipairs(formats.starts) do either[#either + 1] = start.type end
	either[#either + 1] = JSON_FEED
	local gives = record({ is = TEXT }, { feed = { is = "either", types = either }, etag = TEXT, modified = TEXT, ttl = AMOUNT })
	local about = { name = "feed", about = "", operations = { { name = "read", about = "", takes = { is = "record", fields = takes, others = nil }, gives = gives, effect = "none", is_in_parts = false, is_old = false } }, names = {}, gaps = {} }
	--: is(about, services.Service)
	local inner = { name = "", about = "", operations = { { name = "read", about = "", takes = { is = "record", fields = takes, others = nil }, gives = ANY, effect = "none", is_in_parts = false, is_old = false } }, names = {}, gaps = {} }
	--: is(inner, services.Service)
	local below = routes.connect(tools, reach, inner, { read = { method = "GET", path = path,
		places = { { field = "etag", name = "If-None-Match", is = "header", style = "simple", is_exploded = false }, { field = "modified", name = "If-Modified-Since", is = "header", style = "simple", is_exploded = false } },
		answers = { { status = "2XX", media = "*/*", type = BYTES, field = "body", headers = { { field = "etag", name = "ETag", is = "header", style = "simple", is_exploded = false }, { field = "modified", name = "Last-Modified", is = "header", style = "simple", is_exploded = false } } } },
		keys = {}, headers = { { "Accept", "application/atom+xml, application/rss+xml, application/feed+json, application/xml;q=0.9, */*;q=0.5" } } } },
		{ base = "", headers = options.headers, failure = function(head)
			if head.status ~= 304 then return nil end
			local same = { is = "same" }
			--: is(same, Fields)
			return { is = "answer", value = { is = "object", fields = same }, notes = {} }
		end })
	local function call(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		return below.call(name, arguments, { progress = hearing.progress, ended = function(outcome)
			if outcome.is ~= "answer" then return hearing.ended(outcome) end
			local got = schema.fields(outcome.value) or NONE
			local body = got.body
			if type(body) ~= "string" then return hearing.ended(outcome) end
			local kind, value, notes = M.read(formats, body)
			if not kind or value == nil then return hearing.ended({ is = "broken", why = notes[1] or "" }) end
			local channel = schema.fields((schema.fields(value) or NONE).channel) or NONE
			local fields = { is = kind, feed = value, etag = got.etag, modified = got.modified, ttl = channel.ttl }
			--: is(fields, Fields)
			hearing.ended({ is = "answer", value = { is = "object", fields = fields }, notes = notes })
		end })
	end
	--: is_function(call, { String, services.Arguments, services.Hearing }, { services.Call })
	return { about = about, call = call, follow = function(hear)
		local is_over, failures, last, is_away = false, 0, {}, false
		--: is(last, services.Arguments)
		local current = nil
		--: is(current, Optional(services.Call))
		local function ask()
			if is_over then return end
			current = call("read", last, { ended = function(outcome)
				if is_over then return end
				local pause = options.every_ms
				if outcome.is == "answer" then
					failures = 0
					if is_away then hear({ is = "there" }) end
					is_away = false
					local got = schema.fields(outcome.value) or NONE
					if got.is ~= "same" then
						-- A site that has neither of these would say every time that it has changed.
						last = { etag = got.etag, modified = got.etag == nil and got.modified or nil }
						hear({ is = "changed", what = "feed", value = outcome.value })
					end
					local ttl = got.ttl
					if type(ttl) == "number" then pause = math.max(pause, ttl * MINUTE) end
				else
					failures = math.min(failures + 1, MOST_DOUBLINGS)
					pause = pause * 2 ^ failures
					local why = outcome.is
					if outcome.is == "not now" then
						why = outcome.why
						pause = math.max(pause, outcome.after_ms or 0)
					elseif outcome.is == "refused" then why = outcome.why elseif outcome.is == "broken" then why = outcome.why else why = outcome.is end
					is_away = true
					hear({ is = "away", why = why, again_ms = pause })
				end
				tools.wake(ask, tools.now_ms() + pause)
			end })
		end
		tools.wake(ask, tools.now_ms())
		return function()
			is_over = true
			local own = current
			if own then own.stop() end
		end
	end }
end
--: is_function(M.connect, { routes.Tools, streams.Reach, Formats, String, Options }, { services.Connection })

return M
