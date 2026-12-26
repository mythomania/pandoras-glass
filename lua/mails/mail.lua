-- Mail, wherever it is kept and however it is sent. That is two interfaces: who reads doesn't always send, and often they are two servers.
--
--   Mailbox: one place with mails, such as the inbox
--     list_mails(told): the newest first
--     follow_new_mails(follower) -> a Running: hears each Mail that arrives from now on. What arrives during an interruption comes afterwards
--   Mail: as it was when it was told
--     arrived_at_unix_seconds: at this mailbox. When it was sent is only what the sender says
--     sender: nil if it doesn't say. recipients, copy_recipients: whom it names. For some they are not all, and this mailbox needn't be among them
--     message_id: what replies to it name (RFC 5322, section 3.6.4), or "". It's for a MailSender, and doesn't lead to the mail
--     read(told): what's in it. That doesn't mark it as read
--     mark_as_read(told), mark_as_unread(told): the Mail as it is then
--     remove(told): for good. It's done, too, if somebody else has removed it
--   MailContent: text: what it says without any looks, or nil if there's only html. html: with looks, or nil. It's from strangers
--     Attachment: content_type: such as "image/png". content: bytes
--   MailSender:
--     send_mail(mail, told): "done" once the server has taken it. Whether it arrives, nobody can tell. Failed: nobody gets it
--   NewMail: subject: one line; breaks in it become blanks. Who sends it is up to whoever made the MailSender. hidden_recipients: get it, too, without the others seeing that. replies_to: a
--     Mail, or nil
--   SentMail: not_sent_to: who won't get it, though others do
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Person = { name = String, address = String }
--: Attachment = { name = String, content_type = String, content = String }
--: MailContent = { text = Optional(String), html = Optional(String), attachments = List(Attachment) }
--: Mail = { sender = Optional(Person), recipients = List(Person), copy_recipients = List(Person), subject = String, message_id = String, arrived_at_unix_seconds = Number, is_read = Boolean, read = Function({ results.Told(MailContent) }, { Running }), mark_as_read = Function({ results.Told(Mail) }, { Running }), mark_as_unread = Function({ results.Told(Mail) }, { Running }), remove = Function({ results.Told(Nothing) }, { Running }) }
--: Mailbox = { list_mails = Function({ results.Told(results.Part(Mail)) }, { Running }), follow_new_mails = Function({ results.Follower(Mail) }, { Running }) }
--: NewMail = { recipients = List(Person), copy_recipients = List(Person), hidden_recipients = List(Person), subject = String, text = String, attachments = List(Attachment), replies_to = Optional(Mail) }
--: Unreached = { person = Person, why = String }
--: SentMail = { not_sent_to = List(Unreached) }
--: MailSender = { send_mail = Function({ NewMail, results.Told(SentMail) }, { Running }) }

return M
