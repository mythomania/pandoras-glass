-- What net makes of descriptions and specifications: the operations, the requests, and the values in both directions.
local support = ...
local eq = support.eq
local abnf = require("net.abnf")
local content_lines = require("net.content_lines")
local dav = require("net.dav")
local feeds = require("net.feeds")
local graphql = require("net.graphql")
local imap = require("net.imap")
local ipp = require("net.ipp")
local json = require("web.json")
local modules = require("net.service_module_writer")
local openapi = require("net.openapi")
local routes = require("net.routes")
local schema = require("net.json_schema")
local services = require("net.service")
local sigv4 = require("net.sigv4")
local smithy = require("net.smithy")
local types = require("net.service_types")
local yaml = require("net.yaml")

local function text(name) return support.read(support.root .. "/data/net/" .. name) end
local function value(written) return assert(json.parse(written)) end
local function lists_of(service) return services.find_operation(service, "calendar-query") end

return {
	yaml_as_json = function()
		eq(json.serialize(assert(yaml.parse_yaml("a: [1, 'x']\nb:\n  - c: |\n      two\n      lines\n  - yes\nd: ~\n"))), '{"a":[1,"x"],"b":[{"c":"two\\u000alines\\u000a"},"yes"],"d":null}')
	end,

	a_field_keeps_its_xml_name_in_all_of = function()
		local document = value('{"openapi":"3.0.0","info":{"title":"t","version":"1"},"paths":{"/p":{"post":{"operationId":"op","responses":{},"requestBody":'
			.. '{"content":{"application/xml":{"schema":{"allOf":['
			.. '{"type":"object","properties":{"pet":{"type":"string","xml":{"name":"Animal","attribute":true}}}},'
			.. '{"type":"object","required":["pet"],"properties":{"pet":{"type":"string"}}}]}}}}}}}}')
		local read = assert(openapi.service_from_document(document))
		local request = routes.create_request(read.routes.op, { body = value('{"pet":"cat"}') }, read.service_description.named_types, "")
		assert(request.body:find('Animal="cat"', 1, true), request.body)
	end,

	-- The example of AWS's documentation: "GET Object" in "Authenticating Requests: Using the Authorization Header".
	signing = function()
		local sign = sigv4.create_request_signer({ access_key_id = "AKIAIOSFODNN7EXAMPLE", secret_access_key = "wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY", region = "us-east-1", service = "s3", host = "examplebucket.s3.amazonaws.com" }, function() return 1369353600 end)
		local signed = assert(sign({ method = "GET", target = "/test.txt", headers = { { "Range", "bytes=0-9" } }, body = "" }, {}))
		local found
		for _, header in ipairs(signed.headers) do if header[1] == "Authorization" then found = header[2] end end
		eq(found:match("Signature=(%x+)"), "f0e8bdb87c964420e857bd35b5d6ed310bd44f0170aba48dd91039c6036bdb41")
	end,

	a_module_with_types = function()
		support.bind()
		local own = assert(graphql.service_from_sdl("type Query { user(id: ID!, order: Order): User } enum Order { UP DOWN } type User { name: String! end: Int old: [String!] }"))
		local written = modules.format_module(own.service_description, nil, "From a test.")
		assert(written:find('User_arguments = { id = Json, order = Optional(OneOf("UP", "DOWN"))', 1, true), written)
		assert(written:find('User = { name = Optional(String), ["end"] = Optional(Number), old = Optional(List(String)) }', 1, true), written)
		local made = assert(support.compile("local require = ... " .. written, "made"))(function(name) return ({ ["web.json"] = json, ["net.json_schema"] = schema, ["net.service"] = services })[name] end)
		local answer, asked = value('{"name":"Ann","old":["An"]}'), nil
		local connection = { service_description = own.service_description, call = function(name, arguments, hearing)
			asked = name .. json.serialize({ discriminator = "object", fields = arguments })
			hearing.on_ended({ discriminator = "answer", value = answer, notes = {} })
		end }
		made.user(connection, { id = "7", order = "UP" }, function(got)
			eq(got.name .. got.old[1], "AnnAn")
			eq(got["end"], nil)
		end)
		eq(asked, 'user{"id":"7","order":"UP"}')
		answer = value('{"name":7}')
		made.user(connection, { id = "7" }, function(got, outcome)
			eq(got, nil)
			eq(outcome.discriminator, "answer")
		end)
	end,

	graphql_selects_what_is_there = function()
		local own = assert(graphql.service_from_sdl("type Query { user(id: ID!): User } type User { name: String! friends(first: Int!): [User!]! home: Place } type Place { city: String }"))
		local query, variables = graphql.create_request(own, "user", { id = "7" }, 3)
		eq(json.serialize({ discriminator = "object", fields = variables }), '{"id":"7"}')
		assert(query:find("name", 1, true) and query:find("home%s*{%s*city%s*}") and not query:find("friends", 1, true), query)
	end,

	smithy_requests = function()
		local read = assert(smithy.service_from_model(value([[{ "smithy": "2.0", "shapes": {
			"a#S": { "type": "service", "version": "1", "operations": [{ "target": "a#Get" }], "traits": { "aws.protocols#restJson1": {}, "aws.auth#sigv4": { "name": "a" } } },
			"a#Get": { "type": "operation", "input": { "target": "a#In" }, "traits": { "smithy.api#http": { "method": "GET", "uri": "/things/{id}", "code": 200 }, "smithy.api#readonly": {} } },
			"a#In": { "type": "structure", "members": { "id": { "target": "smithy.api#String", "traits": { "smithy.api#required": {}, "smithy.api#httpLabel": {} } }, "most": { "target": "smithy.api#Integer", "traits": { "smithy.api#httpQuery": "max" } } } } } }]])))
		eq(read.service_description.operations[1].effect, "read_only")
		eq(routes.create_request(read.routes.Get, { id = "a b", most = 3 }, read.service_description.named_types, "").target, "/things/a%20b?max=3")
	end,

	a_grammar_reads_and_writes = function()
		local grammar = abnf.parse_grammar('line = name ":" SP count *("," count)\nname = 1*ALPHA\ncount = 1*DIGIT\n')
		local speaker = abnf.create_codec(grammar, { rule_codecs = {}, text_rules = { name = true, count = true } })
		local got = speaker.parse_rule_value("line", "a: 1,22")
		eq(json.serialize(got), '{"count":["1","22"],"name":"a"}')
		eq(speaker.format_rule_value("line", got), "a: 1,22")
	end,

	imap_commands = function()
		local speech = imap.create_grammar(text("imap.abnf") .. text("imap.added.abnf"))
		eq(imap.format_command(speech, "login", { userid = "ann", password = 'a "b"' }), 'LOGIN ann "a \\"b\\""')
		eq(imap.format_command(speech, "login", { userid = "ann" }), nil)
		-- What fits nothing, where a rule has itself in it: search-key = ... / "(" search-key *(SP search-key) ")"
		eq(speech.codec.format_rule_value("search-key", "NONSENSE"), nil)
		eq(speech.codec.format_rule_value("search-key", "FLAGGED"), "FLAGGED")
	end,

	dav_asks_for_names = function()
		local read = dav.service_from_specifications({ webdav_dtd = text("rfc4918.dtd"), caldav_dtd = text("rfc4791.dtd"), carddav_dtd = text("rfc6352.dtd"), sync_collection_dtd = text("rfc6578.dtd"), extended_mkcol_dtd = text("rfc5689.dtd"), supplement_dtd = text("dav.added.dtd") }, text("http-methods.txt"))
		eq(#read.service_description.operations, 19)
		eq(lists_of(read.service_description).effect, "read_only")
		local request = routes.create_request(read.routes.propfind, { href = "/a/", depth = "1", propfind = value('{"prop":["getetag","{urn:x}y"]}') }, read.service_description.named_types, "")
		eq(request.method, "PROPFIND")
		assert(request.body:find("getetag", 1, true) and request.body:find("urn:x", 1, true), request.body)
		local problems = services.check_arguments(read.service_description, "propfind", { href = "/", depth = "2" })
		assert(problems and #problems == 2, "depth can't be 2, and propfind is missing")
	end,

	calendars_and_contacts = function()
		local format = content_lines.format_from_grammar(text("icalendar.abnf") .. text("icalendar.added.abnf"))
		local written = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:x\r\nBEGIN:VEVENT\r\nCATEGORIES:a,b\\,c\r\nDTSTAMP:20260101T000000Z\r\nDTSTART;TZID=Europe/Berlin:20260102T100000\r\nRRULE:FREQ=WEEKLY;BYDAY=MO,WE\r\nSUMMARY:"
			.. ("é"):rep(33) .. "\r\n " .. ("é"):rep(9) .. "\\; so\r\nUID:1\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n"
		local got, notes = content_lines.parse_components(format, written)
		eq(#notes, 0)
		eq(#types.validate_value(got[1], format.named_types.VCALENDAR, format.named_types), 0)
		local event = got[1].fields.VEVENT.items[1].fields
		eq(json.serialize(event.CATEGORIES), '[{"value":["a","b,c"]}]')
		eq(event.SUMMARY.fields.value, ("é"):rep(42) .. "; so")
		eq(event.DTSTART.fields.parameters.fields.TZID, "Europe/Berlin")
		eq(content_lines.format_component(format, got[1]), written)
		event.UID = nil
		eq(types.validate_value(got[1], format.named_types.VCALENDAR, format.named_types)[1], "VEVENT[1].UID: missing")

		local cards = content_lines.format_from_grammar(text("vcard.abnf"))
		local card = "BEGIN:VCARD\r\nVERSION:4.0\r\nitem1.EMAIL;TYPE=\"a,b\":a@example.org\r\nFN:Ann\r\nN:Lee;Ann;Jo,Mary;;\r\nEND:VCARD\r\n"
		local own = content_lines.parse_components(cards, card)
		eq(json.serialize(own[1].fields.N.fields.value), '[["Lee"],["Ann"],["Jo","Mary"],[""],[""]]')
		eq(content_lines.format_component(cards, own[1]), card)
	end,

	news = function()
		local formats = feeds.formats_from_schemas({ text("atom.rnc"), text("rss.added.rnc") })
		local is, got, notes = feeds.parse_feed(formats, '<feed xmlns="http://www.w3.org/2005/Atom"><id>1</id><title>T</title><updated>2026-01-01T00:00:00Z</updated><entry><id>2</id><title>One</title><updated>2026-01-01T00:00:00Z</updated>'
			.. '<content type="xhtml"><div xmlns="http://www.w3.org/1999/xhtml">a <b>c</b></div></content></entry></feed>')
		eq(is, "Atom feed")
		eq(table.concat(notes, "; "), "")
		eq(got.fields.entry.items[1].fields.content.fields[""], '<div xmlns="http://www.w3.org/1999/xhtml">a <b>c</b></div>')
		eq((feeds.parse_feed(formats, "<html/>")), nil)
	end,

	printing = function()
		local registry = ipp.parse_registry(text("ipp.txt"))
		local asked = ipp.encode_request(registry, 2, { path = "/", printer_uri = "ipp://p/", user_name = nil }, { ["job-name"] = "a", document = "DATA",
			["job-attributes"] = value('{"copies":2,"print-quality":"high","sides":"one-sided","media-col":{"media-size":{"x-dimension":21000,"y-dimension":29700}}}') })
		eq(asked:sub(-5), "\3DATA")
		-- An answer has the same form, with a status where the operation was.
		local status, groups = ipp.parse_response(registry, asked:sub(1, 2) .. "\0\0" .. asked:sub(5))
		eq(status, 0)
		eq(json.serialize(groups["job-attributes"][1]), '{"copies":2,"media-col":{"media-size":{"x-dimension":21000,"y-dimension":29700}},"print-quality":"high","sides":"one-sided"}')
		eq(ipp.parse_response(registry, asked:sub(1, 40)), nil)
		local about = ipp.service_from_registry(registry, value('{"operations-supported":["Print-Job"],"sides-supported":["one-sided"],"copies-supported":{"from":1,"to":9}}').fields)
		eq(#about.operations, 1)
		eq(services.check_arguments(about, "Print-Job", { document = "", ["job-attributes"] = value('{"copies":10}') })[1], "job-attributes.copies: more than 9")
	end,


}
