-- Mail, wherever it is kept and however it is sent. Who reads doesn't always send, and often they are two servers; and who may read one mailbox
-- needn't get the others.
--
--   MailAccount: all mailboxes of somebody
--     list_mailboxes(told), add_mailbox(name, told)
--   Mailbox: one place with mails, such as the inbox
--     name: for people. is_for: "ordinary", if it's for nothing special
--     list_mails(told): the newest first
--     follow_new_mails(follower) -> a Running: hears each Mail that arrives from now on. What arrives during an interruption comes afterwards
--     search(search, told): the newest first of those that everything in `search` fits. A part can have few mails, or none, though there are more
--     add_draft(mail, told): only where drafts are kept. It isn't sent
--     add_sent_mail(copy, told): only where mails are kept that one has sent. mail, sent: what a MailSender was given, and what it told. Some servers keep them there by themselves
--     rename(name, told): the Mailbox with its new name. Mailboxes that the server has inside of it go along. nil for the inbox
--     remove_with_all_mails(told): for good
--   Search: nil: it doesn't matter. Upper and lower case are the same. words: anywhere in the mail. sender, recipient: in the name or the address.
--     How it looks for words is up to the server: some find parts of words, and some only whole ones; and some find what has just arrived only a moment later. label: the whole
--   Mail: as it was when it was told
--     is_same_as(other): whether it's the same one in the same mailbox, one of them perhaps as it was before
--     arrived_at_unix_seconds: at this mailbox. When it was sent is only what the sender says
--     sender: nil if it doesn't say. recipients, copy_recipients, hidden_recipients: whom it names. For some they are not all, and this mailbox needn't be among
--       them. Hidden ones are only known of drafts and of what one has sent, and to servers that took it
--     reference: what replies to it name (RFC 5322, section 3.6.4), for a NewMail; nil if it has none. It doesn't lead to the mail
--     draft: only there where drafts are kept
--     is_flagged: nil where nothing can be flagged
--     labels: words of one's own. set_labels(labels, told): these, and no others. Not every server takes every word: then it fails, and nothing is changed
--     read(told): what's in it. That doesn't mark it as read
--     mark_as_...(told), set_labels: the Mail as it is then
--     move_to(mailbox, told): one of the same account, or it fails. The mail is done with then, and the other mailbox has it
--     move_to_trash(told): nil where there is none, and for what is in it
--     remove_for_good(told): it's done, too, if somebody else has removed it. nil where a server can only do so for all marked ones at once
--   Draft: read(told): the mail as it can be written on. Lost can be what a NewMail doesn't have, such as pictures within the text
--     replace(mail, told): the Mail that is there now. Fails if the draft isn't there any more, as when somebody has changed or sent it. At no time neither is there:
--       if it's told as lost that the draft before was removed, both are
--   MailContent: text: what it says without any looks, or nil if there's only html. html: with looks, or nil. It's from strangers
--     Attachment: content_type: such as "image/png". content: bytes
--   MailSender:
--     send_mail(mail, told): "done" once the server has taken it. Whether it arrives, nobody can tell. Failed: nobody gets it
--   NewMail: subject: one line; breaks in it become blanks. Who sends it is up to whoever made the MailSender. hidden_recipients: get it, too, without the others seeing that. replies_to: a
--     Mail's reference, or nil. html: the same as the text, with looks; nil if there is only text. text: "" if there is only html
--   SentMail: not_sent_to: who won't get it, though others do. reference: nil if nobody knows
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Person = { name = String, address = String }
--: Attachment = { name = String, content_type = String, content = results.Content(String) }
--: MailContent = { text = Optional(results.Content(String)), html = Optional(results.Content(String)), attachments = List(Attachment) }
-- message_id: with its "<" and ">". earlier_message_ids: of what it answers, the first first
--: Reference = { message_id = String, earlier_message_ids = List(String) }
--: Mail = { is_same_as = Function({ Mail }, { Boolean }), sender = Optional(Person), recipients = List(Person), copy_recipients = List(Person), hidden_recipients = List(Person), subject = results.Content(String), reference = Optional(Reference), arrived_at_unix_seconds = Number, is_read = Boolean, is_flagged = Optional(Boolean), labels = List(String), read = results.ReadOnly(Function({ results.Told(MailContent) }, { Running })), mark_as_read = results.Idempotent(Function({ results.Told(Mail) }, { Running })), mark_as_unread = results.Idempotent(Function({ results.Told(Mail) }, { Running })), mark_as_flagged = Optional(results.Idempotent(Function({ results.Told(Mail) }, { Running }))), mark_as_unflagged = Optional(results.Idempotent(Function({ results.Told(Mail) }, { Running }))), set_labels = Optional(results.Idempotent(Function({ List(String), results.Told(Mail) }, { Running }))), move_to = Optional(Function({ Mailbox, results.Told(Nothing) }, { Running })), move_to_trash = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))), remove_for_good = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))), draft = Optional(Draft) }
--: Draft = { read = results.ReadOnly(Function({ results.Told(results.WithLosses(NewMail)) }, { Running })), replace = Optional(results.Destructive(Function({ NewMail, results.Told(results.WithLosses(Mail)) }, { Running }))) }
--: NewMail = { recipients = List(Person), copy_recipients = List(Person), hidden_recipients = List(Person), subject = results.Content(String), text = results.Content(String), html = Optional(results.Content(String)), attachments = List(Attachment), replies_to = Optional(Reference) }
--: Search = { words = Optional(results.Content(String)), sender = Optional(String), recipient = Optional(String), subject = Optional(results.Content(String)), label = Optional(String), is_read = Optional(Boolean), arrived_since_unix_seconds = Optional(Number), arrived_before_unix_seconds = Optional(Number) }
--: MailboxUse = OneOf("ordinary", "inbox", "drafts", "sent", "trash", "junk", "archive")
--: Mailbox = { name = results.Key(String), is_for = MailboxUse, list_mails = results.ReadOnly(Function({ results.Told(results.Part(Mail)) }, { Running })), follow_new_mails = results.ReadOnly(Function({ results.Follower(Mail) }, { Running })), search = results.ReadOnly(Function({ Search, results.Told(results.Part(Mail)) }, { Running })), add_draft = Optional(Function({ NewMail, results.Told(Mail) }, { Running })), add_sent_mail = Optional(Function({ SentCopy, results.Told(Mail) }, { Running })), rename = Optional(Function({ String, results.Told(Mailbox) }, { Running })), remove_with_all_mails = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))) }
--: MailAccount = { list_mailboxes = results.ReadOnly(Function({ results.Told(List(Mailbox)) }, { Running })), add_mailbox = Optional(Function({ String, results.Told(Mailbox) }, { Running })) }
--: Unreached = { person = Person, why = String }
--: SentMail = { not_sent_to = List(Unreached), reference = Optional(Reference), sent_at_unix_seconds = Number }
--: SentCopy = { mail = NewMail, sent = SentMail }
--: MailSender = { send_mail = Function({ NewMail, results.Told(SentMail) }, { Running }) }

local function has(text, part)
	--: is(text, String)
	--: is(part, String)
	return text:lower():find(part:lower(), 1, true) ~= nil
end
--: is_function(has, { String, String }, { Boolean })

-- For impls, whose servers find more than was asked for: whether it arrived when it should have, and whether somebody has this in the name or the
-- address. And why nothing can be searched like that, or nil.
function M.arrived_in(search, mail)
	--: is(search, Search)
	--: is(mail, Mail)
	local since, before = search.arrived_since_unix_seconds, search.arrived_before_unix_seconds
	return (not since or mail.arrived_at_unix_seconds >= since) and (not before or mail.arrived_at_unix_seconds < before)
end
--: is_function(M.arrived_in, { Search, Mail }, { Boolean })
function M.names(persons, part)
	--: is(persons, List(Person))
	--: is(part, String)
	for _, one in ipairs(persons) do if has(one.name, part) or has(one.address, part) then return true end end
	return false
end
--: is_function(M.names, { List(Person), String }, { Boolean })
function M.problem_of_search(search)
	--: is(search, Search)
	for _, one in ipairs({ search.words or "x", search.sender or "x", search.recipient or "x", search.subject or "x", search.label or "x" }) do
		if not one:find("%S") then return "nothing can be found by a blank" end
		if one:find("%c") then return "nothing can be found by what isn't on one line" end
	end
	return nil
end
--: is_function(M.problem_of_search, { Search }, { Optional(String) })

return M
