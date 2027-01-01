-- Sends mail over SMTP (RFC 5321), with authentication (RFC 4954) and STARTTLS (RFC 3207).
--
-- The syntax of commands and addresses comes from the grammar of the RFC. The order of the commands and the meaning of the replies are
-- written by hand, because the RFC has them only in prose.
local abnf = require("net.abnf")
local hash = require("web.hash")
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")
local streams = require("net.streams")
local tls = require("net.tls")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: SmtpCredentials = { user_name = String, password = String }
-- starttls: Nothing but the greeting is sent unless the server offers STARTTLS. connector: The connector already leads through TLS. none:
-- The mail and the password are sent unencrypted.
--: SmtpTransportSecurity = OneOf({ discriminator = "starttls", trust_store = tls.TrustStore }, { discriminator = "connector" }, { discriminator = "none" })
-- client_name: How this computer introduces itself, such as "[127.0.0.1]".
--: SmtpOptions = { client_name = String, credentials = Optional(SmtpCredentials), transport_security = SmtpTransportSecurity }

-- How long a server may take for a reply, and for the one after the message (section 4.5.3.2).
local REPLY_TIMEOUT_MS, MESSAGE_REPLY_TIMEOUT_MS = 300000, 600000

local ADDRESS_TYPE = { discriminator = "named", name = "Address" }
--: is(ADDRESS_TYPE, types.DataType)
local SERVICE_DESCRIPTION = { name = "SMTP", description = "", named_types = { Address = { discriminator = "text", format = "email" } }, gaps = {}, operations = { {
	name = "send", documentation = "Hands a message over to be delivered.", effect = "non_idempotent", has_partial_results = false, is_deprecated = false,
	argument_data_type = { discriminator = "record", additional_fields_type = nil, fields = {
		{ name = "from", data_type = ADDRESS_TYPE, is_required = false, description = "where it goes back to if it can't be delivered" },
		{ name = "to", data_type = { discriminator = "list", element_type = ADDRESS_TYPE, min_items = 1 }, is_required = true },
		{ name = "message", data_type = { discriminator = "bytes" }, is_required = true, description = "as RFC 5322 has it, with its header" } } },
	result_data_type = { discriminator = "record", additional_fields_type = nil, fields = {
		{ name = "said", data_type = { discriminator = "text" }, is_required = true },
		{ name = "not_for", data_type = { discriminator = "record", fields = {}, additional_fields_type = { discriminator = "text" } }, is_required = true, description = "to whom it won't go, and why" } } },
} } }
--: is(SERVICE_DESCRIPTION, services.Service)

-- text: data/net/smtp.abnf followed by data/net/smtp.added.abnf.
function M.create_grammar(text)
	--: is(text, String)
	--: returns(abnf.AbnfCodec)
	return abnf.create_codec((abnf.parse_grammar(text)), { rule_codecs = {}, text_rules = {} })
end

--: SmtpReply = { code = Number, lines = List(String) }
local function send_message(event_loop, connector, grammar, options, sender, recipients, message, handlers)
	--: is(event_loop, results.EventLoop)
	--: is(connector, streams.Connector)
	--: is(grammar, abnf.AbnfCodec)
	--: is(options, SmtpOptions)
	--: is(sender, String)
	--: is(recipients, List(String))
	--: is(message, String)
	--: is(handlers, services.CallHandlers)
	--: returns(results.Operation)
	local link, received, reply_lines, has_ended = nil, "", {}, false
	--: is(link, Optional(streams.Link)); is(reply_lines, List(String))
	local was_sent, on_reply = false, nil
	--: is(on_reply, Optional(Function({ SmtpReply }, {})))
	local cancel_opening = function() end
	--: is(cancel_opening, Function({}, {}))
	local on_timeout

	local function finish(outcome)
		--: is(outcome, services.CallOutcome)
		--: returns()
		if has_ended then return end
		has_ended = true
		event_loop.schedule(on_timeout, nil)
		cancel_opening()
		local open_link = link
		if open_link then open_link:close() end
		handlers.on_ended(outcome)
	end
	local function fail(error_message)
		--: is(error_message, String)
		--: returns()
		if was_sent then finish({ discriminator = "unclear", error_message = error_message }) else finish({ discriminator = "not now", error_message = error_message, retry_after_ms = nil }) end
	end
	function on_timeout() fail("the server doesn't respond") end
	local function send_command(command_text, callback)
		--: is(command_text, String)
		--: is(callback, Function({ SmtpReply }, {}))
		--: returns()
		on_reply = callback
		event_loop.schedule(on_timeout, event_loop.now_ms() + (was_sent and MESSAGE_REPLY_TIMEOUT_MS or REPLY_TIMEOUT_MS))
		local open_link = link
		if open_link then open_link:send(command_text) end
	end
	-- 4yz is a temporary failure, 5yz a permanent one (section 4.2.1).
	local function finish_with_refusal(reply)
		--: is(reply, SmtpReply)
		--: returns()
		local error_message = table.concat(reply.lines, " ")
		if reply.code < 500 then finish({ discriminator = "not now", error_message = error_message, retry_after_ms = nil })
		else finish({ discriminator = "refused", code = ("%d"):format(reply.code), error_message = error_message, value = { discriminator = "null" } }) end
	end
	local function is_positive(reply)
		--: is(reply, SmtpReply)
		--: returns(Boolean)
		return reply.code >= 200 and reply.code < 400
	end
	local function encode_command(rule_name, keyword, value)
		--: is(rule_name, String)
		--: is(keyword, String)
		--: is(value, Json)
		--: returns(Optional(String))
		return (grammar.format_rule_value(rule_name, { discriminator = "object", fields = { [keyword] = value } }))
	end

	local refused_recipients = {}
	--: is(refused_recipients, Map(String, Json))
	local function start_transaction()
		local accepted_count = 0
		local mail_command = encode_command("mail", "MAIL FROM:", { discriminator = "object", fields = { ["Reverse-path"] = sender == "" and "<>" or "<" .. sender .. ">" } })
		if not mail_command then return finish({ discriminator = "wrong", problems = { "from: no address" } }) end
		local function send_next_recipient(index, last_reply)
			--: is(index, Number)
			--: is(last_reply, Optional(SmtpReply))
			--: returns()
			local recipient = recipients[index]
			if not recipient then
				if accepted_count == 0 and last_reply then return finish_with_refusal(last_reply) end
				return send_command("DATA\r\n", function(reply)
					if reply.code ~= 354 then return finish_with_refusal(reply) end
					was_sent = true
					-- A line that contains only a dot would end the message (section 4.5.2).
					local text = message:gsub("\r?\n", "\r\n"):gsub("^%.", ".."):gsub("\n%.", "\n..")
					if text:sub(-2) ~= "\r\n" then text = text .. "\r\n" end
					send_command(text .. ".\r\n", function(result)
						if not is_positive(result) then return finish_with_refusal(result) end
						finish({ discriminator = "answer", value = { discriminator = "object", fields = { said = table.concat(result.lines, " "), not_for = { discriminator = "object", fields = refused_recipients } } }, deviations = {} })
					end)
				end)
			end
			local text = encode_command("rcpt", "RCPT TO:", { discriminator = "object", fields = { word = "<" .. recipient .. ">" } })
			if not text then return finish({ discriminator = "wrong", problems = { "to: " .. recipient .. " is no address" } }) end
			send_command(text, function(reply)
				if is_positive(reply) then accepted_count = accepted_count + 1 else refused_recipients[recipient] = ("%d "):format(reply.code) .. table.concat(reply.lines, " ") end
				send_next_recipient(index + 1, reply)
			end)
		end
		send_command(mail_command, function(reply)
			if is_positive(reply) then send_next_recipient(1, nil) else finish_with_refusal(reply) end
		end)
	end

	local attach_stream
	local function send_ehlo(has_started_tls)
		--: is(has_started_tls, Boolean)
		--: returns()
		send_command("EHLO " .. options.client_name .. "\r\n", function(reply)
			if not is_positive(reply) then return finish_with_refusal(reply) end
			local extensions, auth_mechanisms = {}, ""
			--: is(extensions, Set(String))
			for line_number, line in ipairs(reply.lines) do
				local keyword, parameters = line:match("^(%S+)%s*(.*)$")
				if keyword and line_number > 1 then
					extensions[keyword:upper()] = true
					if keyword:upper() == "AUTH" then auth_mechanisms = " " .. (parameters or ""):upper() .. " " end
				end
			end
			local transport_security, credentials = options.transport_security, options.credentials
			if transport_security.discriminator == "starttls" and not has_started_tls then
				if not extensions.STARTTLS then return finish({ discriminator = "refused", code = "STARTTLS", error_message = "the server doesn't talk inside TLS", value = { discriminator = "null" } }) end
				return send_command("STARTTLS\r\n", function(tls_reply)
					if not is_positive(tls_reply) then return finish_with_refusal(tls_reply) end
					local open_link = link
					local plain_stream = open_link and open_link:release()
					link, received = nil, ""
					if not plain_stream then return end
					cancel_opening = tls.create_tls_stream(event_loop, transport_security.trust_store, plain_stream, connector.name:gsub(":%d+$", ""), function(tls_stream, error_message)
						if not tls_stream then return fail(error_message or "") end
						attach_stream(tls_stream)
						send_ehlo(true)
					end)
				end)
			end
			if not credentials then return start_transaction() end
			if not auth_mechanisms:find(" PLAIN ", 1, true) then return finish({ discriminator = "refused", code = "AUTH", error_message = "the server doesn't take a password (AUTH PLAIN)", value = { discriminator = "null" } }) end
			send_command("AUTH PLAIN " .. hash.base64_from_bytes("\0" .. credentials.user_name .. "\0" .. credentials.password) .. "\r\n", function(auth_reply)
				if is_positive(auth_reply) then start_transaction() else finish_with_refusal(auth_reply) end
			end)
		end)
	end

	function attach_stream(stream)
		--: is(stream, streams.Stream)
		--: returns()
		link = streams.create_link(stream, { on_data = function(bytes)
			--: is(bytes, String)
			received = received .. bytes
			while not has_ended do
				local line, next_line = received:match("^([^\n]*)\n()")
				if not line then return end
				received = received:sub(next_line or 1)
				local code, mark, text = line:gsub("\r$", ""):match("^(%d%d%d)([ -]?)(.*)$")
				if not code then
					local error_message = "no reply: " .. line:sub(1, 80)
					-- Before the message was sent, no server can have accepted it, so trying again is safe.
					return finish(was_sent and { discriminator = "broken", error_message = error_message } or { discriminator = "not now", error_message = error_message, retry_after_ms = nil })
				end
				reply_lines[#reply_lines + 1] = text or ""
				if mark ~= "-" then
					local reply, callback = { code = tonumber(code) or 0, lines = reply_lines }, on_reply
					--: is(reply, SmtpReply)
					reply_lines, on_reply = {}, nil
					if callback then callback(reply) end
				end
			end
		end, on_ended = fail, on_bytes_sent = function() if was_sent then event_loop.schedule(on_timeout, event_loop.now_ms() + MESSAGE_REPLY_TIMEOUT_MS) end end })
	end
	cancel_opening = connector.open(function(stream, error_message)
		if not stream then return fail(error_message or "it can't be reached") end
		on_reply = function(greeting) if is_positive(greeting) then send_ehlo(false) else finish_with_refusal(greeting) end end
		event_loop.schedule(on_timeout, event_loop.now_ms() + REPLY_TIMEOUT_MS)
		attach_stream(stream)
	end)
	return { cancel = function() finish({ discriminator = "stopped", was_sent = was_sent }) end }
end

-- Opens a session for each message. "answer" means that the server has accepted the message for every recipient except those in `not_for`.
function M.connect(event_loop, connector, grammar, options)
	--: is(event_loop, results.EventLoop)
	--: is(connector, streams.Connector)
	--: is(grammar, abnf.AbnfCodec)
	--: is(options, SmtpOptions)
	--: returns(services.Connection)
	return { service_description = SERVICE_DESCRIPTION, call = function(name, arguments, handlers)
		--: is(name, String)
		--: is(arguments, services.Arguments)
		--: is(handlers, services.CallHandlers)
		local problems = services.check_arguments(SERVICE_DESCRIPTION, name, arguments)
		if problems then
			local has_ended = false
			local function finish(outcome)
				--: is(outcome, services.CallOutcome)
				--: returns()
				if not has_ended then has_ended = true handlers.on_ended(outcome) end
			end
			event_loop.schedule(function() finish({ discriminator = "wrong", problems = problems }) end, event_loop.now_ms())
			return { cancel = function() finish({ discriminator = "stopped", was_sent = false }) end }
		end
		local recipients, sender, message, list = {}, arguments.from, arguments.message, arguments.to
		--: is(recipients, List(String))
		for _, recipient in ipairs(schema.items_from_json(list) or {}) do if type(recipient) == "string" then recipients[#recipients + 1] = recipient end end
		return send_message(event_loop, connector, grammar, options, type(sender) == "string" and sender or "", recipients, type(message) == "string" and message or "", handlers)
	end }
end

return M
