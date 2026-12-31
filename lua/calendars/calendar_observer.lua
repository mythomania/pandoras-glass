-- From lua/calendars/calendar.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local calendar = require("calendars.calendar")
local results = require("results")
local call_observer = require("call_observer")
local days = require("times.days")
local days_observer = require("times.days_observer")
local recurrence = require("times.recurrence")
local recurrence_observer = require("times.recurrence_observer")

--: Place = OneOf("Event.icalendar", "Event.notes", "Event.place", "Event.title", "EventChanges.notes", "EventChanges.place", "EventChanges.title", "NewEvent.notes", "NewEvent.place", "NewEvent.title")
--: EventChanges = { title = Optional(call_observer.ObservedContent), when = Optional(calendar.When), place = Optional(call_observer.ObservedContent), notes = Optional(call_observer.ObservedContent), link = Optional(String), labels = Optional(List(String)), is_busy = Optional(Boolean), is_canceled = Optional(Boolean), guests = Optional(List(calendar.Invited)), reminders = Optional(List(calendar.Reminder)) }
--: Event = { key = String, icalendar = Optional(call_observer.ObservedContent), title = call_observer.ObservedContent, when = calendar.When, place = call_observer.ObservedContent, notes = call_observer.ObservedContent, link = String, labels = List(String), is_busy = Boolean, is_canceled = Boolean, guests = List(calendar.Guest), organizer = Optional(calendar.Guest), reminders = List(calendar.Reminder), series = Optional(calendar.Series), change = Optional(Function({ calendar.EventChanges, results.ResultCallback(calendar.Event) }, { results.Operation })), remove = Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })), answer = Optional(Function({ calendar.Answer, results.ResultCallback(calendar.Event) }, { results.Operation })) }
--: NewEvent = { title = call_observer.ObservedContent, when = calendar.When, place = call_observer.ObservedContent, notes = call_observer.ObservedContent, link = String, labels = List(String), is_busy = Boolean, guests = List(calendar.Invited), reminders = List(calendar.Reminder), repeats = Optional(recurrence.RecurrenceRule) }
--: EventAdded = { discriminator = "added", event = Event }
--: EventChanged = { discriminator = "changed", event = Event }
--: EventRemoved = { discriminator = "removed", event = Event }
--: EventHappening = OneOf(EventAdded, EventChanged, EventRemoved)
--: Series_change_all = { does = "calendar.Series.change_all", on = calendar.Series, given = EventChanges, result = Optional(results.Result(Event)) }
--: Series_change_from_here = { does = "calendar.Series.change_from_here", on = calendar.Series, given = EventChanges, result = Optional(results.Result(Event)) }
--: Series_repeat_differently = { does = "calendar.Series.repeat_differently", on = calendar.Series, given = recurrence.RecurrenceRule, result = Optional(results.Result(Event)) }
--: Series_remove_all = { does = "calendar.Series.remove_all", on = calendar.Series, result = Optional(results.Result(results.NoValue)) }
--: Series_remove_from_here = { does = "calendar.Series.remove_from_here", on = calendar.Series, result = Optional(results.Result(results.NoValue)) }
--: Series_answer_all = { does = "calendar.Series.answer_all", on = calendar.Series, given = calendar.Answer, result = Optional(results.Result(Event)) }
--: Event_change = { does = "calendar.Event.change", on = Event, given = EventChanges, result = Optional(results.Result(Event)) }
--: Event_remove = { does = "calendar.Event.remove", on = Event, result = Optional(results.Result(results.NoValue)) }
--: Event_answer = { does = "calendar.Event.answer", on = Event, given = calendar.Answer, result = Optional(results.Result(Event)) }
--: Calendar_list_events = { does = "calendar.Calendar.list_events", on = calendar.Calendar, given = calendar.Period, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(Event)))) }
--: Calendar_find_one = { does = "calendar.Calendar.find_one", on = calendar.Calendar, given = String, result = Optional(results.Result(Optional(Event))) }
--: Calendar_add_event = { does = "calendar.Calendar.add_event", on = calendar.Calendar, given = NewEvent, result = Optional(results.Result(Event)) }
--: Calendar_subscribe_to_changes = { does = "calendar.Calendar.subscribe_to_changes", on = calendar.Calendar, heard = Optional(call_observer.SubscriptionEvent(EventHappening)) }
--: Calendar_remove_with_all_events = { does = "calendar.Calendar.remove_with_all_events", on = calendar.Calendar, result = Optional(results.Result(results.NoValue)) }
--: CalendarAccount_list_calendars = { does = "calendar.CalendarAccount.list_calendars", on = calendar.CalendarAccount, result = Optional(results.Result(List(calendar.Calendar))) }
--: CalendarAccount_add_calendar = { does = "calendar.CalendarAccount.add_calendar", on = calendar.CalendarAccount, given = String, result = Optional(results.Result(calendar.Calendar)) }
--: Call = OneOf(Series_change_all, Series_change_from_here, Series_repeat_differently, Series_remove_all, Series_remove_from_here, Series_answer_all, Event_change, Event_remove, Event_answer, Calendar_list_events, Calendar_find_one, Calendar_add_event, Calendar_subscribe_to_changes, Calendar_remove_with_all_events, CalendarAccount_list_calendars, CalendarAccount_add_calendar)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Series = Optional(Function({ calendar.Series }, {})), Event = Optional(Function({ Event }, {})), Calendar = Optional(Function({ calendar.Calendar }, {})), CalendarAccount = Optional(Function({ calendar.CalendarAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Series_originals = weak_map() --: is(Series_originals, Map(calendar.Series, calendar.Series))
local Event_originals = weak_map() --: is(Event_originals, Map(calendar.Event, calendar.Event))
local Calendar_originals = weak_map() --: is(Calendar_originals, Map(calendar.Calendar, calendar.Calendar))
local CalendarAccount_originals = weak_map() --: is(CalendarAccount_originals, Map(calendar.CalendarAccount, calendar.CalendarAccount))
local Event_whole = weak_map() --: is(Event_whole, Map(Event, calendar.Event))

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
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(days.Day, days.Day))
	return days_observer.kinds.Day(days_watcher(watcher))
end

local function recurrence_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(recurrence_observer.Watcher)
	return {  }
end
local function kind_recurrence_RecurrenceRule(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(recurrence.RecurrenceRule, recurrence.RecurrenceRule))
	return recurrence_observer.kinds.RecurrenceRule(recurrence_watcher(watcher))
end

function kinds.OnDays(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.OnDays, calendar.OnDays))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.OnDays(value)
	--: is(value, calendar.OnDays)
	--: returns(String)
	return call_observer.format_record("OnDays", call_observer.format_field("first_day", days_observer.texts.Day(value.first_day)) .. call_observer.format_field("last_day", days_observer.texts.Day(value.last_day)))
end

function kinds.AtTimes(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.AtTimes, calendar.AtTimes))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.AtTimes(value)
	--: is(value, calendar.AtTimes)
	--: returns(String)
	return call_observer.format_record("AtTimes", call_observer.format_field("from_unix_seconds", call_observer.text_from_number(value.from_unix_seconds)) .. call_observer.format_field("to_unix_seconds", call_observer.text_from_number(value.to_unix_seconds)) .. call_observer.format_field("zone_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.zone_name)))
end

function kinds.ByTheWall(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.ByTheWall, calendar.ByTheWall))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ByTheWall(value)
	--: is(value, calendar.ByTheWall)
	--: returns(String)
	return call_observer.format_record("ByTheWall", call_observer.format_field("from_clock", call_observer.text_from_number(value.from_clock)) .. call_observer.format_field("to_clock", call_observer.text_from_number(value.to_clock)))
end

function kinds.When(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.When, calendar.When))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.When(value)
	--: is(value, calendar.When)
	--: returns(String)
		if value.discriminator == "days" then return texts.OnDays(value)
		elseif value.discriminator == "times" then return texts.AtTimes(value)
		else return texts.ByTheWall(value) end
end

function kinds.Answer(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Answer, calendar.Answer))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Answer(value)
	--: is(value, calendar.Answer)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Guest(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Guest, calendar.Guest))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Guest(value)
	--: is(value, calendar.Guest)
	--: returns(String)
	return call_observer.format_record("Guest", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("address", call_observer.quote_text(value.address)) .. call_observer.format_field("answer", texts.Answer(value.answer)) .. call_observer.format_field("is_needed", call_observer.text_from_boolean(value.is_needed)) .. call_observer.format_field("is_me", call_observer.text_from_boolean(value.is_me)))
end

function kinds.Invited(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Invited, calendar.Invited))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Invited(value)
	--: is(value, calendar.Invited)
	--: returns(String)
	return call_observer.format_record("Invited", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("address", call_observer.quote_text(value.address)) .. call_observer.format_field("is_needed", call_observer.text_from_boolean(value.is_needed)))
end

function kinds.Reminder(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Reminder, calendar.Reminder))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Reminder(value)
	--: is(value, calendar.Reminder)
	--: returns(String)
	return call_observer.format_record("Reminder", call_observer.format_field("seconds_before", call_observer.text_from_number(value.seconds_before)))
end

function kinds.EventChanges(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.EventChanges, EventChanges))
	local function create_observed_value(value)
		--: is(value, calendar.EventChanges)
		--: returns(EventChanges)
		local own = { title = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "EventChanges.title"))).create_observed_value(value.title), when = value.when, place = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "EventChanges.place"))).create_observed_value(value.place), notes = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "EventChanges.notes"))).create_observed_value(value.notes), link = value.link, labels = value.labels, is_busy = value.is_busy, is_canceled = value.is_canceled, guests = value.guests, reminders = value.reminders } --: is(own, EventChanges)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.EventChanges(value)
	--: is(value, EventChanges)
	--: returns(String)
	return call_observer.format_record("EventChanges", call_observer.format_field("title", call_observer.create_optional_formatter(call_observer.text_from_content)(value.title)) .. call_observer.format_field("when", call_observer.create_optional_formatter(texts.When)(value.when)) .. call_observer.format_field("place", call_observer.create_optional_formatter(call_observer.text_from_content)(value.place)) .. call_observer.format_field("notes", call_observer.create_optional_formatter(call_observer.text_from_content)(value.notes)) .. call_observer.format_field("link", call_observer.create_optional_formatter(call_observer.quote_text)(value.link)) .. call_observer.format_field("labels", call_observer.create_optional_formatter(call_observer.create_list_formatter(call_observer.quote_text))(value.labels)) .. call_observer.format_field("is_busy", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_busy)) .. call_observer.format_field("is_canceled", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_canceled)) .. call_observer.format_field("guests", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.Invited))(value.guests)) .. call_observer.format_field("reminders", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.Reminder))(value.reminders)))
end

function kinds.Series(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Series, calendar.Series))
	local function unwrap(value)
		--: is(value, calendar.Series)
		--: returns(calendar.Series)
		return Series_originals[value] or value
	end
	local function wrap(value)
		--: is(value, calendar.Series)
		--: returns(calendar.Series)
		local own_change_all = value.change_all
		local own_change_from_here = value.change_from_here
		local own_repeat_differently = value.repeat_differently
		local own_remove_all = value.remove_all
		local own_remove_from_here = value.remove_from_here
		local own_answer_all = value.answer_all
		local kept = {} --: is(kept, List(calendar.Series))
		local function on() return kept[1] or value end
		local wrapped = {
			repeats = value.repeats,
			extra_clocks = value.extra_clocks,
			left_out_clocks = value.left_out_clocks,
			change_all = function(given, told)
			local given_noted = kinds.EventChanges(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_all(kinds.EventChanges(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.change_all", on = on(), given = given_noted, result = result } --: is(call, Series_change_all)
				return call
			end)(told)
		end,
			change_from_here = function(given, told)
			local given_noted = kinds.EventChanges(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_from_here(kinds.EventChanges(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.change_from_here", on = on(), given = given_noted, result = result } --: is(call, Series_change_from_here)
				return call
			end)(told)
		end,
			repeat_differently = function(given, told)
			local given_noted = kind_recurrence_RecurrenceRule(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_repeat_differently(kind_recurrence_RecurrenceRule(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.repeat_differently", on = on(), given = given_noted, result = result } --: is(call, Series_repeat_differently)
				return call
			end)(told)
		end,
			remove_all = call_observer.wrap_async_function(own_remove_all, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "calendar.Series.remove_all", on = on(), result = result } --: is(call, Series_remove_all)
				return call
			end),
			remove_from_here = call_observer.wrap_async_function(own_remove_from_here, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "calendar.Series.remove_from_here", on = on(), result = result } --: is(call, Series_remove_from_here)
				return call
			end),
			answer_all = own_answer_all and function(given, told)
			local given_noted = kinds.Answer(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_answer_all(kinds.Answer(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.answer_all", on = on(), given = given_noted, result = result } --: is(call, Series_answer_all)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, calendar.Series)
		kept[1] = wrapped
		Series_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Series(value)
	--: is(value, calendar.Series)
	--: returns(String)
	return call_observer.format_record("Series", call_observer.format_field("repeats", call_observer.create_optional_formatter(recurrence_observer.texts.RecurrenceRule)(value.repeats)) .. call_observer.format_field("extra_clocks", call_observer.create_list_formatter(call_observer.text_from_number)(value.extra_clocks)) .. call_observer.format_field("left_out_clocks", call_observer.create_list_formatter(call_observer.text_from_number)(value.left_out_clocks)))
end
function walks.Series(value, visitor)
	--: is(value, calendar.Series)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Series
	if take then take(value) end
end

function kinds.Event(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Event, Event))
	local function create_observed_value(value)
		--: is(value, calendar.Event)
		--: returns(Event)
		local own = { key = value.key, icalendar = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Event.icalendar"))).create_observed_value(value.icalendar), title = call_observer.create_content_wrapper(keeps(watcher, "Event.title")).create_observed_value(value.title), when = value.when, place = call_observer.create_content_wrapper(keeps(watcher, "Event.place")).create_observed_value(value.place), notes = call_observer.create_content_wrapper(keeps(watcher, "Event.notes")).create_observed_value(value.notes), link = value.link, labels = value.labels, is_busy = value.is_busy, is_canceled = value.is_canceled, guests = value.guests, organizer = value.organizer, reminders = value.reminders, series = value.series, change = value.change, remove = value.remove, answer = value.answer } --: is(own, Event)
		if keeps(watcher, "Event.icalendar") and keeps(watcher, "Event.notes") and keeps(watcher, "Event.place") and keeps(watcher, "Event.title") then Event_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, calendar.Event)
		--: returns(calendar.Event)
		return Event_originals[value] or value
	end
	local function wrap(value)
		--: is(value, calendar.Event)
		--: returns(calendar.Event)
		local own_change = value.change
		local own_remove = value.remove
		local own_answer = value.answer
		local kept = {} --: is(kept, List(calendar.Event))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			key = value.key,
			icalendar = value.icalendar,
			title = value.title,
			when = value.when,
			place = value.place,
			notes = value.notes,
			link = value.link,
			labels = value.labels,
			is_busy = value.is_busy,
			is_canceled = value.is_canceled,
			guests = value.guests,
			organizer = value.organizer,
			reminders = value.reminders,
			series = call_observer.create_optional_wrapper(kinds.Series(watcher)).wrap(value.series),
			change = own_change and function(given, told)
			local given_noted = kinds.EventChanges(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(kinds.EventChanges(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Event.change", on = on(), given = given_noted, result = result } --: is(call, Event_change)
				return call
			end)(told)
		end or nil,
			remove = own_remove and call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "calendar.Event.remove", on = on(), result = result } --: is(call, Event_remove)
				return call
			end) or nil,
			answer = own_answer and function(given, told)
			local given_noted = kinds.Answer(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_answer(kinds.Answer(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Event.answer", on = on(), given = given_noted, result = result } --: is(call, Event_answer)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, calendar.Event)
		kept[1] = wrapped
		Event_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Event(value)
	--: is(value, Event)
	--: returns(String)
	return call_observer.format_record("Event", call_observer.format_field("key", call_observer.quote_text(value.key)) .. call_observer.format_field("icalendar", call_observer.create_optional_formatter(call_observer.text_from_content)(value.icalendar)) .. call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("when", texts.When(value.when)) .. call_observer.format_field("place", call_observer.text_from_content(value.place)) .. call_observer.format_field("notes", call_observer.text_from_content(value.notes)) .. call_observer.format_field("link", call_observer.quote_text(value.link)) .. call_observer.format_field("labels", call_observer.create_list_formatter(call_observer.quote_text)(value.labels)) .. call_observer.format_field("is_busy", call_observer.text_from_boolean(value.is_busy)) .. call_observer.format_field("is_canceled", call_observer.text_from_boolean(value.is_canceled)) .. call_observer.format_field("guests", call_observer.create_list_formatter(texts.Guest)(value.guests)) .. call_observer.format_field("organizer", call_observer.create_optional_formatter(texts.Guest)(value.organizer)) .. call_observer.format_field("reminders", call_observer.create_list_formatter(texts.Reminder)(value.reminders)) .. call_observer.format_field("series", call_observer.create_optional_formatter(texts.Series)(value.series)))
end
function walks.Event(value, visitor)
	--: is(value, Event)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Event
	if take then take(value) end
	call_observer.walk_optional(walks.Series)(value.series, visitor)
end

function kinds.NewEvent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.NewEvent, NewEvent))
	local function create_observed_value(value)
		--: is(value, calendar.NewEvent)
		--: returns(NewEvent)
		local own = { title = call_observer.create_content_wrapper(keeps(watcher, "NewEvent.title")).create_observed_value(value.title), when = value.when, place = call_observer.create_content_wrapper(keeps(watcher, "NewEvent.place")).create_observed_value(value.place), notes = call_observer.create_content_wrapper(keeps(watcher, "NewEvent.notes")).create_observed_value(value.notes), link = value.link, labels = value.labels, is_busy = value.is_busy, guests = value.guests, reminders = value.reminders, repeats = value.repeats } --: is(own, NewEvent)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewEvent(value)
	--: is(value, NewEvent)
	--: returns(String)
	return call_observer.format_record("NewEvent", call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("when", texts.When(value.when)) .. call_observer.format_field("place", call_observer.text_from_content(value.place)) .. call_observer.format_field("notes", call_observer.text_from_content(value.notes)) .. call_observer.format_field("link", call_observer.quote_text(value.link)) .. call_observer.format_field("labels", call_observer.create_list_formatter(call_observer.quote_text)(value.labels)) .. call_observer.format_field("is_busy", call_observer.text_from_boolean(value.is_busy)) .. call_observer.format_field("guests", call_observer.create_list_formatter(texts.Invited)(value.guests)) .. call_observer.format_field("reminders", call_observer.create_list_formatter(texts.Reminder)(value.reminders)) .. call_observer.format_field("repeats", call_observer.create_optional_formatter(recurrence_observer.texts.RecurrenceRule)(value.repeats)))
end

function kinds.Period(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Period, calendar.Period))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Period(value)
	--: is(value, calendar.Period)
	--: returns(String)
	return call_observer.format_record("Period", call_observer.format_field("from_unix_seconds", call_observer.text_from_number(value.from_unix_seconds)) .. call_observer.format_field("before_unix_seconds", call_observer.text_from_number(value.before_unix_seconds)))
end

function kinds.EventAdded(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.EventAdded, EventAdded))
	local function create_observed_value(value)
		--: is(value, calendar.EventAdded)
		--: returns(EventAdded)
		local own = { discriminator = "added", event = kinds.Event(watcher).create_observed_value(value.event) } --: is(own, EventAdded)
		return own
	end
	local function unwrap(value)
		--: is(value, calendar.EventAdded)
		--: returns(calendar.EventAdded)
		return { discriminator = "added", event = kinds.Event(watcher).unwrap(value.event) }
	end
	local function wrap(value)
		--: is(value, calendar.EventAdded)
		--: returns(calendar.EventAdded)
		return {
			discriminator = "added",
			event = kinds.Event(watcher).wrap(value.event),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.EventAdded(value)
	--: is(value, EventAdded)
	--: returns(String)
	return call_observer.format_record("EventAdded", call_observer.format_field("event", texts.Event(value.event)))
end
function walks.EventAdded(value, visitor)
	--: is(value, EventAdded)
	--: is(visitor, Visitor)
	--: returns()
	walks.Event(value.event, visitor)
end

function kinds.EventChanged(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.EventChanged, EventChanged))
	local function create_observed_value(value)
		--: is(value, calendar.EventChanged)
		--: returns(EventChanged)
		local own = { discriminator = "changed", event = kinds.Event(watcher).create_observed_value(value.event) } --: is(own, EventChanged)
		return own
	end
	local function unwrap(value)
		--: is(value, calendar.EventChanged)
		--: returns(calendar.EventChanged)
		return { discriminator = "changed", event = kinds.Event(watcher).unwrap(value.event) }
	end
	local function wrap(value)
		--: is(value, calendar.EventChanged)
		--: returns(calendar.EventChanged)
		return {
			discriminator = "changed",
			event = kinds.Event(watcher).wrap(value.event),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.EventChanged(value)
	--: is(value, EventChanged)
	--: returns(String)
	return call_observer.format_record("EventChanged", call_observer.format_field("event", texts.Event(value.event)))
end
function walks.EventChanged(value, visitor)
	--: is(value, EventChanged)
	--: is(visitor, Visitor)
	--: returns()
	walks.Event(value.event, visitor)
end

function kinds.EventRemoved(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.EventRemoved, EventRemoved))
	local function create_observed_value(value)
		--: is(value, calendar.EventRemoved)
		--: returns(EventRemoved)
		local own = { discriminator = "removed", event = kinds.Event(watcher).create_observed_value(value.event) } --: is(own, EventRemoved)
		return own
	end
	local function unwrap(value)
		--: is(value, calendar.EventRemoved)
		--: returns(calendar.EventRemoved)
		return { discriminator = "removed", event = kinds.Event(watcher).unwrap(value.event) }
	end
	local function wrap(value)
		--: is(value, calendar.EventRemoved)
		--: returns(calendar.EventRemoved)
		return {
			discriminator = "removed",
			event = kinds.Event(watcher).wrap(value.event),
		}
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.EventRemoved(value)
	--: is(value, EventRemoved)
	--: returns(String)
	return call_observer.format_record("EventRemoved", call_observer.format_field("event", texts.Event(value.event)))
end
function walks.EventRemoved(value, visitor)
	--: is(value, EventRemoved)
	--: is(visitor, Visitor)
	--: returns()
	walks.Event(value.event, visitor)
end

function kinds.EventHappening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.EventHappening, EventHappening))
	local function create_observed_value(value)
		--: is(value, calendar.EventHappening)
		--: returns(EventHappening)
		if value.discriminator == "added" then return kinds.EventAdded(watcher).create_observed_value(value)
		elseif value.discriminator == "changed" then return kinds.EventChanged(watcher).create_observed_value(value)
		else return kinds.EventRemoved(watcher).create_observed_value(value) end
	end
	local function unwrap(value)
		--: is(value, calendar.EventHappening)
		--: returns(calendar.EventHappening)
		if value.discriminator == "added" then return kinds.EventAdded(watcher).unwrap(value)
		elseif value.discriminator == "changed" then return kinds.EventChanged(watcher).unwrap(value)
		else return kinds.EventRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, calendar.EventHappening)
		--: returns(calendar.EventHappening)
		if value.discriminator == "added" then return kinds.EventAdded(watcher).wrap(value)
		elseif value.discriminator == "changed" then return kinds.EventChanged(watcher).wrap(value)
		else return kinds.EventRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.EventHappening(value)
	--: is(value, EventHappening)
	--: returns(String)
		if value.discriminator == "added" then return texts.EventAdded(value)
		elseif value.discriminator == "changed" then return texts.EventChanged(value)
		else return texts.EventRemoved(value) end
end
function walks.EventHappening(value, visitor)
	--: is(value, EventHappening)
	--: is(visitor, Visitor)
	--: returns()
		if value.discriminator == "added" then walks.EventAdded(value, visitor)
		elseif value.discriminator == "changed" then walks.EventChanged(value, visitor)
		else walks.EventRemoved(value, visitor) end
end

function kinds.Calendar(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Calendar, calendar.Calendar))
	local function unwrap(value)
		--: is(value, calendar.Calendar)
		--: returns(calendar.Calendar)
		return Calendar_originals[value] or value
	end
	local function wrap(value)
		--: is(value, calendar.Calendar)
		--: returns(calendar.Calendar)
		local own_list_events = value.list_events
		local own_find_one = value.find_one
		local own_add_event = value.add_event
		local own_subscribe_to_changes = value.subscribe_to_changes
		local own_remove_with_all_events = value.remove_with_all_events
		local kept = {} --: is(kept, List(calendar.Calendar))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_events = function(given, told)
			local given_noted = kinds.Period(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_list_events(kinds.Period(watcher).unwrap(given), own_told) end, call_observer.create_with_data_losses_wrapper(call_observer.create_list_wrapper(kinds.Event(watcher))), watcher.began, function(result)
				local call = { does = "calendar.Calendar.list_events", on = on(), given = given_noted, result = result } --: is(call, Calendar_list_events)
				return call
			end)(told)
		end,
			find_one = function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_one(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.create_optional_wrapper(kinds.Event(watcher)), watcher.began, function(result)
				local call = { does = "calendar.Calendar.find_one", on = on(), given = given_noted, result = result } --: is(call, Calendar_find_one)
				return call
			end)(told)
		end,
			add_event = own_add_event and function(given, told)
			local given_noted = kinds.NewEvent(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_event(kinds.NewEvent(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Calendar.add_event", on = on(), given = given_noted, result = result } --: is(call, Calendar_add_event)
				return call
			end)(told)
		end or nil,
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, kinds.EventHappening(watcher), watcher.began, function(heard)
				local call = { does = "calendar.Calendar.subscribe_to_changes", on = on(), heard = heard } --: is(call, Calendar_subscribe_to_changes)
				return call
			end) or nil,
			remove_with_all_events = own_remove_with_all_events and call_observer.wrap_async_function(own_remove_with_all_events, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "calendar.Calendar.remove_with_all_events", on = on(), result = result } --: is(call, Calendar_remove_with_all_events)
				return call
			end) or nil,
		} --: is(wrapped, calendar.Calendar)
		kept[1] = wrapped
		Calendar_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Calendar(value)
	--: is(value, calendar.Calendar)
	--: returns(String)
	return call_observer.format_record("Calendar", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.Calendar(value, visitor)
	--: is(value, calendar.Calendar)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Calendar
	if take then take(value) end
end

function kinds.CalendarAccount(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.CalendarAccount, calendar.CalendarAccount))
	local function unwrap(value)
		--: is(value, calendar.CalendarAccount)
		--: returns(calendar.CalendarAccount)
		return CalendarAccount_originals[value] or value
	end
	local function wrap(value)
		--: is(value, calendar.CalendarAccount)
		--: returns(calendar.CalendarAccount)
		local own_list_calendars = value.list_calendars
		local own_add_calendar = value.add_calendar
		local kept = {} --: is(kept, List(calendar.CalendarAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_calendars = call_observer.wrap_async_function(own_list_calendars, call_observer.create_list_wrapper(kinds.Calendar(watcher)), watcher.began, function(result)
				local call = { does = "calendar.CalendarAccount.list_calendars", on = on(), result = result } --: is(call, CalendarAccount_list_calendars)
				return call
			end),
			add_calendar = own_add_calendar and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_add_calendar(call_observer.text_wrapper.unwrap(given), own_told) end, kinds.Calendar(watcher), watcher.began, function(result)
				local call = { does = "calendar.CalendarAccount.add_calendar", on = on(), given = given_noted, result = result } --: is(call, CalendarAccount_add_calendar)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, calendar.CalendarAccount)
		kept[1] = wrapped
		CalendarAccount_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.CalendarAccount(_)
	--: is(_, calendar.CalendarAccount)
	--: returns(String)
	return "CalendarAccount"
end
function walks.CalendarAccount(value, visitor)
	--: is(value, calendar.CalendarAccount)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.CalendarAccount
	if take then take(value) end
end

function kinds.Free(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(calendar.Free, calendar.Free))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Free(value)
	--: is(value, calendar.Free)
	--: returns(String)
	return call_observer.format_record("Free", call_observer.format_field("from_unix_seconds", call_observer.text_from_number(value.from_unix_seconds)) .. call_observer.format_field("to_unix_seconds", call_observer.text_from_number(value.to_unix_seconds)))
end

function M.Series(value, watcher)
	--: is(value, calendar.Series)
	--: is(watcher, Watcher)
	--: returns(calendar.Series)
	return kinds.Series(watcher).wrap(value)
end

function M.Event(value, watcher)
	--: is(value, calendar.Event)
	--: is(watcher, Watcher)
	--: returns(calendar.Event)
	return kinds.Event(watcher).wrap(value)
end

function M.Calendar(value, watcher)
	--: is(value, calendar.Calendar)
	--: is(watcher, Watcher)
	--: returns(calendar.Calendar)
	return kinds.Calendar(watcher).wrap(value)
end

function M.CalendarAccount(value, watcher)
	--: is(value, calendar.CalendarAccount)
	--: is(watcher, Watcher)
	--: returns(calendar.CalendarAccount)
	return kinds.CalendarAccount(watcher).wrap(value)
end

function M.whole_Event(value)
	--: is(value, Event)
	--: returns(Optional(calendar.Event))
	return Event_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "calendar.Series.change_all" then
		walks.Series(call.on, visitor)
		call_observer.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Series.change_from_here" then
		walks.Series(call.on, visitor)
		call_observer.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Series.repeat_differently" then
		walks.Series(call.on, visitor)
		call_observer.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Series.remove_all" then
		walks.Series(call.on, visitor)
	elseif call.does == "calendar.Series.remove_from_here" then
		walks.Series(call.on, visitor)
	elseif call.does == "calendar.Series.answer_all" then
		walks.Series(call.on, visitor)
		call_observer.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Event.change" then
		walks.Event(call.on, visitor)
		call_observer.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Event.remove" then
		walks.Event(call.on, visitor)
	elseif call.does == "calendar.Event.answer" then
		walks.Event(call.on, visitor)
		call_observer.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Calendar.list_events" then
		walks.Calendar(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(call_observer.walk_list(walks.Event)))(call.result, visitor)
	elseif call.does == "calendar.Calendar.find_one" then
		walks.Calendar(call.on, visitor)
		call_observer.walk_result(call_observer.walk_optional(walks.Event))(call.result, visitor)
	elseif call.does == "calendar.Calendar.add_event" then
		walks.Calendar(call.on, visitor)
		call_observer.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Calendar.subscribe_to_changes" then
		walks.Calendar(call.on, visitor)
		call_observer.walk_subscription_event(walks.EventHappening)(call.heard, visitor)
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		walks.Calendar(call.on, visitor)
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		walks.CalendarAccount(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Calendar))(call.result, visitor)
	else
		walks.CalendarAccount(call.on, visitor)
		call_observer.walk_result(walks.Calendar)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "calendar.Series.change_all" then
		return texts.Series(call.on) .. ": change_all(" .. texts.EventChanges(call.given) .. ")" .. call_observer.create_result_formatter(texts.Event)(call.result)
	elseif call.does == "calendar.Series.change_from_here" then
		return texts.Series(call.on) .. ": change_from_here(" .. texts.EventChanges(call.given) .. ")" .. call_observer.create_result_formatter(texts.Event)(call.result)
	elseif call.does == "calendar.Series.repeat_differently" then
		return texts.Series(call.on) .. ": repeat_differently(" .. recurrence_observer.texts.RecurrenceRule(call.given) .. ")" .. call_observer.create_result_formatter(texts.Event)(call.result)
	elseif call.does == "calendar.Series.remove_all" then
		return texts.Series(call.on) .. ": remove_all()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "calendar.Series.remove_from_here" then
		return texts.Series(call.on) .. ": remove_from_here()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "calendar.Series.answer_all" then
		return texts.Series(call.on) .. ": answer_all(" .. texts.Answer(call.given) .. ")" .. call_observer.create_result_formatter(texts.Event)(call.result)
	elseif call.does == "calendar.Event.change" then
		return texts.Event(call.on) .. ": change(" .. texts.EventChanges(call.given) .. ")" .. call_observer.create_result_formatter(texts.Event)(call.result)
	elseif call.does == "calendar.Event.remove" then
		return texts.Event(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "calendar.Event.answer" then
		return texts.Event(call.on) .. ": answer(" .. texts.Answer(call.given) .. ")" .. call_observer.create_result_formatter(texts.Event)(call.result)
	elseif call.does == "calendar.Calendar.list_events" then
		return texts.Calendar(call.on) .. ": list_events(" .. texts.Period(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.create_list_formatter(texts.Event)))(call.result)
	elseif call.does == "calendar.Calendar.find_one" then
		return texts.Calendar(call.on) .. ": find_one(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_optional_formatter(texts.Event))(call.result)
	elseif call.does == "calendar.Calendar.add_event" then
		return texts.Calendar(call.on) .. ": add_event(" .. texts.NewEvent(call.given) .. ")" .. call_observer.create_result_formatter(texts.Event)(call.result)
	elseif call.does == "calendar.Calendar.subscribe_to_changes" then
		return texts.Calendar(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.EventHappening)(call.heard)
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		return texts.Calendar(call.on) .. ": remove_with_all_events()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		return texts.CalendarAccount(call.on) .. ": list_calendars()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Calendar))(call.result)
	else
		return texts.CalendarAccount(call.on) .. ": add_calendar(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(texts.Calendar)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
