-- From lua/mail/mail.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local mail = require("mail.mail")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "4f550817"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Attachment_of = weak.create() --: is(Attachment_of, weak.WeakTable(carried.RegisteredObject, mail.Attachment))
local Attachment_at = weak.create() --: is(Attachment_at, weak.WeakTable(mail.Attachment, String))
local Mail_of = weak.create() --: is(Mail_of, weak.WeakTable(carried.RegisteredObject, mail.Mail))
local Mail_at = weak.create() --: is(Mail_at, weak.WeakTable(mail.Mail, String))
local Draft_of = weak.create() --: is(Draft_of, weak.WeakTable(carried.RegisteredObject, mail.Draft))
local Draft_at = weak.create() --: is(Draft_at, weak.WeakTable(mail.Draft, String))
local Mailbox_of = weak.create() --: is(Mailbox_of, weak.WeakTable(carried.RegisteredObject, mail.Mailbox))
local Mailbox_at = weak.create() --: is(Mailbox_at, weak.WeakTable(mail.Mailbox, String))
local MailAccount_of = weak.create() --: is(MailAccount_of, weak.WeakTable(carried.RegisteredObject, mail.MailAccount))
local MailAccount_at = weak.create() --: is(MailAccount_at, weak.WeakTable(mail.MailAccount, String))
local MailSender_of = weak.create() --: is(MailSender_of, weak.WeakTable(carried.RegisteredObject, mail.MailSender))
local MailSender_at = weak.create() --: is(MailSender_at, weak.WeakTable(mail.MailSender, String))

function M.Person(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.Person))
	local function write(value, way)
		--: is(value, mail.Person)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("address", carried.text.write(value.address, way .. "/address")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Person)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), address = carried.text.read(f.address) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Attachment(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.Attachment))
	local function write(value, way)
		--: is(value, mail.Attachment)
		--: is(way, String)
		--: returns(String)
		local at = Attachment_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "mail.mail.Attachment", carried.join_fields({ carried.serialize_field("key", carried.text.write(value.key, way .. "/key")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.serialize_field("size_bytes", carried.number.write(value.size_bytes, way .. "/size_bytes")) }), calls)
		Attachment_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Attachment)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Attachment_of.get(entry) or values.reject("Attachment")
		end
		local own = {
			key = carried.text.read(f.key),
			name = carried.text.read(f.name),
			content_type = carried.text.read(f.content_type),
			size_bytes = carried.number.read(f.size_bytes),
			read = function(told) return carried.call_remote_method(side, at, "read", "reads", nil, carried.content, told) end,
		} --: is(own, mail.Attachment)
		Attachment_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, mail.Attachment)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewAttachment(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.NewAttachment))
	local function write(value, way)
		--: is(value, mail.NewAttachment)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("content_type", carried.text.write(value.content_type, way .. "/content_type")), carried.serialize_field("content", carried.content.write(value.content, way .. "/content")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.NewAttachment)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), content_type = carried.text.read(f.content_type), content = carried.content.read(f.content) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MailContent(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.MailContent))
	local function write(value, way)
		--: is(value, mail.MailContent)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.serialize_field("html", carried.optional(carried.content).write(value.html, way .. "/html")), carried.serialize_field("attachments", carried.list(M.Attachment(side), side).write(value.attachments, way .. "/attachments")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailContent)
		local f = values.expect_fields(value)
		return { text = carried.optional(carried.content).read(f.text), html = carried.optional(carried.content).read(f.html), attachments = carried.list(M.Attachment(side), side).read(f.attachments) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Reference(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.Reference))
	local function write(value, way)
		--: is(value, mail.Reference)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("message_id", carried.text.write(value.message_id, way .. "/message_id")), carried.serialize_field("earlier_message_ids", carried.list(carried.text, side).write(value.earlier_message_ids, way .. "/earlier_message_ids")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Reference)
		local f = values.expect_fields(value)
		return { message_id = carried.text.read(f.message_id), earlier_message_ids = carried.list(carried.text, side).read(f.earlier_message_ids) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Mail(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.Mail))
	local function write(value, way)
		--: is(value, mail.Mail)
		--: is(way, String)
		--: returns(String)
		local at = Mail_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read, M.MailContent(side), own_way, hear)
		end }
		local own_mark_as_read = value.mark_as_read
		calls["mark_as_read"] = { side_effects = "can repeat", call = function(_, own_way, hear)
			return carried.serve_call(own_mark_as_read, M.Mail(side), own_way, hear)
		end }
		local own_mark_as_unread = value.mark_as_unread
		calls["mark_as_unread"] = { side_effects = "can repeat", call = function(_, own_way, hear)
			return carried.serve_call(own_mark_as_unread, M.Mail(side), own_way, hear)
		end }
		local own_mark_as_flagged = value.mark_as_flagged
		if own_mark_as_flagged then
			calls["mark_as_flagged"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_mark_as_flagged, M.Mail(side), own_way, hear)
			end }
		end
		local own_mark_as_unflagged = value.mark_as_unflagged
		if own_mark_as_unflagged then
			calls["mark_as_unflagged"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_mark_as_unflagged, M.Mail(side), own_way, hear)
			end }
		end
		local own_set_labels = value.set_labels
		if own_set_labels then
			calls["set_labels"] = { side_effects = "can repeat", call = function(given, own_way, hear)
				local own_given = carried.list(carried.text, side).read(given)
				return carried.serve_call(function(told) return own_set_labels(own_given, told) end, M.Mail(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.Mailbox(side).read(given)
				return carried.serve_call(function(told) return own_move_to(own_given, told) end, carried.no_value, own_way, hear)
			end }
		end
		local own_move_to_trash = value.move_to_trash
		if own_move_to_trash then
			calls["move_to_trash"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_move_to_trash, carried.no_value, own_way, hear)
			end }
		end
		local own_remove_for_good = value.remove_for_good
		if own_remove_for_good then
			calls["remove_for_good"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_remove_for_good, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "mail.mail.Mail", carried.join_fields({ carried.serialize_field("key", carried.text.write(value.key, way .. "/key")), carried.serialize_field("sender", carried.optional(M.Person(side)).write(value.sender, way .. "/sender")), carried.serialize_field("recipients", carried.list(M.Person(side), side).write(value.recipients, way .. "/recipients")), carried.serialize_field("copy_recipients", carried.list(M.Person(side), side).write(value.copy_recipients, way .. "/copy_recipients")), carried.serialize_field("hidden_recipients", carried.list(M.Person(side), side).write(value.hidden_recipients, way .. "/hidden_recipients")), carried.serialize_field("subject", carried.content.write(value.subject, way .. "/subject")), carried.serialize_field("reference", carried.optional(M.Reference(side)).write(value.reference, way .. "/reference")), carried.serialize_field("arrived_at_unix_seconds", carried.number.write(value.arrived_at_unix_seconds, way .. "/arrived_at_unix_seconds")), carried.serialize_field("is_read", carried.boolean.write(value.is_read, way .. "/is_read")), carried.serialize_field("is_flagged", carried.optional(carried.boolean).write(value.is_flagged, way .. "/is_flagged")), carried.serialize_field("labels", carried.list(carried.text, side).write(value.labels, way .. "/labels")), carried.serialize_field("draft", carried.optional(M.Draft(side)).write(value.draft, way .. "/draft")) }), calls)
		Mail_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Mail)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Mail_of.get(entry) or values.reject("Mail")
		end
		local can = carried.read_method_names(f.can)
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
			read = function(told) return carried.call_remote_method(side, at, "read", "reads", nil, M.MailContent(side), told) end,
			mark_as_read = function(told) return carried.call_remote_method(side, at, "mark_as_read", "can repeat", nil, M.Mail(side), told) end,
			mark_as_unread = function(told) return carried.call_remote_method(side, at, "mark_as_unread", "can repeat", nil, M.Mail(side), told) end,
			mark_as_flagged = can["mark_as_flagged"] and function(told) return carried.call_remote_method(side, at, "mark_as_flagged", "can repeat", nil, M.Mail(side), told) end or nil,
			mark_as_unflagged = can["mark_as_unflagged"] and function(told) return carried.call_remote_method(side, at, "mark_as_unflagged", "can repeat", nil, M.Mail(side), told) end or nil,
			set_labels = can["set_labels"] and function(given, told) return carried.call_remote_method(side, at, "set_labels", "can repeat", carried.list(carried.text, side).write(given, ""), M.Mail(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.call_remote_method(side, at, "move_to", "changes", M.Mailbox(side).write(given, ""), carried.no_value, told) end or nil,
			move_to_trash = can["move_to_trash"] and function(told) return carried.call_remote_method(side, at, "move_to_trash", "can repeat", nil, carried.no_value, told) end or nil,
			remove_for_good = can["remove_for_good"] and function(told) return carried.call_remote_method(side, at, "remove_for_good", "can repeat", nil, carried.no_value, told) end or nil,
			draft = carried.optional(M.Draft(side)).read(f.draft),
		} --: is(own, mail.Mail)
		Mail_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, mail.Mail)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Draft(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.Draft))
	local function write(value, way)
		--: is(value, mail.Draft)
		--: is(way, String)
		--: returns(String)
		local at = Draft_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read, carried.with_data_losses(M.NewMail(side), side), own_way, hear)
		end }
		local own_replace = value.replace
		if own_replace then
			calls["replace"] = { side_effects = "changes", can_destroy_data = true, call = function(given, own_way, hear)
				local own_given = M.NewMail(side).read(given)
				return carried.serve_call(function(told) return own_replace(own_given, told) end, carried.with_data_losses(M.Mail(side), side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "mail.mail.Draft", carried.join_fields({  }), calls)
		Draft_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Draft)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Draft_of.get(entry) or values.reject("Draft")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			read = function(told) return carried.call_remote_method(side, at, "read", "reads", nil, carried.with_data_losses(M.NewMail(side), side), told) end,
			replace = can["replace"] and function(given, told) return carried.call_remote_method(side, at, "replace", "changes", M.NewMail(side).write(given, ""), carried.with_data_losses(M.Mail(side), side), told) end or nil,
		} --: is(own, mail.Draft)
		Draft_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewMail(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.NewMail))
	local function write(value, way)
		--: is(value, mail.NewMail)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("recipients", carried.list(M.Person(side), side).write(value.recipients, way .. "/recipients")), carried.serialize_field("copy_recipients", carried.list(M.Person(side), side).write(value.copy_recipients, way .. "/copy_recipients")), carried.serialize_field("hidden_recipients", carried.list(M.Person(side), side).write(value.hidden_recipients, way .. "/hidden_recipients")), carried.serialize_field("subject", carried.content.write(value.subject, way .. "/subject")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")), carried.serialize_field("html", carried.optional(carried.content).write(value.html, way .. "/html")), carried.serialize_field("attachments", carried.list(M.NewAttachment(side), side).write(value.attachments, way .. "/attachments")), carried.serialize_field("replies_to", carried.optional(M.Reference(side)).write(value.replies_to, way .. "/replies_to")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.NewMail)
		local f = values.expect_fields(value)
		return { recipients = carried.list(M.Person(side), side).read(f.recipients), copy_recipients = carried.list(M.Person(side), side).read(f.copy_recipients), hidden_recipients = carried.list(M.Person(side), side).read(f.hidden_recipients), subject = carried.content.read(f.subject), text = carried.content.read(f.text), html = carried.optional(carried.content).read(f.html), attachments = carried.list(M.NewAttachment(side), side).read(f.attachments), replies_to = carried.optional(M.Reference(side)).read(f.replies_to) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MailboxUse(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.MailboxUse))
	local function write(value)
		--: is(value, mail.MailboxUse)
		--: returns(String)
		return json.serialize_surrogateescape_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailboxUse)
		local text = values.expect_text(value)
		if text == "ordinary" then return "ordinary" end
		if text == "inbox" then return "inbox" end
		if text == "drafts" then return "drafts" end
		if text == "sent" then return "sent" end
		if text == "trash" then return "trash" end
		if text == "junk" then return "junk" end
		if text == "archive" then return "archive" end
		return values.reject("MailboxUse")
	end
	local function key(_)
		--: is(_, mail.MailboxUse)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Mailbox(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.Mailbox))
	local function write(value, way)
		--: is(value, mail.Mailbox)
		--: is(way, String)
		--: returns(String)
		local at = Mailbox_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list_mails = value.list_mails
		calls["list_mails"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, own_way, hear)
			return carried.serve_call(own_list_mails, carried.list_page(M.Mail(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.serve_call(function(told) return own_find_one(own_given, told) end, carried.optional(M.Mail(side)), own_way, hear)
		end }
		local own_find_one_by_message_id = value.find_one_by_message_id
		calls["find_one_by_message_id"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.serve_call(function(told) return own_find_one_by_message_id(own_given, told) end, carried.optional(M.Mail(side)), own_way, hear)
		end }
		local own_follow_new_mails = value.follow_new_mails
		calls["follow_new_mails"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow_new_mails, M.Mail(side), own_way, hear) end }
		local own_find_items = value.find_items
		calls["find_items"] = { side_effects = "reads", item_method_name = "find_one", call = function(given, own_way, hear)
			local own_given = carried.list(property_codec.Condition(side), side).read(given)
			return carried.serve_call(function(told) return own_find_items(own_given, told) end, carried.list_page(M.Mail(side), side), own_way, hear)
		end }
		local own_add_draft = value.add_draft
		if own_add_draft then
			calls["add_draft"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewMail(side).read(given)
				return carried.serve_call(function(told) return own_add_draft(own_given, told) end, M.Mail(side), own_way, hear)
			end }
		end
		local own_add_sent_mail = value.add_sent_mail
		if own_add_sent_mail then
			calls["add_sent_mail"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.SentCopy(side).read(given)
				return carried.serve_call(function(told) return own_add_sent_mail(own_given, told) end, M.Mail(side), own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_rename(own_given, told) end, M.Mailbox(side), own_way, hear)
			end }
		end
		local own_remove_with_all_mails = value.remove_with_all_mails
		if own_remove_with_all_mails then
			calls["remove_with_all_mails"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_remove_with_all_mails, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "mail.mail.Mailbox", carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("is_for", M.MailboxUse(side).write(value.is_for, way .. "/is_for")) }), calls)
		Mailbox_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Mailbox)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Mailbox_of.get(entry) or values.reject("Mailbox")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			name = carried.text.read(f.name),
			is_for = M.MailboxUse(side).read(f.is_for),
			list_mails = function(told) return carried.call_remote_method(side, at, "list_mails", "reads", nil, carried.list_page(M.Mail(side), side), told) end,
			find_one = function(given, told) return carried.call_remote_method(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Mail(side)), told) end,
			find_one_by_message_id = function(given, told) return carried.call_remote_method(side, at, "find_one_by_message_id", "reads", carried.text.write(given, ""), carried.optional(M.Mail(side)), told) end,
			follow_new_mails = function(follower) return carried.subscribe_to_remote_events(side, at, "follow_new_mails", M.Mail(side), follower) end,
			find_items = function(given, told) return carried.call_remote_method(side, at, "find_items", "reads", carried.list(property_codec.Condition(side), side).write(given, ""), carried.list_page(M.Mail(side), side), told) end,
			add_draft = can["add_draft"] and function(given, told) return carried.call_remote_method(side, at, "add_draft", "changes", M.NewMail(side).write(given, ""), M.Mail(side), told) end or nil,
			add_sent_mail = can["add_sent_mail"] and function(given, told) return carried.call_remote_method(side, at, "add_sent_mail", "changes", M.SentCopy(side).write(given, ""), M.Mail(side), told) end or nil,
			rename = can["rename"] and function(given, told) return carried.call_remote_method(side, at, "rename", "changes", carried.text.write(given, ""), M.Mailbox(side), told) end or nil,
			remove_with_all_mails = can["remove_with_all_mails"] and function(told) return carried.call_remote_method(side, at, "remove_with_all_mails", "can repeat", nil, carried.no_value, told) end or nil,
		} --: is(own, mail.Mailbox)
		Mailbox_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, mail.Mailbox)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MailAccount(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.MailAccount))
	local function write(value, way)
		--: is(value, mail.MailAccount)
		--: is(way, String)
		--: returns(String)
		local at = MailAccount_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list_mailboxes = value.list_mailboxes
		calls["list_mailboxes"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_list_mailboxes, carried.list(M.Mailbox(side), side), own_way, hear)
		end }
		local own_add_mailbox = value.add_mailbox
		if own_add_mailbox then
			calls["add_mailbox"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_add_mailbox(own_given, told) end, M.Mailbox(side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "mail.mail.MailAccount", carried.join_fields({  }), calls)
		MailAccount_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailAccount)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and MailAccount_of.get(entry) or values.reject("MailAccount")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			list_mailboxes = function(told) return carried.call_remote_method(side, at, "list_mailboxes", "reads", nil, carried.list(M.Mailbox(side), side), told) end,
			add_mailbox = can["add_mailbox"] and function(given, told) return carried.call_remote_method(side, at, "add_mailbox", "changes", carried.text.write(given, ""), M.Mailbox(side), told) end or nil,
		} --: is(own, mail.MailAccount)
		MailAccount_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.FailedRecipient(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.FailedRecipient))
	local function write(value, way)
		--: is(value, mail.FailedRecipient)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("person", M.Person(side).write(value.person, way .. "/person")), carried.serialize_field("error_message", carried.text.write(value.error_message, way .. "/error_message")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.FailedRecipient)
		local f = values.expect_fields(value)
		return { person = M.Person(side).read(f.person), error_message = carried.text.read(f.error_message) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SentMail(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.SentMail))
	local function write(value, way)
		--: is(value, mail.SentMail)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("not_sent_to", carried.list(M.FailedRecipient(side), side).write(value.not_sent_to, way .. "/not_sent_to")), carried.serialize_field("reference", carried.optional(M.Reference(side)).write(value.reference, way .. "/reference")), carried.serialize_field("sent_at_unix_seconds", carried.number.write(value.sent_at_unix_seconds, way .. "/sent_at_unix_seconds")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.SentMail)
		local f = values.expect_fields(value)
		return { not_sent_to = carried.list(M.FailedRecipient(side), side).read(f.not_sent_to), reference = carried.optional(M.Reference(side)).read(f.reference), sent_at_unix_seconds = carried.number.read(f.sent_at_unix_seconds) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SentCopy(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.SentCopy))
	local function write(value, way)
		--: is(value, mail.SentCopy)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("mail", M.NewMail(side).write(value.mail, way .. "/mail")), carried.serialize_field("sent", M.SentMail(side).write(value.sent, way .. "/sent")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.SentCopy)
		local f = values.expect_fields(value)
		return { mail = M.NewMail(side).read(f.mail), sent = M.SentMail(side).read(f.sent) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MailSender(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(mail.MailSender))
	local function write(value, way)
		--: is(value, mail.MailSender)
		--: is(way, String)
		--: returns(String)
		local at = MailSender_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_send_mail = value.send_mail
		calls["send_mail"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = M.NewMail(side).read(given)
			return carried.serve_call(function(told) return own_send_mail(own_given, told) end, M.SentMail(side), own_way, hear)
		end }
		local entry = side.register_object(way, "mail.mail.MailSender", carried.join_fields({  }), calls)
		MailSender_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailSender)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and MailSender_of.get(entry) or values.reject("MailSender")
		end
		local own = {
			send_mail = function(given, told) return carried.call_remote_method(side, at, "send_mail", "changes", M.NewMail(side).write(given, ""), M.SentMail(side), told) end,
		} --: is(own, mail.MailSender)
		MailSender_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
