-- Invitations as they go by mail (iTIP and iMIP, RFC 5546 and RFC 6047): out of a calendar, and from a mail into one.
--
--   invitations.of(options) -> Invitations. options: calendars.kept's, and sender: a mail.MailSender
--     read(content, told): what is in a mail.MailContent. Lost is what is there as an invitation, but can't be understood. Each:
--       is: "invited": answer(answer, told): it's put into the calendar with this answer, and the organizer gets it by mail. Series: for all times
--         "canceled": accept(told): it's marked as canceled in the calendar
--         "answered": guest says so. accept(told): it's put down in the calendar
--       event: what the mail says, which isn't in the calendar yet
--     invite(event, told): sends it to all its guests, also once it was changed or canceled. Told is who couldn't be reached. Of what repeats, it sends all times
-- They fail if the calendar has a newer version, or if it's not there. Nobody checks that a mail is from whom it says.
-- The mail is sent once the calendar has it. If that fails, it's "unclear" and says so: the calendar isn't changed back.
local calendars = require("calendars.calendar")
local card = require("cards.card")
local content_lines = require("net.content_lines")
local fields = require("cards.fields")
local kept = require("calendars.kept")
local mails = require("mails.mail")
local results = require("results")
local schema = require("net.schema")

local M = {}

--: local Running = results.Running
--: local Event = calendars.Event
--: local Component = schema.Fields
--: Invited = { is = "invited", event = Event, answer = Function({ calendars.Answer, results.Told(Event) }, { Running }) }
--: Canceled = { is = "canceled", event = Event, accept = results.Idempotent(Function({ results.Told(Event) }, { Running })) }
--: Answered = { is = "answered", event = Event, guest = calendars.Guest, accept = results.Idempotent(Function({ results.Told(Event) }, { Running })) }
--: Invitation = OneOf(Invited, Canceled, Answered)
--: Invitations = { read = results.ReadOnly(Function({ mails.MailContent, results.Told(results.WithLosses(List(Invitation))) }, { Running })), invite = Function({ Event, results.Told(List(mails.Unreached)) }, { Running }) }

local VERBS = { comes = "Accepted", ["doesn't come"] = "Declined", ["may come"] = "Tentative", ["hasn't answered"] = "Not decided" }
--: is(VERBS, Map(String, String))

local function whole_of(format, text)
	--: is(format, content_lines.Format)
	--: is(text, String)
	return schema.fields(content_lines.parse(format, text)[1])
end
--: is_function(whole_of, { content_lines.Format, String }, { Optional(Component) })
local function id_of(event) return fields.text(event, "RECURRENCE-ID") end
--: is_function(id_of, { Component }, { String })

function M.of(options, sender)
	--: is(options, kept.Options)
	--: is(sender, mails.MailSender)
	local cards, format, own = options.cards, options.format, kept.of(options)
	local mine = {}
	--: is(mine, Set(String))
	for _, one in ipairs(options.my_addresses) do mine[one:lower()] = true end

	local function text_of(whole)
		--: is(whole, Component)
		return content_lines.write(format, { is = "object", fields = whole }, "VCALENDAR")
	end
	--: is_function(text_of, { Component }, { String })
	-- The card with this event, and what is in it; nil: there is none.
	local function find(steps, uid, fail, next_)
		--: is(steps, results.Steps)
		--: is(uid, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Optional(card.Card), Component }, {}))
		steps.now(cards.list({ component = "VEVENT", from_unix_seconds = nil, before_unix_seconds = nil }, function(listed)
			if listed.is ~= "done" then return fail(listed) end
			for _, one in ipairs(listed.value) do
				local whole = whole_of(format, one.text)
				local event = whole and fields.inner(whole, "VEVENT")[1]
				if whole and event and fields.text(event, "UID") == uid then return next_(one, whole) end
			end
			next_(nil, {})
		end))
	end
	--: is_function(find, { results.Steps, String, Function({ results.Trouble }, {}), Function({ Optional(card.Card), Component }, {}) }, {})

	local function send(method, whole, to, subject, text, told)
		--: is(method, String)
		--: is(whole, Component)
		--: is(to, List(mails.Person))
		--: is(subject, String)
		--: is(text, String)
		--: is(told, results.Told(mails.SentMail))
		local message = fields.copy(whole)
		fields.put(message, "METHOD", fields.property(method, nil))
		local events = fields.inner(message, "VEVENT")
		-- When somebody wants to be reminded is nobody else's business.
		for _, one in ipairs(events) do fields.put_inner(one, "VALARM", {}) end
		fields.put_inner(message, "VEVENT", events)
		return sender.send_mail({ recipients = to, copy_recipients = {}, hidden_recipients = {}, subject = subject, text = text, replies_to = nil,
			attachments = { { name = "invite.ics", content_type = "text/calendar; method=" .. method .. "; charset=utf-8", content = text_of(message) } } }, told)
	end
	--: is_function(send, { String, Component, List(mails.Person), String, String, results.Told(mails.SentMail) }, { Running })

	-- What came, put into what is there: whole times over each other, unless what is there is newer.
	local function merged(there, came)
		--: is(there, Component)
		--: is(came, Component)
		local whole, events = fields.copy(there), {}
		--: is(events, List(Component))
		local new = fields.inner(came, "VEVENT")
		for i, one in ipairs(fields.inner(there, "VEVENT")) do
			events[i] = one
			for _, other in ipairs(new) do
				if id_of(one) == id_of(other) and (tonumber(fields.text(one, "SEQUENCE")) or 0) > (tonumber(fields.text(other, "SEQUENCE")) or 0) then return nil end
			end
		end
		local first = new[1]
		-- All of it anew.
		if first and id_of(first) == "" then events = {} end
		for _, other in ipairs(new) do
			local at = #events + 1
			for i, one in ipairs(events) do if id_of(one) == id_of(other) then at = i end end
			events[at] = other
		end
		fields.put_inner(whole, "VEVENT", events)
		if #fields.inner(came, "VTIMEZONE") > 0 then fields.put_inner(whole, "VTIMEZONE", fields.inner(came, "VTIMEZONE")) end
		return whole
	end
	--: is_function(merged, { Component, Component }, { Optional(Component) })

	local function invited(came, uid, event)
		--: is(came, Component)
		--: is(uid, String)
		--: is(event, Event)
		return function(answer, told)
			--: is(answer, calendars.Answer)
			--: is(told, results.Told(Event))
			local steps, new = results.steps(), fields.copy(came)
			fields.put(new, "METHOD", nil)
			local events = fields.inner(new, "VEVENT")
			for _, one in ipairs(events) do kept.set_answer(one, answer, mine) end
			fields.put_inner(new, "VEVENT", events)
			local organizer = event.organizer
			local function written(result)
				--: is(result, results.Result(card.Card))
				if result.is ~= "done" then return told(result) end
				local there = own.event_of(result.value, nil)
				if not there then return told({ is = "unclear", why = "it was written, but can't be understood" }) end
				if not organizer then return told(results.done(there)) end
				-- Only what one says oneself (RFC 5546, section 3.2.3).
				local reply = fields.copy(new)
				local said = fields.inner(reply, "VEVENT")
				for _, one in ipairs(said) do
					local me = {}
					--: is(me, List(fields.Property))
					for _, guest in ipairs(fields.all(one, "ATTENDEE")) do if mine[fields.plain(guest.value):lower():gsub("^mailto:", "")] then me[#me + 1] = guest end end
					fields.put_all(one, "ATTENDEE", me)
				end
				fields.put_inner(reply, "VEVENT", said)
				local subject = (VERBS[answer] or "") .. ": " .. event.title
				steps.now(send("REPLY", reply, { { name = organizer.name, address = organizer.address } }, subject, subject, function(sent)
					local why = sent.is == "done" and (sent.value.not_sent_to[1] or { why = "" }).why or sent.is ~= "done" and results.why(sent) or ""
					if why ~= "" then told({ is = "unclear", why = "it's in the calendar, but the answer may not have been sent: " .. why }) else told(results.done(there)) end
				end))
			end
			--: is(written, results.Told(card.Card))
			find(steps, uid, told, function(there, before)
				if not there then
					local add = cards.add
					if not add then return told(results.failed("the calendar can only be read")) end
					return steps.now(add({ uid = uid, text = text_of(new) }, written))
				end
				local replace, whole = there.replace, merged(before, new)
				if not whole then return told(results.failed("the calendar has a newer version")) end
				if not replace then return told(results.failed("the calendar can only be read")) end
				steps.now(replace(text_of(whole), written))
			end)
			return steps.running
		end
	end
	--: is_function(invited, { Component, String, Event }, { Function({ calendars.Answer, results.Told(Event) }, { Running }) })

	-- Changes each event in the calendar that one in the mail is about.
	local function accepting(came, uid, edit)
		--: is(came, Component)
		--: is(uid, String)
		--: is(edit, Function({ Component, Component }, {}))
		return function(told)
			--: is(told, results.Told(Event))
			local steps = results.steps()
			find(steps, uid, told, function(there, whole)
				local replace = there and there.replace
				if not there then return told(results.failed("it isn't in the calendar")) end
				if not replace then return told(results.failed("the calendar can only be read")) end
				local events = fields.inner(whole, "VEVENT")
				for _, other in ipairs(fields.inner(came, "VEVENT")) do
					local target
					for _, one in ipairs(events) do if id_of(one) == id_of(other) then target = one end end
					if not target then
						-- One time that so far is only one of all.
						local master = events[1]
						if not master or id_of(master) ~= "" or not fields.first(other, "DTSTART") then return told(results.failed("the calendar has no such time")) end
						target = fields.copy(master)
						for _, name in ipairs({ "RRULE", "RDATE", "EXDATE" }) do fields.put(target, name, nil) end
						for _, name in ipairs({ "RECURRENCE-ID", "DTSTART", "DTEND", "DURATION" }) do fields.put(target, name, fields.first(other, name)) end
						events[#events + 1] = target
					end
					if (tonumber(fields.text(target, "SEQUENCE")) or 0) > (tonumber(fields.text(other, "SEQUENCE")) or 0) then return told(results.failed("the calendar has a newer version")) end
					edit(target, other)
				end
				fields.put_inner(whole, "VEVENT", events)
				steps.now(replace(text_of(whole), function(result)
					if result.is ~= "done" then return told(result) end
					local event = own.event_of(result.value, nil)
					if event then told(results.done(event)) else told({ is = "unclear", why = "it was written, but can't be understood" }) end
				end))
			end)
			return steps.running
		end
	end
	--: is_function(accepting, { Component, String, Function({ Component, Component }, {}) }, { Function({ results.Told(Event) }, { Running }) })

	return { read = function(content, told)
		local all, losses, known = {}, {}, {}
		--: is(all, List(Invitation)); is(losses, List(results.Loss)); is(known, Set(String))
		local function take(one, text)
			--: is(one, mails.Attachment)
			--: is(text, String)
			local whole = whole_of(format, text)
			local first = whole and fields.inner(whole, "VEVENT")[1]
			local event = own.event_of({ key = "", text = text }, nil)
			if whole and first and event then
				local method, uid = fields.text(whole, "METHOD"):upper(), fields.text(first, "UID")
				-- Many mails have it twice, as a part and as a file.
				local key = method .. uid .. id_of(first)
				if known[key] or uid == "" then return end
				known[key] = true
				if method == "REQUEST" then all[#all + 1] = { is = "invited", event = event, answer = invited(whole, uid, event) }
				elseif method == "CANCEL" then
					all[#all + 1] = { is = "canceled", event = event, accept = accepting(whole, uid, function(target, other)
						fields.put(target, "STATUS", fields.property("CANCELLED", nil))
						fields.put(target, "SEQUENCE", fields.first(other, "SEQUENCE"))
					end) }
				elseif method == "REPLY" then
					local guest = event.guests[1]
					if guest then
						all[#all + 1] = { is = "answered", event = event, guest = guest, accept = accepting(whole, uid, function(target) kept.set_answer(target, guest.answer, { [guest.address:lower()] = true }) end) }
					end
				end
			else losses[#losses + 1] = { what = one.name ~= "" and one.name or "an invitation", why = "there is no event in it" } end
		end
		local wanted = {}
		--: is(wanted, List(mails.Attachment))
		for _, one in ipairs(content.attachments) do if one.content_type == "text/calendar" or one.content_type == "application/ics" then wanted[#wanted + 1] = one end end
		if #wanted == 0 then return results.later(options.tools, told, results.with_losses(all, losses)) end
		local steps = results.steps()
		local function read_from(i)
			--: is(i, Number)
			local one = wanted[i]
			if not one then return told(results.with_losses(all, losses)) end
			steps.now(one.read(function(got)
				if got.is ~= "done" then return told(got) end
				take(one, got.value)
				read_from(i + 1)
			end))
		end
		--: is_function(read_from, { Number }, {})
		read_from(1)
		return steps.running
	end, invite = function(event, told)
		local to = {}
		--: is(to, List(mails.Person))

		for _, one in ipairs(event.guests) do if not one.is_me then to[#to + 1] = { name = one.name, address = one.address } end end
		local whole = whole_of(format, event.icalendar or "")
		if #to == 0 or not whole then
			local trouble = results.failed(#to == 0 and "nobody is invited" or "it isn't kept as something that can be sent")
			options.tools.wake(function() told(trouble) end, options.tools.now_ms())
			return { stop = function() end }
		end
		if event.is_canceled then
			-- Of what repeats, maybe only some times.
			local events = {}
			--: is(events, List(Component))
			for _, one in ipairs(fields.inner(whole, "VEVENT")) do if fields.text(one, "STATUS"):upper() == "CANCELLED" then events[#events + 1] = one end end
			fields.put_inner(whole, "VEVENT", events)
		end
		return send(event.is_canceled and "CANCEL"
 or "REQUEST", whole, to, (event.is_canceled and "Canceled: " or "Invitation: ") .. event.title, event.title .. "\n" .. event.place .. "\n" .. event.notes, function(sent)
			if sent.is == "done" then told(results.done(sent.value.not_sent_to)) else told(sent) end
		end)
	end }
end
--: is_function(M.of, { kept.Options, mails.MailSender }, { Invitations })

return M
