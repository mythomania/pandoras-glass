-- From lua/mail/mail.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local mail = require("mail.mail")
local results = require("results")
local call_observer = require("call_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")

--: Place = OneOf("Attachment.read", "Mail.subject", "MailContent.html", "MailContent.text", "NewAttachment.content", "NewMail.html", "NewMail.subject", "NewMail.text", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: NewAttachment = { name = String, content_type = String, content = call_observer.ObservedContent }
--: MailContent = { text = Optional(call_observer.ObservedContent), html = Optional(call_observer.ObservedContent), attachments = List(mail.Attachment) }
--: Mail = { key = String, sender = Optional(mail.Person), recipients = List(mail.Person), copy_recipients = List(mail.Person), hidden_recipients = List(mail.Person), subject = call_observer.ObservedContent, reference = Optional(mail.Reference), arrived_at_unix_seconds = Number, is_read = Boolean, is_flagged = Optional(Boolean), labels = List(String), read = Function({ results.ResultCallback(mail.MailContent) }, { results.Operation }), mark_as_read = Function({ results.ResultCallback(mail.Mail) }, { results.Operation }), mark_as_unread = Function({ results.ResultCallback(mail.Mail) }, { results.Operation }), mark_as_flagged = Optional(Function({ results.ResultCallback(mail.Mail) }, { results.Operation })), mark_as_unflagged = Optional(Function({ results.ResultCallback(mail.Mail) }, { results.Operation })), set_labels = Optional(Function({ List(String), results.ResultCallback(mail.Mail) }, { results.Operation })), move_to = Optional(Function({ mail.Mailbox, results.ResultCallback(results.NoValue) }, { results.Operation })), move_to_trash = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), remove_for_good = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), draft = Optional(mail.Draft) }
--: NewMail = { recipients = List(mail.Person), copy_recipients = List(mail.Person), hidden_recipients = List(mail.Person), subject = call_observer.ObservedContent, text = call_observer.ObservedContent, html = Optional(call_observer.ObservedContent), attachments = List(NewAttachment), replies_to = Optional(mail.Reference) }
--: SentCopy = { mail = NewMail, sent = mail.SentMail }
--: Attachment_read = { does = "mail.Attachment.read", on = mail.Attachment, result = Optional(results.Result(call_observer.ObservedContent)) }
--: Mail_read = { does = "mail.Mail.read", on = Mail, result = Optional(results.Result(MailContent)) }
--: Mail_mark_as_read = { does = "mail.Mail.mark_as_read", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_mark_as_unread = { does = "mail.Mail.mark_as_unread", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_mark_as_flagged = { does = "mail.Mail.mark_as_flagged", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_mark_as_unflagged = { does = "mail.Mail.mark_as_unflagged", on = Mail, result = Optional(results.Result(Mail)) }
--: Mail_set_labels = { does = "mail.Mail.set_labels", on = Mail, given = List(String), result = Optional(results.Result(Mail)) }
--: Mail_move_to = { does = "mail.Mail.move_to", on = Mail, given = mail.Mailbox, result = Optional(results.Result(results.NoValue)) }
--: Mail_move_to_trash = { does = "mail.Mail.move_to_trash", on = Mail, result = Optional(results.Result(results.NoValue)) }
--: Mail_remove_for_good = { does = "mail.Mail.remove_for_good", on = Mail, result = Optional(results.Result(results.NoValue)) }
--: Draft_read = { does = "mail.Draft.read", on = mail.Draft, result = Optional(results.Result(call_observer.ObservedWithDataLosses(NewMail))) }
--: Draft_replace = { does = "mail.Draft.replace", on = mail.Draft, given = NewMail, result = Optional(results.Result(call_observer.ObservedWithDataLosses(Mail))) }
--: Mailbox_list_mails = { does = "mail.Mailbox.list_mails", on = mail.Mailbox, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Mail))) }
--: Mailbox_find_one = { does = "mail.Mailbox.find_one", on = mail.Mailbox, given = String, result = Optional(results.Result(Optional(Mail))) }
--: Mailbox_find_one_by_message_id = { does = "mail.Mailbox.find_one_by_message_id", on = mail.Mailbox, given = String, result = Optional(results.Result(Optional(Mail))) }
--: Mailbox_follow_new_mails = { does = "mail.Mailbox.follow_new_mails", on = mail.Mailbox, heard = Optional(call_observer.SubscriptionEvent(Mail)) }
--: Mailbox_find_items = { does = "mail.Mailbox.find_items", on = mail.Mailbox, given = List(property_observer.Condition), part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Mail))) }
--: Mailbox_add_draft = { does = "mail.Mailbox.add_draft", on = mail.Mailbox, given = NewMail, result = Optional(results.Result(Mail)) }
--: Mailbox_add_sent_mail = { does = "mail.Mailbox.add_sent_mail", on = mail.Mailbox, given = SentCopy, result = Optional(results.Result(Mail)) }
--: Mailbox_rename = { does = "mail.Mailbox.rename", on = mail.Mailbox, given = String, result = Optional(results.Result(mail.Mailbox)) }
--: Mailbox_remove_with_all_mails = { does = "mail.Mailbox.remove_with_all_mails", on = mail.Mailbox, result = Optional(results.Result(results.NoValue)) }
--: MailAccount_list_mailboxes = { does = "mail.MailAccount.list_mailboxes", on = mail.MailAccount, result = Optional(results.Result(List(mail.Mailbox))) }
--: MailAccount_add_mailbox = { does = "mail.MailAccount.add_mailbox", on = mail.MailAccount, given = String, result = Optional(results.Result(mail.Mailbox)) }
--: MailSender_send_mail = { does = "mail.MailSender.send_mail", on = mail.MailSender, given = NewMail, result = Optional(results.Result(mail.SentMail)) }
--: Call = OneOf(Attachment_read, Mail_read, Mail_mark_as_read, Mail_mark_as_unread, Mail_mark_as_flagged, Mail_mark_as_unflagged, Mail_set_labels, Mail_move_to, Mail_move_to_trash, Mail_remove_for_good, Draft_read, Draft_replace, Mailbox_list_mails, Mailbox_find_one, Mailbox_find_one_by_message_id, Mailbox_follow_new_mails, Mailbox_find_items, Mailbox_add_draft, Mailbox_add_sent_mail, Mailbox_rename, Mailbox_remove_with_all_mails, MailAccount_list_mailboxes, MailAccount_add_mailbox, MailSender_send_mail, property_observer.Call)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Attachment = Optional(Function({ mail.Attachment }, {})), Mail = Optional(Function({ Mail }, {})), Draft = Optional(Function({ mail.Draft }, {})), Mailbox = Optional(Function({ mail.Mailbox }, {})), MailAccount = Optional(Function({ mail.MailAccount }, {})), MailSender = Optional(Function({ mail.MailSender }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Attachment_originals = weak_map() --: is(Attachment_originals, Map(mail.Attachment, mail.Attachment))
local Mail_originals = weak_map() --: is(Mail_originals, Map(mail.Mail, mail.Mail))
local Draft_originals = weak_map() --: is(Draft_originals, Map(mail.Draft, mail.Draft))
local Mailbox_originals = weak_map() --: is(Mailbox_originals, Map(mail.Mailbox, mail.Mailbox))
local MailAccount_originals = weak_map() --: is(MailAccount_originals, Map(mail.MailAccount, mail.MailAccount))
local MailSender_originals = weak_map() --: is(MailSender_originals, Map(mail.MailSender, mail.MailSender))
local Mail_whole = weak_map() --: is(Mail_whole, Map(Mail, mail.Mail))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end
local function kind_property_Condition(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(property.Condition, property_observer.Condition))
	return property_observer.kinds.Condition(property_watcher(watcher))
end

function kinds.Person(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(mail.Person, mail.Person))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Person(value)
	--: is(value, mail.Person)
	--: returns(String)
	return call_observer.format_record("Person", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("address", call_observer.quote_text(value.address)))
end

function kinds.Attachment(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.Attachment, mail.Attachment))
	local function unwrap(value)
		--: is(value, mail.Attachment)
		--: returns(mail.Attachment)
		return Attachment_originals[value] or value
	end
	local function wrap(value)
		--: is(value, mail.Attachment)
		--: returns(mail.Attachment)
		local own_read = value.read
		local kept = {} --: is(kept, List(mail.Attachment))
		local function on() return kept[1] or value end
		local wrapped = {
			key = value.key,
			name = value.name,
			content_type = value.content_type,
			size_bytes = value.size_bytes,
			read = call_observer.wrap_async_function(own_read, call_observer.create_content_wrapper(keeps(watcher, "Attachment.read")), watcher.began, function(result)
				local call = { does = "mail.Attachment.read", on = on(), result = result } --: is(call, Attachment_read)
				return call
			end),
		} --: is(wrapped, mail.Attachment)
		kept[1] = wrapped
		Attachment_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Attachment(value)
	--: is(value, mail.Attachment)
	--: returns(String)
	return call_observer.format_record("Attachment", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content_type", call_observer.quote_text(value.content_type)) .. call_observer.format_field("size_bytes", call_observer.text_from_number(value.size_bytes)))
end
function walks.Attachment(value, visitor)
	--: is(value, mail.Attachment)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Attachment
	if take then take(value) end
end

function kinds.NewAttachment(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.NewAttachment, NewAttachment))
	local function create_observed_value(value)
		--: is(value, mail.NewAttachment)
		--: returns(NewAttachment)
		local own = { name = value.name, content_type = value.content_type, content = call_observer.create_content_wrapper(keeps(watcher, "NewAttachment.content")).create_observed_value(value.content) } --: is(own, NewAttachment)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewAttachment(value)
	--: is(value, NewAttachment)
	--: returns(String)
	return call_observer.format_record("NewAttachment", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content_type", call_observer.quote_text(value.content_type)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.MailContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.MailContent, MailContent))
	local function create_observed_value(value)
		--: is(value, mail.MailContent)
		--: returns(MailContent)
		local own = { text = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "MailContent.text"))).create_observed_value(value.text), html = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "MailContent.html"))).create_observed_value(value.html), attachments = value.attachments } --: is(own, MailContent)
		return own
	end
	local function unwrap(value)
		--: is(value, mail.MailContent)
		--: returns(mail.MailContent)
		return { text = value.text, html = value.html, attachments = call_observer.create_list_wrapper(kinds.Attachment(watcher)).unwrap(value.attachments) }
	end
	local function wrap(value)
		--: is(value, mail.MailContent)
		--: returns(mail.MailContent)
		return {
			text = value.text,
			html = value.html,
			attachments = call_observer.create_list_wrapper(kinds.Attachment(watcher)).wrap(value.attachments),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.MailContent(value)
	--: is(value, MailContent)
	--: returns(String)
	return call_observer.format_record("MailContent", call_observer.format_field("text", call_observer.create_optional_formatter(call_observer.text_from_content)(value.text)) .. call_observer.format_field("html", call_observer.create_optional_formatter(call_observer.text_from_content)(value.html)) .. call_observer.format_field("attachments", call_observer.create_list_formatter(texts.Attachment)(value.attachments)))
end
function walks.MailContent(value, visitor)
	--: is(value, MailContent)
	--: is(visitor, Visitor)
	--: returns()
	call_observer.walk_list(walks.Attachment)(value.attachments, visitor)
end

function kinds.Reference(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(mail.Reference, mail.Reference))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Reference(value)
	--: is(value, mail.Reference)
	--: returns(String)
	return call_observer.format_record("Reference", call_observer.format_field("message_id", call_observer.quote_text(value.message_id)) .. call_observer.format_field("earlier_message_ids", call_observer.create_list_formatter(call_observer.quote_text)(value.earlier_message_ids)))
end

function kinds.Mail(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.Mail, Mail))
	local function create_observed_value(value)
		--: is(value, mail.Mail)
		--: returns(Mail)
		local own = { key = value.key, sender = value.sender, recipients = value.recipients, copy_recipients = value.copy_recipients, hidden_recipients = value.hidden_recipients, subject = call_observer.create_content_wrapper(keeps(watcher, "Mail.subject")).create_observed_value(value.subject), reference = value.reference, arrived_at_unix_seconds = value.arrived_at_unix_seconds, is_read = value.is_read, is_flagged = value.is_flagged, labels = value.labels, read = value.read, mark_as_read = value.mark_as_read, mark_as_unread = value.mark_as_unread, mark_as_flagged = value.mark_as_flagged, mark_as_unflagged = value.mark_as_unflagged, set_labels = value.set_labels, move_to = value.move_to, move_to_trash = value.move_to_trash, remove_for_good = value.remove_for_good, draft = value.draft } --: is(own, Mail)
		if keeps(watcher, "Mail.subject") then Mail_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, mail.Mail)
		--: returns(mail.Mail)
		return Mail_originals[value] or value
	end
	local function wrap(value)
		--: is(value, mail.Mail)
		--: returns(mail.Mail)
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
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			sender = value.sender,
			recipients = value.recipients,
			copy_recipients = value.copy_recipients,
			hidden_recipients = value.hidden_recipients,
			subject = value.subject,
			reference = value.reference,
			arrived_at_unix_seconds = value.arrived_at_unix_seconds,
			is_read = value.is_read,
			is_flagged = value.is_flagged,
			labels = value.labels,
			read = call_observer.wrap_async_function(own_read, kinds.MailContent(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.read", on = on(), result = result } --: is(call, Mail_read)
				return call
			end),
			mark_as_read = call_observer.wrap_async_function(own_mark_as_read, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_read", on = on(), result = result } --: is(call, Mail_mark_as_read)
				return call
			end),
			mark_as_unread = call_observer.wrap_async_function(own_mark_as_unread, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_unread", on = on(), result = result } --: is(call, Mail_mark_as_unread)
				return call
			end),
			mark_as_flagged = own_mark_as_flagged and call_observer.wrap_async_function(own_mark_as_flagged, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_flagged", on = on(), result = result } --: is(call, Mail_mark_as_flagged)
				return call
			end) or nil,
			mark_as_unflagged = own_mark_as_unflagged and call_observer.wrap_async_function(own_mark_as_unflagged, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.mark_as_unflagged", on = on(), result = result } --: is(call, Mail_mark_as_unflagged)
				return call
			end) or nil,
			set_labels = own_set_labels and function(given, told)
			local given_noted = call_observer.create_list_wrapper(call_observer.text_wrapper).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_labels(call_observer.create_list_wrapper(call_observer.text_wrapper).unwrap(given), own_told) end, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mail.set_labels", on = on(), given = given_noted, result = result } --: is(call, Mail_set_labels)
				return call
			end)(told)
		end or nil,
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.Mailbox(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_move_to(kinds.Mailbox(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "mail.Mail.move_to", on = on(), given = given_noted, result = result } --: is(call, Mail_move_to)
				return call
			end)(told)
		end or nil,
			move_to_trash = own_move_to_trash and call_observer.wrap_async_function(own_move_to_trash, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "mail.Mail.move_to_trash", on = on(), result = result } --: is(call, Mail_move_to_trash)
				return call
			end) or nil,
			remove_for_good = own_remove_for_good and call_observer.wrap_async_function(own_remove_for_good, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "mail.Mail.remove_for_good", on = on(), result = result } --: is(call, Mail_remove_for_good)
				return call
			end) or nil,
			draft = call_observer.create_optional_wrapper(kinds.Draft(watcher)).wrap(value.draft),
		} --: is(wrapped, mail.Mail)
		kept[1] = wrapped
		Mail_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Mail(value)
	--: is(value, Mail)
	--: returns(String)
	return call_observer.format_record("Mail", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("sender", call_observer.create_optional_formatter(texts.Person)(value.sender)) .. call_observer.format_field("recipients", call_observer.create_list_formatter(texts.Person)(value.recipients)) .. call_observer.format_field("copy_recipients", call_observer.create_list_formatter(texts.Person)(value.copy_recipients)) .. call_observer.format_field("hidden_recipients", call_observer.create_list_formatter(texts.Person)(value.hidden_recipients)) .. call_observer.format_field("subject", call_observer.text_from_content(value.subject)) .. call_observer.format_field("reference", call_observer.create_optional_formatter(texts.Reference)(value.reference)) .. call_observer.format_field("arrived_at_unix_seconds", call_observer.text_from_number(value.arrived_at_unix_seconds)) .. call_observer.format_field("is_read", call_observer.text_from_boolean(value.is_read)) .. call_observer.format_field("is_flagged", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_flagged)) .. call_observer.format_field("labels", call_observer.create_list_formatter(call_observer.quote_text)(value.labels)) .. call_observer.format_field("draft", call_observer.create_optional_formatter(texts.Draft)(value.draft)))
end
function walks.Mail(value, visitor)
	--: is(value, Mail)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Mail
	if take then take(value) end
	call_observer.walk_optional(walks.Draft)(value.draft, visitor)
end

function kinds.Draft(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.Draft, mail.Draft))
	local function unwrap(value)
		--: is(value, mail.Draft)
		--: returns(mail.Draft)
		return Draft_originals[value] or value
	end
	local function wrap(value)
		--: is(value, mail.Draft)
		--: returns(mail.Draft)
		local own_read = value.read
		local own_replace = value.replace
		local kept = {} --: is(kept, List(mail.Draft))
		local function on() return kept[1] or value end
		local wrapped = {
			read = call_observer.wrap_async_function(own_read, call_observer.create_with_data_losses_wrapper(kinds.NewMail(watcher)), watcher.began, function(result)
				local call = { does = "mail.Draft.read", on = on(), result = result } --: is(call, Draft_read)
				return call
			end),
			replace = own_replace and function(given, told)
			local given_noted = kinds.NewMail(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_replace(kinds.NewMail(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(kinds.Mail(watcher)), watcher.began, function(result)
				local call = { does = "mail.Draft.replace", on = on(), given = given_noted, result = result } --: is(call, Draft_replace)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, mail.Draft)
		kept[1] = wrapped
		Draft_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Draft(_)
	--: is(_, mail.Draft)
	--: returns(String)
	return "Draft"
end
function walks.Draft(value, visitor)
	--: is(value, mail.Draft)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Draft
	if take then take(value) end
end

function kinds.NewMail(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.NewMail, NewMail))
	local function create_observed_value(value)
		--: is(value, mail.NewMail)
		--: returns(NewMail)
		local own = { recipients = value.recipients, copy_recipients = value.copy_recipients, hidden_recipients = value.hidden_recipients, subject = call_observer.create_content_wrapper(keeps(watcher, "NewMail.subject")).create_observed_value(value.subject), text = call_observer.create_content_wrapper(keeps(watcher, "NewMail.text")).create_observed_value(value.text), html = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "NewMail.html"))).create_observed_value(value.html), attachments = call_observer.create_list_wrapper(kinds.NewAttachment(watcher)).create_observed_value(value.attachments), replies_to = value.replies_to } --: is(own, NewMail)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewMail(value)
	--: is(value, NewMail)
	--: returns(String)
	return call_observer.format_record("NewMail", call_observer.format_field("recipients", call_observer.create_list_formatter(texts.Person)(value.recipients)) .. call_observer.format_field("copy_recipients", call_observer.create_list_formatter(texts.Person)(value.copy_recipients)) .. call_observer.format_field("hidden_recipients", call_observer.create_list_formatter(texts.Person)(value.hidden_recipients)) .. call_observer.format_field("subject", call_observer.text_from_content(value.subject)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("html", call_observer.create_optional_formatter(call_observer.text_from_content)(value.html)) .. call_observer.format_field("attachments", call_observer.create_list_formatter(texts.NewAttachment)(value.attachments)) .. call_observer.format_field("replies_to", call_observer.create_optional_formatter(texts.Reference)(value.replies_to)))
end

function kinds.MailboxUse(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(mail.MailboxUse, mail.MailboxUse))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MailboxUse(value)
	--: is(value, mail.MailboxUse)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Mailbox(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.Mailbox, mail.Mailbox))
	local function unwrap(value)
		--: is(value, mail.Mailbox)
		--: returns(mail.Mailbox)
		return Mailbox_originals[value] or value
	end
	local function wrap(value)
		--: is(value, mail.Mailbox)
		--: returns(mail.Mailbox)
		local own_list_mails = value.list_mails
		local own_find_one = value.find_one
		local own_find_one_by_message_id = value.find_one_by_message_id
		local own_follow_new_mails = value.follow_new_mails
		local own_find_items = value.find_items
		local own_add_draft = value.add_draft
		local own_add_sent_mail = value.add_sent_mail
		local own_rename = value.rename
		local own_remove_with_all_mails = value.remove_with_all_mails
		local kept = {} --: is(kept, List(mail.Mailbox))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_for = value.is_for,
			list_mails = call_observer.wrap_list_function(own_list_mails, kinds.Mail(watcher), watcher.began, function(part, result)
				local call = { does = "mail.Mailbox.list_mails", on = on(), part = part, result = result } --: is(call, Mailbox_list_mails)
				return call
			end, 1),
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Mail(watcher)), watcher.began, function(result)
				local call = { does = "mail.Mailbox.find_one", on = on(), given = given_noted, result = result } --: is(call, Mailbox_find_one)
				return call
			end)(told)
		end,
			find_one_by_message_id = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one_by_message_id(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Mail(watcher)), watcher.began, function(result)
				local call = { does = "mail.Mailbox.find_one_by_message_id", on = on(), given = given_noted, result = result } --: is(call, Mailbox_find_one_by_message_id)
				return call
			end)(told)
		end,
			follow_new_mails = call_observer.wrap_subscription(own_follow_new_mails, kinds.Mail(watcher), watcher.began, function(heard)
				local call = { does = "mail.Mailbox.follow_new_mails", on = on(), heard = heard } --: is(call, Mailbox_follow_new_mails)
				return call
			end),
			find_items = function(given, told)
			local given_noted = call_observer.create_list_wrapper(kind_property_Condition(watcher)).create_observed_value(given)
			return call_observer.wrap_list_function(function(own_told) return own_find_items(call_observer.create_list_wrapper(kind_property_Condition(watcher)).unwrap(given), own_told) end, kinds.Mail(watcher), watcher.began, function(part, result)
				local call = { does = "mail.Mailbox.find_items", on = on(), given = given_noted, part = part, result = result } --: is(call, Mailbox_find_items)
				return call
			end, 1)(told)
		end,
			add_draft = own_add_draft and function(given, told)
			local given_noted = kinds.NewMail(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_draft(kinds.NewMail(watcher).unwrap(given), own_told) end, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mailbox.add_draft", on = on(), given = given_noted, result = result } --: is(call, Mailbox_add_draft)
				return call
			end)(told)
		end or nil,
			add_sent_mail = own_add_sent_mail and function(given, told)
			local given_noted = kinds.SentCopy(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_sent_mail(kinds.SentCopy(watcher).unwrap(given), own_told) end, kinds.Mail(watcher), watcher.began, function(result)
				local call = { does = "mail.Mailbox.add_sent_mail", on = on(), given = given_noted, result = result } --: is(call, Mailbox_add_sent_mail)
				return call
			end)(told)
		end or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Mailbox(watcher), watcher.began, function(result)
				local call = { does = "mail.Mailbox.rename", on = on(), given = given_noted, result = result } --: is(call, Mailbox_rename)
				return call
			end)(told)
		end or nil,
			remove_with_all_mails = own_remove_with_all_mails and call_observer.wrap_async_function(own_remove_with_all_mails, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "mail.Mailbox.remove_with_all_mails", on = on(), result = result } --: is(call, Mailbox_remove_with_all_mails)
				return call
			end) or nil,
		} --: is(wrapped, mail.Mailbox)
		kept[1] = wrapped
		Mailbox_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Mailbox(value)
	--: is(value, mail.Mailbox)
	--: returns(String)
	return call_observer.format_record("Mailbox", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("is_for", texts.MailboxUse(value.is_for)))
end
function walks.Mailbox(value, visitor)
	--: is(value, mail.Mailbox)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Mailbox
	if take then take(value) end
end

function kinds.MailAccount(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.MailAccount, mail.MailAccount))
	local function unwrap(value)
		--: is(value, mail.MailAccount)
		--: returns(mail.MailAccount)
		return MailAccount_originals[value] or value
	end
	local function wrap(value)
		--: is(value, mail.MailAccount)
		--: returns(mail.MailAccount)
		local own_list_mailboxes = value.list_mailboxes
		local own_add_mailbox = value.add_mailbox
		local kept = {} --: is(kept, List(mail.MailAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_mailboxes = call_observer.wrap_async_function(own_list_mailboxes, call_observer.create_list_wrapper(kinds.Mailbox(watcher)), watcher.began, function(result)
				local call = { does = "mail.MailAccount.list_mailboxes", on = on(), result = result } --: is(call, MailAccount_list_mailboxes)
				return call
			end),
			add_mailbox = own_add_mailbox and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_mailbox(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Mailbox(watcher), watcher.began, function(result)
				local call = { does = "mail.MailAccount.add_mailbox", on = on(), given = given_noted, result = result } --: is(call, MailAccount_add_mailbox)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, mail.MailAccount)
		kept[1] = wrapped
		MailAccount_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.MailAccount(_)
	--: is(_, mail.MailAccount)
	--: returns(String)
	return "MailAccount"
end
function walks.MailAccount(value, visitor)
	--: is(value, mail.MailAccount)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.MailAccount
	if take then take(value) end
end

function kinds.FailedRecipient(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(mail.FailedRecipient, mail.FailedRecipient))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.FailedRecipient(value)
	--: is(value, mail.FailedRecipient)
	--: returns(String)
	return call_observer.format_record("FailedRecipient", call_observer.format_field("person", texts.Person(value.person)) .. call_observer.format_field("error_message", call_observer.quote_text(value.error_message)))
end

function kinds.SentMail(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(mail.SentMail, mail.SentMail))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SentMail(value)
	--: is(value, mail.SentMail)
	--: returns(String)
	return call_observer.format_record("SentMail", call_observer.format_field("not_sent_to", call_observer.create_list_formatter(texts.FailedRecipient)(value.not_sent_to)) .. call_observer.format_field("reference", call_observer.create_optional_formatter(texts.Reference)(value.reference)) .. call_observer.format_field("sent_at_unix_seconds", call_observer.text_from_number(value.sent_at_unix_seconds)))
end

function kinds.SentCopy(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.SentCopy, SentCopy))
	local function create_observed_value(value)
		--: is(value, mail.SentCopy)
		--: returns(SentCopy)
		local own = { mail = kinds.NewMail(watcher).create_observed_value(value.mail), sent = value.sent } --: is(own, SentCopy)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SentCopy(value)
	--: is(value, SentCopy)
	--: returns(String)
	return call_observer.format_record("SentCopy", call_observer.format_field("mail", texts.NewMail(value.mail)) .. call_observer.format_field("sent", texts.SentMail(value.sent)))
end

function kinds.MailSender(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.MailSender, mail.MailSender))
	local function unwrap(value)
		--: is(value, mail.MailSender)
		--: returns(mail.MailSender)
		return MailSender_originals[value] or value
	end
	local function wrap(value)
		--: is(value, mail.MailSender)
		--: returns(mail.MailSender)
		local own_send_mail = value.send_mail
		local kept = {} --: is(kept, List(mail.MailSender))
		local function on() return kept[1] or value end
		local wrapped = {
			send_mail = function(given, told)
			local given_noted = kinds.NewMail(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_send_mail(kinds.NewMail(watcher).unwrap(given), own_told) end, kinds.SentMail(watcher), watcher.began, function(result)
				local call = { does = "mail.MailSender.send_mail", on = on(), given = given_noted, result = result } --: is(call, MailSender_send_mail)
				return call
			end)(told)
		end,
		} --: is(wrapped, mail.MailSender)
		kept[1] = wrapped
		MailSender_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.MailSender(_)
	--: is(_, mail.MailSender)
	--: returns(String)
	return "MailSender"
end
function walks.MailSender(value, visitor)
	--: is(value, mail.MailSender)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.MailSender
	if take then take(value) end
end

function M.Attachment(value, watcher)
	--: is(value, mail.Attachment)
	--: is(watcher, Watcher)
	--: returns(mail.Attachment)
	return kinds.Attachment(watcher).wrap(value)
end

function M.Mail(value, watcher)
	--: is(value, mail.Mail)
	--: is(watcher, Watcher)
	--: returns(mail.Mail)
	return kinds.Mail(watcher).wrap(value)
end

function M.Draft(value, watcher)
	--: is(value, mail.Draft)
	--: is(watcher, Watcher)
	--: returns(mail.Draft)
	return kinds.Draft(watcher).wrap(value)
end

function M.Mailbox(value, watcher)
	--: is(value, mail.Mailbox)
	--: is(watcher, Watcher)
	--: returns(mail.Mailbox)
	return kinds.Mailbox(watcher).wrap(value)
end

function M.MailAccount(value, watcher)
	--: is(value, mail.MailAccount)
	--: is(watcher, Watcher)
	--: returns(mail.MailAccount)
	return kinds.MailAccount(watcher).wrap(value)
end

function M.MailSender(value, watcher)
	--: is(value, mail.MailSender)
	--: is(watcher, Watcher)
	--: returns(mail.MailSender)
	return kinds.MailSender(watcher).wrap(value)
end

function M.whole_Mail(value)
	--: is(value, Mail)
	--: returns(Optional(mail.Mail))
	return Mail_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "mail.Attachment.read" then
		walks.Attachment(call.on, visitor)
	elseif call.does == "mail.Mail.read" then
		walks.Mail(call.on, visitor)
		call_observer.walk_result(walks.MailContent)(call.result, visitor)
	elseif call.does == "mail.Mail.mark_as_read" then
		walks.Mail(call.on, visitor)
		call_observer.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.mark_as_unread" then
		walks.Mail(call.on, visitor)
		call_observer.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		walks.Mail(call.on, visitor)
		call_observer.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		walks.Mail(call.on, visitor)
		call_observer.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.set_labels" then
		walks.Mail(call.on, visitor)
		call_observer.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mail.move_to" then
		walks.Mail(call.on, visitor)
		walks.Mailbox(call.given, visitor)
	elseif call.does == "mail.Mail.move_to_trash" then
		walks.Mail(call.on, visitor)
	elseif call.does == "mail.Mail.remove_for_good" then
		walks.Mail(call.on, visitor)
	elseif call.does == "mail.Draft.read" then
		walks.Draft(call.on, visitor)
	elseif call.does == "mail.Draft.replace" then
		walks.Draft(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(walks.Mail))(call.result, visitor)
	elseif call.does == "mail.Mailbox.list_mails" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Mail))(call.result, visitor)
	elseif call.does == "mail.Mailbox.find_one" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Mail))(call.result, visitor)
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Mail))(call.result, visitor)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_subscription_event(walks.Mail)(call.heard, visitor)
	elseif call.does == "mail.Mailbox.find_items" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list_page(walks.Mail))(call.result, visitor)
	elseif call.does == "mail.Mailbox.add_draft" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_result(walks.Mail)(call.result, visitor)
	elseif call.does == "mail.Mailbox.rename" then
		walks.Mailbox(call.on, visitor)
		call_observer.walk_result(walks.Mailbox)(call.result, visitor)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		walks.Mailbox(call.on, visitor)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		walks.MailAccount(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Mailbox))(call.result, visitor)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		walks.MailAccount(call.on, visitor)
		call_observer.walk_result(walks.Mailbox)(call.result, visitor)
	else
		walks.MailSender(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "mail.Attachment.read" then
		return texts.Attachment(call.on) .. ": read()" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "mail.Mail.read" then
		return texts.Mail(call.on) .. ": read()" .. call_observer.create_result_formatter(texts.MailContent)(call.result)
	elseif call.does == "mail.Mail.mark_as_read" then
		return texts.Mail(call.on) .. ": mark_as_read()" .. call_observer.create_result_formatter(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.mark_as_unread" then
		return texts.Mail(call.on) .. ": mark_as_unread()" .. call_observer.create_result_formatter(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		return texts.Mail(call.on) .. ": mark_as_flagged()" .. call_observer.create_result_formatter(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		return texts.Mail(call.on) .. ": mark_as_unflagged()" .. call_observer.create_result_formatter(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.set_labels" then
		return texts.Mail(call.on) .. ": set_labels(" .. call_observer.create_list_formatter(call_observer.quote_text)(call.given) .. ")" .. call_observer.create_result_formatter(texts.Mail)(call.result)
	elseif call.does == "mail.Mail.move_to" then
		return texts.Mail(call.on) .. ": move_to(" .. texts.Mailbox(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "mail.Mail.move_to_trash" then
		return texts.Mail(call.on) .. ": move_to_trash()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "mail.Mail.remove_for_good" then
		return texts.Mail(call.on) .. ": remove_for_good()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "mail.Draft.read" then
		return texts.Draft(call.on) .. ": read()" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.NewMail))(call.result)
	elseif call.does == "mail.Draft.replace" then
		return texts.Draft(call.on) .. ": replace(" .. texts.NewMail(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(texts.Mail))(call.result)
	elseif call.does == "mail.Mailbox.list_mails" then
		return texts.Mailbox(call.on) .. ": list_mails(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Mail))(call.result)
	elseif call.does == "mail.Mailbox.find_one" then
		return texts.Mailbox(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Mail))(call.result)
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		return texts.Mailbox(call.on) .. ": find_one_by_message_id(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Mail))(call.result)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		return texts.Mailbox(call.on) .. ": follow_new_mails()" .. call_observer.create_subscription_event_formatter(texts.Mail)(call.heard)
	elseif call.does == "mail.Mailbox.find_items" then
		return texts.Mailbox(call.on) .. ": find_items(" .. call_observer.create_list_formatter(property_observer.texts.Condition)(call.given) .. ", part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Mail))(call.result)
	elseif call.does == "mail.Mailbox.add_draft" then
		return texts.Mailbox(call.on) .. ": add_draft(" .. texts.NewMail(call.given) .. ")" .. call_observer.create_result_formatter(texts.Mail)(call.result)
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		return texts.Mailbox(call.on) .. ": add_sent_mail(" .. texts.SentCopy(call.given) .. ")" .. call_observer.create_result_formatter(texts.Mail)(call.result)
	elseif call.does == "mail.Mailbox.rename" then
		return texts.Mailbox(call.on) .. ": rename(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Mailbox)(call.result)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		return texts.Mailbox(call.on) .. ": remove_with_all_mails()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		return texts.MailAccount(call.on) .. ": list_mailboxes()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Mailbox))(call.result)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		return texts.MailAccount(call.on) .. ": add_mailbox(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Mailbox)(call.result)
	else
		return texts.MailSender(call.on) .. ": send_mail(" .. texts.NewMail(call.given) .. ")" .. call_observer.create_result_formatter(texts.SentMail)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
