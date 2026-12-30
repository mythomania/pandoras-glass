-- From lua/calendars/invitations.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local invitations = require("calendars.invitations")
local results = require("results")
local watching = require("watching")
local days = require("times.days")
local days_watched = require("times.days_watched")
local repeats = require("times.repeats")
local repeats_watched = require("times.repeats_watched")
local calendar = require("calendars.calendar")
local calendar_watched = require("calendars.calendar_watched")
local property = require("finding.property")
local property_watched = require("finding.property_watched")
local mail = require("mails.mail")
local mail_watched = require("mails.mail_watched")

--: Place = OneOf("Attachment.read", "Event.icalendar", "Event.notes", "Event.place", "Event.title", "EventChanges.notes", "EventChanges.place", "EventChanges.title", "Mail.subject", "MailContent.html", "MailContent.text", "NewAttachment.content", "NewEvent.notes", "NewEvent.place", "NewEvent.title", "NewMail.html", "NewMail.subject", "NewMail.text", "Text.text", "TextContains.text", "TextEquals.text", "UnreadText.read")
--: Invited = { discriminator = "invited", event = calendar_watched.Event, answer = Function({ calendar.Answer, results.ResultCallback(calendar.Event) }, { results.Operation }) }
--: EventCancellation = { discriminator = "canceled", event = calendar_watched.Event, accept = Function({ results.ResultCallback(calendar.Event) }, { results.Operation }) }
--: Answered = { discriminator = "answered", event = calendar_watched.Event, guest = calendar.Guest, accept = Function({ results.ResultCallback(calendar.Event) }, { results.Operation }) }
--: Invitation = OneOf(Invited, EventCancellation, Answered)
--: Invited_answer = { does = "invitations.Invited.answer", on = Invited, given = calendar.Answer, result = Optional(results.Result(calendar_watched.Event)) }
--: EventCancellation_accept = { does = "invitations.EventCancellation.accept", on = EventCancellation, result = Optional(results.Result(calendar_watched.Event)) }
--: Answered_accept = { does = "invitations.Answered.accept", on = Answered, result = Optional(results.Result(calendar_watched.Event)) }
--: Invitations_read = { does = "invitations.Invitations.read", on = invitations.Invitations, given = mail_watched.MailContent, result = Optional(results.Result(watching.ObservedWithDataLosses(List(Invitation)))) }
--: Invitations_invite = { does = "invitations.Invitations.invite", on = invitations.Invitations, given = calendar_watched.Event, result = Optional(results.Result(List(mail.FailedRecipient))) }
--: Call = OneOf(Invited_answer, EventCancellation_accept, Answered_accept, Invitations_read, Invitations_invite, calendar_watched.Series_change_all, calendar_watched.Series_change_from_here, calendar_watched.Series_repeat_differently, calendar_watched.Series_remove_all, calendar_watched.Series_remove_from_here, calendar_watched.Series_answer_all, calendar_watched.Event_change, calendar_watched.Event_remove, calendar_watched.Event_answer, calendar_watched.Calendar_list_events, calendar_watched.Calendar_find_one, calendar_watched.Calendar_add_event, calendar_watched.Calendar_follow_changes, calendar_watched.Calendar_remove_with_all_events, calendar_watched.CalendarAccount_list_calendars, calendar_watched.CalendarAccount_add_calendar, property_watched.Call, mail_watched.Attachment_read, mail_watched.Mail_read, mail_watched.Mail_mark_as_read, mail_watched.Mail_mark_as_unread, mail_watched.Mail_mark_as_flagged, mail_watched.Mail_mark_as_unflagged, mail_watched.Mail_set_labels, mail_watched.Mail_move_to, mail_watched.Mail_move_to_trash, mail_watched.Mail_remove_for_good, mail_watched.Draft_read, mail_watched.Draft_replace, mail_watched.Mailbox_list_mails, mail_watched.Mailbox_find_one, mail_watched.Mailbox_find_one_by_message_id, mail_watched.Mailbox_follow_new_mails, mail_watched.Mailbox_find_items, mail_watched.Mailbox_add_draft, mail_watched.Mailbox_add_sent_mail, mail_watched.Mailbox_rename, mail_watched.Mailbox_remove_with_all_mails, mail_watched.MailAccount_list_mailboxes, mail_watched.MailAccount_add_mailbox, mail_watched.MailSender_send_mail)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Invited = Optional(Function({ Invited }, {})), EventCancellation = Optional(Function({ EventCancellation }, {})), Answered = Optional(Function({ Answered }, {})), Invitations = Optional(Function({ invitations.Invitations }, {})), Series = Optional(Function({ calendar.Series }, {})), Event = Optional(Function({ calendar_watched.Event }, {})), Calendar = Optional(Function({ calendar.Calendar }, {})), CalendarAccount = Optional(Function({ calendar.CalendarAccount }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Attachment = Optional(Function({ mail.Attachment }, {})), Mail = Optional(Function({ mail_watched.Mail }, {})), Draft = Optional(Function({ mail.Draft }, {})), Mailbox = Optional(Function({ mail.Mailbox }, {})), MailAccount = Optional(Function({ mail.MailAccount }, {})), MailSender = Optional(Function({ mail.MailSender }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Invited_originals = weak_map() --: is(Invited_originals, Map(invitations.Invited, invitations.Invited))
local EventCancellation_originals = weak_map() --: is(EventCancellation_originals, Map(invitations.EventCancellation, invitations.EventCancellation))
local Answered_originals = weak_map() --: is(Answered_originals, Map(invitations.Answered, invitations.Answered))
local Invitations_originals = weak_map() --: is(Invitations_originals, Map(invitations.Invitations, invitations.Invitations))
local Invited_whole = weak_map() --: is(Invited_whole, Map(Invited, invitations.Invited))
local EventCancellation_whole = weak_map() --: is(EventCancellation_whole, Map(EventCancellation, invitations.EventCancellation))
local Answered_whole = weak_map() --: is(Answered_whole, Map(Answered, invitations.Answered))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(days_watched.Watcher)
	return {  }
end

local function repeats_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(repeats_watched.Watcher)
	return {  }
end

local function calendar_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(calendar_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function calendar_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(calendar_watched.Visitor)
	return { Series = visitor.Series, Event = visitor.Event, Calendar = visitor.Calendar, CalendarAccount = visitor.CalendarAccount }
end
local function kind_calendar_Answer(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(calendar.Answer, calendar.Answer))
	return calendar_watched.kinds.Answer(calendar_watcher(watcher))
end
local function kind_calendar_Guest(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(calendar.Guest, calendar.Guest))
	return calendar_watched.kinds.Guest(calendar_watcher(watcher))
end
local function walk_calendar_Event(value, visitor)
	--: is(value, calendar_watched.Event)
	--: is(visitor, Visitor)
	--: returns()
	calendar_watched.walks.Event(value, calendar_visitor(visitor))
end
local function kind_calendar_Event(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(calendar.Event, calendar_watched.Event))
	return calendar_watched.kinds.Event(calendar_watcher(watcher))
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_watched.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function mail_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(mail_watched.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function mail_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(mail_watched.Visitor)
	return { UnreadText = visitor.UnreadText, Attachment = visitor.Attachment, Mail = visitor.Mail, Draft = visitor.Draft, Mailbox = visitor.Mailbox, MailAccount = visitor.MailAccount, MailSender = visitor.MailSender }
end
local function walk_mail_MailContent(value, visitor)
	--: is(value, mail_watched.MailContent)
	--: is(visitor, Visitor)
	--: returns()
	mail_watched.walks.MailContent(value, mail_visitor(visitor))
end
local function kind_mail_MailContent(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(mail.MailContent, mail_watched.MailContent))
	return mail_watched.kinds.MailContent(mail_watcher(watcher))
end
local function kind_mail_FailedRecipient(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(mail.FailedRecipient, mail.FailedRecipient))
	return mail_watched.kinds.FailedRecipient(mail_watcher(watcher))
end

function kinds.Invited(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(invitations.Invited, Invited))
	local function create_observed_value(value)
		--: is(value, invitations.Invited)
		--: returns(Invited)
		local own = { discriminator = "invited", event = kind_calendar_Event(watcher).create_observed_value(value.event), answer = value.answer } --: is(own, Invited)
		if keeps(watcher, "Event.icalendar") and keeps(watcher, "Event.notes") and keeps(watcher, "Event.place") and keeps(watcher, "Event.title") then Invited_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, invitations.Invited)
		--: returns(invitations.Invited)
		return Invited_originals[value] or value
	end
	local function wrap(value)
		--: is(value, invitations.Invited)
		--: returns(invitations.Invited)
		local own_answer = value.answer
		local kept = {} --: is(kept, List(invitations.Invited))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "invited",
			event = kind_calendar_Event(watcher).wrap(value.event),
			answer = function(given, told)
			local given_noted = kind_calendar_Answer(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_answer(kind_calendar_Answer(watcher).unwrap(given), own_told) end, kind_calendar_Event(watcher), watcher.began, function(result)
				local call = { does = "invitations.Invited.answer", on = on(), given = given_noted, result = result } --: is(call, Invited_answer)
				return call
			end)(told)
		end,
		} --: is(wrapped, invitations.Invited)
		kept[1] = wrapped
		Invited_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Invited(value)
	--: is(value, Invited)
	--: returns(String)
	return watching.fields("Invited", watching.field("event", calendar_watched.texts.Event(value.event)))
end
function walks.Invited(value, visitor)
	--: is(value, Invited)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Invited
	if take then take(value) end
	walk_calendar_Event(value.event, visitor)
end

function kinds.EventCancellation(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(invitations.EventCancellation, EventCancellation))
	local function create_observed_value(value)
		--: is(value, invitations.EventCancellation)
		--: returns(EventCancellation)
		local own = { discriminator = "canceled", event = kind_calendar_Event(watcher).create_observed_value(value.event), accept = value.accept } --: is(own, EventCancellation)
		if keeps(watcher, "Event.icalendar") and keeps(watcher, "Event.notes") and keeps(watcher, "Event.place") and keeps(watcher, "Event.title") then EventCancellation_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, invitations.EventCancellation)
		--: returns(invitations.EventCancellation)
		return EventCancellation_originals[value] or value
	end
	local function wrap(value)
		--: is(value, invitations.EventCancellation)
		--: returns(invitations.EventCancellation)
		local own_accept = value.accept
		local kept = {} --: is(kept, List(invitations.EventCancellation))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "canceled",
			event = kind_calendar_Event(watcher).wrap(value.event),
			accept = watching.wrap_async_function(own_accept, kind_calendar_Event(watcher), watcher.began, function(result)
				local call = { does = "invitations.EventCancellation.accept", on = on(), result = result } --: is(call, EventCancellation_accept)
				return call
			end),
		} --: is(wrapped, invitations.EventCancellation)
		kept[1] = wrapped
		EventCancellation_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.EventCancellation(value)
	--: is(value, EventCancellation)
	--: returns(String)
	return watching.fields("EventCancellation", watching.field("event", calendar_watched.texts.Event(value.event)))
end
function walks.EventCancellation(value, visitor)
	--: is(value, EventCancellation)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.EventCancellation
	if take then take(value) end
	walk_calendar_Event(value.event, visitor)
end

function kinds.Answered(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(invitations.Answered, Answered))
	local function create_observed_value(value)
		--: is(value, invitations.Answered)
		--: returns(Answered)
		local own = { discriminator = "answered", event = kind_calendar_Event(watcher).create_observed_value(value.event), guest = value.guest, accept = value.accept } --: is(own, Answered)
		if keeps(watcher, "Event.icalendar") and keeps(watcher, "Event.notes") and keeps(watcher, "Event.place") and keeps(watcher, "Event.title") then Answered_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, invitations.Answered)
		--: returns(invitations.Answered)
		return Answered_originals[value] or value
	end
	local function wrap(value)
		--: is(value, invitations.Answered)
		--: returns(invitations.Answered)
		local own_accept = value.accept
		local kept = {} --: is(kept, List(invitations.Answered))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			discriminator = "answered",
			event = kind_calendar_Event(watcher).wrap(value.event),
			guest = value.guest,
			accept = watching.wrap_async_function(own_accept, kind_calendar_Event(watcher), watcher.began, function(result)
				local call = { does = "invitations.Answered.accept", on = on(), result = result } --: is(call, Answered_accept)
				return call
			end),
		} --: is(wrapped, invitations.Answered)
		kept[1] = wrapped
		Answered_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Answered(value)
	--: is(value, Answered)
	--: returns(String)
	return watching.fields("Answered", watching.field("event", calendar_watched.texts.Event(value.event)) .. watching.field("guest", calendar_watched.texts.Guest(value.guest)))
end
function walks.Answered(value, visitor)
	--: is(value, Answered)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Answered
	if take then take(value) end
	walk_calendar_Event(value.event, visitor)
end

function kinds.Invitation(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(invitations.Invitation, Invitation))
	local function create_observed_value(value)
		--: is(value, invitations.Invitation)
		--: returns(Invitation)
		if value.discriminator == "invited" then return kinds.Invited(watcher).create_observed_value(value)
		elseif value.discriminator == "canceled" then return kinds.EventCancellation(watcher).create_observed_value(value)
		else return kinds.Answered(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, invitations.Invitation)
		--: returns(invitations.Invitation)
		if value.discriminator == "invited" then return kinds.Invited(watcher).unwrap(value)
		elseif value.discriminator == "canceled" then return kinds.EventCancellation(watcher).unwrap(value)
		else return kinds.Answered(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, invitations.Invitation)
		--: returns(invitations.Invitation)
		if value.discriminator == "invited" then return kinds.Invited(watcher).wrap(value)
		elseif value.discriminator == "canceled" then return kinds.EventCancellation(watcher).wrap(value)
		else return kinds.Answered(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Invitation(value)
	--: is(value, Invitation)
	--: returns(String)
		if value.discriminator == "invited" then return texts.Invited(value)
		elseif value.discriminator == "canceled" then return texts.EventCancellation(value)
		else return texts.Answered(value) end
end
function walks.Invitation(value, visitor)
	--: is(value, Invitation)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "invited" then walks.Invited(value, visitor)
		elseif value.discriminator == "canceled" then walks.EventCancellation(value, visitor)
		else walks.Answered(value, visitor) end
end

function kinds.Invitations(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(invitations.Invitations, invitations.Invitations))
	local function unwrap(value)
		--: is(value, invitations.Invitations)
		--: returns(invitations.Invitations)
		return Invitations_originals[value] or value
	end
	local function wrap(value)
		--: is(value, invitations.Invitations)
		--: returns(invitations.Invitations)
		local own_read = value.read
		local own_invite = value.invite
		local kept = {} --: is(kept, List(invitations.Invitations))
		local function on() return kept[1] or value end
		local wrapped = {
			read = function(given, told)
			local given_noted = kind_mail_MailContent(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_read(kind_mail_MailContent(watcher).unwrap(given), own_told) end, watching.with_losses(watching.list(kinds.Invitation(watcher))), watcher.began, function(result)
				local call = { does = "invitations.Invitations.read", on = on(), given = given_noted, result = result } --: is(call, Invitations_read)
				return call
			end)(told)
		end,
			invite = function(given, told)
			local given_noted = kind_calendar_Event(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_invite(kind_calendar_Event(watcher).unwrap(given), own_told) end, watching.list(kind_mail_FailedRecipient(watcher)), watcher.began, function(result)
				local call = { does = "invitations.Invitations.invite", on = on(), given = given_noted, result = result } --: is(call, Invitations_invite)
				return call
			end)(told)
		end,
		} --: is(wrapped, invitations.Invitations)
		kept[1] = wrapped
		Invitations_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Invitations(_)
	--: is(_, invitations.Invitations)
	--: returns(String)
	return "Invitations"
end
function walks.Invitations(value, visitor)
	--: is(value, invitations.Invitations)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Invitations
	if take then take(value) end
end

function M.Invited(value, watcher)
	--: is(value, invitations.Invited)
	--: is(watcher, Watcher)
	--: returns(invitations.Invited)
	return kinds.Invited(watcher).wrap(value)
end

function M.EventCancellation(value, watcher)
	--: is(value, invitations.EventCancellation)
	--: is(watcher, Watcher)
	--: returns(invitations.EventCancellation)
	return kinds.EventCancellation(watcher).wrap(value)
end

function M.Answered(value, watcher)
	--: is(value, invitations.Answered)
	--: is(watcher, Watcher)
	--: returns(invitations.Answered)
	return kinds.Answered(watcher).wrap(value)
end

function M.Invitations(value, watcher)
	--: is(value, invitations.Invitations)
	--: is(watcher, Watcher)
	--: returns(invitations.Invitations)
	return kinds.Invitations(watcher).wrap(value)
end

function M.whole_Invited(value)
	--: is(value, Invited)
	--: returns(Optional(invitations.Invited))
	return Invited_whole[value]
end

function M.whole_EventCancellation(value)
	--: is(value, EventCancellation)
	--: returns(Optional(invitations.EventCancellation))
	return EventCancellation_whole[value]
end

function M.whole_Answered(value)
	--: is(value, Answered)
	--: returns(Optional(invitations.Answered))
	return Answered_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "calendar.Series.change_all" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.change_from_here" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.repeat_differently" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.remove_all" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.remove_from_here" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.answer_all" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Event.change" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Event.remove" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Event.answer" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.list_events" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.find_one" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.add_event" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.follow_changes" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.CalendarAccount.add_calendar" then
		calendar_watched.visit(call, calendar_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
		property_watched.visit(call, property_visitor(visitor))
	elseif call.does == "mail.Attachment.read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unread" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_flagged" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.set_labels" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to_trash" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.remove_for_good" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.read" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.replace" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.list_mails" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_items" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_draft" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.rename" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.add_mailbox" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailSender.send_mail" then
		mail_watched.visit(call, mail_visitor(visitor))
	elseif call.does == "invitations.Invited.answer" then
		walks.Invited(call.on, visitor)
		watching.walk_result(walk_calendar_Event)(call.result, visitor)
	elseif call.does == "invitations.EventCancellation.accept" then
		walks.EventCancellation(call.on, visitor)
		watching.walk_result(walk_calendar_Event)(call.result, visitor)
	elseif call.does == "invitations.Answered.accept" then
		walks.Answered(call.on, visitor)
		watching.walk_result(walk_calendar_Event)(call.result, visitor)
	elseif call.does == "invitations.Invitations.read" then
		walks.Invitations(call.on, visitor)
		walk_mail_MailContent(call.given, visitor)
		watching.walk_result(watching.walk_losses(watching.walk_list(walks.Invitation)))(call.result, visitor)
	else
		walks.Invitations(call.on, visitor)
		walk_calendar_Event(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "calendar.Series.change_all" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Series.change_from_here" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Series.repeat_differently" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Series.remove_all" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Series.remove_from_here" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Series.answer_all" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Event.change" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Event.remove" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Event.answer" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Calendar.list_events" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Calendar.find_one" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Calendar.add_event" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Calendar.follow_changes" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		return calendar_watched.to_text(call)
	elseif call.does == "calendar.CalendarAccount.add_calendar" then
		return calendar_watched.to_text(call)
	elseif call.does == "property.UnreadText.read" then
		return property_watched.to_text(call)
	elseif call.does == "mail.Attachment.read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unread" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.set_labels" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.move_to" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.move_to_trash" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mail.remove_for_good" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Draft.read" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Draft.replace" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.list_mails" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.find_one" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.find_items" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.add_draft" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.rename" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		return mail_watched.to_text(call)
	elseif call.does == "mail.MailSender.send_mail" then
		return mail_watched.to_text(call)
	elseif call.does == "invitations.Invited.answer" then
		return texts.Invited(call.on) .. ": answer(" .. calendar_watched.texts.Answer(call.given) .. ")" .. watching.result_text(calendar_watched.texts.Event)(call.result)
	elseif call.does == "invitations.EventCancellation.accept" then
		return texts.EventCancellation(call.on) .. ": accept()" .. watching.result_text(calendar_watched.texts.Event)(call.result)
	elseif call.does == "invitations.Answered.accept" then
		return texts.Answered(call.on) .. ": accept()" .. watching.result_text(calendar_watched.texts.Event)(call.result)
	elseif call.does == "invitations.Invitations.read" then
		return texts.Invitations(call.on) .. ": read(" .. mail_watched.texts.MailContent(call.given) .. ")" .. watching.result_text(watching.losses_text(watching.list_text(texts.Invitation)))(call.result)
	else
		return texts.Invitations(call.on) .. ": invite(" .. calendar_watched.texts.Event(call.given) .. ")" .. watching.result_text(watching.list_text(mail_watched.texts.FailedRecipient))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
