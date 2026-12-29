-- From lua/calendars/calendar.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local calendar = require("calendars.calendar")
local results = require("results")
local watching = require("watching")
local days = require("times.days")
local days_watched = require("times.days_watched")
local repeats = require("times.repeats")
local repeats_watched = require("times.repeats_watched")

--: Place = OneOf("Event.icalendar", "Event.notes", "Event.place", "Event.title", "EventChanges.notes", "EventChanges.place", "EventChanges.title", "NewEvent.notes", "NewEvent.place", "NewEvent.title")
--: EventChanges = { title = Optional(watching.Content), when = Optional(calendar.When), place = Optional(watching.Content), notes = Optional(watching.Content), link = Optional(String), labels = Optional(List(String)), is_busy = Optional(Boolean), is_canceled = Optional(Boolean), guests = Optional(List(calendar.Invited)), reminders = Optional(List(calendar.Reminder)) }
--: Event = { key = String, icalendar = Optional(watching.Content), title = watching.Content, when = calendar.When, place = watching.Content, notes = watching.Content, link = String, labels = List(String), is_busy = Boolean, is_canceled = Boolean, guests = List(calendar.Guest), organizer = Optional(calendar.Guest), reminders = List(calendar.Reminder), series = Optional(calendar.Series), change = Optional(Function({ calendar.EventChanges, results.Told(calendar.Event) }, { results.Running })), remove = Optional(Function({ results.Told(results.Nothing) }, { results.Running })), answer = Optional(Function({ calendar.Answer, results.Told(calendar.Event) }, { results.Running })) }
--: NewEvent = { title = watching.Content, when = calendar.When, place = watching.Content, notes = watching.Content, link = String, labels = List(String), is_busy = Boolean, guests = List(calendar.Invited), reminders = List(calendar.Reminder), repeats = Optional(repeats.Repeats) }
--: EventAdded = { is = "added", event = Event }
--: EventChanged = { is = "changed", event = Event }
--: EventRemoved = { is = "removed", event = Event }
--: EventHappening = OneOf(EventAdded, EventChanged, EventRemoved)
--: Series_change_all = { does = "calendar.Series.change_all", on = calendar.Series, given = EventChanges, result = Optional(results.Result(Event)) }
--: Series_change_from_here = { does = "calendar.Series.change_from_here", on = calendar.Series, given = EventChanges, result = Optional(results.Result(Event)) }
--: Series_repeat_differently = { does = "calendar.Series.repeat_differently", on = calendar.Series, given = repeats.Repeats, result = Optional(results.Result(Event)) }
--: Series_remove_all = { does = "calendar.Series.remove_all", on = calendar.Series, result = Optional(results.Result(results.Nothing)) }
--: Series_remove_from_here = { does = "calendar.Series.remove_from_here", on = calendar.Series, result = Optional(results.Result(results.Nothing)) }
--: Series_answer_all = { does = "calendar.Series.answer_all", on = calendar.Series, given = calendar.Answer, result = Optional(results.Result(Event)) }
--: Event_change = { does = "calendar.Event.change", on = Event, given = EventChanges, result = Optional(results.Result(Event)) }
--: Event_remove = { does = "calendar.Event.remove", on = Event, result = Optional(results.Result(results.Nothing)) }
--: Event_answer = { does = "calendar.Event.answer", on = Event, given = calendar.Answer, result = Optional(results.Result(Event)) }
--: Calendar_list_events = { does = "calendar.Calendar.list_events", on = calendar.Calendar, given = calendar.Period, result = Optional(results.Result(watching.SeenWithLosses(List(Event)))) }
--: Calendar_find_one = { does = "calendar.Calendar.find_one", on = calendar.Calendar, given = String, result = Optional(results.Result(Optional(Event))) }
--: Calendar_add_event = { does = "calendar.Calendar.add_event", on = calendar.Calendar, given = NewEvent, result = Optional(results.Result(Event)) }
--: Calendar_follow_changes = { does = "calendar.Calendar.follow_changes", on = calendar.Calendar, heard = Optional(watching.Heard(EventHappening)) }
--: Calendar_remove_with_all_events = { does = "calendar.Calendar.remove_with_all_events", on = calendar.Calendar, result = Optional(results.Result(results.Nothing)) }
--: CalendarAccount_list_calendars = { does = "calendar.CalendarAccount.list_calendars", on = calendar.CalendarAccount, result = Optional(results.Result(List(calendar.Calendar))) }
--: CalendarAccount_add_calendar = { does = "calendar.CalendarAccount.add_calendar", on = calendar.CalendarAccount, given = String, result = Optional(results.Result(calendar.Calendar)) }
--: Call = OneOf(Series_change_all, Series_change_from_here, Series_repeat_differently, Series_remove_all, Series_remove_from_here, Series_answer_all, Event_change, Event_remove, Event_answer, Calendar_list_events, Calendar_find_one, Calendar_add_event, Calendar_follow_changes, Calendar_remove_with_all_events, CalendarAccount_list_calendars, CalendarAccount_add_calendar)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Series = Optional(Function({ calendar.Series }, {})), Event = Optional(Function({ Event }, {})), Calendar = Optional(Function({ calendar.Calendar }, {})), CalendarAccount = Optional(Function({ calendar.CalendarAccount }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Series_originals = weak_map() --: is(Series_originals, Map(calendar.Series, calendar.Series))
local Event_originals = weak_map() --: is(Event_originals, Map(calendar.Event, calendar.Event))
local Calendar_originals = weak_map() --: is(Calendar_originals, Map(calendar.Calendar, calendar.Calendar))
local CalendarAccount_originals = weak_map() --: is(CalendarAccount_originals, Map(calendar.CalendarAccount, calendar.CalendarAccount))
local Event_whole = weak_map() --: is(Event_whole, Map(Event, calendar.Event))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

local function days_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(days_watcher, { Watcher }, { days_watched.Watcher })
local function kind_days_Day(watcher)
	--: is(watcher, Watcher)
	return days_watched.kinds.Day(days_watcher(watcher))
end

local function repeats_watcher(watcher)
	--: is(watcher, Watcher)
	return {  }
end
--: is_function(repeats_watcher, { Watcher }, { repeats_watched.Watcher })
local function kind_repeats_Repeats(watcher)
	--: is(watcher, Watcher)
	return repeats_watched.kinds.Repeats(repeats_watcher(watcher))
end

function kinds.OnDays(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.OnDays, { Watcher }, { watching.Kind(calendar.OnDays, calendar.OnDays) })
function texts.OnDays(value)
	--: is(value, calendar.OnDays)
	return watching.fields("OnDays", watching.field("first_day", days_watched.texts.Day(value.first_day)) .. watching.field("last_day", days_watched.texts.Day(value.last_day)))
end

function kinds.AtTimes(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.AtTimes, { Watcher }, { watching.Kind(calendar.AtTimes, calendar.AtTimes) })
function texts.AtTimes(value)
	--: is(value, calendar.AtTimes)
	return watching.fields("AtTimes", watching.field("from_unix_seconds", watching.number_text(value.from_unix_seconds)) .. watching.field("to_unix_seconds", watching.number_text(value.to_unix_seconds)) .. watching.field("zone_name", watching.optional_text(watching.quoted)(value.zone_name)))
end

function kinds.ByTheWall(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ByTheWall, { Watcher }, { watching.Kind(calendar.ByTheWall, calendar.ByTheWall) })
function texts.ByTheWall(value)
	--: is(value, calendar.ByTheWall)
	return watching.fields("ByTheWall", watching.field("from_clock", watching.number_text(value.from_clock)) .. watching.field("to_clock", watching.number_text(value.to_clock)))
end

function kinds.When(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.When, { Watcher }, { watching.Kind(calendar.When, calendar.When) })
function texts.When(value)
	--: is(value, calendar.When)
		if value.is == "days" then return texts.OnDays(value)
		elseif value.is == "times" then return texts.AtTimes(value)
		else return texts.ByTheWall(value) end
end

function kinds.Answer(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Answer, { Watcher }, { watching.Kind(calendar.Answer, calendar.Answer) })
function texts.Answer(value)
	--: is(value, calendar.Answer)
	return watching.quoted(value)
end

function kinds.Guest(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Guest, { Watcher }, { watching.Kind(calendar.Guest, calendar.Guest) })
function texts.Guest(value)
	--: is(value, calendar.Guest)
	return watching.fields("Guest", watching.field("name", watching.quoted(value.name)) .. watching.field("address", watching.quoted(value.address)) .. watching.field("answer", texts.Answer(value.answer)) .. watching.field("is_needed", watching.boolean_text(value.is_needed)) .. watching.field("is_me", watching.boolean_text(value.is_me)))
end

function kinds.Invited(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Invited, { Watcher }, { watching.Kind(calendar.Invited, calendar.Invited) })
function texts.Invited(value)
	--: is(value, calendar.Invited)
	return watching.fields("Invited", watching.field("name", watching.quoted(value.name)) .. watching.field("address", watching.quoted(value.address)) .. watching.field("is_needed", watching.boolean_text(value.is_needed)))
end

function kinds.Reminder(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Reminder, { Watcher }, { watching.Kind(calendar.Reminder, calendar.Reminder) })
function texts.Reminder(value)
	--: is(value, calendar.Reminder)
	return watching.fields("Reminder", watching.field("seconds_before", watching.number_text(value.seconds_before)))
end

function kinds.EventChanges(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, calendar.EventChanges)
		local own = { title = watching.optional(watching.content(keeps(watcher, "EventChanges.title"))).note(value.title), when = value.when, place = watching.optional(watching.content(keeps(watcher, "EventChanges.place"))).note(value.place), notes = watching.optional(watching.content(keeps(watcher, "EventChanges.notes"))).note(value.notes), link = value.link, labels = value.labels, is_busy = value.is_busy, is_canceled = value.is_canceled, guests = value.guests, reminders = value.reminders } --: is(own, EventChanges)
		return own
	end
	--: is_function(note, { calendar.EventChanges }, { EventChanges })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.EventChanges, { Watcher }, { watching.Kind(calendar.EventChanges, EventChanges) })
function texts.EventChanges(value)
	--: is(value, EventChanges)
	return watching.fields("EventChanges", watching.field("title", watching.optional_text(watching.content_text)(value.title)) .. watching.field("when", watching.optional_text(texts.When)(value.when)) .. watching.field("place", watching.optional_text(watching.content_text)(value.place)) .. watching.field("notes", watching.optional_text(watching.content_text)(value.notes)) .. watching.field("link", watching.optional_text(watching.quoted)(value.link)) .. watching.field("labels", watching.optional_text(watching.list_text(watching.quoted))(value.labels)) .. watching.field("is_busy", watching.optional_text(watching.boolean_text)(value.is_busy)) .. watching.field("is_canceled", watching.optional_text(watching.boolean_text)(value.is_canceled)) .. watching.field("guests", watching.optional_text(watching.list_text(texts.Invited))(value.guests)) .. watching.field("reminders", watching.optional_text(watching.list_text(texts.Reminder))(value.reminders)))
end

function kinds.Series(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, calendar.Series)
		return Series_originals[value] or value
	end
	--: is_function(unwrap, { calendar.Series }, { calendar.Series })
	local function wrap(value)
		--: is(value, calendar.Series)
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
			local given_noted = kinds.EventChanges(watcher).note(given)
			return watching.called(function(own_told) return own_change_all(kinds.EventChanges(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.change_all", on = on(), given = given_noted, result = result } --: is(call, Series_change_all)
				return call
			end)(told)
		end,
			change_from_here = function(given, told)
			local given_noted = kinds.EventChanges(watcher).note(given)
			return watching.called(function(own_told) return own_change_from_here(kinds.EventChanges(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.change_from_here", on = on(), given = given_noted, result = result } --: is(call, Series_change_from_here)
				return call
			end)(told)
		end,
			repeat_differently = function(given, told)
			local given_noted = kind_repeats_Repeats(watcher).note(given)
			return watching.called(function(own_told) return own_repeat_differently(kind_repeats_Repeats(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.repeat_differently", on = on(), given = given_noted, result = result } --: is(call, Series_repeat_differently)
				return call
			end)(told)
		end,
			remove_all = watching.called(own_remove_all, watching.nothing, watcher.began, function(result)
				local call = { does = "calendar.Series.remove_all", on = on(), result = result } --: is(call, Series_remove_all)
				return call
			end),
			remove_from_here = watching.called(own_remove_from_here, watching.nothing, watcher.began, function(result)
				local call = { does = "calendar.Series.remove_from_here", on = on(), result = result } --: is(call, Series_remove_from_here)
				return call
			end),
			answer_all = own_answer_all and function(given, told)
			local given_noted = kinds.Answer(watcher).note(given)
			return watching.called(function(own_told) return own_answer_all(kinds.Answer(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Series.answer_all", on = on(), given = given_noted, result = result } --: is(call, Series_answer_all)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, calendar.Series)
		kept[1] = wrapped
		Series_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { calendar.Series }, { calendar.Series })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Series, { Watcher }, { watching.Kind(calendar.Series, calendar.Series) })
function texts.Series(value)
	--: is(value, calendar.Series)
	return watching.fields("Series", watching.field("repeats", watching.optional_text(repeats_watched.texts.Repeats)(value.repeats)) .. watching.field("extra_clocks", watching.list_text(watching.number_text)(value.extra_clocks)) .. watching.field("left_out_clocks", watching.list_text(watching.number_text)(value.left_out_clocks)))
end
function walks.Series(value, visitor)
	--: is(value, calendar.Series)
	--: is(visitor, Visitor)
	local take = visitor.Series
	if take then take(value) end
end

function kinds.Event(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, calendar.Event)
		local own = { key = value.key, icalendar = watching.optional(watching.content(keeps(watcher, "Event.icalendar"))).note(value.icalendar), title = watching.content(keeps(watcher, "Event.title")).note(value.title), when = value.when, place = watching.content(keeps(watcher, "Event.place")).note(value.place), notes = watching.content(keeps(watcher, "Event.notes")).note(value.notes), link = value.link, labels = value.labels, is_busy = value.is_busy, is_canceled = value.is_canceled, guests = value.guests, organizer = value.organizer, reminders = value.reminders, series = value.series, change = value.change, remove = value.remove, answer = value.answer } --: is(own, Event)
		if keeps(watcher, "Event.icalendar") and keeps(watcher, "Event.notes") and keeps(watcher, "Event.place") and keeps(watcher, "Event.title") then Event_whole[own] = value end
		return own
	end
	--: is_function(note, { calendar.Event }, { Event })
	local function unwrap(value)
		--: is(value, calendar.Event)
		return Event_originals[value] or value
	end
	--: is_function(unwrap, { calendar.Event }, { calendar.Event })
	local function wrap(value)
		--: is(value, calendar.Event)
		local own_change = value.change
		local own_remove = value.remove
		local own_answer = value.answer
		local kept = {} --: is(kept, List(calendar.Event))
		local function on() return note(kept[1] or value) end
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
			series = watching.optional(kinds.Series(watcher)).wrap(value.series),
			change = own_change and function(given, told)
			local given_noted = kinds.EventChanges(watcher).note(given)
			return watching.called(function(own_told) return own_change(kinds.EventChanges(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Event.change", on = on(), given = given_noted, result = result } --: is(call, Event_change)
				return call
			end)(told)
		end or nil,
			remove = own_remove and watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "calendar.Event.remove", on = on(), result = result } --: is(call, Event_remove)
				return call
			end) or nil,
			answer = own_answer and function(given, told)
			local given_noted = kinds.Answer(watcher).note(given)
			return watching.called(function(own_told) return own_answer(kinds.Answer(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Event.answer", on = on(), given = given_noted, result = result } --: is(call, Event_answer)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, calendar.Event)
		kept[1] = wrapped
		Event_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { calendar.Event }, { calendar.Event })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Event, { Watcher }, { watching.Kind(calendar.Event, Event) })
function texts.Event(value)
	--: is(value, Event)
	return watching.fields("Event", watching.field("key", watching.quoted(value.key)) .. watching.field("icalendar", watching.optional_text(watching.content_text)(value.icalendar)) .. watching.field("title", watching.content_text(value.title)) .. watching.field("when", texts.When(value.when)) .. watching.field("place", watching.content_text(value.place)) .. watching.field("notes", watching.content_text(value.notes)) .. watching.field("link", watching.quoted(value.link)) .. watching.field("labels", watching.list_text(watching.quoted)(value.labels)) .. watching.field("is_busy", watching.boolean_text(value.is_busy)) .. watching.field("is_canceled", watching.boolean_text(value.is_canceled)) .. watching.field("guests", watching.list_text(texts.Guest)(value.guests)) .. watching.field("organizer", watching.optional_text(texts.Guest)(value.organizer)) .. watching.field("reminders", watching.list_text(texts.Reminder)(value.reminders)) .. watching.field("series", watching.optional_text(texts.Series)(value.series)))
end
function walks.Event(value, visitor)
	--: is(value, Event)
	--: is(visitor, Visitor)
	local take = visitor.Event
	if take then take(value) end
	watching.walk_optional(walks.Series)(value.series, visitor)
end

function kinds.NewEvent(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, calendar.NewEvent)
		local own = { title = watching.content(keeps(watcher, "NewEvent.title")).note(value.title), when = value.when, place = watching.content(keeps(watcher, "NewEvent.place")).note(value.place), notes = watching.content(keeps(watcher, "NewEvent.notes")).note(value.notes), link = value.link, labels = value.labels, is_busy = value.is_busy, guests = value.guests, reminders = value.reminders, repeats = value.repeats } --: is(own, NewEvent)
		return own
	end
	--: is_function(note, { calendar.NewEvent }, { NewEvent })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewEvent, { Watcher }, { watching.Kind(calendar.NewEvent, NewEvent) })
function texts.NewEvent(value)
	--: is(value, NewEvent)
	return watching.fields("NewEvent", watching.field("title", watching.content_text(value.title)) .. watching.field("when", texts.When(value.when)) .. watching.field("place", watching.content_text(value.place)) .. watching.field("notes", watching.content_text(value.notes)) .. watching.field("link", watching.quoted(value.link)) .. watching.field("labels", watching.list_text(watching.quoted)(value.labels)) .. watching.field("is_busy", watching.boolean_text(value.is_busy)) .. watching.field("guests", watching.list_text(texts.Invited)(value.guests)) .. watching.field("reminders", watching.list_text(texts.Reminder)(value.reminders)) .. watching.field("repeats", watching.optional_text(repeats_watched.texts.Repeats)(value.repeats)))
end

function kinds.Period(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Period, { Watcher }, { watching.Kind(calendar.Period, calendar.Period) })
function texts.Period(value)
	--: is(value, calendar.Period)
	return watching.fields("Period", watching.field("from_unix_seconds", watching.number_text(value.from_unix_seconds)) .. watching.field("before_unix_seconds", watching.number_text(value.before_unix_seconds)))
end

function kinds.EventAdded(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, calendar.EventAdded)
		local own = { is = "added", event = kinds.Event(watcher).note(value.event) } --: is(own, EventAdded)
		return own
	end
	--: is_function(note, { calendar.EventAdded }, { EventAdded })
	local function unwrap(value)
		--: is(value, calendar.EventAdded)
		return { is = "added", event = kinds.Event(watcher).unwrap(value.event) }
	end
	--: is_function(unwrap, { calendar.EventAdded }, { calendar.EventAdded })
	local function wrap(value)
		--: is(value, calendar.EventAdded)
		return {
			is = "added",
			event = kinds.Event(watcher).wrap(value.event),
		}
	end
	--: is_function(wrap, { calendar.EventAdded }, { calendar.EventAdded })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.EventAdded, { Watcher }, { watching.Kind(calendar.EventAdded, EventAdded) })
function texts.EventAdded(value)
	--: is(value, EventAdded)
	return watching.fields("EventAdded", watching.field("event", texts.Event(value.event)))
end
function walks.EventAdded(value, visitor)
	--: is(value, EventAdded)
	--: is(visitor, Visitor)
	walks.Event(value.event, visitor)
end

function kinds.EventChanged(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, calendar.EventChanged)
		local own = { is = "changed", event = kinds.Event(watcher).note(value.event) } --: is(own, EventChanged)
		return own
	end
	--: is_function(note, { calendar.EventChanged }, { EventChanged })
	local function unwrap(value)
		--: is(value, calendar.EventChanged)
		return { is = "changed", event = kinds.Event(watcher).unwrap(value.event) }
	end
	--: is_function(unwrap, { calendar.EventChanged }, { calendar.EventChanged })
	local function wrap(value)
		--: is(value, calendar.EventChanged)
		return {
			is = "changed",
			event = kinds.Event(watcher).wrap(value.event),
		}
	end
	--: is_function(wrap, { calendar.EventChanged }, { calendar.EventChanged })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.EventChanged, { Watcher }, { watching.Kind(calendar.EventChanged, EventChanged) })
function texts.EventChanged(value)
	--: is(value, EventChanged)
	return watching.fields("EventChanged", watching.field("event", texts.Event(value.event)))
end
function walks.EventChanged(value, visitor)
	--: is(value, EventChanged)
	--: is(visitor, Visitor)
	walks.Event(value.event, visitor)
end

function kinds.EventRemoved(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, calendar.EventRemoved)
		local own = { is = "removed", event = kinds.Event(watcher).note(value.event) } --: is(own, EventRemoved)
		return own
	end
	--: is_function(note, { calendar.EventRemoved }, { EventRemoved })
	local function unwrap(value)
		--: is(value, calendar.EventRemoved)
		return { is = "removed", event = kinds.Event(watcher).unwrap(value.event) }
	end
	--: is_function(unwrap, { calendar.EventRemoved }, { calendar.EventRemoved })
	local function wrap(value)
		--: is(value, calendar.EventRemoved)
		return {
			is = "removed",
			event = kinds.Event(watcher).wrap(value.event),
		}
	end
	--: is_function(wrap, { calendar.EventRemoved }, { calendar.EventRemoved })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.EventRemoved, { Watcher }, { watching.Kind(calendar.EventRemoved, EventRemoved) })
function texts.EventRemoved(value)
	--: is(value, EventRemoved)
	return watching.fields("EventRemoved", watching.field("event", texts.Event(value.event)))
end
function walks.EventRemoved(value, visitor)
	--: is(value, EventRemoved)
	--: is(visitor, Visitor)
	walks.Event(value.event, visitor)
end

function kinds.EventHappening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, calendar.EventHappening)
		if value.is == "added" then return kinds.EventAdded(watcher).note(value)
		elseif value.is == "changed" then return kinds.EventChanged(watcher).note(value)
		else return kinds.EventRemoved(watcher).note(value) end
	end
	local function unwrap(value)
		--: is(value, calendar.EventHappening)
		if value.is == "added" then return kinds.EventAdded(watcher).unwrap(value)
		elseif value.is == "changed" then return kinds.EventChanged(watcher).unwrap(value)
		else return kinds.EventRemoved(watcher).unwrap(value) end
	end
	local function wrap(value)
		--: is(value, calendar.EventHappening)
		if value.is == "added" then return kinds.EventAdded(watcher).wrap(value)
		elseif value.is == "changed" then return kinds.EventChanged(watcher).wrap(value)
		else return kinds.EventRemoved(watcher).wrap(value) end
	end
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.EventHappening, { Watcher }, { watching.Kind(calendar.EventHappening, EventHappening) })
function texts.EventHappening(value)
	--: is(value, EventHappening)
		if value.is == "added" then return texts.EventAdded(value)
		elseif value.is == "changed" then return texts.EventChanged(value)
		else return texts.EventRemoved(value) end
end
function walks.EventHappening(value, visitor)
	--: is(value, EventHappening)
	--: is(visitor, Visitor)
		if value.is == "added" then walks.EventAdded(value, visitor)
		elseif value.is == "changed" then walks.EventChanged(value, visitor)
		else walks.EventRemoved(value, visitor) end
end

function kinds.Calendar(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, calendar.Calendar)
		return Calendar_originals[value] or value
	end
	--: is_function(unwrap, { calendar.Calendar }, { calendar.Calendar })
	local function wrap(value)
		--: is(value, calendar.Calendar)
		local own_list_events = value.list_events
		local own_find_one = value.find_one
		local own_add_event = value.add_event
		local own_follow_changes = value.follow_changes
		local own_remove_with_all_events = value.remove_with_all_events
		local kept = {} --: is(kept, List(calendar.Calendar))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			list_events = function(given, told)
			local given_noted = kinds.Period(watcher).note(given)
			return watching.called(function(own_told) return own_list_events(kinds.Period(watcher).unwrap(given), own_told) end, watching.with_losses(watching.list(kinds.Event(watcher))), watcher.began, function(result)
				local call = { does = "calendar.Calendar.list_events", on = on(), given = given_noted, result = result } --: is(call, Calendar_list_events)
				return call
			end)(told)
		end,
			find_one = function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_find_one(watching.text.unwrap(given), own_told) end, watching.optional(kinds.Event(watcher)), watcher.began, function(result)
				local call = { does = "calendar.Calendar.find_one", on = on(), given = given_noted, result = result } --: is(call, Calendar_find_one)
				return call
			end)(told)
		end,
			add_event = own_add_event and function(given, told)
			local given_noted = kinds.NewEvent(watcher).note(given)
			return watching.called(function(own_told) return own_add_event(kinds.NewEvent(watcher).unwrap(given), own_told) end, kinds.Event(watcher), watcher.began, function(result)
				local call = { does = "calendar.Calendar.add_event", on = on(), given = given_noted, result = result } --: is(call, Calendar_add_event)
				return call
			end)(told)
		end or nil,
			follow_changes = own_follow_changes and watching.followed(own_follow_changes, kinds.EventHappening(watcher), watcher.began, function(heard)
				local call = { does = "calendar.Calendar.follow_changes", on = on(), heard = heard } --: is(call, Calendar_follow_changes)
				return call
			end) or nil,
			remove_with_all_events = own_remove_with_all_events and watching.called(own_remove_with_all_events, watching.nothing, watcher.began, function(result)
				local call = { does = "calendar.Calendar.remove_with_all_events", on = on(), result = result } --: is(call, Calendar_remove_with_all_events)
				return call
			end) or nil,
		} --: is(wrapped, calendar.Calendar)
		kept[1] = wrapped
		Calendar_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { calendar.Calendar }, { calendar.Calendar })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Calendar, { Watcher }, { watching.Kind(calendar.Calendar, calendar.Calendar) })
function texts.Calendar(value)
	--: is(value, calendar.Calendar)
	return watching.fields("Calendar", watching.field("name", watching.quoted(value.name)))
end
function walks.Calendar(value, visitor)
	--: is(value, calendar.Calendar)
	--: is(visitor, Visitor)
	local take = visitor.Calendar
	if take then take(value) end
end

function kinds.CalendarAccount(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, calendar.CalendarAccount)
		return CalendarAccount_originals[value] or value
	end
	--: is_function(unwrap, { calendar.CalendarAccount }, { calendar.CalendarAccount })
	local function wrap(value)
		--: is(value, calendar.CalendarAccount)
		local own_list_calendars = value.list_calendars
		local own_add_calendar = value.add_calendar
		local kept = {} --: is(kept, List(calendar.CalendarAccount))
		local function on() return kept[1] or value end
		local wrapped = {
			list_calendars = watching.called(own_list_calendars, watching.list(kinds.Calendar(watcher)), watcher.began, function(result)
				local call = { does = "calendar.CalendarAccount.list_calendars", on = on(), result = result } --: is(call, CalendarAccount_list_calendars)
				return call
			end),
			add_calendar = own_add_calendar and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_add_calendar(watching.text.unwrap(given), own_told) end, kinds.Calendar(watcher), watcher.began, function(result)
				local call = { does = "calendar.CalendarAccount.add_calendar", on = on(), given = given_noted, result = result } --: is(call, CalendarAccount_add_calendar)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, calendar.CalendarAccount)
		kept[1] = wrapped
		CalendarAccount_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { calendar.CalendarAccount }, { calendar.CalendarAccount })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.CalendarAccount, { Watcher }, { watching.Kind(calendar.CalendarAccount, calendar.CalendarAccount) })
function texts.CalendarAccount(_)
	--: is(_, calendar.CalendarAccount)
	return "CalendarAccount"
end
function walks.CalendarAccount(value, visitor)
	--: is(value, calendar.CalendarAccount)
	--: is(visitor, Visitor)
	local take = visitor.CalendarAccount
	if take then take(value) end
end

function kinds.Free(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Free, { Watcher }, { watching.Kind(calendar.Free, calendar.Free) })
function texts.Free(value)
	--: is(value, calendar.Free)
	return watching.fields("Free", watching.field("from_unix_seconds", watching.number_text(value.from_unix_seconds)) .. watching.field("to_unix_seconds", watching.number_text(value.to_unix_seconds)))
end

function M.Series(value, watcher)
	--: is(value, calendar.Series)
	--: is(watcher, Watcher)
	return kinds.Series(watcher).wrap(value)
end
--: is_function(M.Series, { calendar.Series, Watcher }, { calendar.Series })

function M.Event(value, watcher)
	--: is(value, calendar.Event)
	--: is(watcher, Watcher)
	return kinds.Event(watcher).wrap(value)
end
--: is_function(M.Event, { calendar.Event, Watcher }, { calendar.Event })

function M.Calendar(value, watcher)
	--: is(value, calendar.Calendar)
	--: is(watcher, Watcher)
	return kinds.Calendar(watcher).wrap(value)
end
--: is_function(M.Calendar, { calendar.Calendar, Watcher }, { calendar.Calendar })

function M.CalendarAccount(value, watcher)
	--: is(value, calendar.CalendarAccount)
	--: is(watcher, Watcher)
	return kinds.CalendarAccount(watcher).wrap(value)
end
--: is_function(M.CalendarAccount, { calendar.CalendarAccount, Watcher }, { calendar.CalendarAccount })

function M.whole_Event(value)
	--: is(value, Event)
	return Event_whole[value]
end
--: is_function(M.whole_Event, { Event }, { Optional(calendar.Event) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "calendar.Series.change_all" then
		walks.Series(call.on, visitor)
		watching.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Series.change_from_here" then
		walks.Series(call.on, visitor)
		watching.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Series.repeat_differently" then
		walks.Series(call.on, visitor)
		watching.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Series.remove_all" then
		walks.Series(call.on, visitor)
	elseif call.does == "calendar.Series.remove_from_here" then
		walks.Series(call.on, visitor)
	elseif call.does == "calendar.Series.answer_all" then
		walks.Series(call.on, visitor)
		watching.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Event.change" then
		walks.Event(call.on, visitor)
		watching.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Event.remove" then
		walks.Event(call.on, visitor)
	elseif call.does == "calendar.Event.answer" then
		walks.Event(call.on, visitor)
		watching.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Calendar.list_events" then
		walks.Calendar(call.on, visitor)
		watching.walk_result(watching.walk_losses(watching.walk_list(walks.Event)))(call.result, visitor)
	elseif call.does == "calendar.Calendar.find_one" then
		walks.Calendar(call.on, visitor)
		watching.walk_result(watching.walk_optional(walks.Event))(call.result, visitor)
	elseif call.does == "calendar.Calendar.add_event" then
		walks.Calendar(call.on, visitor)
		watching.walk_result(walks.Event)(call.result, visitor)
	elseif call.does == "calendar.Calendar.follow_changes" then
		walks.Calendar(call.on, visitor)
		watching.walk_heard(walks.EventHappening)(call.heard, visitor)
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		walks.Calendar(call.on, visitor)
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		walks.CalendarAccount(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Calendar))(call.result, visitor)
	else
		walks.CalendarAccount(call.on, visitor)
		watching.walk_result(walks.Calendar)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "calendar.Series.change_all" then
		return texts.Series(call.on) .. ": change_all(" .. texts.EventChanges(call.given) .. ")" .. watching.result_text(texts.Event)(call.result)
	elseif call.does == "calendar.Series.change_from_here" then
		return texts.Series(call.on) .. ": change_from_here(" .. texts.EventChanges(call.given) .. ")" .. watching.result_text(texts.Event)(call.result)
	elseif call.does == "calendar.Series.repeat_differently" then
		return texts.Series(call.on) .. ": repeat_differently(" .. repeats_watched.texts.Repeats(call.given) .. ")" .. watching.result_text(texts.Event)(call.result)
	elseif call.does == "calendar.Series.remove_all" then
		return texts.Series(call.on) .. ": remove_all()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "calendar.Series.remove_from_here" then
		return texts.Series(call.on) .. ": remove_from_here()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "calendar.Series.answer_all" then
		return texts.Series(call.on) .. ": answer_all(" .. texts.Answer(call.given) .. ")" .. watching.result_text(texts.Event)(call.result)
	elseif call.does == "calendar.Event.change" then
		return texts.Event(call.on) .. ": change(" .. texts.EventChanges(call.given) .. ")" .. watching.result_text(texts.Event)(call.result)
	elseif call.does == "calendar.Event.remove" then
		return texts.Event(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "calendar.Event.answer" then
		return texts.Event(call.on) .. ": answer(" .. texts.Answer(call.given) .. ")" .. watching.result_text(texts.Event)(call.result)
	elseif call.does == "calendar.Calendar.list_events" then
		return texts.Calendar(call.on) .. ": list_events(" .. texts.Period(call.given) .. ")" .. watching.result_text(watching.losses_text(watching.list_text(texts.Event)))(call.result)
	elseif call.does == "calendar.Calendar.find_one" then
		return texts.Calendar(call.on) .. ": find_one(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.optional_text(texts.Event))(call.result)
	elseif call.does == "calendar.Calendar.add_event" then
		return texts.Calendar(call.on) .. ": add_event(" .. texts.NewEvent(call.given) .. ")" .. watching.result_text(texts.Event)(call.result)
	elseif call.does == "calendar.Calendar.follow_changes" then
		return texts.Calendar(call.on) .. ": follow_changes()" .. watching.heard_text(texts.EventHappening)(call.heard)
	elseif call.does == "calendar.Calendar.remove_with_all_events" then
		return texts.Calendar(call.on) .. ": remove_with_all_events()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "calendar.CalendarAccount.list_calendars" then
		return texts.CalendarAccount(call.on) .. ": list_calendars()" .. watching.result_text(watching.list_text(texts.Calendar))(call.result)
	else
		return texts.CalendarAccount(call.on) .. ": add_calendar(" .. watching.quoted(call.given) .. ")" .. watching.result_text(texts.Calendar)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
