-- From lua/mails/mail.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local mail = require("mails.mail")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local property_carried = require("finding.property_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "a6f57c63"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Attachment_of = weak.create() --: is(Attachment_of, weak.Weak(carried.Entry, mail.Attachment))
local Attachment_at = weak.create() --: is(Attachment_at, weak.Weak(mail.Attachment, String))
local Mail_of = weak.create() --: is(Mail_of, weak.Weak(carried.Entry, mail.Mail))
local Mail_at = weak.create() --: is(Mail_at, weak.Weak(mail.Mail, String))
local Draft_of = weak.create() --: is(Draft_of, weak.Weak(carried.Entry, mail.Draft))
local Draft_at = weak.create() --: is(Draft_at, weak.Weak(mail.Draft, String))
local Mailbox_of = weak.create() --: is(Mailbox_of, weak.Weak(carried.Entry, mail.Mailbox))
local Mailbox_at = weak.create() --: is(Mailbox_at, weak.Weak(mail.Mailbox, String))
local MailAccount_of = weak.create() --: is(MailAccount_of, weak.Weak(carried.Entry, mail.MailAccount))
local MailAccount_at = weak.create() --: is(MailAccount_at, weak.Weak(mail.MailAccount, String))
local MailSender_of = weak.create() --: is(MailSender_of, weak.Weak(carried.Entry, mail.MailSender))
local MailSender_at = weak.create() --: is(MailSender_at, weak.Weak(mail.MailSender, String))

function M.Person(_)
	local function write(value, way)
		--: is(value, mail.Person)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("address", carried.text.write(value.address, way .. "/address")) }) .. "}"
	end
	--: is_function(write, { mail.Person, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), address = carried.text.read(f.address) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.Person })
	local function key() return nil end
	--: is_function(key, { mail.Person }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Person, { carried.Side }, { carried.Carried(mail.Person) })

function M.Attachment(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.Attachment)
		--: is(way, String)
		local at = Attachment_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_read, carried.content, own_way, hear)
		end }
		local entry = side.add(way, "mails.mail.Attachment", carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.field("size_bytes", carried.number.write(value.size_bytes, way .. "/size_bytes")) }), calls)
		Attachment_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { mail.Attachment, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Attachment_of.get(entry) or values.wrong("Attachment")
		end
		local own = {
			key = carried.text.read(f.key),
			name = carried.text.read(f.name),
			content_type = carried.text.read(f.content_type),
			size_bytes = carried.number.read(f.size_bytes),
			read = function(told) return carried.ask(side, at, "read", "reads", nil, carried.content, told) end,
		} --: is(own, mail.Attachment)
		Attachment_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { mail.Attachment })
	local function key(value)
		--: is(value, mail.Attachment)
		return value.key
	end
	--: is_function(key, { mail.Attachment }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Attachment, { carried.Side }, { carried.Carried(mail.Attachment) })

function M.NewAttachment(_)
	local function write(value, way)
		--: is(value, mail.NewAttachment)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.field("content", carried.content.write(value.content, way .. "/content")) }) .. "}"
	end
	--: is_function(write, { mail.NewAttachment, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), content_type = carried.text.read(f.content_type), content = carried.content.read(f.content) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.NewAttachment })
	local function key() return nil end
	--: is_function(key, { mail.NewAttachment }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewAttachment, { carried.Side }, { carried.Carried(mail.NewAttachment) })

function M.MailContent(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.MailContent)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.field("html", carried.optional(carried.content).write(value.html, way .. "/html")), carried.field("attachments", carried.list(M.Attachment(side), side).write(value.attachments, way .. "/attachments")) }) .. "}"
	end
	--: is_function(write, { mail.MailContent, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { text = carried.optional(carried.content).read(f.text), html = carried.optional(carried.content).read(f.html), attachments = carried.list(M.Attachment(side), side).read(f.attachments) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.MailContent })
	local function key() return nil end
	--: is_function(key, { mail.MailContent }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.MailContent, { carried.Side }, { carried.Carried(mail.MailContent) })

function M.Reference(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.Reference)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("message_id", carried.text.write(value.message_id, way .. "/message_id")), carried.field("earlier_message_ids", carried.list(carried.text, side).write(value.earlier_message_ids, way .. "/earlier_message_ids")) }) .. "}"
	end
	--: is_function(write, { mail.Reference, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { message_id = carried.text.read(f.message_id), earlier_message_ids = carried.list(carried.text, side).read(f.earlier_message_ids) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.Reference })
	local function key() return nil end
	--: is_function(key, { mail.Reference }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Reference, { carried.Side }, { carried.Carried(mail.Reference) })

function M.Mail(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.Mail)
		--: is(way, String)
		local at = Mail_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_read, M.MailContent(side), own_way, hear)
		end }
		local own_mark_as_read = value.mark_as_read
		calls["mark_as_read"] = { does = "can repeat", call = function(_, own_way, hear)
			return carried.give(own_mark_as_read, M.Mail(side), own_way, hear)
		end }
		local own_mark_as_unread = value.mark_as_unread
		calls["mark_as_unread"] = { does = "can repeat", call = function(_, own_way, hear)
			return carried.give(own_mark_as_unread, M.Mail(side), own_way, hear)
		end }
		local own_mark_as_flagged = value.mark_as_flagged
		if own_mark_as_flagged then
			calls["mark_as_flagged"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_mark_as_flagged, M.Mail(side), own_way, hear)
			end }
		end
		local own_mark_as_unflagged = value.mark_as_unflagged
		if own_mark_as_unflagged then
			calls["mark_as_unflagged"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_mark_as_unflagged, M.Mail(side), own_way, hear)
			end }
		end
		local own_set_labels = value.set_labels
		if own_set_labels then
			calls["set_labels"] = { does = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.list(carried.text, side).read(given)
				return carried.give(function(told) return own_set_labels(own_given, told) end, M.Mail(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.Mailbox(side).read(given)
				return carried.give(function(told) return own_move_to(own_given, told) end, carried.nothing, own_way, hear)
			end }
		end
		local own_move_to_trash = value.move_to_trash
		if own_move_to_trash then
			calls["move_to_trash"] = { does = "can repeat", call = function(_, own_way, hear)
				return carried.give(own_move_to_trash, carried.nothing, own_way, hear)
			end }
		end
		local own_remove_for_good = value.remove_for_good
		if own_remove_for_good then
			calls["remove_for_good"] = { does = "can repeat", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_remove_for_good, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "mails.mail.Mail", carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("sender", carried.optional(M.Person(side)).write(value.sender, way .. "/sender")), carried.field("recipients", carried.list(M.Person(side), side).write(value.recipients, way .. "/recipients")), carried.field("copy_recipients", carried.list(M.Person(side), side).write(value.copy_recipients, way .. "/copy_recipients")), carried.field("hidden_recipients", carried.list(M.Person(side), side).write(value.hidden_recipients, way .. "/hidden_recipients")), carried.field("subject", carried.content.write(value.subject, way .. "/subject")), carried.field("reference", carried.optional(M.Reference(side)).write(value.reference, way .. "/reference")), carried.field("arrived_at_unix_seconds", carried.number.write(value.arrived_at_unix_seconds, way .. "/arrived_at_unix_seconds")), carried.field("is_read", carried.boolean.write(value.is_read, way .. "/is_read")), carried.field("is_flagged", carried.optional(carried.boolean).write(value.is_flagged, way .. "/is_flagged")), carried.field("labels", carried.list(carried.text, side).write(value.labels, way .. "/labels")), carried.field("draft", carried.optional(M.Draft(side)).write(value.draft, way .. "/draft")) }), calls)
		Mail_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { mail.Mail, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Mail_of.get(entry) or values.wrong("Mail")
		end
		local can = carried.names(f.can)
		local own = {
			key = carried.text.read(f.key),
			sender = carried.optional(M.Person(side)).read(f.sender),
			recipients = carried.list(M.Person(side), side).read(f.recipients),
			copy_recipients = carried.list(M.Person(side), side).read(f.copy_recipients),
			hidden_recipients = carried.list(M.Person(side), side).read(f.hidden_recipients),
			subject = carried.content.read(f.subject),
			reference = carried.optional(M.Reference(side)).read(f.reference),
			arrived_at_unix_seconds = carried.number.read(f.arrived_at_unix_seconds),
			is_read = carried.boolean.read(f.is_read),
			is_flagged = carried.optional(carried.boolean).read(f.is_flagged),
			labels = carried.list(carried.text, side).read(f.labels),
			read = function(told) return carried.ask(side, at, "read", "reads", nil, M.MailContent(side), told) end,
			mark_as_read = function(told) return carried.ask(side, at, "mark_as_read", "can repeat", nil, M.Mail(side), told) end,
			mark_as_unread = function(told) return carried.ask(side, at, "mark_as_unread", "can repeat", nil, M.Mail(side), told) end,
			mark_as_flagged = can["mark_as_flagged"] and function(told) return carried.ask(side, at, "mark_as_flagged", "can repeat", nil, M.Mail(side), told) end or nil,
			mark_as_unflagged = can["mark_as_unflagged"] and function(told) return carried.ask(side, at, "mark_as_unflagged", "can repeat", nil, M.Mail(side), told) end or nil,
			set_labels = can["set_labels"] and function(given, told) return carried.ask(side, at, "set_labels", "can repeat", carried.list(carried.text, side).write(given, ""), M.Mail(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.ask(side, at, "move_to", "changes", M.Mailbox(side).write(given, ""), carried.nothing, told) end or nil,
			move_to_trash = can["move_to_trash"] and function(told) return carried.ask(side, at, "move_to_trash", "can repeat", nil, carried.nothing, told) end or nil,
			remove_for_good = can["remove_for_good"] and function(told) return carried.ask(side, at, "remove_for_good", "can repeat", nil, carried.nothing, told) end or nil,
			draft = carried.optional(M.Draft(side)).read(f.draft),
		} --: is(own, mail.Mail)
		Mail_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { mail.Mail })
	local function key(value)
		--: is(value, mail.Mail)
		return value.key
	end
	--: is_function(key, { mail.Mail }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Mail, { carried.Side }, { carried.Carried(mail.Mail) })

function M.Draft(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.Draft)
		--: is(way, String)
		local at = Draft_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_read, carried.with_losses(M.NewMail(side), side), own_way, hear)
		end }
		local own_replace = value.replace
		if own_replace then
			calls["replace"] = { does = "changes", destroys = true, call = function(given, own_way, hear)
				local own_given = M.NewMail(side).read(given)
				return carried.give(function(told) return own_replace(own_given, told) end, carried.with_losses(M.Mail(side), side), own_way, hear)
			end }
		end
		local entry = side.add(way, "mails.mail.Draft", carried.join({  }), calls)
		Draft_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { mail.Draft, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Draft_of.get(entry) or values.wrong("Draft")
		end
		local can = carried.names(f.can)
		local own = {
			read = function(told) return carried.ask(side, at, "read", "reads", nil, carried.with_losses(M.NewMail(side), side), told) end,
			replace = can["replace"] and function(given, told) return carried.ask(side, at, "replace", "changes", M.NewMail(side).write(given, ""), carried.with_losses(M.Mail(side), side), told) end or nil,
		} --: is(own, mail.Draft)
		Draft_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { mail.Draft })
	local function key() return nil end
	--: is_function(key, { mail.Draft }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Draft, { carried.Side }, { carried.Carried(mail.Draft) })

function M.NewMail(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.NewMail)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("recipients", carried.list(M.Person(side), side).write(value.recipients, way .. "/recipients")), carried.field("copy_recipients", carried.list(M.Person(side), side).write(value.copy_recipients, way .. "/copy_recipients")), carried.field("hidden_recipients", carried.list(M.Person(side), side).write(value.hidden_recipients, way .. "/hidden_recipients")), carried.field("subject", carried.content.write(value.subject, way .. "/subject")), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("html", carried.optional(carried.content).write(value.html, way .. "/html")), carried.field("attachments", carried.list(M.NewAttachment(side), side).write(value.attachments, way .. "/attachments")), carried.field("replies_to", carried.optional(M.Reference(side)).write(value.replies_to, way .. "/replies_to")) }) .. "}"
	end
	--: is_function(write, { mail.NewMail, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { recipients = carried.list(M.Person(side), side).read(f.recipients), copy_recipients = carried.list(M.Person(side), side).read(f.copy_recipients), hidden_recipients = carried.list(M.Person(side), side).read(f.hidden_recipients), subject = carried.content.read(f.subject), text = carried.content.read(f.text), html = carried.optional(carried.content).read(f.html), attachments = carried.list(M.NewAttachment(side), side).read(f.attachments), replies_to = carried.optional(M.Reference(side)).read(f.replies_to) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.NewMail })
	local function key() return nil end
	--: is_function(key, { mail.NewMail }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewMail, { carried.Side }, { carried.Carried(mail.NewMail) })

function M.MailboxUse(_)
	local function write(value)
		--: is(value, mail.MailboxUse)
		return json.any_text(value)
	end
	--: is_function(write, { mail.MailboxUse, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local text = values.text(value)
		if text == "ordinary" then return "ordinary" end
		if text == "inbox" then return "inbox" end
		if text == "drafts" then return "drafts" end
		if text == "sent" then return "sent" end
		if text == "trash" then return "trash" end
		if text == "junk" then return "junk" end
		if text == "archive" then return "archive" end
		return values.wrong("MailboxUse")
	end
	--: is_function(read, { Optional(json.Json) }, { mail.MailboxUse })
	local function key(_)
		return nil
	end
	--: is_function(key, { mail.MailboxUse }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.MailboxUse, { carried.Side }, { carried.Carried(mail.MailboxUse) })

function M.Mailbox(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.Mailbox)
		--: is(way, String)
		local at = Mailbox_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list_mails = value.list_mails
		calls["list_mails"] = { does = "reads", one = "find_one", call = function(_, own_way, hear)
			return carried.give(own_list_mails, carried.part(M.Mail(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_find_one(own_given, told) end, carried.optional(M.Mail(side)), own_way, hear)
		end }
		local own_find_one_by_message_id = value.find_one_by_message_id
		calls["find_one_by_message_id"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_find_one_by_message_id(own_given, told) end, carried.optional(M.Mail(side)), own_way, hear)
		end }
		local own_follow_new_mails = value.follow_new_mails
		calls["follow_new_mails"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow_new_mails, M.Mail(side), own_way, hear) end }
		local own_find = value.find
		calls["find"] = { does = "reads", one = "find_one", call = function(given, own_way, hear)
			local own_given = carried.list(property_carried.Condition(side), side).read(given)
			return carried.give(function(told) return own_find(own_given, told) end, carried.part(M.Mail(side), side), own_way, hear)
		end }
		local own_add_draft = value.add_draft
		if own_add_draft then
			calls["add_draft"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.NewMail(side).read(given)
				return carried.give(function(told) return own_add_draft(own_given, told) end, M.Mail(side), own_way, hear)
			end }
		end
		local own_add_sent_mail = value.add_sent_mail
		if own_add_sent_mail then
			calls["add_sent_mail"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = M.SentCopy(side).read(given)
				return carried.give(function(told) return own_add_sent_mail(own_given, told) end, M.Mail(side), own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_rename(own_given, told) end, M.Mailbox(side), own_way, hear)
			end }
		end
		local own_remove_with_all_mails = value.remove_with_all_mails
		if own_remove_with_all_mails then
			calls["remove_with_all_mails"] = { does = "can repeat", destroys = true, call = function(_, own_way, hear)
				return carried.give(own_remove_with_all_mails, carried.nothing, own_way, hear)
			end }
		end
		local entry = side.add(way, "mails.mail.Mailbox", carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("is_for", M.MailboxUse(side).write(value.is_for, way .. "/is_for")) }), calls)
		Mailbox_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { mail.Mailbox, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Mailbox_of.get(entry) or values.wrong("Mailbox")
		end
		local can = carried.names(f.can)
		local own = {
			name = carried.text.read(f.name),
			is_for = M.MailboxUse(side).read(f.is_for),
			list_mails = function(told) return carried.ask(side, at, "list_mails", "reads", nil, carried.part(M.Mail(side), side), told) end,
			find_one = function(given, told) return carried.ask(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Mail(side)), told) end,
			find_one_by_message_id = function(given, told) return carried.ask(side, at, "find_one_by_message_id", "reads", carried.text.write(given, ""), carried.optional(M.Mail(side)), told) end,
			follow_new_mails = function(follower) return carried.follow(side, at, "follow_new_mails", M.Mail(side), follower) end,
			find = function(given, told) return carried.ask(side, at, "find", "reads", carried.list(property_carried.Condition(side), side).write(given, ""), carried.part(M.Mail(side), side), told) end,
			add_draft = can["add_draft"] and function(given, told) return carried.ask(side, at, "add_draft", "changes", M.NewMail(side).write(given, ""), M.Mail(side), told) end or nil,
			add_sent_mail = can["add_sent_mail"] and function(given, told) return carried.ask(side, at, "add_sent_mail", "changes", M.SentCopy(side).write(given, ""), M.Mail(side), told) end or nil,
			rename = can["rename"] and function(given, told) return carried.ask(side, at, "rename", "changes", carried.text.write(given, ""), M.Mailbox(side), told) end or nil,
			remove_with_all_mails = can["remove_with_all_mails"] and function(told) return carried.ask(side, at, "remove_with_all_mails", "can repeat", nil, carried.nothing, told) end or nil,
		} --: is(own, mail.Mailbox)
		Mailbox_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { mail.Mailbox })
	local function key(value)
		--: is(value, mail.Mailbox)
		return value.name
	end
	--: is_function(key, { mail.Mailbox }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Mailbox, { carried.Side }, { carried.Carried(mail.Mailbox) })

function M.MailAccount(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.MailAccount)
		--: is(way, String)
		local at = MailAccount_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_list_mailboxes = value.list_mailboxes
		calls["list_mailboxes"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_list_mailboxes, carried.list(M.Mailbox(side), side), own_way, hear)
		end }
		local own_add_mailbox = value.add_mailbox
		if own_add_mailbox then
			calls["add_mailbox"] = { does = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.give(function(told) return own_add_mailbox(own_given, told) end, M.Mailbox(side), own_way, hear)
			end }
		end
		local entry = side.add(way, "mails.mail.MailAccount", carried.join({  }), calls)
		MailAccount_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { mail.MailAccount, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and MailAccount_of.get(entry) or values.wrong("MailAccount")
		end
		local can = carried.names(f.can)
		local own = {
			list_mailboxes = function(told) return carried.ask(side, at, "list_mailboxes", "reads", nil, carried.list(M.Mailbox(side), side), told) end,
			add_mailbox = can["add_mailbox"] and function(given, told) return carried.ask(side, at, "add_mailbox", "changes", carried.text.write(given, ""), M.Mailbox(side), told) end or nil,
		} --: is(own, mail.MailAccount)
		MailAccount_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { mail.MailAccount })
	local function key() return nil end
	--: is_function(key, { mail.MailAccount }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.MailAccount, { carried.Side }, { carried.Carried(mail.MailAccount) })

function M.Unreached(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.Unreached)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("person", M.Person(side).write(value.person, way .. "/person")), carried.field("why", carried.text.write(value.why, way .. "/why")) }) .. "}"
	end
	--: is_function(write, { mail.Unreached, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { person = M.Person(side).read(f.person), why = carried.text.read(f.why) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.Unreached })
	local function key() return nil end
	--: is_function(key, { mail.Unreached }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Unreached, { carried.Side }, { carried.Carried(mail.Unreached) })

function M.SentMail(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.SentMail)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("not_sent_to", carried.list(M.Unreached(side), side).write(value.not_sent_to, way .. "/not_sent_to")), carried.field("reference", carried.optional(M.Reference(side)).write(value.reference, way .. "/reference")), carried.field("sent_at_unix_seconds", carried.number.write(value.sent_at_unix_seconds, way .. "/sent_at_unix_seconds")) }) .. "}"
	end
	--: is_function(write, { mail.SentMail, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { not_sent_to = carried.list(M.Unreached(side), side).read(f.not_sent_to), reference = carried.optional(M.Reference(side)).read(f.reference), sent_at_unix_seconds = carried.number.read(f.sent_at_unix_seconds) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.SentMail })
	local function key() return nil end
	--: is_function(key, { mail.SentMail }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SentMail, { carried.Side }, { carried.Carried(mail.SentMail) })

function M.SentCopy(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.SentCopy)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("mail", M.NewMail(side).write(value.mail, way .. "/mail")), carried.field("sent", M.SentMail(side).write(value.sent, way .. "/sent")) }) .. "}"
	end
	--: is_function(write, { mail.SentCopy, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { mail = M.NewMail(side).read(f.mail), sent = M.SentMail(side).read(f.sent) }
	end
	--: is_function(read, { Optional(json.Json) }, { mail.SentCopy })
	local function key() return nil end
	--: is_function(key, { mail.SentCopy }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SentCopy, { carried.Side }, { carried.Carried(mail.SentCopy) })

function M.MailSender(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, mail.MailSender)
		--: is(way, String)
		local at = MailSender_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_send_mail = value.send_mail
		calls["send_mail"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.NewMail(side).read(given)
			return carried.give(function(told) return own_send_mail(own_given, told) end, M.SentMail(side), own_way, hear)
		end }
		local entry = side.add(way, "mails.mail.MailSender", carried.join({  }), calls)
		MailSender_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { mail.MailSender, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and MailSender_of.get(entry) or values.wrong("MailSender")
		end
		local own = {
			send_mail = function(given, told) return carried.ask(side, at, "send_mail", "changes", M.NewMail(side).write(given, ""), M.SentMail(side), told) end,
		} --: is(own, mail.MailSender)
		MailSender_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { mail.MailSender })
	local function key() return nil end
	--: is_function(key, { mail.MailSender }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.MailSender, { carried.Side }, { carried.Carried(mail.MailSender) })

return M
