-- Handing over mail (SMTP, RFC 5321; RFC 4954 for who is asking). What can be said, and what an address is, comes from the grammar in the RFC.
-- Which command follows which, and what the replies mean, the RFC has only in prose, so that is written here.
--
--   smtp.speaker(text) -> an abnf.Speaker: data/net/smtp.abnf and then data/net/smtp.added.abnf
--   smtp.connect(tools, reach, speaker, options) -> a Connection (net.service) with one operation, "send". options: { host, keys, trust }
--     host: how this machine calls itself, such as "[127.0.0.1]". keys: { user, password } or nil. trust: of net.tls, to go on inside TLS
--     if the reach isn't already: nothing is sent then unless the server does it, too (STARTTLS, RFC 3207)
--
-- send opens a session for each message. "answer" means that the server has it now, for all of those that it doesn't name in `not_for`.
local abnf = require("net.abnf")
local hash = require("web.hash")
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")
local streams = require("net.streams")
local tls = require("net.tls")
local types = require("net.types")

local M = {}

--: local Json = json.Json
--: Keys = { user = String, password = String }
--: Options = { host = String, keys = Optional(Keys), trust = Optional(tls.Trust) }
--: local Tools = tls.Tools

-- Section 4.5.3.2: what a server may take for each reply, and after the message itself.
local SILENT_MS, END_MS = 300000, 600000

local PERSON = { is = "named", name = "Address" }
--: is(PERSON, types.Type)
local ABOUT = { name = "SMTP", about = "", names = { Address = { is = "text", format = "email" } }, gaps = {}, operations = { {
	name = "send", about = "Hands a message over to be delivered.", effect = "each", is_in_parts = false, is_old = false,
	takes = { is = "record", others = nil, fields = {
		{ name = "from", type = PERSON, is_required = false, about = "where it goes back to if it can't be delivered" },
		{ name = "to", type = { is = "list", of = PERSON, least = 1 }, is_required = true },
		{ name = "message", type = { is = "bytes" }, is_required = true, about = "as RFC 5322 has it, with its header" } } },
	gives = { is = "record", others = nil, fields = {
		{ name = "said", type = { is = "text" }, is_required = true },
		{ name = "not_for", type = { is = "record", fields = {}, others = { is = "text" } }, is_required = true, about = "to whom it won't go, and why" } } },
} } }
--: is(ABOUT, services.Service)

function M.speaker(text)
	--: is(text, String)
	return abnf.speaker((abnf.read(text)), { values = {}, whole = {} })
end
--: is_function(M.speaker, { String }, { abnf.Speaker })

--: Reply = { code = Number, lines = List(String) }
local function send(tools, reach, speaker, options, from, to, message, hearing)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(speaker, abnf.Speaker)
	--: is(options, Options)
	--: is(from, String)
	--: is(to, List(String))
	--: is(message, String)
	--: is(hearing, services.Hearing)
	local link, buffer, lines, is_over = nil, "", {}, false
	--: is(link, Optional(streams.Link)); is(lines, List(String))
	local was_sent, hear = false, nil
	--: is(hear, Optional(Function({ Reply }, {})))
	local cancel = function() end
	--: is(cancel, Function({}, {}))
	local give_up

	local function finish(outcome)
		--: is(outcome, services.Outcome)
		if is_over then return end
		is_over = true
		tools.wake(give_up, nil)
		cancel()
		local own = link
		if own then own:close() end
		hearing.ended(outcome)
	end
	local function fail(why)
		--: is(why, String)
		if was_sent then finish({ is = "unclear", why = why }) else finish({ is = "not now", why = why, after_ms = nil }) end
	end
	function give_up() fail("the server doesn't respond") end
	local function say(text, next_)
		--: is(text, String)
		--: is(next_, Function({ Reply }, {}))
		hear = next_
		tools.wake(give_up, tools.now_ms() + (was_sent and END_MS or SILENT_MS))
		local own = link
		if own then own:send(text) end
	end
	-- 4yz: not now, 5yz: never as it is (section 4.2.1).
	local function refuse(reply)
		--: is(reply, Reply)
		local why = table.concat(reply.lines, " ")
		if reply.code < 500 then finish({ is = "not now", why = why, after_ms = nil })
		else finish({ is = "refused", code = ("%d"):format(reply.code), why = why, value = { is = "null" } }) end
	end
	local function is_good(reply)
		--: is(reply, Reply)
		return reply.code >= 200 and reply.code < 400
	end
	local function command(rule, word, value)
		--: is(rule, String)
		--: is(word, String)
		--: is(value, Json)
		return (speaker.write(rule, { is = "object", fields = { [word] = value } }))
	end
	--: is_function(command, { String, String, Json }, { Optional(String) })

	local not_for = {}
	--: is(not_for, Map(String, Json))
	local function transfer()
		local count = 0
		local begin = command("mail", "MAIL FROM:", { is = "object", fields = { ["Reverse-path"] = from == "" and "<>" or "<" .. from .. ">" } })
		if not begin then return finish({ is = "wrong", problems = { "from: no address" } }) end
		local function name_next(i, last)
			--: is(i, Number)
			--: is(last, Optional(Reply))
			local one = to[i]
			if not one then
				if count == 0 and last then return refuse(last) end
				return say("DATA\r\n", function(reply)
					if reply.code ~= 354 then return refuse(reply) end
					was_sent = true
					-- A line that is only a dot would end it (section 4.5.2).
					local text = message:gsub("\r?\n", "\r\n"):gsub("^%.", ".."):gsub("\n%.", "\n..")
					if text:sub(-2) ~= "\r\n" then text = text .. "\r\n" end
					say(text .. ".\r\n", function(result)
						if not is_good(result) then return refuse(result) end
						finish({ is = "answer", value = { is = "object", fields = { said = table.concat(result.lines, " "), not_for = { is = "object", fields = not_for } } }, notes = {} })
					end)
				end)
			end
			local text = command("rcpt", "RCPT TO:", { is = "object", fields = { word = "<" .. one .. ">" } })
			if not text then return finish({ is = "wrong", problems = { "to: " .. one .. " is no address" } }) end
			say(text, function(reply)
				if is_good(reply) then count = count + 1 else not_for[one] = ("%d "):format(reply.code) .. table.concat(reply.lines, " ") end
				name_next(i + 1, reply)
			end)
		end
		--: is_function(name_next, { Number, Optional(Reply) }, {})
		say(begin, function(reply)
			if is_good(reply) then name_next(1, nil) else refuse(reply) end
		end)
	end

	local attach
	local function greet(is_inside)
		--: is(is_inside, Boolean)
		say("EHLO " .. options.host .. "\r\n", function(reply)
			if not is_good(reply) then return refuse(reply) end
			local can, mechanisms = {}, ""
			--: is(can, Set(String))
			for i, line in ipairs(reply.lines) do
				local word, rest = line:match("^(%S+)%s*(.*)$")
				if word and i > 1 then
					can[word:upper()] = true
					if word:upper() == "AUTH" then mechanisms = " " .. (rest or ""):upper() .. " " end
				end
			end
			local trust, keys = options.trust, options.keys
			if trust and not is_inside then
				if not can.STARTTLS then return finish({ is = "refused", code = "STARTTLS", why = "the server doesn't talk inside TLS", value = { is = "null" } }) end
				return say("STARTTLS\r\n", function(answer)
					if not is_good(answer) then return refuse(answer) end
					local own = link
					local stream = own and own:release()
					link, buffer = nil, ""
					if not stream then return end
					cancel = tls.upgrade(tools, trust, stream, reach.name:gsub(":%d+$", ""), function(inside, why)
						if not inside then return fail(why or "") end
						attach(inside)
						greet(true)
					end)
				end)
			end
			if not keys then return transfer() end
			if not mechanisms:find(" PLAIN ", 1, true) then return finish({ is = "refused", code = "AUTH", why = "the server doesn't take a password (AUTH PLAIN)", value = { is = "null" } }) end
			say("AUTH PLAIN " .. hash.base64("\0" .. keys.user .. "\0" .. keys.password) .. "\r\n", function(answer)
				if is_good(answer) then transfer() else refuse(answer) end
			end)
		end)
	end
	--: is_function(greet, { Boolean }, {})

	function attach(stream)
		--: is(stream, streams.Stream)
		link = streams.link(stream, { got = function(piece)
			--: is(piece, String)
			buffer = buffer .. piece
			while not is_over do
				local line, stop = buffer:match("^([^\n]*)\n()")
				if not line then return end
				buffer = buffer:sub(stop or 1)
				local code, mark, text = line:gsub("\r$", ""):match("^(%d%d%d)([ -]?)(.*)$")
				if not code then
					local why = "no reply: " .. line:sub(1, 80)
					-- As long as the mail wasn't sent, nobody has it, whoever this is.
					return finish(was_sent and { is = "broken", why = why } or { is = "not now", why = why, after_ms = nil })
				end
				lines[#lines + 1] = text or ""
				if mark ~= "-" then
					local reply, own = { code = tonumber(code) or 0, lines = lines }, hear
					--: is(reply, Reply)
					lines, hear = {}, nil
					if own then own(reply) end
				end
			end
		end, ended = fail, sent = function() if was_sent then tools.wake(give_up, tools.now_ms() + END_MS) end end })
	end
	--: is_function(attach, { streams.Stream }, {})
	cancel = reach.open(function(stream, why)
		if not stream then return fail(why or "it can't be reached") end
		hear = function(reply) if is_good(reply) then greet(false) else refuse(reply) end end
		tools.wake(give_up, tools.now_ms() + SILENT_MS)
		attach(stream)
	end)
	return { stop = function() finish({ is = "stopped", was_sent = was_sent }) end }
end
--: is_function(send, { Tools, streams.Reach, abnf.Speaker, Options, String, List(String), String, services.Hearing }, { services.Call })

function M.connect(tools, reach, speaker, options)
	--: is(tools, Tools)
	--: is(reach, streams.Reach)
	--: is(speaker, abnf.Speaker)
	--: is(options, Options)
	return { about = ABOUT, call = function(name, arguments, hearing)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(hearing, services.Hearing)
		local problems = services.checked(ABOUT, name, arguments)
		if problems then
			local is_over = false
			local function ended(outcome)
				--: is(outcome, services.Outcome)
				if not is_over then is_over = true hearing.ended(outcome) end
			end
			tools.wake(function() ended({ is = "wrong", problems = problems }) end, tools.now_ms())
			return { stop = function() ended({ is = "stopped", was_sent = false }) end }
		end
		local to, from, message, list = {}, arguments.from, arguments.message, arguments.to
		--: is(to, List(String))
		for _, one in ipairs(schema.items(list) or {}) do if type(one) == "string" then to[#to + 1] = one end end
		return send(tools, reach, speaker, options, type(from) == "string" and from or "", to, type(message) == "string" and message or "", hearing)
	end }
end
--: is_function(M.connect, { Tools, streams.Reach, abnf.Speaker, Options }, { services.Connection })

return M
