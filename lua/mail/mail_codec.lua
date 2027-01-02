-- From lua/mail/mail.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local mail = require("mail.mail")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "dd09418c"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Attachment_by_registered_object = weak_maps.create() --: is(Attachment_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, mail.Attachment))
local Attachment_addresses = weak_maps.create() --: is(Attachment_addresses, weak_maps.WeakTable(mail.Attachment, String))
local Mail_by_registered_object = weak_maps.create() --: is(Mail_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, mail.Mail))
local Mail_addresses = weak_maps.create() --: is(Mail_addresses, weak_maps.WeakTable(mail.Mail, String))
local Draft_by_registered_object = weak_maps.create() --: is(Draft_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, mail.Draft))
local Draft_addresses = weak_maps.create() --: is(Draft_addresses, weak_maps.WeakTable(mail.Draft, String))
local Mailbox_by_registered_object = weak_maps.create() --: is(Mailbox_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, mail.Mailbox))
local Mailbox_addresses = weak_maps.create() --: is(Mailbox_addresses, weak_maps.WeakTable(mail.Mailbox, String))
local MailAccount_by_registered_object = weak_maps.create() --: is(MailAccount_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, mail.MailAccount))
local MailAccount_addresses = weak_maps.create() --: is(MailAccount_addresses, weak_maps.WeakTable(mail.MailAccount, String))
local MailSender_by_registered_object = weak_maps.create() --: is(MailSender_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, mail.MailSender))
local MailSender_addresses = weak_maps.create() --: is(MailSender_addresses, weak_maps.WeakTable(mail.MailSender, String))

function M.Person(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.Person))
	local function write(value, path)
		--: is(value, mail.Person)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "address", json_field_value = codec.text.write(value.address, path .. "/address") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Person)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), address = codec.text.read(fields.address) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Attachment(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.Attachment))
	local function write(value, path)
		--: is(value, mail.Attachment)
		--: is(path, String)
		--: returns(json.Json)
		local address = Attachment_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_function, codec.content, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "mail.mail.Attachment", codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "content_type", json_field_value = codec.text.write(value.content_type, path .. "/content_type") }, { json_field_name = "size_bytes", json_field_value = codec.number.write(value.size_bytes, path .. "/size_bytes") } }), remote_methods)
		Attachment_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Attachment)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Attachment_by_registered_object.get(registered_object) or json_validation.reject("Attachment")
		end
		local remote_object = {
			key = codec.text.read(fields.key),
			name = codec.text.read(fields.name),
			content_type = codec.text.read(fields.content_type),
			size_bytes = codec.number.read(fields.size_bytes),
			read = function(callback) return codec.call_remote_method(endpoint, address, "read", "reads", nil, codec.content, callback) end,
		} --: is(remote_object, mail.Attachment)
		Attachment_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, mail.Attachment)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewAttachment(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.NewAttachment))
	local function write(value, path)
		--: is(value, mail.NewAttachment)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "content_type", json_field_value = codec.text.write(value.content_type, path .. "/content_type") }, { json_field_name = "content", json_field_value = codec.content.write(value.content, path .. "/content") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.NewAttachment)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), content_type = codec.text.read(fields.content_type), content = codec.content.read(fields.content) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MailContent(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.MailContent))
	local function write(value, path)
		--: is(value, mail.MailContent)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "text", json_field_value = codec.optional(codec.content).write(value.text, path .. "/text") }, { json_field_name = "html", json_field_value = codec.optional(codec.content).write(value.html, path .. "/html") }, { json_field_name = "attachments", json_field_value = codec.list(M.Attachment(endpoint), endpoint).write(value.attachments, path .. "/attachments") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailContent)
		local fields = json_validation.expect_fields(value)
		return { text = codec.optional(codec.content).read(fields.text), html = codec.optional(codec.content).read(fields.html), attachments = codec.list(M.Attachment(endpoint), endpoint).read(fields.attachments) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Reference(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.Reference))
	local function write(value, path)
		--: is(value, mail.Reference)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "message_id", json_field_value = codec.text.write(value.message_id, path .. "/message_id") }, { json_field_name = "earlier_message_ids", json_field_value = codec.list(codec.text, endpoint).write(value.earlier_message_ids, path .. "/earlier_message_ids") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Reference)
		local fields = json_validation.expect_fields(value)
		return { message_id = codec.text.read(fields.message_id), earlier_message_ids = codec.list(codec.text, endpoint).read(fields.earlier_message_ids) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Mail(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.Mail))
	local function write(value, path)
		--: is(value, mail.Mail)
		--: is(path, String)
		--: returns(json.Json)
		local address = Mail_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_function, M.MailContent(endpoint), result_path, callback)
		end }
		local mark_as_read_function = value.mark_as_read
		remote_methods["mark_as_read"] = { side_effects = "can repeat", call = function(_, result_path, callback)
			return codec.serve_call(mark_as_read_function, M.Mail(endpoint), result_path, callback)
		end }
		local mark_as_unread_function = value.mark_as_unread
		remote_methods["mark_as_unread"] = { side_effects = "can repeat", call = function(_, result_path, callback)
			return codec.serve_call(mark_as_unread_function, M.Mail(endpoint), result_path, callback)
		end }
		local mark_as_flagged_function = value.mark_as_flagged
		if mark_as_flagged_function then
			remote_methods["mark_as_flagged"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(mark_as_flagged_function, M.Mail(endpoint), result_path, callback)
			end }
		end
		local mark_as_unflagged_function = value.mark_as_unflagged
		if mark_as_unflagged_function then
			remote_methods["mark_as_unflagged"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(mark_as_unflagged_function, M.Mail(endpoint), result_path, callback)
			end }
		end
		local set_labels_function = value.set_labels
		if set_labels_function then
			remote_methods["set_labels"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
				local argument = codec.list(codec.text, endpoint).read(json_value)
				return codec.serve_call(function(on_result) return set_labels_function(argument, on_result) end, M.Mail(endpoint), result_path, callback)
			end }
		end
		local move_to_function = value.move_to
		if move_to_function then
			remote_methods["move_to"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.Mailbox(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return move_to_function(argument, on_result) end, codec.no_value, result_path, callback)
			end }
		end
		local move_to_trash_function = value.move_to_trash
		if move_to_trash_function then
			remote_methods["move_to_trash"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(move_to_trash_function, codec.no_value, result_path, callback)
			end }
		end
		local remove_for_good_function = value.remove_for_good
		if remove_for_good_function then
			remote_methods["remove_for_good"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(remove_for_good_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "mail.mail.Mail", codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "sender", json_field_value = codec.optional(M.Person(endpoint)).write(value.sender, path .. "/sender") }, { json_field_name = "recipients", json_field_value = codec.list(M.Person(endpoint), endpoint).write(value.recipients, path .. "/recipients") }, { json_field_name = "copy_recipients", json_field_value = codec.list(M.Person(endpoint), endpoint).write(value.copy_recipients, path .. "/copy_recipients") }, { json_field_name = "hidden_recipients", json_field_value = codec.list(M.Person(endpoint), endpoint).write(value.hidden_recipients, path .. "/hidden_recipients") }, { json_field_name = "subject", json_field_value = codec.content.write(value.subject, path .. "/subject") }, { json_field_name = "reference", json_field_value = codec.optional(M.Reference(endpoint)).write(value.reference, path .. "/reference") }, { json_field_name = "arrived_at_unix_seconds", json_field_value = codec.number.write(value.arrived_at_unix_seconds, path .. "/arrived_at_unix_seconds") }, { json_field_name = "is_read", json_field_value = codec.boolean.write(value.is_read, path .. "/is_read") }, { json_field_name = "is_flagged", json_field_value = codec.optional(codec.boolean).write(value.is_flagged, path .. "/is_flagged") }, { json_field_name = "labels", json_field_value = codec.list(codec.text, endpoint).write(value.labels, path .. "/labels") }, { json_field_name = "draft", json_field_value = codec.optional(M.Draft(endpoint)).write(value.draft, path .. "/draft") } }), remote_methods)
		Mail_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Mail)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Mail_by_registered_object.get(registered_object) or json_validation.reject("Mail")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			key = codec.text.read(fields.key),
			sender = codec.optional(M.Person(endpoint)).read(fields.sender),
			recipients = codec.list(M.Person(endpoint), endpoint).read(fields.recipients),
			copy_recipients = codec.list(M.Person(endpoint), endpoint).read(fields.copy_recipients),
			hidden_recipients = codec.list(M.Person(endpoint), endpoint).read(fields.hidden_recipients),
			subject = codec.content.read(fields.subject),
			reference = codec.optional(M.Reference(endpoint)).read(fields.reference),
			arrived_at_unix_seconds = codec.number.read(fields.arrived_at_unix_seconds),
			is_read = codec.boolean.read(fields.is_read),
			is_flagged = codec.optional(codec.boolean).read(fields.is_flagged),
			labels = codec.list(codec.text, endpoint).read(fields.labels),
			read = function(callback) return codec.call_remote_method(endpoint, address, "read", "reads", nil, M.MailContent(endpoint), callback) end,
			mark_as_read = function(callback) return codec.call_remote_method(endpoint, address, "mark_as_read", "can repeat", nil, M.Mail(endpoint), callback) end,
			mark_as_unread = function(callback) return codec.call_remote_method(endpoint, address, "mark_as_unread", "can repeat", nil, M.Mail(endpoint), callback) end,
			mark_as_flagged = method_names["mark_as_flagged"] and function(callback) return codec.call_remote_method(endpoint, address, "mark_as_flagged", "can repeat", nil, M.Mail(endpoint), callback) end or nil,
			mark_as_unflagged = method_names["mark_as_unflagged"] and function(callback) return codec.call_remote_method(endpoint, address, "mark_as_unflagged", "can repeat", nil, M.Mail(endpoint), callback) end or nil,
			set_labels = method_names["set_labels"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "set_labels", "can repeat", codec.list(codec.text, endpoint).write(argument, ""), M.Mail(endpoint), callback) end or nil,
			move_to = method_names["move_to"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "move_to", "changes", M.Mailbox(endpoint).write(argument, ""), codec.no_value, callback) end or nil,
			move_to_trash = method_names["move_to_trash"] and function(callback) return codec.call_remote_method(endpoint, address, "move_to_trash", "can repeat", nil, codec.no_value, callback) end or nil,
			remove_for_good = method_names["remove_for_good"] and function(callback) return codec.call_remote_method(endpoint, address, "remove_for_good", "can repeat", nil, codec.no_value, callback) end or nil,
			draft = codec.optional(M.Draft(endpoint)).read(fields.draft),
		} --: is(remote_object, mail.Mail)
		Mail_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, mail.Mail)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Draft(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.Draft))
	local function write(value, path)
		--: is(value, mail.Draft)
		--: is(path, String)
		--: returns(json.Json)
		local address = Draft_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_function, codec.with_data_losses(M.NewMail(endpoint), endpoint), result_path, callback)
		end }
		local replace_function = value.replace
		if replace_function then
			remote_methods["replace"] = { side_effects = "changes", can_destroy_data = true, call = function(json_value, result_path, callback)
				local argument = M.NewMail(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return replace_function(argument, on_result) end, codec.with_data_losses(M.Mail(endpoint), endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "mail.mail.Draft", codec.create_json_object_without_null_fields({  }), remote_methods)
		Draft_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Draft)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Draft_by_registered_object.get(registered_object) or json_validation.reject("Draft")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			read = function(callback) return codec.call_remote_method(endpoint, address, "read", "reads", nil, codec.with_data_losses(M.NewMail(endpoint), endpoint), callback) end,
			replace = method_names["replace"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "replace", "changes", M.NewMail(endpoint).write(argument, ""), codec.with_data_losses(M.Mail(endpoint), endpoint), callback) end or nil,
		} --: is(remote_object, mail.Draft)
		Draft_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewMail(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.NewMail))
	local function write(value, path)
		--: is(value, mail.NewMail)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "recipients", json_field_value = codec.list(M.Person(endpoint), endpoint).write(value.recipients, path .. "/recipients") }, { json_field_name = "copy_recipients", json_field_value = codec.list(M.Person(endpoint), endpoint).write(value.copy_recipients, path .. "/copy_recipients") }, { json_field_name = "hidden_recipients", json_field_value = codec.list(M.Person(endpoint), endpoint).write(value.hidden_recipients, path .. "/hidden_recipients") }, { json_field_name = "subject", json_field_value = codec.content.write(value.subject, path .. "/subject") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") }, { json_field_name = "html", json_field_value = codec.optional(codec.content).write(value.html, path .. "/html") }, { json_field_name = "attachments", json_field_value = codec.list(M.NewAttachment(endpoint), endpoint).write(value.attachments, path .. "/attachments") }, { json_field_name = "replies_to", json_field_value = codec.optional(M.Reference(endpoint)).write(value.replies_to, path .. "/replies_to") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.NewMail)
		local fields = json_validation.expect_fields(value)
		return { recipients = codec.list(M.Person(endpoint), endpoint).read(fields.recipients), copy_recipients = codec.list(M.Person(endpoint), endpoint).read(fields.copy_recipients), hidden_recipients = codec.list(M.Person(endpoint), endpoint).read(fields.hidden_recipients), subject = codec.content.read(fields.subject), text = codec.content.read(fields.text), html = codec.optional(codec.content).read(fields.html), attachments = codec.list(M.NewAttachment(endpoint), endpoint).read(fields.attachments), replies_to = codec.optional(M.Reference(endpoint)).read(fields.replies_to) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MailboxUse(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.MailboxUse))
	local function write(value)
		--: is(value, mail.MailboxUse)
		--: returns(json.Json)
		return value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailboxUse)
		local text = json_validation.expect_text(value)
		if text == "ordinary" then return "ordinary" end
		if text == "inbox" then return "inbox" end
		if text == "drafts" then return "drafts" end
		if text == "sent" then return "sent" end
		if text == "trash" then return "trash" end
		if text == "junk" then return "junk" end
		if text == "archive" then return "archive" end
		return json_validation.reject("MailboxUse")
	end
	local function key_from_value(_)
		--: is(_, mail.MailboxUse)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Mailbox(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.Mailbox))
	local function write(value, path)
		--: is(value, mail.Mailbox)
		--: is(path, String)
		--: returns(json.Json)
		local address = Mailbox_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_mails_function = value.list_mails
		remote_methods["list_mails"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, result_path, callback)
			return codec.serve_call(list_mails_function, codec.list_page(M.Mail(endpoint), endpoint), result_path, callback)
		end }
		local find_one_function = value.find_one
		remote_methods["find_one"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return find_one_function(argument, on_result) end, codec.optional(M.Mail(endpoint)), result_path, callback)
		end }
		local find_one_by_message_id_function = value.find_one_by_message_id
		remote_methods["find_one_by_message_id"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return find_one_by_message_id_function(argument, on_result) end, codec.optional(M.Mail(endpoint)), result_path, callback)
		end }
		local follow_new_mails_function = value.follow_new_mails
		remote_methods["follow_new_mails"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(follow_new_mails_function, M.Mail(endpoint), result_path, callback) end }
		local find_items_function = value.find_items
		remote_methods["find_items"] = { side_effects = "reads", item_method_name = "find_one", call = function(json_value, result_path, callback)
			local argument = codec.list(property_codec.Condition(endpoint), endpoint).read(json_value)
			return codec.serve_call(function(on_result) return find_items_function(argument, on_result) end, codec.list_page(M.Mail(endpoint), endpoint), result_path, callback)
		end }
		local add_draft_function = value.add_draft
		if add_draft_function then
			remote_methods["add_draft"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewMail(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_draft_function(argument, on_result) end, M.Mail(endpoint), result_path, callback)
			end }
		end
		local add_sent_mail_function = value.add_sent_mail
		if add_sent_mail_function then
			remote_methods["add_sent_mail"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.SentCopy(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_sent_mail_function(argument, on_result) end, M.Mail(endpoint), result_path, callback)
			end }
		end
		local rename_function = value.rename
		if rename_function then
			remote_methods["rename"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return rename_function(argument, on_result) end, M.Mailbox(endpoint), result_path, callback)
			end }
		end
		local remove_with_all_mails_function = value.remove_with_all_mails
		if remove_with_all_mails_function then
			remote_methods["remove_with_all_mails"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(remove_with_all_mails_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "mail.mail.Mailbox", codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "is_for", json_field_value = M.MailboxUse(endpoint).write(value.is_for, path .. "/is_for") } }), remote_methods)
		Mailbox_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.Mailbox)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Mailbox_by_registered_object.get(registered_object) or json_validation.reject("Mailbox")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			name = codec.text.read(fields.name),
			is_for = M.MailboxUse(endpoint).read(fields.is_for),
			list_mails = function(callback) return codec.call_remote_method(endpoint, address, "list_mails", "reads", nil, codec.list_page(M.Mail(endpoint), endpoint), callback) end,
			find_one = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_one", "reads", codec.text.write(argument, ""), codec.optional(M.Mail(endpoint)), callback) end,
			find_one_by_message_id = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_one_by_message_id", "reads", codec.text.write(argument, ""), codec.optional(M.Mail(endpoint)), callback) end,
			follow_new_mails = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "follow_new_mails", M.Mail(endpoint), listener) end,
			find_items = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_items", "reads", codec.list(property_codec.Condition(endpoint), endpoint).write(argument, ""), codec.list_page(M.Mail(endpoint), endpoint), callback) end,
			add_draft = method_names["add_draft"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_draft", "changes", M.NewMail(endpoint).write(argument, ""), M.Mail(endpoint), callback) end or nil,
			add_sent_mail = method_names["add_sent_mail"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_sent_mail", "changes", M.SentCopy(endpoint).write(argument, ""), M.Mail(endpoint), callback) end or nil,
			rename = method_names["rename"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "rename", "changes", codec.text.write(argument, ""), M.Mailbox(endpoint), callback) end or nil,
			remove_with_all_mails = method_names["remove_with_all_mails"] and function(callback) return codec.call_remote_method(endpoint, address, "remove_with_all_mails", "can repeat", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, mail.Mailbox)
		Mailbox_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, mail.Mailbox)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MailAccount(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.MailAccount))
	local function write(value, path)
		--: is(value, mail.MailAccount)
		--: is(path, String)
		--: returns(json.Json)
		local address = MailAccount_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_mailboxes_function = value.list_mailboxes
		remote_methods["list_mailboxes"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(list_mailboxes_function, codec.list(M.Mailbox(endpoint), endpoint), result_path, callback)
		end }
		local add_mailbox_function = value.add_mailbox
		if add_mailbox_function then
			remote_methods["add_mailbox"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return add_mailbox_function(argument, on_result) end, M.Mailbox(endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "mail.mail.MailAccount", codec.create_json_object_without_null_fields({  }), remote_methods)
		MailAccount_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailAccount)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and MailAccount_by_registered_object.get(registered_object) or json_validation.reject("MailAccount")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			list_mailboxes = function(callback) return codec.call_remote_method(endpoint, address, "list_mailboxes", "reads", nil, codec.list(M.Mailbox(endpoint), endpoint), callback) end,
			add_mailbox = method_names["add_mailbox"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_mailbox", "changes", codec.text.write(argument, ""), M.Mailbox(endpoint), callback) end or nil,
		} --: is(remote_object, mail.MailAccount)
		MailAccount_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.FailedRecipient(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.FailedRecipient))
	local function write(value, path)
		--: is(value, mail.FailedRecipient)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "person", json_field_value = M.Person(endpoint).write(value.person, path .. "/person") }, { json_field_name = "error_message", json_field_value = codec.text.write(value.error_message, path .. "/error_message") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.FailedRecipient)
		local fields = json_validation.expect_fields(value)
		return { person = M.Person(endpoint).read(fields.person), error_message = codec.text.read(fields.error_message) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SentMail(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.SentMail))
	local function write(value, path)
		--: is(value, mail.SentMail)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "not_sent_to", json_field_value = codec.list(M.FailedRecipient(endpoint), endpoint).write(value.not_sent_to, path .. "/not_sent_to") }, { json_field_name = "reference", json_field_value = codec.optional(M.Reference(endpoint)).write(value.reference, path .. "/reference") }, { json_field_name = "sent_at_unix_seconds", json_field_value = codec.number.write(value.sent_at_unix_seconds, path .. "/sent_at_unix_seconds") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.SentMail)
		local fields = json_validation.expect_fields(value)
		return { not_sent_to = codec.list(M.FailedRecipient(endpoint), endpoint).read(fields.not_sent_to), reference = codec.optional(M.Reference(endpoint)).read(fields.reference), sent_at_unix_seconds = codec.number.read(fields.sent_at_unix_seconds) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SentCopy(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.SentCopy))
	local function write(value, path)
		--: is(value, mail.SentCopy)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "mail", json_field_value = M.NewMail(endpoint).write(value.mail, path .. "/mail") }, { json_field_name = "sent", json_field_value = M.SentMail(endpoint).write(value.sent, path .. "/sent") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.SentCopy)
		local fields = json_validation.expect_fields(value)
		return { mail = M.NewMail(endpoint).read(fields.mail), sent = M.SentMail(endpoint).read(fields.sent) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MailSender(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(mail.MailSender))
	local function write(value, path)
		--: is(value, mail.MailSender)
		--: is(path, String)
		--: returns(json.Json)
		local address = MailSender_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local send_mail_function = value.send_mail
		remote_methods["send_mail"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = M.NewMail(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return send_mail_function(argument, on_result) end, M.SentMail(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "mail.mail.MailSender", codec.create_json_object_without_null_fields({  }), remote_methods)
		MailSender_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(mail.MailSender)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and MailSender_by_registered_object.get(registered_object) or json_validation.reject("MailSender")
		end
		local remote_object = {
			send_mail = function(argument, callback) return codec.call_remote_method(endpoint, address, "send_mail", "changes", M.NewMail(endpoint).write(argument, ""), M.SentMail(endpoint), callback) end,
		} --: is(remote_object, mail.MailSender)
		MailSender_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
