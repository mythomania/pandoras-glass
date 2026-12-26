-- What happens when: a calendar, wherever it is kept.
--
--   CalendarAccount: all calendars of somebody
--     list_calendars(told), add_calendar(name, told)
--   Calendar:
--     list_events(period, told): all that has any part in it, by when they begin. What repeats is there once for each time that it happens. Lost is what can't be
--       understood, such as an event without a time
--     find_one(key, told): nil if there is no event with this key now
--     add_event(event, told): the Event as it is then; of what repeats, the first. nil where one can only read
--     follow_changes(follower): what was added, changed or removed from now on, wherever that was done. An event that repeats is told once, as its first time
--     remove_with_all_events(told): for good
--   When.is:
--     "days": whole days, wherever one is. last_day: with it: the same as the first for a single one
--     "times": from one time to another. zone_name: of the IANA database: by whose clocks it was planned, which matters for what repeats. nil: nobody said
--     "wall clock": when the clocks show that, wherever one is. A Clock is times.days'
--   Event: as it was when it was told
--     key: the same after a change, but of one time of what repeats only as long as it's a time at which it would
--     is_canceled: it's still there, but won't happen. is_busy: whether whoever has it can't do anything else then
--     guests: who is invited. organizer: who does so, or nil if nobody is
--     reminders: how long before its beginning. One at a fixed time isn't told
--     link: an address with more about it, or ""
--     change(changes, told): of what repeats, only this one time. remove(told): likewise. Fails if somebody else has changed it since
--     series: of what repeats, or nil
--     answer(answer, told): whether one comes. Only there if whoever has the calendar is invited. This only writes it down, and some servers
--       tell the others then; calendars.invitations tells them by mail

--     icalendar: with all its times, as the text of a file that others can read (RFC 5545). nil if it isn't kept as one
--   Series: all times of what repeats

--     change_all(changes, told): `when` is for the first time, and moves all others as much. The times that were changed on their own keep what was different
--     change_from_here(changes, told), remove_from_here(told): this one time and all after it. The first tells the Event of this time, in a series of its own
--     repeat_differently(repeats, told): the first time stays
--     answer_all(answer, told): as an Event's, for all times but those that were changed on their own
--     repeats: nil in it stands for what can't be said (lua/times/repeats.lua): then only the times themselves are known
--     extra_clocks, left_out_clocks: when it begins besides, and when it doesn't although it would
--   EventChanges: nil: stays as it is. A text is taken away with ""
--   A calendar that can't keep something of a NewEvent fails, and adds nothing.
--
--   calendar.source(calendar) -> a finding.sources Source of all events, for finding.indexed, or nil if it can only be asked for a period
--   calendar.properties_of(event, unix_of), calendar.findable(calendar, period, unix_of) -> for finding what is in a period: "starts_at" and "ends_at" are times. "title",
--     "place", "note", "link". "person": whoever is invited or invites, by name and address. "tag": the labels. "is_busy", "is_canceled"
--   calendar.free_times(calendars, period, at_least_seconds, unix_of, told): when nothing is in any of them that makes busy, for at least so long. unix_of(clock): for
--     what is by the clocks of wherever one is
local days = require("times.days")
local repeats = require("times.repeats")
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")
local sources = require("finding.sources")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Day = days.Day
--: OnDays = { is = "days", first_day = Day, last_day = Day }
--: AtTimes = { is = "times", from_unix_seconds = Number, to_unix_seconds = Number, zone_name = Optional(String) }
--: ByTheWall = { is = "wall clock", from_clock = Number, to_clock = Number }
--: When = OneOf(OnDays, AtTimes, ByTheWall)
--: Answer = OneOf("comes", "doesn't come", "may come", "hasn't answered")
--: Guest = { name = String, address = String, answer = Answer, is_needed = Boolean, is_me = Boolean }
--: Invited = { name = String, address = String, is_needed = Boolean }
--: Reminder = { seconds_before = Number }
--: local Repeats = repeats.Repeats
--: EventChanges = { title = Optional(results.Content(String)), when = Optional(When), place = Optional(results.Content(String)), notes = Optional(results.Content(String)), link = Optional(String), labels = Optional(List(String)), is_busy = Optional(Boolean), is_canceled = Optional(Boolean), guests = Optional(List(Invited)), reminders = Optional(List(Reminder)) }
--: Series = { repeats = Optional(Repeats), extra_clocks = List(Number), left_out_clocks = List(Number), change_all = Function({ EventChanges, results.Told(Event) }, { Running }), change_from_here = Function({ EventChanges, results.Told(Event) }, { Running }), repeat_differently = Function({ Repeats, results.Told(Event) }, { Running }), remove_all = results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running }))), remove_from_here = results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running }))), answer_all = Optional(results.Idempotent(Function({ Answer, results.Told(Event) }, { Running }))) }
--: Event = { key = results.Key(String), icalendar = Optional(results.Content(String)), title = results.Content(String), when = When, place = results.Content(String), notes = results.Content(String), link = String, labels = List(String), is_busy = Boolean, is_canceled = Boolean, guests = List(Guest), organizer = Optional(Guest), reminders = List(Reminder), series = Optional(Series), change = Optional(results.Idempotent(Function({ EventChanges, results.Told(Event) }, { Running }))), remove = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))), answer = Optional(results.Idempotent(Function({ Answer, results.Told(Event) }, { Running }))) }
--: NewEvent = { title = results.Content(String), when = When, place = results.Content(String), notes = results.Content(String), link = String, labels = List(String), is_busy = Boolean, guests = List(Invited), reminders = List(Reminder), repeats = Optional(Repeats) }
--: Period = { from_unix_seconds = Number, before_unix_seconds = Number }
--: EventAdded = { is = "added", event = Event }
--: EventChanged = { is = "changed", event = Event }
--: EventRemoved = { is = "removed", event = Event }
--: EventHappening = OneOf(EventAdded, EventChanged, EventRemoved)
--: Calendar = { name = String, list_events = results.ReadOnly(Function({ Period, results.Told(results.WithLosses(List(Event))) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Event)) }, { Running })), add_event = Optional(Function({ NewEvent, results.Told(Event) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(EventHappening) }, { Running }))), remove_with_all_events = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))) }
--: CalendarAccount = { list_calendars = results.ReadOnly(Function({ results.Told(List(Calendar)) }, { Running })), add_calendar = Optional(Function({ String, results.Told(Calendar) }, { Running })) }
--: Free = { from_unix_seconds = Number, to_unix_seconds = Number }

-- What only has a title and a time.
function M.new(title, when)
	--: is(title, String)
	--: is(when, When)
	return { title = title, when = when, place = "", notes = "", link = "", labels = {}, is_busy = true, guests = {}, reminders = {}, repeats = nil }
end
--: is_function(M.new, { String, When }, { NewEvent })

-- From when on and until when it is, for somebody whose clocks are ahead of UTC as offset_at says.
function M.times_of(when, unix_of)
	--: is(when, When)
	--: is(unix_of, Function({ Number }, { Number }))
	if when.is == "times" then return when.from_unix_seconds, when.to_unix_seconds end
	if when.is == "wall clock" then return unix_of(when.from_clock), unix_of(when.to_clock) end
	return unix_of(days.number(when.first_day) * 86400), unix_of((days.number(when.last_day) + 1) * 86400)
end
--: is_function(M.times_of, { When, Function({ Number }, { Number }) }, { Number, Number })

function M.properties_of(event, unix_of)
	--: is(event, Event)
	--: is(unix_of, Function({ Number }, { Number }))
	local from, to = M.times_of(event.when, unix_of)
	local all = { property.title(event.title), { is = "time", name = "starts_at", unix_seconds = from }, { is = "time", name = "ends_at", unix_seconds = to }, { is = "yes or no", name = "is_busy", is_so = event.is_busy },
		{ is = "yes or no", name = "is_canceled", is_so = event.is_canceled } }
	--: is(all, List(property.Property))
	local function add(kind, text)
		--: is(kind, String); is(text, String)
		if text ~= "" then all[#all + 1] = { is = "text", name = kind, text = text } end
	end
	add("place", event.place)
	add("link", event.link)
	add(property.names.note, event.notes)
	for _, one in ipairs(event.labels) do add(property.names.tag, one) end
	local everybody, organizer = {}, event.organizer
	--: is(everybody, List(Guest))
	for i, one in ipairs(event.guests) do everybody[i] = one end
	if organizer then everybody[#everybody + 1] = organizer end
	for _, one in ipairs(everybody) do
		add(property.names.person, one.name)
		add(property.names.person, one.address)
	end
	return all
end
--: is_function(M.properties_of, { Event, Function({ Number }, { Number }) }, { List(property.Property) })

function M.findable(calendar, period, unix_of)
	--: is(calendar, Calendar)
	--: is(period, Period)
	--: is(unix_of, Function({ Number }, { Number }))
	return finding.by_looking(function(told)
		--: is(told, results.Told(results.Part(Event)))
		return calendar.list_events(period, function(listed) if listed.is == "done" then told(results.part(listed.value.value, nil, listed.value.losses)) else told(listed) end end)
	end, function(event)
		--: is(event, Event)
		return M.properties_of(event, unix_of)
	end)
end
--: is_function(M.findable, { Calendar, Period, Function({ Number }, { Number }) }, { finding.Findable(Event) })

-- For impls: a Source of all events, whenever they are. What repeats is there once, as its first time. A calendar without one can only be asked for a period.
M.sources = weak_map() --: is(M.sources, Map(Calendar, sources.Source(Event)))

function M.source(calendar)
	--: is(calendar, Calendar)
	return M.sources[calendar]
end
--: is_function(M.source, { Calendar }, { Optional(sources.Source(Event)) })

-- unix_of: for whole days, and for what is by the clock on the wall.
function M.free_times(calendars, period, at_least_seconds, unix_of, told)
	--: is(calendars, List(Calendar))
	--: is(period, Period)
	--: is(at_least_seconds, Number)
	--: is(unix_of, Function({ Number }, { Number }))
	--: is(told, results.Told(List(Free)))
	local steps, busy, i = results.steps(), {}, 0
	--: is(busy, List(Free))
	local function finish()
		table.sort(busy, function(a, b) return a.from_unix_seconds < b.from_unix_seconds end)
		local free, at = {}, period.from_unix_seconds
		--: is(free, List(Free))
		local function add(to)
			--: is(to, Number)
			if to - at >= at_least_seconds and to > at then free[#free + 1] = { from_unix_seconds = at, to_unix_seconds = to } end
		end
		for _, one in ipairs(busy) do
			add(math.min(one.from_unix_seconds, period.before_unix_seconds))
			at = math.max(at, one.to_unix_seconds)
		end
		add(period.before_unix_seconds)
		told(results.done(free))
	end
	local function go_on()
		i = i + 1
		local calendar = calendars[i]
		if not calendar then return finish() end
		steps.now(calendar.list_events(period, function(result)
			if result.is ~= "done" then return told(result) end
			for _, event in ipairs(result.value.value) do
				if event.is_busy and not event.is_canceled then
					local from, to = M.times_of(event.when, unix_of)
					busy[#busy + 1] = { from_unix_seconds = from, to_unix_seconds = to }
				end
			end
			go_on()
		end))
	end
	--: is_function(go_on, {}, {})
	if #calendars == 0 then error("no calendars", 0) end
	go_on()
	return steps.running
end
--: is_function(M.free_times, { List(Calendar), Period, Number, Function({ Number }, { Number }), results.Told(List(Free)) }, { Running })

return M
