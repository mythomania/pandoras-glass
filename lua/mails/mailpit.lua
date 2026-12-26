-- The mails that a Mailpit has (https://mailpit.axllent.org), and sending some to it. It's a mail server for trying programs out: it takes all mail
-- and passes none on. This is its HTTP API (net.openapi, data/net/mailpit.json).
--
--   mailpit.mailbox({ tools, connection, poll_ms }) -> a mail.Mailbox. poll_ms: how often to look for new mails while somebody follows
--   mailpit.account({ tools, connection, poll_ms }) -> a mail.MailAccount: it has this one mailbox, and can't have more
--   mailpit.sender({ tools, connection, from }) -> a mail.MailSender. from: a mail.Person: who all of it is from
local hash = require("web.hash")
local mailpit = require("services.mailpit")
local finding = require("mails.finding")
local mails = require("mails.mail")
local message = require("mails.message")
local outcomes = require("services.outcomes")
local results = require("results")
local services = require("net.service")
local times = require("services.times")

local M = {}

--: MailboxOptions = { tools = results.Tools, connection = services.Connection, poll_ms = Number }
--: SenderTools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }) }
--: extends(SenderTools, results.Tools)
--: SenderOptions = { tools = SenderTools, connection = services.Connection, from = mails.Person }
--: local Mail = mails.Mail
--: local Nothing = results.Nothing
--: Summaries = List(mailpit.MessageSummary)

-- What it finds is more than what was asked for, so that has to be looked at again: `fits`.

-- How many mails are told at a time.
local PART = 50

local function person(address)
	--: is(address, mailpit.Address)
	return { name = address.Name or "", address = address.Address or "" }
end
--: is_function(person, { mailpit.Address }, { mails.Person })
local function persons(list)
	--: is(list, Optional(List(mailpit.Address)))
	local all = {}
	--: is(all, List(mails.Person))
	for i, one in ipairs(list or {}) do all[i] = person(one) end
	return all
end
--: is_function(persons, { Optional(List(mailpit.Address)) }, { List(mails.Person) })

function M.mailbox(options)
	--: is(options, MailboxOptions)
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
		--: is(steps, results.Steps)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		steps.now(mailpit.GetHeadersParams(connection, { ID = id }, function(answer, outcome)
			if answer then next_() else told(outcomes.trouble(outcome, false)) end
		end))
	end

	local mail
	local function set_labels(id, about, is_read, labels, told)
		--: is(id, String)
		--: is(about, mailpit.MessageSummary)
		--: is(is_read, Boolean)
		--: is(labels, List(String))
		--: is(told, results.Told(Mail))
		-- It would leave out those that it can't have, or change them, and say nothing.
		for _, one in ipairs(labels) do
			if #one > 100 or one:find("[^%w%-_.@ ]") or one:find("^ ") or one:find(" $") or one:find("  ") or one == "" then
				return results.later(tools, told, results.failed(("Mailpit can't have %q as a label"):format(one)))
			end
		end
		local steps = results.steps()
		if_there(id, steps, told, function()
			steps.now(mailpit.SetTagsParams(connection, { body = { IDs = only(id), Tags = labels } }, outcomes.expect(true, told, function()
				local function unclear(trouble) told({ is = "unclear", why = "it has the labels, but doesn't say how they are written now: " .. results.why(trouble) }) end
				--: is_function(unclear, { results.Trouble }, {})
				-- One that it knew before stays in the case that it had.
				steps.now(mailpit.GetAllTags(connection, {}, outcomes.expect(false, unclear, function(known)
					--: is(known, List(String))
					local wanted, now = {}, {}
					--: is(wanted, Set(String)); is(now, List(String))
					for _, one in ipairs(labels) do wanted[one:lower()] = true end
					for _, one in ipairs(known) do if wanted[one:lower()] then now[#now + 1] = one end end
					told(results.done(mail(id, about, is_read, now)))
				end)))
			end)))
		end)
		return steps.running
	end
	--: is_function(set_labels, { String, mailpit.MessageSummary, Boolean, List(String), results.Told(Mail) }, { results.Running })
	local function changed(id, about, is_read, labels)
		--: is(id, String)
		--: is(about, mailpit.MessageSummary)
		--: is(is_read, Boolean)
		--: is(labels, List(String))
		return function(told)
			--: is(told, results.Told(Mail))
			local steps = results.steps()
			if_there(id, steps, told, function()
				steps.now(mailpit.SetReadStatusParams(connection, { tz = nil, body = { IDs = only(id), Read = is_read, Search = nil } }, function(_, outcome)
					if outcome.is == "answer" then told(results.done(mail(id, about, is_read, labels))) else told(outcomes.trouble(outcome, true)) end
				end))
			end)
			return steps.running
		end
	end
	--: is_function(changed, { String, mailpit.MessageSummary, Boolean, List(String) }, { Function({ results.Told(Mail) }, { results.Running }) })

	mail = function(id, about, is_read, labels)
		--: is(id, String)
		--: is(about, mailpit.MessageSummary)
		--: is(is_read, Boolean)
		--: is(labels, List(String))
		local message_id = about.MessageID or ""
		local made = { key = id, sender = about.From and person(about.From), recipients = persons(about.To), copy_recipients = persons(about.Cc), hidden_recipients = persons(about.Bcc), subject = about.Subject or "",
			reference = message_id ~= "" and { message_id = "<" .. message_id .. ">", earlier_message_ids = {} } or nil, arrived_at_unix_seconds = times.seconds(about.Created or "") or 0, is_read = is_read,
			labels = labels, set_labels = function(wanted, told) return set_labels(id, about, is_read, wanted, told) end,
			read = function(told)
				-- Its other ways to read one mark it as read.
				return mailpit.DownloadRawParams(connection, { ID = id }, outcomes.expect(false, told, function(bytes)
					--: is(bytes, String)
					told(results.done(message.read(tools, bytes)))
				end))
			end,
			mark_as_read = changed(id, about, true, labels), mark_as_unread = changed(id, about, false, labels),
			remove_for_good = function(told)
				return mailpit.DeleteMessagesParams(connection, { body = { IDs = only(id) } }, function(_, outcome)
					if outcome.is == "answer" then told(results.nothing) else told(outcomes.trouble(outcome, true)) end
				end)
			end } --: is(made, Mail)
		return made
	end
	--: is_function(mail, { String, mailpit.MessageSummary, Boolean, List(String) }, { Mail })
	local function told_mail(about)
		--: is(about, mailpit.MessageSummary)
		return mail(about.ID or "", about, about.Read == true, about.Tags or {})
	end

	local function came_at(about)
		--: is(about, mailpit.MessageSummary)
		return times.seconds(about.Created or "") or 0
	end
	--: is_function(came_at, { mailpit.MessageSummary }, { Number })

	-- `count` mails from the newest on, but for the first `from`.
	local function ask(steps, query, from, count, fail, next_)
		--: is(steps, results.Steps)
		--: is(query, Optional(String))
		--: is(from, Number)
		--: is(count, Number)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Summaries }, {}))
		local hear = outcomes.expect(false, fail, function(answer)
			--: is(answer, mailpit.MessagesSummary)
			next_(answer.messages or {})
		end)
		if query then steps.now(mailpit.SearchParams(connection, { query = query, start = ("%d"):format(from), limit = ("%d"):format(count), tz = nil }, hear))
		else steps.now(mailpit.GetMessagesParams(connection, { start = from, limit = count }, hear)) end
	end

	-- Mails that came or went since the last part have moved the others, so it begins with one that was told before.
	-- before: the ids of all that were told, or left out, and newest: when the newest of them came; nil at first.
	local function list(query, from, before, newest, told)
		--: is(query, Optional(String))
		--: is(from, Number)
		--: is(before, Set(String))
		--: is(newest, Optional(Number))
		--: is(told, results.Told(results.Part(Mail)))
		local steps = results.steps()
		local function look(at)
			--: is(at, Number)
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
				if #found < PART then return told(results.part(all, nil)) end
				if #all == 0 then
					before, newest = ids, last
					return look(at + PART - 1)
				end
				told(results.part(all, function(more) return list(query, at + PART - 1, ids, last, more) end))
			end)
		end
		--: is_function(look, { Number }, {})
		look(from)
		return steps.running
	end
	--: is_function(list, { Optional(String), Number, Set(String), Optional(Number), results.Told(results.Part(Mail)) }, { results.Running })

	-- All with this one are few: it's copies of one mail.
	local function look_for(steps, message_id, is_it, told)
		--: is(steps, results.Steps); is(message_id, String); is(is_it, Function({ mailpit.MessageSummary }, { Boolean })); is(told, results.Told(Optional(Mail)))
		local own = message_id:match("^%s*<([^<>%s\"]+)>%s*$")
		if not own then return told(results.done(nil)) end
		ask(steps, '"message-id:' .. own .. '"', 0, PART, told, function(found)
			for _, one in ipairs(found) do if is_it(one) then return told(results.done(told_mail(one))) end end
			told(results.done(nil))
		end)
	end
	return { name = "Mailpit", is_for = "inbox", list_mails = function(told) return list(nil, 0, {}, nil, told) end, find_one = function(key, told)
		local steps = results.steps()
		-- What it tells of a mail by its id alone marks it as read, so it's looked for by a header.
		steps.now(mailpit.GetHeadersParams(connection, { ID = key }, function(answer, outcome)
			if not answer then return told(outcome.is == "refused" and outcome.code == "404" and results.done(nil) or outcomes.trouble(outcome, false)) end
			for name, all in pairs(answer) do
				local message_id = name:lower() == "message-id" and all[1]
				if message_id then return look_for(steps, message_id, function(one) return one.ID == key end, told) end
			end
			told(results.failed("Mailpit can't look for a mail without a Message-ID"))
		end))
		return steps.running
	end, find_one_by_message_id = function(message_id, told)
		local steps = results.steps()
		tools.wake(function() look_for(steps, message_id, function(one) return "<" .. (one.MessageID or "") .. ">" == message_id end, told) end, tools.now_ms())
		return steps.running
	end, find = function(conditions, told) return finding.find(false, function(narrowed, hear)
		--: is(narrowed, finding.Narrowed)
		--: is(hear, results.Told(results.Part(Mail)))
		local query = {} --: is(query, List(String))
		local function add(prefix, value)
			--: is(prefix, String)
			--: is(value, Optional(String))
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
			-- It takes ten digits to be seconds since 1970, and what it can't read it leaves out.
			if seconds and seconds >= 1e9 and seconds < 1e10 - 1 then query[#query + 1] = ("%s%d"):format(prefix, seconds) end
		end
		local before = narrowed.arrived_before_unix_seconds
		add_time("after:", narrowed.arrived_since_unix_seconds)
		add_time("before:", before and before + 1)
		return list(#query > 0 and table.concat(query, " ") or nil, 0, {}, nil, hear)
	end, conditions, told) end, follow_new_mails = function(given)
		--: is(given, results.Follower(Mail))
		local steps, is_over, follower = results.steps(), false, results.steady(given)
		-- The newest mails that were told, and when the newest of them came; nil: not looked yet.
		local known, newest = {}, nil
		--: is(known, Set(String)); is(newest, Optional(Number))
		local look
		local function again()
			tools.wake(function() if not is_over then look() end end, tools.now_ms() + options.poll_ms)
		end
		local function fail(result)
			--: is(result, results.Trouble)
			if is_over then return end
			follower.interrupted(results.why(result))
			again()
		end
		look = function()
			local fresh = {}
			--: is(fresh, Summaries)
			local function go(from)
				--: is(from, Number)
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
					follower.started({ can_have_missed_some = false })
					if since then
						for i = #fresh, 1, -1 do
							local one = fresh[i]
							if one and not is_over then follower.heard(told_mail(one)) end
						end
					end
					again()
				end)
			end
			--: is_function(go, { Number }, {})
			go(0)
		end
		look()
		return { stop = function()
			is_over = true
			steps.running.stop()
		end }
	end }
end
--: is_function(M.mailbox, { MailboxOptions }, { mails.Mailbox })
function M.account(options)
	--: is(options, MailboxOptions)
	local mailbox = M.mailbox(options)
	return { list_mailboxes = function(told) return results.later(options.tools, told, results.done({ mailbox })) end }
end
--: is_function(M.account, { MailboxOptions }, { mails.MailAccount })

function M.sender(options)
	--: is(options, SenderOptions)
	local from = options.from

	return { send_mail = function(mail, told)
		--: is(mail, mails.NewMail)
		--: is(told, results.Told(mails.SentMail))
		local to, cc, hidden, attachments, headers = {}, {}, {}, {}, {}
		--: is(to, List(mailpit.SendMessageParams_body_To_item)); is(cc, List(mailpit.SendMessageParams_body_Cc_item)); is(hidden, List(String)); is(attachments, List(mailpit.SendMessageParams_body_Attachments_item)); is(headers, Map(String, String))
		if #mail.recipients + #mail.copy_recipients + #mail.hidden_recipients == 0 then return results.later(options.tools, told, results.failed("it isn't for anybody")) end
		for i, one in ipairs(mail.recipients) do to[i] = { Email = one.address, Name = one.name } end
		for i, one in ipairs(mail.copy_recipients) do cc[i] = { Email = one.address, Name = one.name } end
		for i, one in ipairs(mail.hidden_recipients) do hidden[i] = one.address end
		for i, one in ipairs(mail.attachments) do attachments[i] = { Filename = one.name, ContentType = one.content_type, Content = hash.base64(one.content), ContentID = nil } end
		local answered = mail.replies_to
		if answered then headers["In-Reply-To"], headers.References = answered.message_id, table.concat(message.reference(mail, "").earlier_message_ids, " ") end
		return mailpit.SendMessageParams(options.connection, { body = { From = { Email = from.address, Name = from.name }, To = to, Cc = cc, Bcc = hidden,
			Subject = message.one_line(mail.subject), Text = mail.text, Attachments = attachments, Headers = headers, HTML = mail.html, ReplyTo = nil, Tags = nil } }, outcomes.expect(true, told, function()
			-- It takes all or none, and doesn't tell which Message-ID it has given the mail.
			local sent = { not_sent_to = {}, reference = nil, sent_at_unix_seconds = options.tools.unix_time() } --: is(sent, mails.SentMail)
			told(results.done(sent))
		end))
	end }
end
--: is_function(M.sender, { SenderOptions }, { mails.MailSender })

return M
