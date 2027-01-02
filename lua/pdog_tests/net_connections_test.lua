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
local butlerd = require("net.butlerd")
local sftp = require("net.sftp")
local smtp = require("net.smtp")

local PETS = assert(openapi.service_from_document(assert(json.parse([[{ "openapi": "3.1.0", "info": { "title": "Pets", "version": "1" }, "paths": {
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
	return routes.connect(world.tools, world.reach(type(answer) == "string" and answer or server.http(answer)), PETS.service_description, PETS.routes, { base_path = "", headers = {} })
end
local function text(name) return support.read(support.root .. "/data/net/" .. name) end

-- A server for SMTP that notes what it's told. replies: for a line, instead of "250 ok"
local function smtp_server(heard, replies)
	local is_content = false
	return function(received, send)
		if received == "" then
			if #heard == 0 then send("220 hello\r\n") end
			return ""
		end
		while true do
			local stop = received:find(is_content and "\r\n.\r\n" or "\r\n", 1, true)
			if not stop then return received end
			local line = received:sub(1, stop - 1)
			received = received:sub(stop + (is_content and 5 or 2))
			heard[#heard + 1] = line
			if is_content then
				is_content = false
				send("250 2.0.0 taken\r\n")
			elseif line == "DATA" then
				is_content = true
				send("354 go on\r\n")
			else send(replies[line] or "250 ok\r\n") end
		end
	end
end
local function send_mail(replies, security, credentials)
	local world, heard = server.new(), {}
	local connection = smtp.connect(world.tools, world.reach(smtp_server(heard, replies)), smtp.create_grammar(text("smtp.abnf") .. text("smtp.added.abnf")),
		{ client_name = "[127.0.0.1]", credentials = credentials, transport_security = security })
	local outcome = ask(world, connection, "send", { from = "ann@example.org", to = { discriminator = "list", items = { "bob@example.org", "eve@example.org" } }, message = "Subject: x\n\n.\nend" })
	return outcome, heard
end

local function uint32(number) return string.char(math.floor(number / 16777216) % 256, math.floor(number / 65536) % 256, math.floor(number / 256) % 256, number % 256) end
local function counted(bytes) return uint32(#bytes) .. bytes end
local function uint32_at(bytes, position)
	local a, b, c, d = bytes:byte(position, position + 3)
	return a * 16777216 + b * 65536 + c * 256 + d
end
-- A server for SFTP. answer(type, id, body) -> the type and what follows the id in the response. The numbers are those of draft-ietf-secsh-filexfer-02, section 3
local function sftp_server(world, answer)
	local sent_until_ms = 0
	return function(received, send_now)
		-- The last byte of each packet arrives by itself, and everything in order.
		local function send(bytes)
			sent_until_ms = math.max(sent_until_ms, world.tools.now_ms())
			world.tools.schedule(function() send_now(bytes:sub(1, -2)) end, sent_until_ms)
			sent_until_ms = sent_until_ms + 1
			world.tools.schedule(function() send_now(bytes:sub(-1)) end, sent_until_ms)
		end
		while #received >= 4 and #received >= 4 + uint32_at(received, 1) do
			local length = uint32_at(received, 1)
			local kind, body = received:byte(5), received:sub(6, 4 + length)
			received = received:sub(5 + length)
			if kind == 1 then send(counted("\2" .. uint32(3) .. counted("posix-rename@openssh.com") .. counted("1")))
			else
				local id = uint32_at(body, 1)
				local response, rest = answer(kind, body:sub(5))
				send(counted(string.char(response) .. uint32(id) .. rest))
			end
		end
		return received
	end
end
local function status(number, message) return 101, uint32(number) .. counted(message) .. counted("") end
local SFTP = sftp.parse_description(text("sftp.packets"))

return {
	mail_goes_to_those_who_are_taken = function()
		local outcome, heard = send_mail({ ["EHLO [127.0.0.1]"] = "250-example\r\n250 AUTH PLAIN\r\n", ["RCPT TO:<eve@example.org>"] = "550 nobody\r\n" }, { discriminator = "connector" }, { user_name = "ann", password = "x" })
		assert(outcome.discriminator == "answer", outcome.error_message)
		eq(json.serialize(outcome.value), '{"not_for":{"eve@example.org":"550 nobody"},"said":"2.0.0 taken"}')
		eq(table.concat(heard, "|"), "EHLO [127.0.0.1]|AUTH PLAIN AGFubgB4|MAIL FROM:<ann@example.org>|RCPT TO:<bob@example.org>|RCPT TO:<eve@example.org>|DATA|Subject: x\r\n\r\n..\r\nend")
	end,

	-- RFC 3207: without STARTTLS, neither the password nor the mail may go out.
	mail_that_would_go_out_unencrypted = function()
		local outcome, heard = send_mail({ ["EHLO [127.0.0.1]"] = "250-example\r\n250 AUTH PLAIN\r\n" }, { discriminator = "starttls", trust_store = {} }, { user_name = "ann", password = "x" })
		eq(outcome.discriminator .. " " .. outcome.code, "refused STARTTLS")
		eq(table.concat(heard, "|"), "EHLO [127.0.0.1]")
	end,

	files_over_sftp = function()
		local content = ("0123456789"):rep(10000)
		local world, open, renamed, written = server.new(), {}, nil, {}
		local connection = sftp.connect(world.tools, world.reach(sftp_server(world, function(kind, body)
			if kind == 3 then
				local name = body:sub(5, 4 + uint32_at(body, 1))
				if name == "missing" then return status(2, "not there") end
				open[name] = true
				return 102, counted(name)
			end
			local handle = body:sub(5, 4 + uint32_at(body, 1))
			local rest = body:sub(5 + #handle)
			if kind == 4 then open[handle] = nil return status(0, "") end
			if kind == 8 then return 105, uint32(1) .. uint32(0) .. uint32(#content) end
			if kind == 5 then
				-- Half of what is asked for, which a server may do.
				local offset, count = uint32_at(rest, 5), uint32_at(rest, 9)
				if offset >= #content then return status(1, "the end") end
				return 103, counted(content:sub(offset + 1, offset + math.ceil(count / 2)))
			end
			if kind == 6 then written[#written + 1] = uint32_at(rest, 5) .. ":" .. rest:sub(13) return status(0, "") end
			if kind == 11 then return 102, counted("directory") end
			if kind == 12 then
				if open.directory then return status(1, "the end") end
				open.directory = true
				return 104, uint32(2) .. counted(".") .. counted("") .. uint32(0) .. counted("a") .. counted("long a") .. uint32(1) .. uint32(0) .. uint32(5)
			end
			if kind == 200 then renamed = handle .. " " .. rest:sub(5) return status(0, "") end
			error("what is " .. kind)
		end)), SFTP)
		local progress = {}
		local got = ask(world, connection, "get", { path = "x" }, { on_progress = function(done, all) progress[#progress + 1] = done .. "/" .. all end })
		assert(got.discriminator == "answer", got.error_message)
		assert(got.value == content, "another content")
		eq(progress[#progress], "100000/100000")
		eq(ask(world, connection, "get", { path = "x", offset = 5, count = 40000 }).value, content:sub(6, 40005))
		local missing = ask(world, connection, "get", { path = "missing" })
		eq(missing.discriminator .. " " .. missing.code .. " " .. missing.error_message, "refused NO_SUCH_FILE not there")
		eq(ask(world, connection, "put", { path = "y", content = "new", offset = 7 }).discriminator, "answer")
		eq(table.concat(written, "|"), "7:new")
		eq(json.serialize(ask(world, connection, "list", { path = "/" }).value), '[{"attrs":{"size":5},"filename":"a","longname":"long a"}]')
		eq(ask(world, connection, "rename-over", { oldpath = "a", newpath = "b" }).discriminator, "answer")
		eq(renamed, "posix-rename@openssh.com a" .. uint32(1) .. "b")
		eq(open.x, nil)
		connection.close()
	end,

	-- It tells who it is first, and what butlerd asks and says in between arrives.
	butlerd_in_both_directions = function()
		local world, heard, notified = server.new(), {}, nil
		local connection = butlerd.connect(world.tools, world.reach(function(received, send)
			for line in received:gmatch("([^\n]*)\n") do
				local message = assert(json.parse(line, 100)).fields
				heard[#heard + 1] = message.method or "result " .. json.serialize(message.result)
				if message.method == "Meta.Authenticate" then
					eq(message.params.fields.secret, "s")
					send('{"jsonrpc":"2.0","id":' .. message.id .. ',"result":{"ok":true}}\n')
				elseif message.method == "Fetch.Caves" then
					send('{"jsonrpc":"2.0","method":"Log","params":{"message":"hi"}}\n{"jsonrpc":"2.0","id":9,"method":"AcceptLicense","params":{"text":"t"}}\n')
					send('{"jsonrpc":"2.0","id":' .. message.id .. ',"result":{"items":[],"nextCursor":"n"}}\n')
				end
			end
			return received:match("([^\n]*)$")
		end), butlerd.service_from_description(assert(json.parse(text("butlerd.json"), 400))), { secret = "s", answer_request = function(name, arguments)
			eq(name .. " " .. arguments.text, "AcceptLicense t")
			return object({ accept = true })
		end, on_notification = function(name, arguments) notified = name .. " " .. arguments.message end })
		local got = ask(world, connection, "Fetch.Caves", {})
		assert(got.discriminator == "answer", got.error_message)
		eq(got.value.fields.nextCursor, "n")
		eq(notified, "Log hi")
		world.run(function() return #heard == 3 end)
		eq(table.concat(heard, "|"), 'Meta.Authenticate|Fetch.Caves|result {"accept":true}')
		connection.close()
		eq(ask(world, connection, "Fetch.Caves", {}).discriminator, "not now")
	end,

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
		local read = assert(openapi.service_from_document(assert(json.parse([[{ "openapi": "3.0.0", "info": { "title": "F", "version": "1" }, "paths": { "/f": { "get": { "operationId": "f",
			"responses": { "200": { "description": "", "content": { "*/*": { "schema": { "type": "string", "format": "binary" } } } } } } } } }]]))))
		local connection = routes.connect(world.tools, world.reach(server.http(function() return server.answer("200 OK", "application/json", '{ "a" : 1 }') end)), read.service_description, read.routes, { base_path = "", headers = {} })
		eq(ask(world, connection, "f", {}).value, '{ "a" : 1 }')
	end,

	refused_and_not_now = function()
		local world, status, more = server.new(), "404 Not Found", ""
		local connection = pets(world, function() return server.answer(status, "text/plain", "no", more) end)
		eq(ask(world, connection, "pet", { id = 7 }).discriminator, "refused")
		status, more = "503 Service Unavailable", "Retry-After: 5\r\n"
		local got = ask(world, connection, "pet", { id = 7 })
		eq(got.discriminator, "not now")
		eq(got.retry_after_ms, 5000)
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
		mcp.connect(world.tools, mcp.create_stream_transport(world.reach(function(received, send, leave, times)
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
		local stop = connection.subscribe_to_events(function(event) seen[#seen + 1] = event.discriminator end)
		world.run(function() return seen[#seen] == "connected" end)
		stop()
		local got = ask(world, connection, "add", { a = 1 })
		eq(got.value.fields.content.items[1].fields.text, "opening 2")
	end,

	irc_ends_with_its_own_pong = function()
		local world = server.new()
		local speech = irc.protocol_from_text(text("irc.txt") .. text("irc.added.txt"))
		local connection = irc.connect(world.tools, world.reach(function(received, send)
			for line in received:gmatch("([^\n]*)\r\n") do
				if line:find("^USER ") then send(":s 001 ann :Welcome\r\n:s 005 ann A=1 :are supported\r\n") end
				if line == "WHOIS bob" then send(":s 311 ann bob b host * :Bob B\r\n:s 318 ann bob :End\r\n:carl!c@h PRIVMSG #x :hi there\r\n") end
				if line:find("^TOPIC ") then send(":s 482 ann #x :You're not channel operator\r\n") end
				local token = line:match("^PING :(.*)$")
				if token then send(":s PONG s :" .. token .. "\r\n") end
			end
			return received:match("[^\n]*$")
		end), speech, { initial_nickname = "ann", user_name = "ann", real_name = "Ann" })
		local heard
		connection.subscribe_to_events(function(event) if event.discriminator == "changed" then heard = event end end)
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
		end), imap.create_grammar(text("imap.abnf") .. text("imap.added.abnf")), { user_name = "ann", password = "x" })
		eq(ask(world, connection, "noop", {}).discriminator, "refused")
		eq(tries, 1)
	end,

	news_that_come_and_a_site_that_goes = function()
		local world, seen, asked = server.new(), {}, 0
		local formats = feeds.formats_from_schemas({ text("atom.rnc"), text("rss.added.rnc") })
		eq(#formats.problems, 0)
		local connection = feeds.connect(world.tools, world.reach(server.http(function(_, _, _, head)
			asked = asked + 1
			if asked == 2 then return server.answer("503 Busy", "text/plain", "") end
			if head:find('If%-None%-Match: "a"') and asked < 5 then return "HTTP/1.1 304 Not Modified\r\nContent-Length: 0\r\n\r\n" end
			return server.answer("200 OK", "text/xml", "<rss version='2.0'><channel><title>T</title><link>x</link><description/><item><title>" .. asked .. "</title></item></channel></rss>", 'ETag: "a"\r\n')
		end)), formats, "/", { headers = {}, poll_interval_ms = 60000 })
		local stop = connection.subscribe_to_events(function(happening)
			seen[#seen + 1] = happening.discriminator == "changed" and happening.value.fields.feed.fields.channel.fields.item.items[1].fields.title or happening.discriminator
		end)
		world.run(function() return #seen == 4 end)
		stop()
		eq(table.concat(seen, " "), "1 disconnected connected 5")
	end,
	-- With a stand-in for win.dll, which can't run here.
	windows_refuses_a_connection_with_an_address_filter = function()
		local waiting, connects = {}, 0
		local event_loop = { schedule = function(callback, at_ms) waiting[callback] = at_ms end, watch = function() return function() end end }
		local network = require("windows.network")({ c = { win_connect = function()
				connects = connects + 1
				return nil, 1
			end, win_message = function() return 0 end }, memory = support.memory, event_loop = event_loop, now_ms = function() return 0 end, now_unix_seconds = function() return 0 end, certificates = function() return nil end, log = error })
		local function run_waiting()
			local callbacks = waiting
			waiting = {}
			for callback in pairs(callbacks) do callback() end
		end
		local function always() return true end
		local stream, error_message, call_count = nil, nil, 0
		local connector = network.create_tcp_connector("example.org", 80, always)
		connector.open(function(...)
			stream, error_message = ...
			call_count = call_count + 1
		end)
		eq(call_count, 0, "it calls back only after open has returned")
		run_waiting()
		eq(call_count, 1) eq(stream, nil) assert(error_message:find("local network", 1, true), error_message)
		connector.open(function() error("called after it was stopped") end)()
		run_waiting()
		eq(connects, 0)
		-- Without a filter it connects as before.
		network.create_tcp_connector("example.org", 80).open(function() end)
		run_waiting()
		eq(connects, 1)
	end,
}
