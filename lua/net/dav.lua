-- Files, calendars and contacts over HTTP: WebDAV (RFC 4918), CalDAV (RFC 4791), CardDAV (RFC 6352), what changed since (RFC 6578), and collections of a kind (RFC 5689).
-- What is sent and what comes back is typed by the DTDs in these RFCs, which data/net has. Which method takes which of
-- them, and which headers, they have in prose, so that is the table here.
--
--   dav.service(texts, methods) -> a Read: { service_description, routes }, for net.routes, or rather dav.connect. texts: { dav, calendar, contacts, sync, kinds, added }: the
--     files rfc4918.dtd, rfc4791.dtd, rfc6352.dtd, rfc6578.dtd, rfc5689.dtd and dav.added.dtd. methods: http-methods.txt
--   dav.connect(tools, reach, read, options) -> a Connection (net.service). options: net.routes'; base has to be ""
--
-- A place is an "href", in the way the server writes them: a path, escaped. net.http's escape(path, "/") makes one. "props" are the names of
-- properties, which stand alone if they are in the RFCs, and otherwise as "{namespace}name".
local dtd = require("net.dtd")
local http = require("net.http")
local json = require("web.json")
local routes = require("net.routes")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")
local xml = require("net.xml")
local xml_values = require("net.xml_values")

local M = {}

--: local Json = json.Json
--: local Type = types.Type
--: Texts = { dav = String, calendar = String, contacts = String, sync = String, kinds = String, added = String }
--: Read = { service_description = services.Service, routes = routes.Routes }

local DAV, CALENDAR, CONTACTS = "DAV:", "urn:ietf:params:xml:ns:caldav", "urn:ietf:params:xml:ns:carddav"
local TEXT, BYTES = { discriminator = "text" }, { discriminator = "bytes" }
--: is(TEXT, Type); is(BYTES, Type)
local DEPTH = { discriminator = "text", choices = { "0", "1", "infinity" } }
--: is(DEPTH, Type)
local YES_NO = { discriminator = "text", choices = { "T", "F" } }
--: is(YES_NO, Type)

-- RFC 4918, section 10, and RFC 9110. By the name of the argument: the header, and its type.
local HEADERS = { depth = { "Depth", DEPTH }, destination = { "Destination", TEXT }, overwrite = { "Overwrite", YES_NO }, timeout = { "Timeout", TEXT }, ["lock-token"] = { "Lock-Token", TEXT },
	["if"] = { "If", TEXT }, ["if-match"] = { "If-Match", TEXT }, ["if-none-match"] = { "If-None-Match", TEXT }, range = { "Range", TEXT }, ["content-type"] = { "Content-Type", TEXT } }
--: is(HEADERS, Map(String, { String, Type }))

-- name, method, headers ("!": required), the element that is sent (is_bare: or nothing), and the one that comes back. "bytes": the content itself.
--: Row = { name = String, method = String, headers = String, sends = Optional({ String, String }), gives = Optional({ String, String }), is_bare = Optional(Boolean), about = String }
local TABLE = {
	{ name = "propfind", method = "PROPFIND", headers = "depth", sends = { DAV, "propfind" }, gives = { DAV, "multistatus" }, about = "What is there, and its properties." },
	{ name = "proppatch", method = "PROPPATCH", headers = "if", sends = { DAV, "propertyupdate" }, gives = { DAV, "multistatus" }, about = "Changes properties." },
	{ name = "get", method = "GET", headers = "range if-none-match", gives = { "", "bytes" }, about = "The content." },
	{ name = "head", method = "HEAD", headers = "", about = "Whether it's there, and as what." },
	{ name = "put", method = "PUT", headers = "content-type if-match if-none-match if", sends = { "", "bytes" }, about = "Replaces the content, or makes it." },
	{ name = "mkcol", method = "MKCOL", headers = "if", sends = { DAV, "mkcol" }, is_bare = true, about = "Makes a collection; with \"mkcol\", one of a kind, such as an address book." },
	{ name = "delete", method = "DELETE", headers = "if-match if", gives = { DAV, "multistatus" }, about = "With all that is in it." },
	{ name = "copy", method = "COPY", headers = "destination! depth overwrite if", gives = { DAV, "multistatus" }, about = "" },
	{ name = "move", method = "MOVE", headers = "destination! overwrite if-match if", gives = { DAV, "multistatus" }, about = "" },
	{ name = "lock", method = "LOCK", headers = "depth timeout if", sends = { DAV, "lockinfo" }, gives = { DAV, "prop" }, about = "" },
	{ name = "unlock", method = "UNLOCK", headers = "lock-token!", about = "" },
	{ name = "options", method = "OPTIONS", headers = "", about = "What the server can do: the header DAV." },
	{ name = "sync-collection", method = "REPORT", headers = "", sends = { DAV, "sync-collection" }, gives = { DAV, "multistatus" }, about = "What has changed since the sync-token that it gave the last time; all of it for an empty one." },
	{ name = "mkcalendar", method = "MKCALENDAR", headers = "", sends = { CALENDAR, "mkcalendar" }, about = "Makes a calendar." },
	{ name = "calendar-query", method = "REPORT", headers = "depth", sends = { CALENDAR, "calendar-query" }, gives = { DAV, "multistatus" }, about = "Entries that a filter lets through." },
	{ name = "calendar-multiget", method = "REPORT", headers = "", sends = { CALENDAR, "calendar-multiget" }, gives = { DAV, "multistatus" }, about = "Several entries by their places." },
	{ name = "free-busy-query", method = "REPORT", headers = "depth", sends = { CALENDAR, "free-busy-query" }, gives = { "", "bytes" }, about = "When somebody is busy." },
	{ name = "addressbook-query", method = "REPORT", headers = "depth", sends = { CONTACTS, "addressbook-query" }, gives = { DAV, "multistatus" }, about = "Contacts that a filter lets through." },
	{ name = "addressbook-multiget", method = "REPORT", headers = "", sends = { CONTACTS, "addressbook-multiget" }, gives = { DAV, "multistatus" }, about = "Several contacts by their places." },
}
--: is(TABLE, List(Row))
local NONE = {}
--: is(NONE, schema.Fields)
local PROP, WANTED = dtd.name(DAV, "prop"), "properties by name"

function M.service(texts, methods)
	--: is(texts, Texts)
	--: is(methods, String)
	--: returns(Read)
	local reader = dtd.reader()
	reader.read(texts.dav, DAV)
	reader.read(texts.kinds, DAV)
	reader.read(texts.sync, DAV)
	reader.read(texts.calendar, CALENDAR)
	reader.read(texts.contacts, CONTACTS)
	-- The last, as it says some of these differently.
	reader.read(texts.added, DAV)

	reader.finish()
	local names = reader.names
	local fields, known, spaces = {}, {}, {}
	--: is(fields, List(types.Field)); is(known, List(String)); is(spaces, Map(String, String))
	local function add(space, name)
		--: is(space, String)
		--: is(name, String)
		--: returns()
		if spaces[name] then return end
		spaces[name] = space
		known[#known + 1] = name
		fields[#fields + 1] = { name = name, data_type = { discriminator = "named", name = dtd.name(space, name) }, is_required = false, xml = { name = name, space = space, is_attribute = false, is_flat = false } }
	end
	for _, one in ipairs(reader.properties) do add(one.space, one.name) end
	-- They aren't properties, but come in the same place (RFC 4791, section 9.6; RFC 6352, section 10.4).
	add(CALENDAR, "calendar-data")
	add(CONTACTS, "address-data")
	-- "ANY", in the DTD.
	names[PROP] = { discriminator = "record", fields = fields, additional_fields_type = types.anything("a property that no RFC here has") }
	names[WANTED] = { discriminator = "list", element_type = { discriminator = "either", types = { { discriminator = "text", choices = known }, { discriminator = "text", pattern = "^{.*}.+$" } } } }

	-- What is asked for are names; what is set, and what comes back, are values.
	local function asking(type_)
		--: is(type_, Type)
		--: returns(Type)
		local record = types.as_record(types.flat(type_, names))
		if not record then return type_ end
		local own = {}
		--: is(own, List(types.Field))
		for i, one in ipairs(record.fields) do
			local is_prop = one.name == "prop" and one.data_type.discriminator == "named" and one.data_type.name == PROP
			own[i] = is_prop and { name = "prop", data_type = { discriminator = "named", name = WANTED }, is_required = one.is_required, xml = one.xml } or one
		end
		return { discriminator = "record", fields = own, additional_fields_type = nil }
	end

	-- From the registry of IANA: "PROPFIND yes yes": safe, and the same if done twice.
	local effects = {}
	--: is(effects, Map(String, OneOf("none", "once", "each", "unknown")))
	for method, is_safe, is_same in methods:gmatch("(%S+) (%a+) (%a+)") do
		--: is(method, String)
		effects[method] = is_safe == "yes" and "none" or is_same == "yes" and "once" or "each"
	end

	local operations, list = {}, {}
	--: is(operations, List(services.Operation)); is(list, routes.Routes)
	for _, one in ipairs(TABLE) do
		local takes = { { name = "href", data_type = TEXT, is_required = true } }
		--: is(takes, List(types.Field))
		local route = { method = one.method, path = "{href+}", places = { { field = "href", name = "href", discriminator = "path", style = "simple", is_exploded = false } }, answers = {}, keys = { { "password" } }, headers = {} }
		--: is(route, routes.Route)
		for name, mark in one.headers:gmatch("([%w-]+)(!?)") do
			--: is(name, String)
			local header = HEADERS[name]
			if header then
				takes[#takes + 1] = { name = name, data_type = header[2], is_required = mark == "!" }
				route.places[#route.places + 1] = { field = name, name = header[1], discriminator = "header", style = "simple", is_exploded = false }
			end
		end
		local sends, gives = one.sends, one.gives
		if sends and sends[2] == "bytes" then
			takes[#takes + 1] = { name = "content", data_type = BYTES, is_required = true }
			route.body = { field = "content", media = "application/octet-stream", type = BYTES }
		elseif sends then
			local space, name = sends[1], sends[2]
			local real = { discriminator = "named", name = dtd.name(space, name) }
			--: is(real, Type)
			local is_asking = one.method == "PROPFIND" or one.method == "REPORT"
			local type_ = is_asking and asking(real) or real
			takes[#takes + 1] = { name = name, data_type = type_, is_required = not one.is_bare }
			route.body = { field = name, media = "application/xml; charset=utf-8", type = type_, write = function(value)
				local own = schema.fields(value) or NONE
				local wanted = is_asking and schema.items(own.prop)
				if not wanted then return xml.write(xml_values.write(value, real, names, name, space)) end
				local prop = xml.element("prop", DAV)
				for _, each in ipairs(wanted) do
					local text = type(each) == "string" and each or ""
					local other_space, other = text:match("^{(.*)}(.+)$")
					xml.append_element(prop, xml.element(other or text, other_space or spaces[text] or DAV))
				end
				local others = {}
				--: is(others, schema.Fields)
				for key, item in pairs(own) do if key ~= "prop" then others[key] = item end end
				local element, whole = xml_values.write({ discriminator = "object", fields = others }, real, names, name, space), xml.element(name, space)
				-- A DTD has an order, and servers can insist on it. "prop" is last only in sync-collection.
				if name ~= "sync-collection" then xml.append_element(whole, prop) end
				for _, inner in ipairs(xml.children(element)) do xml.append_element(whole, inner) end
				if name == "sync-collection" then xml.append_element(whole, prop) end
				return xml.write(whole)
			end }
		end
		local result = { discriminator = "record", fields = { { name = "etag", data_type = TEXT, is_required = false }, { name = "content", data_type = BYTES, is_required = false } }, additional_fields_type = nil }
		--: is(result, Type)
		if gives and gives[2] == "bytes" then
			route.answers[1] = { status = "2XX", media = "*/*", type = BYTES, field = "content", headers = { { field = "etag", name = "ETag", discriminator = "header", style = "simple", is_exploded = false } } }
		elseif gives then
			-- All went well, with nothing to say, or it says for each what happened.
			result = { discriminator = "either", types = { { discriminator = "named", name = dtd.name(gives[1], gives[2]) }, { discriminator = "null" } } }
			local is_status = gives[2] == "multistatus"
			route.answers[1] = { status = is_status and "207" or "2XX", media = "application/xml", type = { discriminator = "named", name = dtd.name(gives[1], gives[2]) }, headers = {} }
			-- What some say for people, such as "Created".
			if is_status then route.answers[2] = { status = "2XX", media = "*/*", type = types.anything("nothing that matters"), headers = {} } end
			if is_status then result = { discriminator = "named", name = dtd.name(gives[1], gives[2]) } end
			if one.method ~= "PROPFIND" and one.method ~= "REPORT" and is_status then result = { discriminator = "either", types = { result, types.anything("all went well") } } end
		else
			local told = { { name = "etag", data_type = TEXT, is_required = false }, { name = "dav", data_type = TEXT, is_required = false }, { name = "allow", data_type = TEXT, is_required = false }, { name = "length", data_type = TEXT, is_required = false },
				{ name = "content-type", data_type = TEXT, is_required = false } }
			--: is(told, List(types.Field))
			result = { discriminator = "record", fields = told, additional_fields_type = types.anything("") }
			local places = {}
			--: is(places, List(routes.Place))
			for i, called in ipairs({ "ETag", "DAV", "Allow", "Content-Length", "Content-Type" }) do
				local field = told[i]
				if field then places[i] = { field = field.name, name = called, discriminator = "header", style = "simple", is_exploded = false } end
			end
			route.answers[1] = { status = "2XX", media = "", type = types.anything(""), field = "content", headers = places }
		end
		list[one.name] = route
		-- A report only looks, as far as those here go; the registry has to speak of all.
		operations[#operations + 1] = { name = one.name, about = one.about, takes = { discriminator = "record", fields = takes, additional_fields_type = nil }, gives = result, effect = one.method == "REPORT" and "none" or effects[one.method] or "unknown",
			is_in_parts = gives ~= nil and gives[2] == "bytes", is_old = false }
	end
	return { service_description = { name = "WebDAV", description = "", operations = operations, names = names, gaps = {} }, routes = list }
end

function M.connect(tools, reach, read, options)
	--: is(tools, routes.HttpServiceDependencies)
	--: is(reach, streams.Connector)
	--: is(read, Read)
	--: is(options, routes.Options)
	--: returns(services.Connection)
	local below = routes.connect(tools, reach, read.service_description, read.routes, options)
	return { service_description = below.service_description, call = function(name, arguments, hearing)
		-- The path is escaped again on its way.
		local own, href = {}, arguments.href
		--: is(own, services.Arguments)
		for key, one in pairs(arguments) do own[key] = one end
		if type(href) == "string" then own.href = http.percent_decode(href:gsub("^%a+://[^/]*", "")) end
		return below.call(name, own, hearing)
	end }
end

return M
