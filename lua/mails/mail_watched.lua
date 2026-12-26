-- From lua/mails/mail.lua. Made by tools/watched/write.lua: don't change it here.
local mail = require("mails.mail")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Mail_originals = weak_map() --: is(Mail_originals, Map(mail.Mail, mail.Mail))
local Mailbox_originals = weak_map() --: is(Mailbox_originals, Map(mail.Mailbox, mail.Mailbox))
local MailAccount_originals = weak_map() --: is(MailAccount_originals, Map(mail.MailAccount, mail.MailAccount))
local MailSender_originals = weak_map() --: is(MailSender_originals, Map(mail.MailSender, mail.MailSender))

function kinds.Person(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Person)
		return "Person { name = " .. watching.text(watcher, "Person.name").describe(value.name) .. ", address = " .. watching.text(watcher, "Person.address").describe(value.address) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Person, { Watcher }, { watching.Kind(mail.Person) })

function kinds.Attachment(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Attachment)
		return "Attachment { name = " .. watching.text(watcher, "Attachment.name").describe(value.name) .. ", content_type = " .. watching.text(watcher, "Attachment.content_type").describe(value.content_type) .. ", content = " .. watching.text(watcher, "Attachment.content").describe(value.content) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Attachment, { Watcher }, { watching.Kind(mail.Attachment) })

function kinds.MailContent(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.MailContent)
		return "MailContent { text = " .. watching.optional(watching.text(watcher, "MailContent.text")).describe(value.text) .. ", html = " .. watching.optional(watching.text(watcher, "MailContent.html")).describe(value.html) .. ", attachments = " .. watching.list(kinds.Attachment(watcher)).describe(value.attachments) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.MailContent, { Watcher }, { watching.Kind(mail.MailContent) })

function kinds.Mail(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Mail)
		return "Mail { sender = " .. watching.optional(kinds.Person(watcher)).describe(value.sender) .. ", recipients = " .. watching.list(kinds.Person(watcher)).describe(value.recipients) .. ", copy_recipients = " .. watching.list(kinds.Person(watcher)).describe(value.copy_recipients) .. ", hidden_recipients = " .. watching.list(kinds.Person(watcher)).describe(value.hidden_recipients) .. ", subject = " .. watching.text(watcher, "Mail.subject").describe(value.subject) .. ", message_id = " .. watching.text(watcher, "Mail.message_id").describe(value.message_id) .. ", arrived_at_unix_seconds = " .. watching.number.describe(value.arrived_at_unix_seconds) .. ", is_read = " .. watching.boolean.describe(value.is_read) .. ", is_flagged = " .. watching.optional(watching.boolean).describe(value.is_flagged) .. ", labels = " .. watching.list(watching.text(watcher, "Mail.labels")).describe(value.labels) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, mail.Mail)
		return Mail_originals[value] or value
	end, wrap = function(value)
		--: is(value, mail.Mail)
		local function on() return describe(value) end
		local wrapped = {
			sender = value.sender,
			recipients = value.recipients,
			copy_recipients = value.copy_recipients,
			hidden_recipients = value.hidden_recipients,
			subject = value.subject,
			message_id = value.message_id,
			arrived_at_unix_seconds = value.arrived_at_unix_seconds,
			is_read = value.is_read,
			is_flagged = value.is_flagged,
			labels = value.labels,
			read = watching.called(watcher, on, "read", value.read, kinds.MailContent(watcher)),
			mark_as_read = watching.called(watcher, on, "mark_as_read", value.mark_as_read, kinds.Mail(watcher)),
			mark_as_unread = watching.called(watcher, on, "mark_as_unread", value.mark_as_unread, kinds.Mail(watcher)),
			mark_as_flagged = value.mark_as_flagged and watching.called(watcher, on, "mark_as_flagged", value.mark_as_flagged, kinds.Mail(watcher)) or nil,
			mark_as_unflagged = value.mark_as_unflagged and watching.called(watcher, on, "mark_as_unflagged", value.mark_as_unflagged, kinds.Mail(watcher)) or nil,
			set_labels = value.set_labels and watching.called_with(watcher, on, "set_labels", value.set_labels, watching.list(watching.text(watcher, "Mail.set_labels")), kinds.Mail(watcher)) or nil,
			move_to = value.move_to and watching.called_with(watcher, on, "move_to", value.move_to, kinds.Mailbox(watcher), watching.nothing) or nil,
			move_to_trash = value.move_to_trash and watching.called(watcher, on, "move_to_trash", value.move_to_trash, watching.nothing) or nil,
			remove_for_good = value.remove_for_good and watching.called(watcher, on, "remove_for_good", value.remove_for_good, watching.nothing) or nil,
		} --: is(wrapped, mail.Mail)
		Mail_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Mail, { Watcher }, { watching.Kind(mail.Mail) })

function kinds.NewMail(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.NewMail)
		return "NewMail { recipients = " .. watching.list(kinds.Person(watcher)).describe(value.recipients) .. ", copy_recipients = " .. watching.list(kinds.Person(watcher)).describe(value.copy_recipients) .. ", hidden_recipients = " .. watching.list(kinds.Person(watcher)).describe(value.hidden_recipients) .. ", subject = " .. watching.text(watcher, "NewMail.subject").describe(value.subject) .. ", text = " .. watching.text(watcher, "NewMail.text").describe(value.text) .. ", attachments = " .. watching.list(kinds.Attachment(watcher)).describe(value.attachments) .. ", replies_to = " .. watching.optional(kinds.Mail(watcher)).describe(value.replies_to) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, mail.NewMail)
		return { recipients = value.recipients, copy_recipients = value.copy_recipients, hidden_recipients = value.hidden_recipients, subject = value.subject, text = value.text, attachments = value.attachments, replies_to = watching.optional(kinds.Mail(watcher)).unwrap(value.replies_to) }
	end, wrap = function(value)
		--: is(value, mail.NewMail)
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

function kinds.Search(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Search)
		return "Search { words = " .. watching.optional(watching.text(watcher, "Search.words")).describe(value.words) .. ", sender = " .. watching.optional(watching.text(watcher, "Search.sender")).describe(value.sender) .. ", recipient = " .. watching.optional(watching.text(watcher, "Search.recipient")).describe(value.recipient) .. ", subject = " .. watching.optional(watching.text(watcher, "Search.subject")).describe(value.subject) .. ", label = " .. watching.optional(watching.text(watcher, "Search.label")).describe(value.label) .. ", is_read = " .. watching.optional(watching.boolean).describe(value.is_read) .. ", arrived_since_unix_seconds = " .. watching.optional(watching.number).describe(value.arrived_since_unix_seconds) .. ", arrived_before_unix_seconds = " .. watching.optional(watching.number).describe(value.arrived_before_unix_seconds) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Search, { Watcher }, { watching.Kind(mail.Search) })

function kinds.MailboxUse(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, mail.MailboxUse)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, mail.MailboxUse)
		return value
	end, unwrap = function(value)
		--: is(value, mail.MailboxUse)
		return value
	end }
end
--: is_function(kinds.MailboxUse, { Watcher }, { watching.Kind(mail.MailboxUse) })

function kinds.Mailbox(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Mailbox)
		return "Mailbox { name = " .. watching.text(watcher, "Mailbox.name").describe(value.name) .. ", is_for = " .. kinds.MailboxUse(watcher).describe(value.is_for) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, mail.Mailbox)
		return Mailbox_originals[value] or value
	end, wrap = function(value)
		--: is(value, mail.Mailbox)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			is_for = value.is_for,
			list_mails = watching.called(watcher, on, "list_mails", value.list_mails, watching.part(watcher, on, "list_mails's list_more", kinds.Mail(watcher))),
			follow_new_mails = watching.following(watcher, on, "follow_new_mails", value.follow_new_mails, kinds.Mail(watcher)),
			search = watching.called_with(watcher, on, "search", value.search, kinds.Search(watcher), watching.part(watcher, on, "search's list_more", kinds.Mail(watcher))),
			add_draft = value.add_draft and watching.called_with(watcher, on, "add_draft", value.add_draft, kinds.NewMail(watcher), kinds.Mail(watcher)) or nil,
			remove_with_all_mails = value.remove_with_all_mails and watching.called(watcher, on, "remove_with_all_mails", value.remove_with_all_mails, watching.nothing) or nil,
		} --: is(wrapped, mail.Mailbox)
		Mailbox_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Mailbox, { Watcher }, { watching.Kind(mail.Mailbox) })

function kinds.MailAccount(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "MailAccount"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, mail.MailAccount)
		return MailAccount_originals[value] or value
	end, wrap = function(value)
		--: is(value, mail.MailAccount)
		local function on() return describe() end
		local wrapped = {
			list_mailboxes = watching.called(watcher, on, "list_mailboxes", value.list_mailboxes, watching.list(kinds.Mailbox(watcher))),
			add_mailbox = value.add_mailbox and watching.called_with(watcher, on, "add_mailbox", value.add_mailbox, watching.text(watcher, "MailAccount.add_mailbox"), kinds.Mailbox(watcher)) or nil,
		} --: is(wrapped, mail.MailAccount)
		MailAccount_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.MailAccount, { Watcher }, { watching.Kind(mail.MailAccount) })

function kinds.Unreached(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.Unreached)
		return "Unreached { person = " .. kinds.Person(watcher).describe(value.person) .. ", why = " .. watching.text(watcher, "Unreached.why").describe(value.why) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Unreached, { Watcher }, { watching.Kind(mail.Unreached) })

function kinds.SentMail(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, mail.SentMail)
		return "SentMail { not_sent_to = " .. watching.list(kinds.Unreached(watcher)).describe(value.not_sent_to) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.SentMail, { Watcher }, { watching.Kind(mail.SentMail) })

function kinds.MailSender(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "MailSender"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, mail.MailSender)
		return MailSender_originals[value] or value
	end, wrap = function(value)
		--: is(value, mail.MailSender)
		local function on() return describe() end
		local wrapped = {
			send_mail = watching.called_with(watcher, on, "send_mail", value.send_mail, kinds.NewMail(watcher), kinds.SentMail(watcher)),
		} --: is(wrapped, mail.MailSender)
		MailSender_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.MailSender, { Watcher }, { watching.Kind(mail.MailSender) })

function M.MailAccount(value, watcher)
	--: is(value, mail.MailAccount)
	--: is(watcher, Watcher)
	return kinds.MailAccount(watcher).wrap(value)
end
--: is_function(M.MailAccount, { mail.MailAccount, Watcher }, { mail.MailAccount })

function M.MailSender(value, watcher)
	--: is(value, mail.MailSender)
	--: is(watcher, Watcher)
	return kinds.MailSender(watcher).wrap(value)
end
--: is_function(M.MailSender, { mail.MailSender, Watcher }, { mail.MailSender })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
