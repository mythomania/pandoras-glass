-- The mails that a Mailpit has (https://mailpit.axllent.org), and sending some to it. It's a mail server for trying programs out: it takes all mail
-- and passes none on. This is its HTTP API (net.openapi, data/net/mailpit.json).
--
--   mailpit.mailbox({ tools, connection, poll_ms }) -> a mail.Mailbox. poll_ms: how often to look for new mails while somebody follows
--   mailpit.account({ tools, connection, poll_ms }) -> a mail.MailAccount: it has this one mailbox, and can't have more
--   mailpit.sender({ tools, connection, from }) -> a mail.MailSender. from: a mail.Person: who all of it is from
local hash = require("web.hash")
local mailpit = require("services.mailpit")
local finding = require("mail.client_side_search")
local mails = require("mail.mail")
local message = require("mail.message")
local outcomes = require("services.results_from_responses")
local results = require("results")
local services = require("net.service")
local rfc3339 = require("services.rfc3339")

local M = {}

--: MailboxOptions = { tools = results.EventLoop, connection = services.Connection, poll_ms = Number }
--: SenderTools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }) }
--: extends(SenderTools, results.EventLoop)
--: SenderOptions = { tools = SenderTools, connection = services.Connection, from = mails.Person }
--: local Mail = mails.Mail
--: local Nothing = results.NoValue
--: Summaries = List(mailpit.MessageSummary)

-- What it finds is more than what was asked for, so that has to be looked at again: `fits`.

-- How many mails are told at a time.
local PART = 50

local function person(address)
	--: is(address, mailpit.Address)
	--: returns(mails.Person)
	return { name = address.Name or "", address = address.Address or "" }
end
local function persons(list)
	--: is(list, Optional(List(mailpit.Address)))
	--: returns(List(mails.Person))
	local all = {}
	--: is(all, List(mails.Person))
	for i, one in ipairs(list or {}) do all[i] = person(one) end
	return all
end

function M.mailbox(options)
	--: is(options, MailboxOptions)
	--: returns(mails.Mailbox)
	local tools, connection = options.tools, options.connection

	-- What is changed is always one mail: without any id, Mailpit takes it to mean all.
	local function only(id)
		--: is(id, String)
		if id == "" then error("a mail without an id") end
		return { id }
	end
	-- Mailpit does as if it had changed one that isn't there, too.
	local function if_there(id, steps, told, next_)
		--: is(id, String)
		--: is(steps, results.OperationSequence)
		--: is(told, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		steps.set_current_operation(mailpit.GetHeadersParams(connection, { ID = id }, function(answer, outcome)
			if answer then next_() else told(outcomes.error_result_from_outcome(outcome, false)) end
		end))
	end

	local mail
	local function set_labels(id, about, is_read, labels, told)
		--: is(id, String)
		--: is(about, mailpit.MessageSummary)
		--: is(is_read, Boolean)
		--: is(labels, List(String))
		--: is(told, results.ResultCallback(Mail))
		--: returns(results.Operation)
		-- It would leave out those that it can't have, or change them, and say nothing.
		for _, one in ipairs(labels) do
			if #one > 100 or one:find("[^%w%-_.@ ]") or one:find("^ ") or one:find(" $") or one:find("  ") or one == "" then
				return results.deliver_later(tools, told, results.failed(("Mailpit doesn't support %q as a label"):format(one)))
			end
		end
		local steps = results.create_operation_sequence()
		if_there(id, steps, told, function()
			steps.set_current_operation(mailpit.SetTagsParams(connection, { body = { IDs = only(id), Tags = labels } }, outcomes.create_response_callback(true, told, function()
				local function unclear(trouble)
					--: is(trouble, results.ErrorResult)
					--: returns()
					told({ discriminator = "unclear", error_message = "the labels were set, but can't be read back: " .. results.error_message_from_result(trouble) })
				end
				-- One that it knew before stays in the case that it had.
				steps.set_current_operation(mailpit.GetAllTags(connection, {}, outcomes.create_response_callback(false, unclear, function(known)
					--: is(known, List(String))
					local wanted, now = {}, {}
					--: is(wanted, Set(String)); is(now, List(String))
					for _, one in ipairs(labels) do wanted[one:lower()] = true end
					for _, one in ipairs(known) do if wanted[one:lower()] then now[#now + 1] = one end end
					told(results.success(mail(id, about, is_read, now)))
				end)))
			end)))
		end)
		return steps.operation
	end
	local function changed(id, about, is_read, labels)
		--: is(id, String)
		--: is(about, mailpit.MessageSummary)
		--: is(is_read, Boolean)
		--: is(labels, List(String))
		--: returns(Function({ results.ResultCallback(Mail) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(Mail))
			local steps = results.create_operation_sequence()
			if_there(id, steps, told, function()
				steps.set_current_operation(mailpit.SetReadStatusParams(connection, { tz = nil, body = { IDs = only(id), Read = is_read, Search = nil } }, function(_, outcome)
					if outcome.discriminator == "answer" then told(results.success(mail(id, about, is_read, labels))) else told(outcomes.error_result_from_outcome(outcome, true)) end
				end))
			end)
			return steps.operation
		end
	end

	mail = function(id, about, is_read, labels)
		--: is(id, String)
		--: is(about, mailpit.MessageSummary)
		--: is(is_read, Boolean)
		--: is(labels, List(String))
		--: returns(Mail)
		local message_id = about.MessageID or ""
		local made = { key = id, sender = about.From and person(about.From), recipients = persons(about.To), copy_recipients = persons(about.Cc), hidden_recipients = persons(about.Bcc), subject = about.Subject or "",
			reference = message_id ~= "" and { message_id = "<" .. message_id .. ">", earlier_message_ids = {} } or nil, arrived_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(about.Created or "") or 0, is_read = is_read,
			labels = labels, set_labels = function(wanted, told) return set_labels(id, about, is_read, wanted, told) end,
			read = function(told)
				-- Its other ways to read one mark it as read.
				return mailpit.DownloadRawParams(connection, { ID = id }, outcomes.create_response_callback(false, told, function(bytes)
					--: is(bytes, String)
					told(results.success(message.read(tools, bytes)))
				end))
			end,
			mark_as_read = changed(id, about, true, labels), mark_as_unread = changed(id, about, false, labels),
			remove_for_good = function(told)
				return mailpit.DeleteMessagesParams(connection, { body = { IDs = only(id) } }, function(_, outcome)
					if outcome.discriminator == "answer" then told(results.success_without_value) else told(outcomes.error_result_from_outcome(outcome, true)) end
				end)
			end } --: is(made, Mail)
		return made
	end
	local function told_mail(about)
		--: is(about, mailpit.MessageSummary)
		--: returns(Mail)
		return mail(about.ID or "", about, about.Read == true, about.Tags or {})
	end

	local function came_at(about)
		--: is(about, mailpit.MessageSummary)
		--: returns(Number)
		return rfc3339.unix_seconds_from_timestamp(about.Created or "") or 0
	end

	-- `count` mails from the newest on, but for the first `from`.
	local function ask(steps, query, from, count, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(query, Optional(String))
		--: is(from, Number)
		--: is(count, Number)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Summaries }, {}))
		--: returns()
		local hear = outcomes.create_response_callback(false, fail, function(answer)
			--: is(answer, mailpit.MessagesSummary)
			next_(answer.messages or {})
		end)
		if query then steps.set_current_operation(mailpit.SearchParams(connection, { query = query, start = ("%d"):format(from), limit = ("%d"):format(count), tz = nil }, hear))
		else steps.set_current_operation(mailpit.GetMessagesParams(connection, { start = from, limit = count }, hear)) end
	end

	-- Mails that came or went since the last part have moved the others, so it begins with one that was told before.
	-- before: the ids of all that were told, or left out, and newest: when the newest of them came; nil at first.
	local function list(query, from, before, newest, told)
		--: is(query, Optional(String))
		--: is(from, Number)
		--: is(before, Set(String))
		--: is(newest, Optional(Number))
		--: is(told, results.ResultCallback(results.ListPage(Mail)))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		local function look(at)
			--: is(at, Number)
			--: returns()
			ask(steps, query, at, PART, told, function(found)
				local first = found[1]
				if at > 0 and not (first and before[first.ID or ""]) then return look(math.max(0, at - PART)) end
				local all, ids, last = {}, {}, newest or first and came_at(first) or 0
				--: is(all, List(Mail)); is(ids, Set(String))
				for id in pairs(before) do ids[id] = true end
				for _, one in ipairs(found) do
					if not before[one.ID or ""] and came_at(one) <= last then
						all[#all + 1] = told_mail(one)
						ids[one.ID or ""] = true
					end
				end
				if #found < PART then return told(results.success_with_list_page(all, nil)) end
				if #all == 0 then
					before, newest = ids, last
					return look(at + PART - 1)
				end
				told(results.success_with_list_page(all, function(more) return list(query, at + PART - 1, ids, last, more) end))
			end)
		end
		look(from)
		return steps.operation
	end

	-- All with this one are few: it's copies of one mail.
	local function look_for(steps, message_id, is_it, told)
		--: is(steps, results.OperationSequence); is(message_id, String); is(is_it, Function({ mailpit.MessageSummary }, { Boolean })); is(told, results.ResultCallback(Optional(Mail)))
		--: returns()
		local own = message_id:match("^%s*<([^<>%s\"]+)>%s*$")
		if not own then return told(results.success(nil)) end
		ask(steps, '"message-id:' .. own .. '"', 0, PART, told, function(found)
			for _, one in ipairs(found) do if is_it(one) then return told(results.success(told_mail(one))) end end
			told(results.success(nil))
		end)
	end
	return { name = "Mailpit", is_for = "inbox", list_mails = function(told) return list(nil, 0, {}, nil, told) end, find_one = function(key, told)
		local steps = results.create_operation_sequence()
		-- What it tells of a mail by its id alone marks it as read, so it's looked for by a header.
		steps.set_current_operation(mailpit.GetHeadersParams(connection, { ID = key }, function(answer, outcome)
			if not answer then return told(outcome.discriminator == "refused" and outcome.code == "404" and results.success(nil) or outcomes.error_result_from_outcome(outcome, false)) end
			for name, all in pairs(answer) do
				local message_id = name:lower() == "message-id" and all[1]
				if message_id then return look_for(steps, message_id, function(one) return one.ID == key end, told) end
			end
			told(results.failed("Mailpit can't find a mail without a Message-ID"))
		end))
		return steps.operation
	end, find_one_by_message_id = function(message_id, told)
		local steps = results.create_operation_sequence()
		tools.schedule(function() look_for(steps, message_id, function(one) return "<" .. (one.MessageID or "") .. ">" == message_id end, told) end, tools.now_ms())
		return steps.operation
	end, find_items = function(conditions, told) return finding.search_mails(false, function(narrowed, hear)
		--: is(narrowed, finding.Narrowed)
		--: is(hear, results.ResultCallback(results.ListPage(Mail)))
		local query = {} --: is(query, List(String))
		local function add(prefix, value)
			--: is(prefix, String)
			--: is(value, Optional(String))
			--: returns()
			if value then query[#query + 1] = '"' .. prefix .. value .. '"' end
		end
		-- It takes the U+FEFF away only once it has looked for "to:" or "-" at the beginning.
		for _, one in ipairs(narrowed.texts) do
			-- "addressed:": To, Cc, Bcc and Reply-To. It has nothing for the text alone.
			add(one.where == "sender" and "from:" or one.where == "recipient" and "addressed:" or one.where == "title" and "subject:" or "\239\187\191", one.text)
		end
		add("tag:", narrowed.label)
		if narrowed.is_read ~= nil then query[#query + 1] = narrowed.is_read and "is:read" or "is:unread" end
		local function add_time(prefix, seconds)
			--: is(prefix, String)
			--: is(seconds, Optional(Number))
			--: returns()
			-- It takes ten digits to be seconds since 1970, and what it can't read it leaves out.
			if seconds and seconds >= 1e9 and seconds < 1e10 - 1 then query[#query + 1] = ("%s%d"):format(prefix, seconds) end
		end
		local before = narrowed.arrived_before_unix_seconds
		add_time("after:", narrowed.arrived_since_unix_seconds)
		add_time("before:", before and before + 1)
		return list(#query > 0 and table.concat(query, " ") or nil, 0, {}, nil, hear)
	end, conditions, told) end, follow_new_mails = function(given)
		--: is(given, results.EventListener(Mail))
		local steps, is_over, follower = results.create_operation_sequence(), false, results.create_order_enforcing_listener(given)
		-- The newest mails that were told, and when the newest of them came; nil: not looked yet.
		local known, newest = {}, nil
		--: is(known, Set(String)); is(newest, Optional(Number))
		local look
		local function again()
			tools.schedule(function() if not is_over then look() end end, tools.now_ms() + options.poll_ms)
		end
		local function fail(result)
			--: is(result, results.ErrorResult)
			--: returns()
			if is_over then return end
			follower.on_interrupted(results.error_message_from_result(result))
			again()
		end
		look = function()
			local fresh = {}
			--: is(fresh, Summaries)
			local function go(from)
				--: is(from, Number)
				--: returns()
				ask(steps, nil, from, PART, fail, function(found)
					if is_over then return end
					local since = newest
					local is_end = #found < PART or not since
					for _, one in ipairs(found) do
						if since and came_at(one) < since then is_end = true
						elseif not known[one.ID or ""] then
							fresh[#fresh + 1] = one
							known[one.ID or ""] = true
						end
					end
					if not is_end then return go(from + PART) end
					local first = fresh[1]
					newest = first and came_at(first) or newest or 0
					follower.on_started({ can_have_missed_events = false })
					if since then
						for i = #fresh, 1, -1 do
							local one = fresh[i]
							if one and not is_over then follower.on_event(told_mail(one)) end
						end
					end
					again()
				end)
			end
			go(0)
		end
		look()
		return { cancel = function()
			is_over = true
			steps.operation.cancel()
		end }
	end }
end
function M.account(options)
	--: is(options, MailboxOptions)
	--: returns(mails.MailAccount)
	local mailbox = M.mailbox(options)
	return { list_mailboxes = function(told) return results.deliver_later(options.tools, told, results.success({ mailbox })) end }
end

function M.sender(options)
	--: is(options, SenderOptions)
	--: returns(mails.MailSender)
	local from = options.from

	return { send_mail = function(mail, told)
		--: is(mail, mails.NewMail)
		--: is(told, results.ResultCallback(mails.SentMail))
		local to, cc, hidden, attachments, headers = {}, {}, {}, {}, {}
		--: is(to, List(mailpit.SendMessageParams_body_To_item)); is(cc, List(mailpit.SendMessageParams_body_Cc_item)); is(hidden, List(String)); is(attachments, List(mailpit.SendMessageParams_body_Attachments_item)); is(headers, Map(String, String))
		if #mail.recipients + #mail.copy_recipients + #mail.hidden_recipients == 0 then return results.deliver_later(options.tools, told, results.failed("it has no recipients")) end
		for i, one in ipairs(mail.recipients) do to[i] = { Email = one.address, Name = one.name } end
		for i, one in ipairs(mail.copy_recipients) do cc[i] = { Email = one.address, Name = one.name } end
		for i, one in ipairs(mail.hidden_recipients) do hidden[i] = one.address end
		for i, one in ipairs(mail.attachments) do attachments[i] = { Filename = one.name, ContentType = one.content_type, Content = hash.base64_from_bytes(one.content), ContentID = nil } end
		local answered = mail.replies_to
		if answered then headers["In-Reply-To"], headers.References = answered.message_id, table.concat(message.reference(mail, "").earlier_message_ids, " ") end
		return mailpit.SendMessageParams(options.connection, { body = { From = { Email = from.address, Name = from.name }, To = to, Cc = cc, Bcc = hidden,
			Subject = message.one_line(mail.subject), Text = mail.text, Attachments = attachments, Headers = headers, HTML = mail.html, ReplyTo = nil, Tags = nil } }, outcomes.create_response_callback(true, told, function()
			-- It takes all or none, and doesn't tell which Message-ID it has given the mail.
			local sent = { not_sent_to = {}, reference = nil, sent_at_unix_seconds = options.tools.now_unix_seconds() } --: is(sent, mails.SentMail)
			told(results.success(sent))
		end))
	end }
end

return M
