-- Sends a draft. Who keeps the drafts and who sends are two rights, and this needs both.
--
--   sending_drafts({ draft, mail, sender, sent_mails }, told): mail: what draft.draft.read told, or what became of it. Sends it, keeps a copy in sent_mails, and then
--     removes the draft. "done" as soon as it's sent, even if the rest didn't work: that is told as lost, and then the draft stays, as sending all of it again would
--     send it twice. Anything else: the draft is there as before. "failed", too, if it isn't there any more, as somebody else may have sent it. sent_mails: a
--     mail.Mailbox with add_sent_mail; nil for no copy, or if the server keeps one itself
local mails = require("mail.mail")
local results = require("results")

--: DraftToSend = { draft = mails.Mail, mail = mails.NewMail, sender = mails.MailSender, sent_mails = Optional(mails.Mailbox) }

local function send_draft(given, told)
	--: is(given, DraftToSend)
	--: is(told, results.ResultCallback(results.WithDataLosses(mails.SentMail)))
	--: returns(results.Operation)
	local steps, own, remove, copies = results.create_operation_sequence(), given.draft.draft, given.draft.remove_for_good, given.sent_mails
	local function send()
		steps.set_current_operation(given.sender.send_mail(given.mail, function(result)
			if result.discriminator ~= "done" then return told(result) end
			local sent = result.value
			local function over(losses)
				--: is(losses, List(results.DataLoss))
				--: returns()
				told(results.success_with_data_losses(sent, losses))
			end
			local function clear()
				if not remove then return over({ { lost_item_description = "the removal of the draft", reason = "the server can't remove it" } }) end
				remove(function(removed)
					over(removed.discriminator ~= "done" and { { lost_item_description = "the removal of the draft", reason = results.error_message_from_result(removed) } } or {})
				end)
			end
			if not copies then return clear() end
			-- Nothing here is a step that can be stopped: it's sent, and the rest belongs to it.
			local add = copies.add_sent_mail
			local function fail(why)
				--: is(why, String)
				--: returns()
				over({ { lost_item_description = "the copy of the sent mail", reason = why }, { lost_item_description = "the removal of the draft", reason = "it's the only copy" } })
			end
			if not add then return fail(copies.name .. " can't store sent mails") end
			add({ mail = given.mail, sent = sent }, function(added)
				if added.discriminator == "done" then clear() else fail(results.error_message_from_result(added)) end
			end)
		end))
	end
	if not own then
		-- Whether it's still there, only a draft can say.
		steps.set_current_operation(given.draft.read(function(read) told(read.discriminator == "done" and results.failed("it isn't a draft") or read) end))
		return steps.operation
	end
	steps.set_current_operation(own.read(function(read)
		if read.discriminator ~= "done" then return told(read) end
		if steps.is_canceled() then return told({ discriminator = "stopped" }) end
		send()
	end))
	return steps.operation
end

return send_draft
