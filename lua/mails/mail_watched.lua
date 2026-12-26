-- From lua/mails/mail.lua. Made by tools/watched/write.lua: don't change it here.
local mail = require("mails.mail")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Attachment.content", "Mail.subject", "MailContent.html", "MailContent.text", "NewMail.subject", "NewMail.text", "Search.subject", "Search.words")
--: Attachment = { name = String, content_type = String, content = watching.Content }
--: MailContent = { text = Optional(watching.Content), html = Optional(watching.Content), attachments = List(Attachment) }
--: Mail = { is_same_as = Function({ mail.Mail }, { Boolean }), sender = Optional(mail.Person), recipients = List(mail.Person), copy_recipients = List(mail.Person), hidden_recipients = List(mail.Person), subject = watching.Content, message_id = String, arrived_at_unix_seconds = Number, is_read = Boolean, is_flagged = Optional(Boolean), labels = List(String), read = Function({ results.Told(mail.MailContent) }, { results.Running }), mark_as_read = Function({ results.Told(mail.Mail) }, { results.Running }), mark_as_unread = Function({ results.Told(mail.Mail) }, { results.Running }), mark_as_flagged = Optional(Function({ results.Told(mail.Mail) }, { results.Running })), mark_as_unflagged = Optional(Function({ results.Told(mail.Mail) }, { results.Running })), set_labels = Optional(Function({ List(String), results.Told(mail.Mail) }, { results.Running })), move_to = Optional(Function({ mail.Mailbox, results.Told(results.Nothing) }, { results.Running })), move_to_trash = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), remove_for_good = Optional(Function({ results.Told(results.Nothing) }, { results.Running })) }
--: NewMail = { recipients = List(mail.Person), copy_recipients = List(mail.Person), hidden_recipients = List(mail.Person), subject = watching.Content, text = watching.Content, attachments = List(Attachment), replies_to = Optional(Mail) }
--: Search = { words = Optional(watching.Content), sender = Optional(String), recipient = Optional(String), subject = Optional(watching.Content), label = Optional(String), is_read = Optional(Boolean), arrived_since_unix_seconds = Optional(Number), arrived_before_unix_seconds = Optional(Number) }
--: Mail_read = { does = "mail.Mail.read", on = Mail, result = Optional(results.Result(MailContent)) }
--: Mail_mark_as_read = { does = "mail.Mail.mark_as_read", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_mark_as_unread = { does = "mail.Mail.mark_as_unread", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_mark_as_flagged = { does = "mail.Mail.mark_as_flagged", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_mark_as_unflagged = { does = "mail.Mail.mark_as_unflagged", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_set_labels = { does = "mail.Mail.set_labels", on = Mail, given = List(String), result = Optional(results.Result(Mail)) }
--: Mail_move_to = { does = "mail.Mail.move_to", on = Mail, given = mail.Mailbox, result = Optional(results.Result(results.Nothing)) }
--: Mail_move_to_trash = { does = "mail.Mail.move_to_trash", on = Mail, result = Optional(results.Result(results.Nothing)) }
--: Mail_remove_for_good = { does = "mail.Mail.remove_for_good", on = Mail, result = Optional(results.Result(results.Nothing)) }
--: Mailbox_list_mails = { does = "mail.Mailbox.list_mails", on = mail.Mailbox, part = Number, result = Optional(results.Result(watching.SomeOf(Mail))) }
--: Mailbox_follow_new_mails = { does = "mail.Mailbox.follow_new_mails", on = mail.Mailbox, heard = Optional(watching.Heard(Mail)) }
--: Mailbox_search = { does = "mail.Mailbox.search", on = mail.Mailbox, given = Search, part = Number, result = Optional(results.Result(watching.SomeOf(Mail))) }
--: Mailbox_add_draft = { does = "mail.Mailbox.add_draft", on = mail.Mailbox, given = NewMail, result = Optional(results.Result(Mail)) }
--: Mailbox_remove_with_all_mails = { does = "mail.Mailbox.remove_with_all_mails", on = mail.Mailbox, result = Optional(results.Result(results.Nothing)) }
--: MailAccount_list_mailboxes = { does = "mail.MailAccount.list_mailboxes", on = mail.MailAccount, result = Optional(results.Result(List(mail.Mailbox))) }
--: MailAccount_add_mailbox = { does = "mail.MailAccount.add_mailbox", on = mail.MailAccount, given = String, result = Optional(results.Result(mail.Mailbox)) }
--: MailSender_send_mail = { does = "mail.MailSender.send_mail", on = mail.MailSender, given = NewMail, result = Optional(results.Result(mail.SentMail)) }
--: Call = OneOf(Mail_read, Mail_mark_as_read, Mail_mark_as_unread, Mail_mark_as_flagged, Mail_mark_as_unflagged, Mail_set_labels, Mail_move_to, Mail_move_to_trash, Mail_remove_for_good, Mailbox_list_mails, Mailbox_follow_new_mails, Mailbox_search, Mailbox_add_draft, Mailbox_remove_with_all_mails, MailAccount_list_mailboxes, MailAccount_add_mailbox, MailSender_send_mail)
--: Watcher = { began = Function({ Call }, { Function({ Call }, {}) }), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Mail = Optional(Function({ Mail }, {})), Mailbox = Optional(Function({ mail.Mailbox }, {})), MailAccount = Optional(Function({ mail.MailAccount }, {})), MailSender = Optional(Function({ mail.MailSender }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Mail_originals = weak_map() --: is(Mail_originals, Map(mail.Mail, mail.Mail))
local Mailbox_originals = weak_map() --: is(Mailbox_originals, Map(mail.Mailbox, mail.Mailbox))
local MailAccount_originals = weak_map() --: is(MailAccount_originals, Map(mail.MailAccount, mail.MailAccount))
local MailSender_originals = weak_map() --: is(MailSender_originals, Map(mail.MailSender, mail.MailSender))
local Mail_whole = weak_map() --: is(Mail_whole, Map(Mail, mail.Mail))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Person(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Person, { Watcher }, { watching.Kind(mail.Person, mail.Person) })
function texts.Person(value)
	--: is(value, mail.Person)
	return "Person { name = " .. watching.quoted(value.name) .. ", address = " .. watching.quoted(value.address) .. " }"
end

function kinds.Attachment(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mail.Attachment)
		local own = { name = value.name, content_type = value.content_type, content = watching.content(keeps(watcher, "Attachment.content")).note(value.content) } --: is(own, Attachment)
		return own
	end
	--: is_function(note, { mail.Attachment }, { Attachment })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Attachment, { Watcher }, { watching.Kind(mail.Attachment, Attachment) })
function texts.Attachment(value)
	--: is(value, Attachment)
	return "Attachment { name = " .. watching.quoted(value.name) .. ", content_type = " .. watching.quoted(value.content_type) .. ", content = " .. watching.content_text(value.content) .. " }"
end

function kinds.MailContent(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mail.MailContent)
		local own = { text = watching.optional(watching.content(keeps(watcher, "MailContent.text"))).note(value.text), html = watching.optional(watching.content(keeps(watcher, "MailContent.html"))).note(value.html), attachments = watching.list(kinds.Attachment(watcher)).note(value.attachments) } --: is(own, MailContent)
		return own
	end
	--: is_function(note, { mail.MailContent }, { MailContent })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.MailContent, { Watcher }, { watching.Kind(mail.MailContent, MailContent) })
function texts.MailContent(value)
	--: is(value, MailContent)
	return "MailContent { text = " .. watching.optional_text(watching.content_text)(value.text) .. ", html = " .. watching.optional_text(watching.content_text)(value.html) .. ", attachments = " .. watching.list_text(texts.Attachment)(value.attachments) .. " }"
end

function kinds.Mail(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mail.Mail)
		local own = { is_same_as = value.is_same_as, sender = value.sender, recipients = value.recipients, copy_recipients = value.copy_recipients, hidden_recipients = value.hidden_recipients, subject = watching.content(keeps(watcher, "Mail.subject")).note(value.subject), message_id = value.message_id, arrived_at_unix_seconds = value.arrived_at_unix_seconds, is_read = value.is_read, is_flagged = value.is_flagged, labels = value.labels, read = value.read, mark_as_read = value.mark_as_read, mark_as_unread = value.mark_as_unread, mark_as_flagged = value.mark_as_flagged, mark_as_unflagged = value.mark_as_unflagged, set_labels = value.set_labels, move_to = value.move_to, move_to_trash = value.move_to_trash, remove_for_good = value.remove_for_good } --: is(own, Mail)
		if keeps(watcher, "Mail.subject") then Mail_whole[own] = value end
		return own
	end
	--: is_function(note, { mail.Mail }, { Mail })
	local function unwrap(value)
		--: is(value, mail.Mail)
		return Mail_originals[value] or value
	end
	--: is_function(unwrap, { mail.Mail }, { mail.Mail })
	local function wrap(value)
		--: is(value, mail.Mail)
		local own_read = value.read
		local own_mark_as_read = value.mark_as_read
		local own_mark_as_unread = value.mark_as_unread
		local own_mark_as_flagged = value.mark_as_flagged
		local own_mark_as_unflagged = value.mark_as_unflagged
		local own_set_labels = value.set_labels
		local own_move_to = value.move_to
		local own_move_to_trash = value.move_to_trash
		local own_remove_for_good = value.remove_for_good
		local kept = {} --: is(kept, List(mail.Mail))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			is_same_as = watching.compared(value.is_same_as, kinds.Mail(watcher)),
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
			read = watching.called(own_read, kinds.MailContent(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.read", on = on(), result = result } --: is(call, Mail_read)
				return call
			end),
			mark_as_read = watching.called(own_mark_as_read, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_read", on = on(), result = result } --: is(call, Mail_mark_as_read)
				return call
			end),
			mark_as_unread = watching.called(own_mark_as_unread, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_unread", on = on(), result = result } --: is(call, Mail_mark_as_unread)
				return call
			end),
			mark_as_flagged = own_mark_as_flagged and watching.called(own_mark_as_flagged, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_flagged", on = on(), result = result } --: is(call, Mail_mark_as_flagged)
				return call
			end) or nil,
			mark_as_unflagged = own_mark_as_unflagged and watching.called(own_mark_as_unflagged, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_unflagged", on = on(), result = result } --: is(call, Mail_mark_as_unflagged)
				return call
			end) or nil,
			set_labels = own_set_labels and function(given, told)
			local given_noted = watching.list(watching.text).note(given)
			return watching.called(function(own_told) return own_set_labels(watching.list(watching.text).unwrap(given), own_told) end, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.set_labels", on = on(), given = given_noted, result = result } --: is(call, Mail_set_labels)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.Mailbox(watcher).note(given)
			return watching.called(function(own_told) return own_move_to(kinds.Mailbox(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "mail.Mail.move_to", on = on(), given = given_noted, result = result } --: is(call, Mail_move_to)
				return call
			end)(told)
		end or nil,
			move_to_trash = own_move_to_trash and watching.called(own_move_to_trash, watching.nothing, watcher.began, function(result)
				local call = { does = "mail.Mail.move_to_trash", on = on(), result = result } --: is(call, Mail_move_to_trash)
				return call
			end) or nil,
			remove_for_good = own_remove_for_good and watching.called(own_remove_for_good, watching.nothing, watcher.began, function(result)
				local call = { does = "mail.Mail.remove_for_good", on = on(), result = result } --: is(call, Mail_remove_for_good)
				return call
			end) or nil,
		} --: is(wrapped, mail.Mail)
		kept[1] = wrapped
		Mail_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { mail.Mail }, { mail.Mail })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Mail, { Watcher }, { watching.Kind(mail.Mail, Mail) })
function texts.Mail(value)
	--: is(value, Mail)
	return "Mail { sender = " .. watching.optional_text(texts.Person)(value.sender) .. ", recipients = " .. watching.list_text(texts.Person)(value.recipients) .. ", copy_recipients = " .. watching.list_text(texts.Person)(value.copy_recipients) .. ", hidden_recipients = " .. watching.list_text(texts.Person)(value.hidden_recipients) .. ", subject = " .. watching.content_text(value.subject) .. ", message_id = " .. watching.quoted(value.message_id) .. ", arrived_at_unix_seconds = " .. watching.number_text(value.arrived_at_unix_seconds) .. ", is_read = " .. watching.boolean_text(value.is_read) .. ", is_flagged = " .. watching.optional_text(watching.boolean_text)(value.is_flagged) .. ", labels = " .. watching.list_text(watching.quoted)(value.labels) .. " }"
end
function walks.Mail(value, visitor)
	--: is(value, Mail)
	--: is(visitor, Visitor)
	local take = visitor.Mail
	if take then take(value) end
end

function kinds.NewMail(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mail.NewMail)
		local own = { recipients = value.recipients, copy_recipients = value.copy_recipients, hidden_recipients = value.hidden_recipients, subject = watching.content(keeps(watcher, "NewMail.subject")).note(value.subject), text = watching.content(keeps(watcher, "NewMail.text")).note(value.text), attachments = watching.list(kinds.Attachment(watcher)).note(value.attachments), replies_to = watching.optional(kinds.Mail(watcher)).note(value.replies_to) } --: is(own, NewMail)
		return own
	end
	--: is_function(note, { mail.NewMail }, { NewMail })
	local function unwrap(value)
		--: is(value, mail.NewMail)
		return { recipients = value.recipients, copy_recipients = value.copy_recipients, hidden_recipients = value.hidden_recipients, subject = value.subject, text = value.text, attachments = value.attachments, replies_to = watching.optional(kinds.Mail(watcher)).unwrap(value.replies_to) }
	end
	--: is_function(unwrap, { mail.NewMail }, { mail.NewMail })
	local function wrap(value)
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
	end
	--: is_function(wrap, { mail.NewMail }, { mail.NewMail })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.NewMail, { Watcher }, { watching.Kind(mail.NewMail, NewMail) })
function texts.NewMail(value)
	--: is(value, NewMail)
	return "NewMail { recipients = " .. watching.list_text(texts.Person)(value.recipients) .. ", copy_recipients = " .. watching.list_text(texts.Person)(value.copy_recipients) .. ", hidden_recipients = " .. watching.list_text(texts.Person)(value.hidden_recipients) .. ", subject = " .. watching.content_text(value.subject) .. ", text = " .. watching.content_text(value.text) .. ", attachments = " .. watching.list_text(texts.Attachment)(value.attachments) .. ", replies_to = " .. watching.optional_text(texts.Mail)(value.replies_to) .. " }"
end
function walks.NewMail(value, visitor)
	--: is(value, NewMail)
	--: is(visitor, Visitor)
	watching.walk_optional(walks.Mail)(value.replies_to, visitor)
end

function kinds.Search(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, mail.Search)
		local own = { words = watching.optional(watching.content(keeps(watcher, "Search.words"))).note(value.words), sender = value.sender, recipient = value.recipient, subject = watching.optional(watching.content(keeps(watcher, "Search.subject"))).note(value.subject), label = value.label, is_read = value.is_read, arrived_since_unix_seconds = value.arrived_since_unix_seconds, arrived_before_unix_seconds = value.arrived_before_unix_seconds } --: is(own, Search)
		return own
	end
	--: is_function(note, { mail.Search }, { Search })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Search, { Watcher }, { watching.Kind(mail.Search, Search) })
function texts.Search(value)
	--: is(value, Search)
	return "Search { words = " .. watching.optional_text(watching.content_text)(value.words) .. ", sender = " .. watching.optional_text(watching.quoted)(value.sender) .. ", recipient = " .. watching.optional_text(watching.quoted)(value.recipient) .. ", subject = " .. watching.optional_text(watching.content_text)(value.subject) .. ", label = " .. watching.optional_text(watching.quoted)(value.label) .. ", is_read = " .. watching.optional_text(watching.boolean_text)(value.is_read) .. ", arrived_since_unix_seconds = " .. watching.optional_text(watching.number_text)(value.arrived_since_unix_seconds) .. ", arrived_before_unix_seconds = " .. watching.optional_text(watching.number_text)(value.arrived_before_unix_seconds) .. " }"
end

function kinds.MailboxUse(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.MailboxUse, { Watcher }, { watching.Kind(mail.MailboxUse, mail.MailboxUse) })
function texts.MailboxUse(value)
	--: is(value, mail.MailboxUse)
	return watching.quoted(value)
end

function kinds.Mailbox(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, mail.Mailbox)
		return Mailbox_originals[value] or value
	end
	--: is_function(unwrap, { mail.Mailbox }, { mail.Mailbox })
	local function wrap(value)
		--: is(value, mail.Mailbox)
		local own_list_mails = value.list_mails
		local own_follow_new_mails = value.follow_new_mails
		local own_search = value.search
		local own_add_draft = value.add_draft
		local own_remove_with_all_mails = value.remove_with_all_mails
		local kept = {} --: is(kept, List(mail.Mailbox))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_for = value.is_for,
			list_mails = watching.listed(own_list_mails, kinds.Mail(watcher), watcher.began, function(part, result)
				local call = { does = "mail.Mailbox.list_mails", on = on(), part = part, result = result } --: is(call, Mailbox_list_mails)
				return call
			end, 1),
			follow_new_mails = watching.followed(own_follow_new_mails, kinds.Mail(watcher), watcher.began, function(heard)
				local call = { does = "mail.Mailbox.follow_new_mails", on = on(), heard = heard } --: is(call, Mailbox_follow_new_mails)
				return call
			end),
			search = function(given, told)
			local given_noted = kinds.Search(watcher).note(given)
			return watching.listed(function(own_told) return own_search(kinds.Search(watcher).unwrap(given), own_told) end, kinds.Mail(watcher), watcher.began, function(part, result)
				local call = { does = "mail.Mailbox.search", on = on(), given = given_noted, part = part, result = result } --: is(call, Mailbox_search)
				return call
			end, 1)(told)
		end,
			add_draft = own_add_draft and function(given, told)
			local given_noted = kinds.NewMail(watcher).note(given)
			return watching.called(function(own_told) return own_add_draft(kinds.NewMail(watcher).unwrap(given), own_told) end, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mailbox.add_draft", on = on(), given = given_noted, result = result } --: is(call, Mailbox_add_draft)
				return call
			end)(told)
		end or nil,
			remove_with_all_mails = own_remove_with_all_mails and watching.called(own_remove_with_all_mails, watching.nothing, watcher.began, function(result)
				local call = { does = "mail.Mailbox.remove_with_all_mails", on = on(), result = result } --: is(call, Mailbox_remove_with_all_mails)
				return call
			end) or nil,
		} --: is(wrapped, mail.Mailbox)
		kept[1] = wrapped
		Mailbox_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { mail.Mailbox }, { mail.Mailbox })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Mailbox, { Watcher }, { watching.Kind(mail.Mailbox, mail.Mailbox) })
function texts.Mailbox(value)
	--: is(value, mail.Mailbox)
	return "Mailbox { name = " .. watching.quoted(value.name) .. ", is_for = " .. texts.MailboxUse(value.is_for) .. " }"
end
function walks.Mailbox(value, visitor)
	--: is(value, mail.Mailbox)
	--: is(visitor, Visitor)
	local take = visitor.Mailbox
	if take then take(value) end
end

function kinds.MailAccount(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, mail.MailAccount)
		return MailAccount_originals[value] or value
	end
	--: is_function(unwrap, { mail.MailAccount }, { mail.MailAccount })
	local function wrap(value)
		--: is(value, mail.MailAccount)
		local own_list_mailboxes = value.list_mailboxes
		local own_add_mailbox = value.add_mailbox
		local kept = {} --: is(kept, List(mail.MailAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_mailboxes = watching.called(own_list_mailboxes, watching.list(kinds.Mailbox(watcher)), watcher.began, function(result)
				local call = { does = "mail.MailAccount.list_mailboxes", on = on(), result = result } --: is(call, MailAccount_list_mailboxes)
				return call
			end),
			add_mailbox = own_add_mailbox and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_mailbox(watching.text.unwrap(given), own_told) end, kinds.Mailbox(watcher), watcher.began, function(result)
				local call = { does = "mail.MailAccount.add_mailbox", on = on(), given = given_noted, result = result } --: is(call, MailAccount_add_mailbox)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, mail.MailAccount)
		kept[1] = wrapped
		MailAccount_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { mail.MailAccount }, { mail.MailAccount })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.MailAccount, { Watcher }, { watching.Kind(mail.MailAccount, mail.MailAccount) })
function texts.MailAccount(_)
	--: is(_, mail.MailAccount)
	return "MailAccount"
end
function walks.MailAccount(value, visitor)
	--: is(value, mail.MailAccount)
	--: is(visitor, Visitor)
	local take = visitor.MailAccount
	if take then take(value) end
end

function kinds.Unreached(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Unreached, { Watcher }, { watching.Kind(mail.Unreached, mail.Unreached) })
function texts.Unreached(value)
	--: is(value, mail.Unreached)
	return "Unreached { person = " .. texts.Person(value.person) .. ", why = " .. watching.quoted(value.why) .. " }"
end

function kinds.SentMail(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.SentMail, { Watcher }, { watching.Kind(mail.SentMail, mail.SentMail) })
function texts.SentMail(value)
	--: is(value, mail.SentMail)
	return "SentMail { not_sent_to = " .. watching.list_text(texts.Unreached)(value.not_sent_to) .. " }"
end

function kinds.MailSender(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, mail.MailSender)
		return MailSender_originals[value] or value
	end
	--: is_function(unwrap, { mail.MailSender }, { mail.MailSender })
	local function wrap(value)
		--: is(value, mail.MailSender)
		local own_send_mail = value.send_mail
		local kept = {} --: is(kept, List(mail.MailSender))
		local function on() return kept[1] or value end
		local wrapped = {
			send_mail = function(given, told)
			local given_noted = kinds.NewMail(watcher).note(given)
			return watching.called(function(own_told) return own_send_mail(kinds.NewMail(watcher).unwrap(given), own_told) end, kinds.SentMail(watcher), watcher.began, function(result)
				local call = { does = "mail.MailSender.send_mail", on = on(), given = given_noted, result = result } --: is(call, MailSender_send_mail)
				return call
			end)(told)
		end,
		} --: is(wrapped, mail.MailSender)
		kept[1] = wrapped
		MailSender_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { mail.MailSender }, { mail.MailSender })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.MailSender, { Watcher }, { watching.Kind(mail.MailSender, mail.MailSender) })
function texts.MailSender(_)
	--: is(_, mail.MailSender)
	return "MailSender"
end
function walks.MailSender(value, visitor)
	--: is(value, mail.MailSender)
	--: is(visitor, Visitor)
	local take = visitor.MailSender
	if take then take(value) end
end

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

function M.whole_Mail(value)
	--: is(value, Mail)
	return Mail_whole[value]
end
--: is_function(M.whole_Mail, { Mail }, { Optional(mail.Mail) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "mail.Mail.read" then
		walks.Mail(call.on, visitor)
	elseif call.does == "mail.Mail.mark_as_read" then
		walks.Mail(call.on, visitor)
		watching.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.mark_as_unread" then
		walks.Mail(call.on, visitor)
		watching.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		walks.Mail(call.on, visitor)
		watching.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		walks.Mail(call.on, visitor)
		watching.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.set_labels" then
		walks.Mail(call.on, visitor)
		watching.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.move_to" then
		walks.Mail(call.on, visitor)
		walks.Mailbox(call.given, visitor)
	elseif call.does == "mail.Mail.move_to_trash" then
		walks.Mail(call.on, visitor)
	elseif call.does == "mail.Mail.remove_for_good" then
		walks.Mail(call.on, visitor)
	elseif call.does == "mail.Mailbox.list_mails" then
		walks.Mailbox(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Mail))(call.result, visitor)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		walks.Mailbox(call.on, visitor)
		watching.walk_heard(walks.Mail)(call.heard, visitor)
	elseif call.does == "mail.Mailbox.search" then
		walks.Mailbox(call.on, visitor)
		watching.walk_result(watching.walk_some(walks.Mail))(call.result, visitor)
	elseif call.does == "mail.Mailbox.add_draft" then
		walks.Mailbox(call.on, visitor)
		walks.NewMail(call.given, visitor)
		watching.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		walks.Mailbox(call.on, visitor)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		walks.MailAccount(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Mailbox))(call.result, visitor)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		walks.MailAccount(call.on, visitor)
		watching.walk_result(walks.Mailbox)(call.result, visitor)
	else
		walks.MailSender(call.on, visitor)
		walks.NewMail(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "mail.Mail.read" then
		return texts.Mail(call.on) .. ": read()" .. watching.result_text(texts.MailContent)(call.result)
	elseif call.does == "mail.Mail.mark_as_read" then
		return texts.Mail(call.on) .. ": mark_as_read()" .. watching.result_text(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.mark_as_unread" then
		return texts.Mail(call.on) .. ": mark_as_unread()" .. watching.result_text(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		return texts.Mail(call.on) .. ": mark_as_flagged()" .. watching.result_text(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		return texts.Mail(call.on) .. ": mark_as_unflagged()" .. watching.result_text(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.set_labels" then
		return texts.Mail(call.on) .. ": set_labels(" .. watching.list_text(watching.quoted)(call.given) .. ")" .. watching.result_text(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.move_to" then
		return texts.Mail(call.on) .. ": move_to(" .. texts.Mailbox(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "mail.Mail.move_to_trash" then
		return texts.Mail(call.on) .. ": move_to_trash()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "mail.Mail.remove_for_good" then
		return texts.Mail(call.on) .. ": remove_for_good()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "mail.Mailbox.list_mails" then
		return texts.Mailbox(call.on) .. ": list_mails(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Mail))(call.result)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		return texts.Mailbox(call.on) .. ": follow_new_mails()" .. watching.heard_text(texts.Mail)(call.heard)
	elseif call.does == "mail.Mailbox.search" then
		return texts.Mailbox(call.on) .. ": search(" .. texts.Search(call.given) .. ", part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Mail))(call.result)
	elseif call.does == "mail.Mailbox.add_draft" then
		return texts.Mailbox(call.on) .. ": add_draft(" .. texts.NewMail(call.given) .. ")" .. watching.result_text(texts.Mail)(call.result)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		return texts.Mailbox(call.on) .. ": remove_with_all_mails()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		return texts.MailAccount(call.on) .. ": list_mailboxes()" .. watching.result_text(watching.list_text(texts.Mailbox))(call.result)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		return texts.MailAccount(call.on) .. ": add_mailbox(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Mailbox)(call.result)
	else
		return texts.MailSender(call.on) .. ": send_mail(" .. texts.NewMail(call.given) .. ")" .. watching.result_text(texts.SentMail)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
