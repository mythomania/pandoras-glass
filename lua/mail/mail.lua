-- Mail, wherever it is kept and however it is sent. Who reads doesn't always send, and often they are two servers; and who may read one mailbox
-- needn't get the others.
--
--   MailAccount: all mailboxes of somebody
--     list_mailboxes(told), add_mailbox(name, told)
--   Mailbox: one place with mails, such as the inbox
--     name: for people. is_for: "ordinary", if it's for nothing special
--     list_mails(told): the newest first
--     find_one(key, told): the Mail with this key, or nil if it isn't in this mailbox any more
--     find_one_by_message_id(message_id, told): the Mail that others call this in their references, or nil. It can have come from another mailbox, where it had another key
--     follow_new_mails(follower) -> a Running: hears each Mail that arrives from now on. What arrives during an interruption comes afterwards
--     find(conditions, told): the newest first (docs/finding.md). A Mailbox is a finding.Findable. mail.client_side_search says which properties a mail has. How a server looks for a text is up to it: some only find whole words, some know no word without its accents, and some find what has just arrived only a
--       moment later
--     add_draft(mail, told): only where drafts are kept. It isn't sent
--     add_sent_mail(copy, told): only where mails are kept that one has sent. mail, sent: what a MailSender was given, and what it told. Some servers keep them there by themselves
--     rename(name, told): the Mailbox with its new name. Mailboxes that the server has inside of it go along. nil for the inbox
--     remove_with_all_mails(told): for good
--   Mail: as it was when it was told
--     key: which one of its mailbox it is, also after a new start and once it's marked as read or the like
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
--     Attachment: key: which one of its mail. content_type: such as "image/png". size_bytes: of what read(told) tells: bytes
--   MailSender:
--     send_mail(mail, told): "done" once the server has taken it. Whether it arrives, nobody can tell. Failed: nobody gets it
--   NewMail: subject: one line; breaks in it become blanks. Who sends it is up to whoever made the MailSender. hidden_recipients: get it, too, without the others seeing that. replies_to: a
--     Mail's reference, or nil. html: the same as the text, with looks; nil if there is only text. text: "" if there is only html
--   SentMail: not_sent_to: who won't get it, though others do. reference: nil if nobody knows
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Person = { name = String, address = String }
local Attachment = {} --: is_interface(Attachment)
Attachment.key = {} --: is_interface_field(Attachment.key, results.Key(String))
Attachment.name = {} --: is_interface_field(Attachment.name, String)
Attachment.content_type = {} --: is_interface_field(Attachment.content_type, String)
Attachment.size_bytes = {} --: is_interface_field(Attachment.size_bytes, Number)
function Attachment.read(on_attachment_read_result)
	--: is(on_attachment_read_result, results.ResultCallback(results.Content(String)))
	--: returns(Running)
end
--: NewAttachment = { name = String, content_type = String, content = results.Content(String) }
--: MailContent = { text = Optional(results.Content(String)), html = Optional(results.Content(String)), attachments = List(Attachment) }
-- message_id: with its "<" and ">". earlier_message_ids: of what it answers, the first first
--: Reference = { message_id = String, earlier_message_ids = List(String) }
local Mail = {} --: is_interface(Mail)
Mail.key = {} --: is_interface_field(Mail.key, results.Key(String))
Mail.sender = {} --: is_interface_field(Mail.sender, Optional(Person))
Mail.recipients = {} --: is_interface_field(Mail.recipients, List(Person))
Mail.copy_recipients = {} --: is_interface_field(Mail.copy_recipients, List(Person))
Mail.hidden_recipients = {} --: is_interface_field(Mail.hidden_recipients, List(Person))
Mail.subject = {} --: is_interface_field(Mail.subject, results.Content(String))
Mail.reference = {} --: is_interface_field(Mail.reference, Optional(Reference))
Mail.arrived_at_unix_seconds = {} --: is_interface_field(Mail.arrived_at_unix_seconds, Number)
Mail.is_read = {} --: is_interface_field(Mail.is_read, Boolean)
Mail.is_flagged = {} --: is_interface_field(Mail.is_flagged, Optional(Boolean))
Mail.labels = {} --: is_interface_field(Mail.labels, List(String))
function Mail.read(on_mail_read_result)
	--: is(on_mail_read_result, results.ResultCallback(MailContent))
	--: returns(Running)
end
function Mail.mark_as_read(on_mail_mark_as_read_result)
	--: is(on_mail_mark_as_read_result, results.ResultCallback(Mail))
	--: returns(Running)
end
function Mail.mark_as_unread(on_mail_mark_as_unread_result)
	--: is(on_mail_mark_as_unread_result, results.ResultCallback(Mail))
	--: returns(Running)
end
Mail.mark_as_flagged = {} --: is_interface_field(Mail.mark_as_flagged, Optional(Function({ results.ResultCallback(Mail) }, { Running })))
Mail.mark_as_unflagged = {} --: is_interface_field(Mail.mark_as_unflagged, Optional(Function({ results.ResultCallback(Mail) }, { Running })))
Mail.set_labels = {} --: is_interface_field(Mail.set_labels, Optional(Function({ List(String), results.ResultCallback(Mail) }, { Running })))
Mail.move_to = {} --: is_interface_field(Mail.move_to, Optional(Function({ Mailbox, results.ResultCallback(Nothing) }, { Running })))
Mail.move_to_trash = {} --: is_interface_field(Mail.move_to_trash, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Mail.remove_for_good = {} --: is_interface_field(Mail.remove_for_good, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Mail.draft = {} --: is_interface_field(Mail.draft, Optional(Draft))
local Draft = {} --: is_interface(Draft)
function Draft.read(on_draft_read_result)
	--: is(on_draft_read_result, results.ResultCallback(results.WithDataLosses(NewMail)))
	--: returns(Running)
end
Draft.replace = {} --: is_interface_field(Draft.replace, Optional(Function({ NewMail, results.ResultCallback(results.WithDataLosses(Mail)) }, { Running })))
--: NewMail = { recipients = List(Person), copy_recipients = List(Person), hidden_recipients = List(Person), subject = results.Content(String), text = results.Content(String), html = Optional(results.Content(String)), attachments = List(NewAttachment), replies_to = Optional(Reference) }
--: MailboxUse = OneOf("ordinary", "inbox", "drafts", "sent", "trash", "junk", "archive")
local Mailbox = {} --: is_interface(Mailbox)
Mailbox.name = {} --: is_interface_field(Mailbox.name, results.Key(String))
Mailbox.is_for = {} --: is_interface_field(Mailbox.is_for, MailboxUse)
function Mailbox.list_mails(on_mailbox_list_mails_result)
	--: is(on_mailbox_list_mails_result, results.ResultCallback(results.ListPage(Mail)))
	--: returns(Running)
end
function Mailbox.find_one(mailbox_mail_key, on_mailbox_find_one_result)
	--: is(mailbox_mail_key, results.Key(String))
	--: is(on_mailbox_find_one_result, results.ResultCallback(Optional(Mail)))
	--: returns(Running)
end
function Mailbox.find_one_by_message_id(mail_message_id, on_mailbox_find_one_by_message_id_result)
	--: is(mail_message_id, String)
	--: is(on_mailbox_find_one_by_message_id_result, results.ResultCallback(Optional(Mail)))
	--: returns(Running)
end
function Mailbox.follow_new_mails(mailbox_follow_new_mails_event_listener)
	--: is(mailbox_follow_new_mails_event_listener, results.EventListener(Mail))
	--: returns(Running)
end
function Mailbox.find_items(search_conditions, on_mailbox_find_items_result)
	--: is(search_conditions, List(property.Condition))
	--: is(on_mailbox_find_items_result, results.ResultCallback(results.ListPage(Mail)))
	--: returns(Running)
end
Mailbox.add_draft = {} --: is_interface_field(Mailbox.add_draft, Optional(Function({ NewMail, results.ResultCallback(Mail) }, { Running })))
Mailbox.add_sent_mail = {} --: is_interface_field(Mailbox.add_sent_mail, Optional(Function({ SentCopy, results.ResultCallback(Mail) }, { Running })))
Mailbox.rename = {} --: is_interface_field(Mailbox.rename, Optional(Function({ String, results.ResultCallback(Mailbox) }, { Running })))
Mailbox.remove_with_all_mails = {} --: is_interface_field(Mailbox.remove_with_all_mails, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
--: extends(Mailbox, finding.SearchableSource(Mail))
local MailAccount = {} --: is_interface(MailAccount)
function MailAccount.list_mailboxes(on_mail_account_list_mailboxes_result)
	--: is(on_mail_account_list_mailboxes_result, results.ResultCallback(List(Mailbox)))
	--: returns(Running)
end
MailAccount.add_mailbox = {} --: is_interface_field(MailAccount.add_mailbox, Optional(Function({ String, results.ResultCallback(Mailbox) }, { Running })))
--: FailedRecipient = { person = Person, error_message = String }
--: SentMail = { not_sent_to = List(FailedRecipient), reference = Optional(Reference), sent_at_unix_seconds = Number }
--: SentCopy = { mail = NewMail, sent = SentMail }
local MailSender = {} --: is_interface(MailSender)
function MailSender.send_mail(outgoing_mail, on_mail_sender_send_mail_result)
	--: is(outgoing_mail, NewMail)
	--: is(on_mail_sender_send_mail_result, results.ResultCallback(SentMail))
	--: returns(Running)
end

M.Attachment, M.Mail, M.Draft, M.Mailbox, M.MailAccount, M.MailSender = Attachment, Mail, Draft, Mailbox, MailAccount, MailSender
M.mail_interface_function_effects = {
	[Attachment.read] = { changes_nothing_observable = true },
	[Mail.read] = { changes_nothing_observable = true },
	[Mail.mark_as_read] = { is_safe_to_repeat = true },
	[Mail.mark_as_unread] = { is_safe_to_repeat = true },
	[Mail.mark_as_flagged] = { is_safe_to_repeat = true },
	[Mail.mark_as_unflagged] = { is_safe_to_repeat = true },
	[Mail.set_labels] = { is_safe_to_repeat = true },
	[Mail.move_to_trash] = { is_safe_to_repeat = true },
	[Mail.remove_for_good] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[Draft.read] = { changes_nothing_observable = true },
	[Draft.replace] = { destroys_irrecoverably = true },
	[Mailbox.list_mails] = { changes_nothing_observable = true },
	[Mailbox.find_one] = { changes_nothing_observable = true },
	[Mailbox.find_one_by_message_id] = { changes_nothing_observable = true },
	[Mailbox.follow_new_mails] = { changes_nothing_observable = true },
	[Mailbox.find_items] = { changes_nothing_observable = true },
	[Mailbox.remove_with_all_mails] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[MailAccount.list_mailboxes] = { changes_nothing_observable = true },
}
--: is(M.mail_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
