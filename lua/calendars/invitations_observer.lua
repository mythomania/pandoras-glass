-- From lua/calendars/invitations.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local invitations = require("calendars.invitations")
local results = require("results")
local call_observer = require("call_observer")
local days = require("times.days")
local days_observer = require("times.days_observer")
local recurrence = require("times.recurrence")
local recurrence_observer = require("times.recurrence_observer")
local calendar = require("calendars.calendar")
local calendar_observer = require("calendars.calendar_observer")
local property = require("search.property")
local property_observer = require("search.property_observer")
local mail = require("mail.mail")
local mail_observer = require("mail.mail_observer")

--: Place = OneOf("Attachment.read", "Event.icalendar", "Event.notes", "Event.place", "Event.title", "EventChanges.notes", "EventChanges.place", "EventChanges.title", "Mail.subject", "MailContent.html", "MailContent.text", "NewAttachment.content", "NewEvent.notes", "NewEvent.place", "NewEvent.title", "NewMail.html", "NewMail.subject", "NewMail.text", "TextContains.text", "TextEquals.text", "TextProperty.text", "UnreadText.read")
--: Invited = { discriminator = "invited", event = calendar_observer.Event, answer = Function({ calendar.Answer, results.ResultCallback(calendar.Event) }, { results.Operation }) }
--: EventCancellation = { discriminator = "canceled", event = calendar_observer.Event, accept = Function({ results.ResultCallback(calendar.Event) }, { results.Operation }) }
--: Answered = { discriminator = "answered", event = calendar_observer.Event, guest = calendar.Guest, accept = Function({ results.ResultCallback(calendar.Event) }, { results.Operation }) }
--: Invitation = OneOf(Invited, EventCancellation, Answered)
--: Invited_answer = { does = "invitations.Invited.answer", on = Invited, given = calendar.Answer, result = Optional(results.Result(calendar_observer.Event)) }
--: EventCancellation_accept = { does = "invitations.EventCancellation.accept", on = EventCancellation, result = Optional(results.Result(calendar_observer.Event)) }
--: Answered_accept = { does = "invitations.Answered.accept", on = Answered, result = Optional(results.Result(calendar_observer.Event)) }
--: Invitations_read = { does = "invitations.Invitations.read", on = invitations.Invitations, given = mail_observer.MailContent, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(Invitation)))) }
--: Invitations_invite = { does = "invitations.Invitations.invite", on = invitations.Invitations, given = calendar_observer.Event, result = Optional(results.Result(List(mail.FailedRecipient))) }
--: Call = OneOf(Invited_answer, EventCancellation_accept, Answered_accept, Invitations_read, Invitations_invite, calendar_observer.Series_change_all, calendar_observer.Series_change_from_here, calendar_observer.Series_repeat_differently, calendar_observer.Series_remove_all, calendar_observer.Series_remove_from_here, calendar_observer.Series_answer_all, calendar_observer.Event_change, calendar_observer.Event_remove, calendar_observer.Event_answer, calendar_observer.Calendar_list_events, calendar_observer.Calendar_find_one, calendar_observer.Calendar_add_event, calendar_observer.Calendar_subscribe_to_changes, calendar_observer.Calendar_remove_with_all_events, calendar_observer.CalendarAccount_list_calendars, calendar_observer.CalendarAccount_add_calendar, property_observer.Call, mail_observer.Attachment_read, mail_observer.Mail_read, mail_observer.Mail_mark_as_read, mail_observer.Mail_mark_as_unread, mail_observer.Mail_mark_as_flagged, mail_observer.Mail_mark_as_unflagged, mail_observer.Mail_set_labels, mail_observer.Mail_move_to, mail_observer.Mail_move_to_trash, mail_observer.Mail_remove_for_good, mail_observer.Draft_read, mail_observer.Draft_replace, mail_observer.Mailbox_list_mails, mail_observer.Mailbox_find_one, mail_observer.Mailbox_find_one_by_message_id, mail_observer.Mailbox_follow_new_mails, mail_observer.Mailbox_find_items, mail_observer.Mailbox_add_draft, mail_observer.Mailbox_add_sent_mail, mail_observer.Mailbox_rename, mail_observer.Mailbox_remove_with_all_mails, mail_observer.MailAccount_list_mailboxes, mail_observer.MailAccount_add_mailbox, mail_observer.MailSender_send_mail)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Invited = Optional(Function({ Invited }, {})), EventCancellation = Optional(Function({ EventCancellation }, {})), Answered = Optional(Function({ Answered }, {})), Invitations = Optional(Function({ invitations.Invitations }, {})), Series = Optional(Function({ calendar.Series }, {})), Event = Optional(Function({ calendar_observer.Event }, {})), Calendar = Optional(Function({ calendar.Calendar }, {})), CalendarAccount = Optional(Function({ calendar.CalendarAccount }, {})), UnreadText = Optional(Function({ property.UnreadText }, {})), Attachment = Optional(Function({ mail.Attachment }, {})), Mail = Optional(Function({ mail_observer.Mail }, {})), Draft = Optional(Function({ mail.Draft }, {})), Mailbox = Optional(Function({ mail.Mailbox }, {})), MailAccount = Optional(Function({ mail.MailAccount }, {})), MailSender = Optional(Function({ mail.MailSender }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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
	--: returns(days_observer.Watcher)
	return {  }
end

local function recurrence_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(recurrence_observer.Watcher)
	return {  }
end

local function calendar_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(calendar_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function calendar_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(calendar_observer.Visitor)
	return { Series = visitor.Series, Event = visitor.Event, Calendar = visitor.Calendar, CalendarAccount = visitor.CalendarAccount }
end
local function kind_calendar_Answer(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Answer, calendar.Answer))
	return calendar_observer.kinds.Answer(calendar_watcher(watcher))
end
local function kind_calendar_Guest(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Guest, calendar.Guest))
	return calendar_observer.kinds.Guest(calendar_watcher(watcher))
end
local function walk_calendar_Event(value, visitor)
	--: is(value, calendar_observer.Event)
	--: is(visitor, Visitor)
	--: returns()
	calendar_observer.walks.Event(value, calendar_visitor(visitor))
end
local function kind_calendar_Event(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Event, calendar_observer.Event))
	return calendar_observer.kinds.Event(calendar_watcher(watcher))
end

local function property_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(property_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function property_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(property_observer.Visitor)
	return { UnreadText = visitor.UnreadText }
end

local function mail_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(mail_observer.Watcher)
	return { began = watcher.began, keeps_content = watcher.keeps_content }
end
local function mail_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(mail_observer.Visitor)
	return { UnreadText = visitor.UnreadText, Attachment = visitor.Attachment, Mail = visitor.Mail, Draft = visitor.Draft, Mailbox = visitor.Mailbox, MailAccount = visitor.MailAccount, MailSender = visitor.MailSender }
end
local function walk_mail_MailContent(value, visitor)
	--: is(value, mail_observer.MailContent)
	--: is(visitor, Visitor)
	--: returns()
	mail_observer.walks.MailContent(value, mail_visitor(visitor))
end
local function kind_mail_MailContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.MailContent, mail_observer.MailContent))
	return mail_observer.kinds.MailContent(mail_watcher(watcher))
end
local function kind_mail_FailedRecipient(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(mail.FailedRecipient, mail.FailedRecipient))
	return mail_observer.kinds.FailedRecipient(mail_watcher(watcher))
end

function kinds.Invited(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(invitations.Invited, Invited))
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
			return call_observer.wrap_async_function(function(own_told) return own_answer(kind_calendar_Answer(watcher).unwrap(given), own_told) end, kind_calendar_Event(watcher), watcher.began, function(result)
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
	return call_observer.format_record("Invited", call_observer.format_field("event", calendar_observer.texts.Event(value.event)))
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
	--: returns(call_observer.ValueWrapper(invitations.EventCancellation, EventCancellation))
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
			accept = call_observer.wrap_async_function(own_accept, kind_calendar_Event(watcher), watcher.began, function(result)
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
	return call_observer.format_record("EventCancellation", call_observer.format_field("event", calendar_observer.texts.Event(value.event)))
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
	--: returns(call_observer.ValueWrapper(invitations.Answered, Answered))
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
			accept = call_observer.wrap_async_function(own_accept, kind_calendar_Event(watcher), watcher.began, function(result)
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
	return call_observer.format_record("Answered", call_observer.format_field("event", calendar_observer.texts.Event(value.event)) .. call_observer.format_field("guest", calendar_observer.texts.Guest(value.guest)))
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
	--: returns(call_observer.ValueWrapper(invitations.Invitation, Invitation))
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
	--: returns(call_observer.ValueWrapper(invitations.Invitations, invitations.Invitations))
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
			return call_observer.wrap_async_function(function(own_told) return own_read(kind_mail_MailContent(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(call_observer.create_list_wrapper(kinds.Invitation(watcher))), watcher.began, function(result)
				local call = { does = "invitations.Invitations.read", on = on(), given = given_noted, result = result } --: is(call, Invitations_read)
				return call
			end)(told)
		end,
			invite = function(given, told)
			local given_noted = kind_calendar_Event(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_invite(kind_calendar_Event(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kind_mail_FailedRecipient(watcher)), watcher.began, function(result)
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
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.change_from_here" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.repeat_differently" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.remove_all" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.remove_from_here" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Series.answer_all" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Event.change" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Event.remove" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Event.answer" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.list_events" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.find_one" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.add_event" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.subscribe_to_changes" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "calendar.CalendarAccount.add_calendar" then
		calendar_observer.visit(call, calendar_visitor(visitor))
	elseif call.does == "property.UnreadText.read" then
		property_observer.visit(call, property_visitor(visitor))
	elseif call.does == "mail.Attachment.read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unread" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_flagged" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.set_labels" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.move_to_trash" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mail.remove_for_good" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.read" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Draft.replace" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.list_mails" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.find_items" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_draft" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.rename" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailAccount.add_mailbox" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "mail.MailSender.send_mail" then
		mail_observer.visit(call, mail_visitor(visitor))
	elseif call.does == "invitations.Invited.answer" then
		walks.Invited(call.on, visitor)
		call_observer.walk_result(walk_calendar_Event)(call.result, visitor)
	elseif call.does == "invitations.EventCancellation.accept" then
		walks.EventCancellation(call.on, visitor)
		call_observer.walk_result(walk_calendar_Event)(call.result, visitor)
	elseif call.does == "invitations.Answered.accept" then
		walks.Answered(call.on, visitor)
		call_observer.walk_result(walk_calendar_Event)(call.result, visitor)
	elseif call.does == "invitations.Invitations.read" then
		walks.Invitations(call.on, visitor)
		walk_mail_MailContent(call.given, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(call_observer.walk_list(walks.Invitation)))(call.result, visitor)
	else
		walks.Invitations(call.on, visitor)
		walk_calendar_Event(call.given, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "calendar.Series.change_all" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Series.change_from_here" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Series.repeat_differently" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Series.remove_all" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Series.remove_from_here" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Series.answer_all" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Event.change" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Event.remove" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Event.answer" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Calendar.list_events" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Calendar.find_one" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Calendar.add_event" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Calendar.subscribe_to_changes" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		return calendar_observer.to_text(call)
	elseif call.does == "calendar.CalendarAccount.add_calendar" then
		return calendar_observer.to_text(call)
	elseif call.does == "property.UnreadText.read" then
		return property_observer.to_text(call)
	elseif call.does == "mail.Attachment.read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unread" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_flagged" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.mark_as_unflagged" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.set_labels" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.move_to" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.move_to_trash" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mail.remove_for_good" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Draft.read" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Draft.replace" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.list_mails" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.find_one" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.find_one_by_message_id" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.follow_new_mails" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.find_items" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.add_draft" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.add_sent_mail" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.rename" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.Mailbox.remove_with_all_mails" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.MailAccount.list_mailboxes" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.MailAccount.add_mailbox" then
		return mail_observer.to_text(call)
	elseif call.does == "mail.MailSender.send_mail" then
		return mail_observer.to_text(call)
	elseif call.does == "invitations.Invited.answer" then
		return texts.Invited(call.on) .. ": answer(" .. calendar_observer.texts.Answer(call.given) .. ")" .. call_observer.create_result_formatter(calendar_observer.texts.Event)(call.result)
	elseif call.does == "invitations.EventCancellation.accept" then
		return texts.EventCancellation(call.on) .. ": accept()" .. call_observer.create_result_formatter(calendar_observer.texts.Event)(call.result)
	elseif call.does == "invitations.Answered.accept" then
		return texts.Answered(call.on) .. ": accept()" .. call_observer.create_result_formatter(calendar_observer.texts.Event)(call.result)
	elseif call.does == "invitations.Invitations.read" then
		return texts.Invitations(call.on) .. ": read(" .. mail_observer.texts.MailContent(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.create_list_formatter(texts.Invitation)))(call.result)
	else
		return texts.Invitations(call.on) .. ": invite(" .. calendar_observer.texts.Event(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(mail_observer.texts.FailedRecipient))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
