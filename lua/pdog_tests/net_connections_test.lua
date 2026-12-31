-- net's connections with others that are slow, answer in parts, leave halfway through, and come back.
local support = ...
local eq = support.eq
local json = require("web.json")
local openapi = require("net.openapi")
local routes = require("net.routes")
local server = require("pdog_tests.net_server")
local mcp = require("net.mcp")
local irc = require("net.irc")
local imap = require("net.imap")
local feeds = require("net.feeds")

local PETS = assert(openapi.read(assert(json.parse([[{ "openapi": "3.1.0", "info": { "title": "Pets", "version": "1" }, "paths": {
	"/pets/{id}": { "get": { "operationId": "pet", "parameters": [{ "name": "id", "in": "path", "required": true, "schema": { "type": "integer" } }],
		"responses": { "200": { "description": "", "content": { "application/json": { "schema": { "$ref": "#/components/schemas/Pet" } } } } } } },
	"/pets": { "post": { "operationId": "add", "requestBody": { "required": true, "content": { "application/json": { "schema": { "$ref": "#/components/schemas/Pet" } } } },
		"responses": { "201": { "description": "" } } } } },
	"components": { "schemas": { "Pet": { "type": "object", "required": ["name"], "properties": { "name": { "type": "string" }, "age": { "type": "integer" } } } } } }]]))))

local function object(fields) return { discriminator = "object", fields = fields } end
-- The outcome of one call.
local function ask(world, connection, name, arguments, hearing)
	local outcome
	hearing = hearing or {}
	hearing.on_ended = function(one)
		assert(not outcome, "ended twice")
		outcome = one
	end
	connection.call(name, arguments, hearing)
	assert(not outcome, "ended before call returned")
	world.run(function() return outcome end)
	return outcome
end
local function pets(world, answer)
	return routes.connect(world.tools, world.reach(type(answer) == "string" and answer or server.http(answer)), PETS.service_description, PETS.routes, { base = "", headers = {} })
end
local function text(name) return support.read(support.root .. "/data/net/" .. name) end

return {
	a_call = function()
		local world = server.new()
		local connection = pets(world, function(method, target, body)
			if method == "POST" then
				eq(body, '{"age":3,"name":"Ann"}')
				return server.answer("201 Created", "text/plain", "")
			end
			eq(target, "/pets/7")
			return server.answer("200 OK", "application/json", '{"name":"Ann","age":3}')
		end)
		local got = ask(world, connection, "pet", { id = 7 })
		assert(got.discriminator == "answer", got.why)
		eq(json.serialize(got.value), '{"age":3,"name":"Ann"}')
		eq(ask(world, connection, "add", { body = object({ name = "Ann", age = 3 }) }).discriminator, "answer")
	end,

	what_does_not_fit_is_not_sent = function()
		local world = server.new()
		local connection = pets(world, function() error("it was sent") end)
		eq(ask(world, connection, "pet", { id = "seven" }).discriminator, "wrong")
		eq(ask(world, connection, "pet", {}).discriminator, "wrong")
		eq(ask(world, connection, "nothing", {}).discriminator, "wrong")
	end,

	a_file_stays_what_it_is = function()
		local world = server.new()
		local read = assert(openapi.read(assert(json.parse([[{ "openapi": "3.0.0", "info": { "title": "F", "version": "1" }, "paths": { "/f": { "get": { "operationId": "f",
			"responses": { "200": { "description": "", "content": { "*/*": { "schema": { "type": "string", "format": "binary" } } } } } } } } }]]))))
		local connection = routes.connect(world.tools, world.reach(server.http(function() return server.answer("200 OK", "application/json", '{ "a" : 1 }') end)), read.service_description, read.routes, { base = "", headers = {} })
		eq(ask(world, connection, "f", {}).value, '{ "a" : 1 }')
	end,

	refused_and_not_now = function()
		local world, status, more = server.new(), "404 Not Found", ""
		local connection = pets(world, function() return server.answer(status, "text/plain", "no", more) end)
		eq(ask(world, connection, "pet", { id = 7 }).discriminator, "refused")
		status, more = "503 Service Unavailable", "Retry-After: 5\r\n"
		local got = ask(world, connection, "pet", { id = 7 })
		eq(got.discriminator, "not now")
		eq(got.after_ms, 5000)
		eq(ask(world, pets(world, "nobody there"), "pet", { id = 7 }).discriminator, "not now")
	end,

	gone_before_the_answer = function()
		local world = server.new()
		local connection = pets(world, function() return nil end)
		eq(ask(world, connection, "add", { body = object({ name = "Ann" }) }).discriminator, "unclear")
	end,

	stopped = function()
		local world, outcome = server.new(), nil
		local connection = pets(world, function() return server.answer("200 OK", "application/json", "{}") end)
		connection.call("pet", { id = 7 }, { on_ended = function(one) outcome = one end }).cancel()
		world.run(function() return outcome end)
		eq(outcome.discriminator, "stopped")
		eq(outcome.was_sent, false)
	end,

	mcp_goes_and_comes_back = function()
		local world, leaves = server.new(), true
		local connection
		mcp.connect(world.tools, mcp.over_stream(world.reach(function(received, send, leave, times)
			for line in received:gmatch("([^\n]*)\n") do
				local message = assert(json.parse(line)).fields
				local method, result = message.method, nil
				if method == "initialize" then result = '{"protocolVersion":"2025-06-18","capabilities":{"tools":{}},"serverInfo":{"name":"stand-in","version":"1"}}'
				elseif method == "tools/list" then result = '{"tools":[{"name":"add","inputSchema":{"type":"object","properties":{"a":{"type":"number"}},"required":["a"]}}]}'
				elseif method == "tools/call" then
					if leaves then leaves = false leave() return "" end
					result = '{"content":[{"type":"text","text":"opening ' .. times .. '"}]}'
				end
				if result then send('{"jsonrpc":"2.0","id":' .. json.serialize(message.id) .. ',"result":' .. result .. "}\n") end
			end
			return received:match("[^\n]*$")
		end)), function(one, why) connection = assert(one, why) end)
		world.run(function() return connection end)
		eq(ask(world, connection, "add", { a = 1 }).discriminator, "unclear")
		local seen = {}
		local stop = connection.follow(function(happening) seen[#seen + 1] = happening.discriminator end)
		world.run(function() return seen[#seen] == "there" end)
		stop()
		local got = ask(world, connection, "add", { a = 1 })
		eq(got.value.fields.content.items[1].fields.text, "opening 2")
	end,

	irc_ends_with_its_own_pong = function()
		local world = server.new()
		local speech = irc.read(text("irc.txt") .. text("irc.added.txt"))
		local connection = irc.connect(world.tools, world.reach(function(received, send)
			for line in received:gmatch("([^\n]*)\r\n") do
				if line:find("^USER ") then send(":s 001 ann :Welcome\r\n:s 005 ann A=1 :are supported\r\n") end
				if line == "WHOIS bob" then send(":s 311 ann bob b host * :Bob B\r\n:s 318 ann bob :End\r\n:carl!c@h PRIVMSG #x :hi there\r\n") end
				if line:find("^TOPIC ") then send(":s 482 ann #x :You're not channel operator\r\n") end
				local token = line:match("^PING :(.*)$")
				if token then send(":s PONG s :" .. token .. "\r\n") end
			end
			return received:match("[^\n]*$")
		end), speech, { nick = "ann", user = "ann", name = "Ann" })
		local heard
		connection.follow(function(happening) if happening.discriminator == "changed" then heard = happening end end)
		local got = ask(world, connection, "WHOIS", { mask = { discriminator = "list", items = { "bob" } } })
		eq(got.value.items[1].fields["real name"], "Bob B")
		eq(#got.value.items, 2)
		eq(heard.event_name, "PRIVMSG")
		eq(heard.value.fields.parameters.items[2], "hi there")
		local no = ask(world, connection, "TOPIC", { channel = "#x", topic = "z" })
		eq(no.discriminator, "refused")
		eq(no.code, "ERR_CHANOPRIVSNEEDED")
		eq(ask(world, connection, "PRIVMSG", { msgtarget = "#x", ["text to be sent"] = "a\r\nQUIT" }).discriminator, "wrong")
	end,

	imap_with_a_wrong_password = function()
		local world, tries = server.new(), 0
		local connection = imap.connect(world.tools, world.reach(function(received, send)
			if received == "" then send("* OK ready\r\n") end
			for tag in received:gmatch("(%S+) LOGIN [^\n]*\n") do
				tries = tries + 1
				send(tag .. " NO [AUTHENTICATIONFAILED] wrong\r\n")
			end
			return received:match("[^\n]*$")
		end), imap.speaker(text("imap.abnf") .. text("imap.added.abnf")), { user = "ann", password = "x" })
		eq(ask(world, connection, "noop", {}).discriminator, "refused")
		eq(tries, 1)
	end,

	news_that_come_and_a_site_that_goes = function()
		local world, seen, asked = server.new(), {}, 0
		local formats = feeds.formats({ text("atom.rnc"), text("rss.added.rnc") })
		eq(#formats.problems, 0)
		local connection = feeds.connect(world.tools, world.reach(server.http(function(_, _, _, head)
			asked = asked + 1
			if asked == 2 then return server.answer("503 Busy", "text/plain", "") end
			if head:find('If%-None%-Match: "a"') and asked < 5 then return "HTTP/1.1 304 Not Modified\r\nContent-Length: 0\r\n\r\n" end
			return server.answer("200 OK", "text/xml", "<rss version='2.0'><channel><title>T</title><link>x</link><description/><item><title>" .. asked .. "</title></item></channel></rss>", 'ETag: "a"\r\n')
		end)), formats, "/", { headers = {}, every_ms = 60000 })
		local stop = connection.follow(function(happening)
			seen[#seen + 1] = happening.discriminator == "changed" and happening.value.fields.feed.fields.channel.fields.item.items[1].fields.title or happening.discriminator
		end)
		world.run(function() return #seen == 4 end)
		stop()
		eq(table.concat(seen, " "), "1 away there 5")
	end,
}
