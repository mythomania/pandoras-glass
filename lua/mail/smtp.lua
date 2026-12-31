-- Mail through a server that speaks SMTP (net.smtp).
--
--   smtp_sender({ tools, connection, from }) -> a mail.MailSender. from: a mail.Person: who all of it is from
local hash = require("web.hash")
local json = require("web.json")
local mails = require("mail.mail")
local message = require("mail.message")
local outcomes = require("services.results_from_responses")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), random_bytes = Function({ Number }, { String }) }
--: extends(Tools, results.EventLoop)
--: Options = { tools = Tools, connection = services.Connection, from = mails.Person }

return function(options)
	--: is(options, Options)
	local tools, connection, from = options.tools, options.connection, options.from
	return { send_mail = function(mail, told)
		--: is(mail, mails.NewMail)
		--: is(told, results.ResultCallback(mails.SentMail))
		local by_address, addresses = {}, {}
		--: is(by_address, Map(String, mails.Person)); is(addresses, List(json.Json))
		for _, list in ipairs({ mail.recipients, mail.copy_recipients, mail.hidden_recipients }) do
			for _, one in ipairs(list) do
				if not by_address[one.address] then addresses[#addresses + 1] = one.address end
				by_address[one.address] = one
			end
		end
		if #addresses == 0 then return results.deliver_later(tools, told, results.failed("it has no recipients")) end
		local now, id = tools.now_unix_seconds(), message.new_id(from, hash.hex_from_bytes(tools.random_bytes(16)))
		local bytes = message.write(mail, from, { unix_time = now, message_id = id })
		return connection.call("send", { from = from.address, to = { discriminator = "list", items = addresses }, message = bytes }, { on_partial_result = nil, on_progress = nil, on_ended = function(outcome)
			--: is(outcome, services.CallOutcome)
			if outcome.discriminator ~= "answer" then return told(outcomes.error_result_from_outcome(outcome, true)) end
			local fields, not_sent_to = schema.fields_from_json(outcome.value), {}
			--: is(not_sent_to, List(mails.FailedRecipient))
			for address, why in pairs(fields and schema.fields_from_json(fields.not_for) or {}) do
				not_sent_to[#not_sent_to + 1] = { person = by_address[address] or { name = "", address = address }, error_message = schema.text_from_json(why) or "" }
			end
			local sent = { not_sent_to = not_sent_to, reference = message.reference(mail, id), sent_at_unix_seconds = now } --: is(sent, mails.SentMail)
			told(results.success(sent))
		end })
	end }
end
