-- From lua/mails/mail.lua. Made by tools/watched/write.lua: don't change it here.
local mail = require("mails.mail")
local watching = require("watching")

--: local Watcher = watching.Watcher
local kinds, M = {}, {}

function kinds.Person(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Person)
		return "Person { " .. "name = " .. watching.text.describe(value.name) .. ", address = " .. watching.text.describe(value.address) .. " }"
	end
	return { describe = describe, wrap = function(value)
		return value
	end }
end
--: is_function(kinds.Person, { Watcher }, { watching.Kind(mail.Person) })

function kinds.Attachment(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Attachment)
		return "Attachment { " .. "name = " .. watching.text.describe(value.name) .. ", content_type = " .. watching.text.describe(value.content_type) .. ", content = " .. watching.text.describe(value.content) .. " }"
	end
	return { describe = describe, wrap = function(value)
		return value
	end }
end
--: is_function(kinds.Attachment, { Watcher }, { watching.Kind(mail.Attachment) })

function kinds.MailContent(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.MailContent)
		return "MailContent { " .. "text = " .. watching.optional(watching.text).describe(value.text) .. ", html = " .. watching.optional(watching.text).describe(value.html) .. ", attachments = " .. watching.list(kinds.Attachment(watcher)).describe(value.attachments) .. " }"
	end
	return { describe = describe, wrap = function(value)
		return value
	end }
end
--: is_function(kinds.MailContent, { Watcher }, { watching.Kind(mail.MailContent) })

function kinds.Mail(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Mail)
		return "Mail { " .. "sender = " .. watching.optional(kinds.Person(watcher)).describe(value.sender) .. ", recipients = " .. watching.list(kinds.Person(watcher)).describe(value.recipients) .. ", copy_recipients = " .. watching.list(kinds.Person(watcher)).describe(value.copy_recipients) .. ", subject = " .. watching.text.describe(value.subject) .. ", message_id = " .. watching.text.describe(value.message_id) .. ", arrived_at_unix_seconds = " .. watching.number.describe(value.arrived_at_unix_seconds) .. ", is_read = " .. watching.boolean.describe(value.is_read) .. " }"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, mail.Mail)
		local function on() return describe(value) end
		return {
			sender = value.sender,
			recipients = value.recipients,
			copy_recipients = value.copy_recipients,
			subject = value.subject,
			message_id = value.message_id,
			arrived_at_unix_seconds = value.arrived_at_unix_seconds,
			is_read = value.is_read,
			read = watching.called(watcher, on, "read", value.read, kinds.MailContent(watcher)),
			mark_as_read = watching.called(watcher, on, "mark_as_read", value.mark_as_read, kinds.Mail(watcher)),
			mark_as_unread = watching.called(watcher, on, "mark_as_unread", value.mark_as_unread, kinds.Mail(watcher)),
			remove = watching.called(watcher, on, "remove", value.remove, watching.nothing),
		}
	end }
end
--: is_function(kinds.Mail, { Watcher }, { watching.Kind(mail.Mail) })

function kinds.Mailbox(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Mailbox"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, mail.Mailbox)
		local function on() return describe() end
		return {
			list_mails = watching.called(watcher, on, "list_mails", value.list_mails, watching.part(watcher, on, "list_mails's list_more", kinds.Mail(watcher))),
			follow_new_mails = watching.following(watcher, on, "follow_new_mails", value.follow_new_mails, kinds.Mail(watcher)),
		}
	end }
end
--: is_function(kinds.Mailbox, { Watcher }, { watching.Kind(mail.Mailbox) })

function kinds.NewMail(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.NewMail)
		return "NewMail { " .. "recipients = " .. watching.list(kinds.Person(watcher)).describe(value.recipients) .. ", copy_recipients = " .. watching.list(kinds.Person(watcher)).describe(value.copy_recipients) .. ", hidden_recipients = " .. watching.list(kinds.Person(watcher)).describe(value.hidden_recipients) .. ", subject = " .. watching.text.describe(value.subject) .. ", text = " .. watching.text.describe(value.text) .. ", attachments = " .. watching.list(kinds.Attachment(watcher)).describe(value.attachments) .. ", replies_to = " .. watching.optional(kinds.Mail(watcher)).describe(value.replies_to) .. " }"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, mail.NewMail)
		local function on() return describe(value) end
		return {
			recipients = value.recipients,
			copy_recipients = value.copy_recipients,
			hidden_recipients = value.hidden_recipients,
			subject = value.subject,
			text = value.text,
			attachments = value.attachments,
			replies_to = watching.optional(kinds.Mail(watcher)).wrap(value.replies_to),
		}
	end }
end
--: is_function(kinds.NewMail, { Watcher }, { watching.Kind(mail.NewMail) })

function kinds.Unreached(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Unreached)
		return "Unreached { " .. "person = " .. kinds.Person(watcher).describe(value.person) .. ", why = " .. watching.text.describe(value.why) .. " }"
	end
	return { describe = describe, wrap = function(value)
		return value
	end }
end
--: is_function(kinds.Unreached, { Watcher }, { watching.Kind(mail.Unreached) })

function kinds.SentMail(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.SentMail)
		return "SentMail { " .. "not_sent_to = " .. watching.list(kinds.Unreached(watcher)).describe(value.not_sent_to) .. " }"
	end
	return { describe = describe, wrap = function(value)
		return value
	end }
end
--: is_function(kinds.SentMail, { Watcher }, { watching.Kind(mail.SentMail) })

function kinds.MailSender(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "MailSender"
	end
	return { describe = describe, wrap = function(value)
		--: is(value, mail.MailSender)
		local function on() return describe() end
		return {
			send_mail = watching.called_with(watcher, on, "send_mail", value.send_mail, kinds.NewMail(watcher), kinds.SentMail(watcher)),
		}
	end }
end
--: is_function(kinds.MailSender, { Watcher }, { watching.Kind(mail.MailSender) })

function M.Mailbox(value, watcher)
	--: is(value, mail.Mailbox)
	--: is(watcher, Watcher)
	return kinds.Mailbox(watcher).wrap(value)
end
--: is_function(M.Mailbox, { mail.Mailbox, Watcher }, { mail.Mailbox })

function M.MailSender(value, watcher)
	--: is(value, mail.MailSender)
	--: is(watcher, Watcher)
	return kinds.MailSender(watcher).wrap(value)
end
--: is_function(M.MailSender, { mail.MailSender, Watcher }, { mail.MailSender })

return M
