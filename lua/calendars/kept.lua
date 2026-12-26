-- A calendar made of cards (lua/cards/card.lua), each one iCalendar (RFC 5545) with one event and all its repetitions.
--
--   kept.calendar({ tools, cards, format, zones_of, here, name, poll_ms, my_addresses }) -> a calendar.Calendar. format: net.content_lines', of
--     data/net/icalendar.abnf. zones_of(name) -> a times.zones' Zone, or nil. here: the Zone where one is, which says which times whole days are.
--     my_addresses: for which guest is me. poll_ms: how often to look for changes while somebody follows
--
-- A change of one time of what repeats is kept beside the whole, as its RECURRENCE-ID says. A split into two series is two cards: the new one is added first,
-- and taken back if the old one can't be shortened. RANGE=THISANDFUTURE, which few programs write, is read as if it were for that one time.
local calendars = require("calendars.calendar")
local card = require("cards.card")
local content_lines = require("net.content_lines")
local days = require("times.days")
local fields = require("cards.fields")
local hash = require("web.hash")
local repeats = require("times.repeats")
local results = require("results")
local rules = require("times.rules")
local schema = require("net.schema")
local zones = require("times.zones")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, cards = card.Cards, format = content_lines.Format, zones_of = fields.ZonesOf, here = zones.Zone, name = String, poll_ms = Number, my_addresses = List(String) }
--: local Component = schema.Fields
--: local Event = calendars.Event
--: local EventChanges = calendars.EventChanges
--: local Running = results.Running
--: TellEvent = Function({ results.Result(Event) }, {})
-- Of one card. master: what says how it repeats, or nil if only single times are there. others: by the clock that each takes the place of. clocks: the times that
-- are there at all, from <= clock < before, by the master's clocks
--: Read = { card = card.Card, whole = Component, uid = String, master = Optional(Component), start = Optional(fields.Moment), length = Number, rule = Optional(repeats.Repeats), extra = List(Number), left_out = List(Number), others = Map(Number, Component), moments = Function({ fields.Property }, { List(fields.Moment) }), problem = Optional(String) }

local ANSWERS = { ACCEPTED = "comes", DECLINED = "doesn't come", TENTATIVE = "may come" }
--: is(ANSWERS, Map(String, calendars.Answer))
local WAY_BACK = 400 * 366 * 86400

local function sorted_set(set)
	--: is(set, Set(Number))
	local all = {}
	--: is(all, List(Number))
	for one in pairs(set) do all[#all + 1] = one end
	table.sort(all)
	return all
end
--: is_function(sorted_set, { Set(Number) }, { List(Number) })

-- How long it is, by the clock.
local function length_of(component, start, moments)
	--: is(component, Component)
	--: is(start, fields.Moment)
	--: is(moments, Function({ fields.Property }, { List(fields.Moment) }))
	local ends = fields.first(component, "DTEND")
	local finish = ends and moments(ends)[1]
	if finish then
		-- It can end in another zone, as a flight does.
		local own, other = start.zone, finish.zone
		if own and other and own.name ~= other.name then return math.max(0, zones.unix_seconds(other, finish.clock) - zones.unix_seconds(own, start.clock)) end
		return math.max(0, finish.clock - start.clock)
	end
	return fields.seconds(fields.text(component, "DURATION")) or start.is_day and 86400 or 0
end
--: is_function(length_of, { Component, fields.Moment, Function({ fields.Property }, { List(fields.Moment) }) }, { Number })

-- Whoever has one of these addresses answers so. whose: in small letters.
local function set_answer(component, answer, whose)
	--: is(component, Component)
	--: is(answer, calendars.Answer)
	--: is(whose, Set(String))
	local all = fields.all(component, "ATTENDEE")
	for i, one in ipairs(all) do
		if whose[fields.plain(one.value):lower():gsub("^mailto:", "")] then
			local parameters = {}
			--: is(parameters, schema.Fields)
			for name, value in pairs(one.parameters) do parameters[name] = value end
			parameters.PARTSTAT = answer == "comes" and "ACCEPTED" or answer == "doesn't come" and "DECLINED" or answer == "may come" and "TENTATIVE" or "NEEDS-ACTION"
			parameters.RSVP = nil
			all[i] = { value = one.value, parameters = parameters }
		end
	end
	fields.put_all(component, "ATTENDEE", all)
end
--: is_function(set_answer, { Component, calendars.Answer, Set(String) }, {})
M.set_answer = set_answer

-- event_of(card, clock): the Event of this one of its times; nil: of the first.
--: Kept = { calendar = calendars.Calendar, event_of = Function({ card.Card, Optional(Number) }, { Optional(Event) }) }
function M.of(options)
	--: is(options, Options)
	local tools, cards, format, here = options.tools, options.cards, options.format, options.here
	local mine = {}
	--: is(mine, Set(String))
	for _, one in ipairs(options.my_addresses) do mine[one:lower()] = true end

	local function read(own)
		--: is(own, card.Card)
		local whole = schema.fields(content_lines.parse(format, own.text)[1])
		if not whole then return nil end
		local moments = fields.moments(options.zones_of, whole)
		local found = { card = own, whole = whole, uid = "", master = nil, start = nil, length = 0, rule = nil, extra = {}, left_out = {}, others = {}, moments = moments, problem = nil }
		--: is(found, Read)
		local events = fields.inner(whole, "VEVENT")
		for _, one in ipairs(events) do if not fields.first(one, "RECURRENCE-ID") then found.master = one end end
		local master = found.master
		if master then
			local begins = fields.first(master, "DTSTART")
			local start = begins and moments(begins)[1]
			if not start then
				found.problem = "it has no time that can be understood"
				return found
			end
			found.start, found.length = start, length_of(master, start, moments)
			local rule = fields.first(master, "RRULE")
			if rule then
				local read_rule, why = rules.read(fields.words(rule), function(text)
					local clock, _, is_utc = fields.clock_of(text)
					if clock and is_utc and not start.is_day then return zones.clock(start.zone or here, clock) end
					return clock
				end)
				found.rule = read_rule
				if not read_rule then found.problem = "how it repeats can't be understood: " .. (why or "") end
			end
		end
		-- By the clocks of the master, whatever zone it's said in.
		local start = found.start
		local function clock(moment)
			--: is(moment, fields.Moment)
			if start and start.is_day then return moment.clock - moment.clock % 86400 end
			local zone, other = start and start.zone, moment.zone
			if zone and other and zone.name ~= other.name then return zones.clock(zone, zones.unix_seconds(other, moment.clock)) end
			return moment.clock
		end
		--: is_function(clock, { fields.Moment }, { Number })
		if master then
			for _, one in ipairs(fields.all(master, "RDATE")) do for _, moment in ipairs(moments(one)) do found.extra[#found.extra + 1] = clock(moment) end end
			for _, one in ipairs(fields.all(master, "EXDATE")) do for _, moment in ipairs(moments(one)) do found.left_out[#found.left_out + 1] = clock(moment) end end
		end
		for _, one in ipairs(events) do
			local id = fields.first(one, "RECURRENCE-ID")
			local moment = id and moments(id)[1]
			if moment then found.others[clock(moment)] = one end
		end
		local first = events[1]
		found.uid = first and fields.text(first, "UID") or ""
		return found
	end
	--: is_function(read, { card.Card }, { Optional(Read) })

	-- By the rule and what is besides, without those that are left out.
	local function clocks_of(found, from, before)
		--: is(found, Read)
		--: is(from, Number)
		--: is(before, Number)
		local all, start, rule = {}, found.start, found.rule
		--: is(all, Set(Number))
		if not start then return {} end
		if rule then for _, clock in ipairs(repeats.clocks(rule, start.clock, from, before)) do all[clock] = true end
		elseif start.clock >= from and start.clock < before then all[start.clock] = true end
		for _, clock in ipairs(found.extra) do if clock >= from and clock < before then all[clock] = true end end
		for _, clock in ipairs(found.left_out) do all[clock] = nil end
		return sorted_set(all)
	end
	--: is_function(clocks_of, { Read, Number, Number }, { List(Number) })

	local function when_of(start, length)
		--: is(start, fields.Moment)
		--: is(length, Number)
		local zone = start.zone
		if start.is_day then
			local first = start.clock / 86400
			return { is = "days", first_day = days.from_number(first), last_day = days.from_number(first + math.max(1, math.floor(length / 86400)) - 1) }
		elseif not zone then return { is = "wall clock", from_clock = start.clock, to_clock = start.clock + length } end
		local from = zones.unix_seconds(zone, start.clock)
		return { is = "times", from_unix_seconds = from, to_unix_seconds = math.max(from, zones.unix_seconds(zone, start.clock + length)), zone_name = zone.name }
	end
	--: is_function(when_of, { fields.Moment, Number }, { calendars.When })

	local function guest(property)
		--: is(property, fields.Property)
		local address = fields.plain(property.value):gsub("^[Mm][Aa][Ii][Ll][Tt][Oo]:", "")
		return { name = fields.parameter(property, "CN"), address = address, answer = ANSWERS[fields.parameter(property, "PARTSTAT"):upper()] or "hasn't answered",
			is_needed = fields.parameter(property, "ROLE"):upper() ~= "OPT-PARTICIPANT" and fields.parameter(property, "ROLE"):upper() ~= "NON-PARTICIPANT", is_me = mine[address:lower()] == true }
	end
	--: is_function(guest, { fields.Property }, { calendars.Guest })

	-- What a When is for the file; nil and why: it can't be.
	local function start_of(when)
		--: is(when, calendars.When)
		if when.is == "days" then
			if not days.is_real(when.first_day) or not days.is_real(when.last_day) then return nil, 0, "there is no such day" end
			local first, last = days.number(when.first_day), days.number(when.last_day)
			if last < first then return nil, 0, "it ends before it begins" end
			return { clock = first * 86400, is_day = true, zone = nil }, (last - first + 1) * 86400, nil
		elseif when.is == "wall clock" then
			if when.to_clock < when.from_clock then return nil, 0, "it ends before it begins" end
			return { clock = math.floor(when.from_clock), is_day = false, zone = nil }, math.floor(when.to_clock) - math.floor(when.from_clock), nil
		end
		local name, from, to = when.zone_name, math.floor(when.from_unix_seconds), math.floor(when.to_unix_seconds)
		local zone = name and options.zones_of(name) or not name and zones.utc or nil
		if not zone then return nil, 0, "there is no zone called " .. (name or "") end
		if to < from then return nil, 0, "it ends before it begins" end
		local clock = zones.clock(zone, from)
		return { clock = clock
, is_day = false, zone = zone }, zones.clock(zone, to) - clock, nil
	end
	--: is_function(start_of, { calendars.When }, { Optional(fields.Moment), Number, Optional(String) })

	local function set_time(component, start, length)
		--: is(component, Component)
		--: is(start, fields.Moment)
		--: is(length, Number)
		fields.put(component, "DTSTART", fields.moment(start))
		fields.put(component, "DURATION", nil)
		fields.put(component, "DTEND", fields.moment({ clock = start.clock + length, is_day = start.is_day, zone = start.zone }))
	end
	-- Whoever reads it has to be told the rules of a zone (RFC 5545, section 3.2.19).
	local function add_zone(whole, start)
		--: is(whole, Component)
		--: is(start, fields.Moment)
		local zone = start.zone
		if not zone or zone.name == "UTC" then return end
		local all = fields.inner(whole, "VTIMEZONE")
		for _, one in ipairs(all) do if fields.text(one, "TZID") == zone.name then return end end
		local own = fields.zone(zone)
		if own then
			all[#all + 1] = own
			fields.put_inner(whole, "VTIMEZONE", all)
		end
	end
	--: is_function(add_zone, { Component, fields.Moment }, {})

	-- sequence: which version of the plan it is. Whoever only answers leaves it as it is (RFC 5546, section 2.1.4).
	local function stamp(component, is_new, is_answer)
		--: is(component, Component)
		--: is(is_new, Boolean)
		--: is(is_answer, Boolean)
		local now = fields.written(math.floor(tools.unix_time()), false) .. "Z"
		fields.put(component, "DTSTAMP", fields.property(now, nil))
		if is_new then return fields.put(component, "CREATED", fields.property(now, nil)) end
		fields.put(component, "LAST-MODIFIED", fields.property(now, nil))
		if not is_answer then fields.put(component, "SEQUENCE", fields.property((tonumber(fields.text(component, "SEQUENCE")) or 0) + 1, nil)) end
	end
	local function set_guests(component, invited)
		--: is(component, Component)
		--: is(invited, List(calendars.Invited))
		local before, all = {}, {}
		--: is(before, Map(String, fields.Property)); is(all, List(fields.Property))
		for _, one in ipairs(fields.all(component, "ATTENDEE")) do before[guest(one).address:lower()] = one end
		for i, one in ipairs(invited) do
			local known = before[one.address:lower()]
			all[i] = fields.property("mailto:" .. one.address, { CN = one.name, ROLE = one.is_needed and "REQ-PARTICIPANT" or "OPT-PARTICIPANT",
				PARTSTAT = known and fields.parameter(known, "PARTSTAT") or "NEEDS-ACTION", RSVP = "TRUE" })
		end
		fields.put_all(component, "ATTENDEE", all)
		local me = options.my_addresses[1]
		if #all == 0 then fields.put(component, "ORGANIZER", nil)
		elseif me and not fields.first(component, "ORGANIZER") then fields.put(component, "ORGANIZER", fields.property("mailto:" .. me, nil)) end
	end
	--: is_function(set_guests, { Component, List(calendars.Invited) }, {})
	-- Those that remind so long before the beginning, and all others.
	local function seconds_before(alarm)
		--: is(alarm, Component)
		local trigger = fields.first(alarm, "TRIGGER")
		local seconds = trigger and fields.parameter(trigger, "RELATED"):upper() ~= "END" and fields.seconds(fields.plain(trigger.value))
		return seconds and -seconds or nil
	end
	--: is_function(seconds_before, { Component }, { Optional(Number) })
	local function set_reminders(component, reminders, title)
		--: is(component, Component)
		--: is(reminders, List(calendars.Reminder))
		--: is(title, String)
		local all = {}
		--: is(all, List(Component))
		for _, one in ipairs(fields.inner(component, "VALARM")) do if not seconds_before(one) then all[#all + 1] = one end end
		for _, one in ipairs(reminders) do
			local alarm = {}
			--: is(alarm, Component)
			fields.put(alarm, "ACTION", fields.property("DISPLAY", nil))
			fields.put(alarm, "DESCRIPTION", fields.property(title, nil))
			fields.put(alarm, "TRIGGER", fields.property(fields.duration(-one.seconds_before), nil))
			all[#all + 1] = alarm
		end
		fields.put_inner(component, "VALARM", all)
	end
	--: is_function(set_reminders, { Component, List(calendars.Reminder), String }, {})
	local function set_labels(component, labels)
		--: is(component, Component)
		--: is(labels, List(String))
		fields.put(component, "CATEGORIES", #labels > 0 and fields.property(fields.list(labels), nil) or nil)
	end
	-- All but the time.
	local function apply(component, changes)
		--: is(component, Component)
		--: is(changes, EventChanges)
		local title, place, notes, link, labels, is_busy, is_canceled, guests, reminders = changes.title, changes.place, changes.notes, changes.link, changes.labels, changes.is_busy, changes.is_canceled, changes.guests, changes.reminders
		if title then fields.put_text(component, "SUMMARY", title) end
		if place then fields.put_text(component, "LOCATION", place) end
		if notes then fields.put_text(component, "DESCRIPTION", notes) end
		if link then fields.put_text(component, "URL", link) end
		if labels then set_labels(component, labels) end
		if is_busy ~= nil then fields.put(component, "TRANSP", fields.property(is_busy and "OPAQUE" or "TRANSPARENT", nil)) end
		if is_canceled ~= nil then fields.put(component, "STATUS", fields.property(is_canceled and "CANCELLED" or "CONFIRMED", nil)) end
		if guests then set_guests(component, guests) end
		if reminders then set_reminders(component, reminders, fields.text(component, "SUMMARY")) end
	end
	--: is_function(apply, { Component, EventChanges }, {})
	local function set_rule(component, rule, start)
		--: is(component, Component)
		--: is(rule, repeats.Repeats)
		--: is(start, fields.Moment)
		local words = rules.write(rule, function(clock)
			if start.is_day then return fields.written(clock, true) end
			local zone = start.zone
			return fields.written(zone and zones.unix_seconds(zone, clock) or clock, false) .. (zone and "Z" or "")
		end)
		-- What nobody could read again isn't written.
		local again, why = rules.read(words, function() return 0 end)
		if not again then return why or "it can't repeat like that" end
		fields.put(component, "RRULE", fields.rule(words))
		return nil
	end
	--: is_function(set_rule, { Component, repeats.Repeats, fields.Moment }, { Optional(String) })
	-- The events in it, the whole first and the others by their time.
	local function put_events(found, master, others)
		--: is(found, Read)
		--: is(master, Optional(Component))
		--: is(others, Map(Number, Component))
		local whole, all, keys = fields.copy(found.whole), {}, {}
		--: is(all, List(Component)); is(keys, Set(Number))
		if master then all[1] = master end
		for clock in pairs(others) do keys[clock] = true end
		for _, clock in ipairs(sorted_set(keys)) do all[#all + 1] = others[clock] end
		fields.put_inner(whole, "VEVENT", all)
		return whole
	end
	--: is_function(put_events, { Read, Optional(Component), Map(Number, Component) }, { Component })
	local function put_moments(component, name, clocks, start)
		--: is(component, Component)
		--: is(name, String)
		--: is(clocks, List(Number))
		--: is(start, fields.Moment)
		local all = {}
		--: is(all, List(fields.Property))
		for i, clock in ipairs(clocks) do all[i] = fields.moment({ clock = clock, is_day = start.is_day, zone = start.zone }) end
		fields.put_all(component, name, all)
	end
	--: is_function(put_moments, { Component, String, List(Number), fields.Moment }, {})
	local function text_of(whole)
		--: is(whole, Component)
		return content_lines.write(format, { is = "object", fields = whole }, "VCALENDAR")
	end
	--: is_function(text_of, { Component }, { String })
	local function not_now(told, why)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(why, String)
		local trouble = results.failed(why)
		tools.wake(function() told(trouble) end, tools.now_ms())
		return { stop = function() end }
	end
	--: is_function(not_now, { Function({ results.Trouble }, {}), String }, { Running })

	-- A key is that of the card, and in front which time it is, or this for what doesn't repeat, so that it can be moved.
	local ONCE = "once"
	local make
	-- Tells the event of this clock in a card as it is after a change; nil: the first there is.
	local function tell(clock, told)
		--: is(clock, Optional(Number))
		--: is(told, results.Told(Event))
		return function(result)
			--: is(result, results.Result(card.Card))
			if result.is ~= "done" then return told(result) end
			local found = read(result.value)
			local event = found and make(found, clock)
			if event then told(results.done(event)) else told({ is = "unclear", why = "it was written, but can't be understood" }) end
		end
	end
	--: is_function(tell, { Optional(Number), results.Told(Event) }, { results.Told(card.Card) })

	-- With all its times moved by so much, and beginning like this.
	local function moved(found, start, length)
		--: is(found, Read)
		--: is(start, fields.Moment)
		--: is(length, Number)
		local master, before = found.master, found.start
		if not master or not before then return nil, {}, "it doesn't repeat" end
		local own, by = fields.copy(master), start.clock - before.clock
		local rule, others = found.rule, {}
		--: is(others, Map(Number, Component))
		if rule then
			local by_days = math.floor(start.clock / 86400) - math.floor(before.clock / 86400)
			local has_days = #rule.days_of_month + #rule.days_of_year + #rule.weeks_of_year + #rule.months + #rule.positions > 0
			local weekdays = {}
			--: is(weekdays, List(repeats.RepeatedDay))
			for i, one in ipairs(rule.weekdays) do
				has_days = has_days or one.nth ~= nil
				weekdays[i] = { weekday = (one.weekday - 1 + by_days) % 7 + 1, nth = nil }
			end
			if by_days ~= 0 and has_days then return nil, {}, "it repeats on certain days, so it has to be said how it repeats then" end
			if start.clock % 86400 ~= before.clock % 86400 and #rule.hours + #rule.minutes + #rule.seconds > 0 then return nil, {}, "it repeats at certain times, so it has to be said how it repeats then" end
			local last = rule.last_clock
			local new = { unit = rule.unit, every = rule.every, times = rule.times, last_clock = last and last + by, months = rule.months, weeks_of_year = rule.weeks_of_year, days_of_year = rule.days_of_year, days_of_month = rule.days_of_month,
				weekdays = by_days == 0 and rule.weekdays or weekdays, hours = rule.hours, minutes = rule.minutes, seconds = rule.seconds, positions = rule.positions, week_starts_on = rule.week_starts_on } --: is(new, repeats.Repeats)
			local why = set_rule(own, new, start)
			if why then return nil, {}, why end
		end
		set_time(own, start, length)
		local function shifted(clocks)
			--: is(clocks, List(Number))
			local all = {}
			--: is(all, List(Number))
			for i, clock in ipairs(clocks) do all[i] = clock + by end
			return all
		end
		put_moments(own, "RDATE", shifted(found.extra), start)
		put_moments(own, "EXDATE", shifted(found.left_out), start)
		for clock, one in pairs(found.others) do
			local other = fields.copy(one)
			fields.put(other, "RECURRENCE-ID", fields.moment({ clock = clock + by, is_day = start.is_day, zone = start.zone }))
			local begins = fields.first(one, "DTSTART")
			local moment = begins and found.moments(begins)[1]
			-- One that was only changed otherwise moves along.
			if moment and moment.clock == clock and moment.is_day == before.is_day then set_time(other, { clock = clock + by, is_day = start.is_day, zone = start.zone }, length) end
			others[clock + by] = other
		end
		return own, others, nil
	end
	--: is_function(moved, { Read, fields.Moment, Number }, { Optional(Component), Map(Number, Component), Optional(String) })

	-- Only what is before this clock, or only what is from it on. How often it repeated before that counts.
	local function part_of(found, master, clock, is_before)
		--: is(found, Read)
		--: is(master, Component)
		--: is(clock, Number)
		--: is(is_before, Boolean)
		local own, start, rule, others = fields.copy(master), found.start, found.rule, {}
		--: is(others, Map(Number, Component))
		if not start then return nil end
		if rule then
			local times = rule.times
			local count = times and #repeats.clocks(rule, start.clock, start.clock, clock) or 0
			local last = rule.last_clock
			local new = { unit = rule.unit, every = rule.every, times = times and not is_before and times - count or nil, last_clock = last, months = rule.months, weeks_of_year = rule.weeks_of_year, days_of_year = rule.days_of_year,
				days_of_month = rule.days_of_month, weekdays = rule.weekdays, hours = rule.hours, minutes = rule.minutes, seconds = rule.seconds, positions = rule.positions, week_starts_on = rule.week_starts_on } --: is(new, repeats.Repeats)
			if is_before then new.last_clock = clock - (start.is_day and 86400 or 1) end
			set_rule(own, new, start)
		end
		local function some(clocks)
			--: is(clocks, List(Number))
			local all = {}
			--: is(all, List(Number))
			for _, one in ipairs(clocks) do if (one < clock) == is_before then all[#all + 1] = one end end
			return all
		end
		--: is_function(some, { List(Number) }, { List(Number) })
		put_moments(own, "RDATE", some(found.extra), start)
		put_moments(own, "EXDATE", some(found.left_out), start)
		for at, one in pairs(found.others) do if (at < clock) == is_before then others[at] = one end end
		local whole = put_events(found, own, others)
		if not is_before then
			set_time(own, { clock = clock, is_day = start.is_day, zone = start.zone }, found.length)
			whole = put_events(found, own, others)
		end
		return whole
	end
	--: is_function(part_of, { Read, Component, Number, Boolean }, { Optional(Component) })

	local function with_uid(whole, uid)
		--: is(whole, Component)
		--: is(uid, String)
		for _, one in ipairs(fields.inner(whole, "VEVENT")) do fields.put(one, "UID", fields.property(uid, nil)) end
	end
	--: is_function(with_uid, { Component, String }, {})
	local function new_uid() return hash.hex(tools.random(16)) end

	local function is_invited(component)
		--: is(component, Component)
		for _, one in ipairs(fields.all(component, "ATTENDEE")) do if guest(one).is_me then return true end end
		return false
	end
	--: is_function(is_invited, { Component }, { Boolean })
	local function series_of(found, clock)
		--: is(found, Read)
		--: is(clock, Number)
		local master, start, own = found.master, found.start, found.card
		local replace, remove, add = own.replace, own.remove, cards.add
		if not master or not start or not replace or not remove or not add then return nil end
		if not found.rule and not fields.first(master, "RRULE") and #found.extra == 0 then return nil end
		local first = start.clock
		local function change_all(which, changes, told, next_)
			--: is(which, Read)
			--: is(changes, EventChanges)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({ Component, Number }, { Running }))
			local whole_master, begins = which.master, which.start
			if not whole_master or not begins then return not_now(told, "it doesn't repeat") end
			local others, at, when = which.others, begins.clock, changes.when
			local new = fields.copy(whole_master)
			local moment = begins
			if when then
				local to, length, why = start_of(when)
				if not to then return not_now(told, why or "") end
				local all, shifted, problem = moved(which, to, length)
				if not all then return not_now(told, problem or "") end
				new, others, at, moment = all, shifted, to.clock, to
			end
			apply(new, changes)
			stamp(new, false, false)
			local whole = put_events(which, new, others)
			add_zone(whole, moment)
			return next_(whole, at)
		end
		--: is_function(change_all, { Read, EventChanges, Function({ results.Trouble }, {}), Function({ Component, Number }, { Running }) }, { Running })
		local function remove_from_here(told)
			--: is(told, results.Told(card.Card))
			local whole = part_of(found, master, clock, true)
			if not whole then return not_now(told, "it doesn't repeat") end
			return replace(text_of(whole), told)
		end
		--: is_function(remove_from_here, { results.Told(card.Card) }, { Running })
		return { repeats = found.rule, extra_clocks = found.extra, left_out_clocks = found.left_out, change_all = function(changes, told)
			return change_all(found, changes, told, function(whole, at) return replace(text_of(whole), tell(at, told)) end)
		end, change_from_here = function(changes, told)
			if clock == first then return change_all(found, changes, told, function(whole, at) return replace(text_of(whole), tell(at, told)) end) end
			local after = part_of(found, master, clock, false)
			local later = after and read({ key = "", text = text_of(after) })
			if not later then return not_now(told, "it can't be split") end
			return change_all(later, changes, told, function(whole, at)
				local uid, steps = new_uid(), results.steps()
				with_uid(whole, uid)
				steps.now(add({ uid = uid, text = text_of(whole) }, function(added)
					if added.is ~= "done" then return told(added) end
					steps.now(remove_from_here(function(shortened)
						if shortened.is == "done" then return tell(at, told)(added) end
						local take_back = added.value.remove
						local function both() told({ is = "unclear", why = "the times from there on may be there twice: " .. results.why(shortened) }) end
						if not take_back then return both() end
						take_back(function(taken) if taken.is == "done" then told(shortened) else both() end end)
					end))
				end))
				return steps.running
			end)
		end, repeat_differently = function(rule, told)
			local new, others = fields.copy(master), {}
			--: is(others, Map(Number, Component))
			local why = set_rule(new, rule, start)
			if why then return not_now(told, why) end
			stamp(new, false, false)
			-- Of those that were changed on their own, the ones that still come up.
			for at, one in pairs(found.others) do if repeats.clocks(rule, first, at, at + 1)[1] then others[at] = one end end
			return replace(text_of(put_events(found, new, others)), tell(first, told))
		end, remove_all = remove, remove_from_here = function(told)
			if clock == first then return remove(told) end
			return remove_from_here(function(result) if result.is == "done" then told(results.nothing) else told(result) end end)
		end, answer_all = is_invited(master) and function(said, told)
			local new = fields.copy(master)
			set_answer(new, said, mine)
			stamp(new, false, true)
			return replace(text_of(put_events(found, new, found.others)), tell(clock, told))
		end or nil }
	end
	--: is_function(series_of, { Read, Number }, { Optional(calendars.Series) })

	-- clock: which of its times; nil: the first there is.
	make = function(found, wanted)
		--: is(found, Read)
		--: is(wanted, Optional(Number))
		local clock, master, start = wanted, found.master, found.start
		if not clock then
			local at = {}
			--: is(at, Set(Number))
			if start then
				local own = clocks_of(found, start.clock, start.clock + WAY_BACK / 40)[1]
				if own then at[own] = true end
			end
			for one in pairs(found.others) do at[one] = true end
			clock = sorted_set(at)[1] or start and start.clock
		end
		if not clock then return nil end
		local at = clock
		local other = found.others[at]
		local component = other or master
		if not component then return nil end
		local begins, length = start and { clock = at, is_day = start.is_day, zone = start.zone } or nil, found.length
		--: is(begins, Optional(fields.Moment))
		if other then
			local said = fields.first(other, "DTSTART")
			begins = said and found.moments(said)[1] or begins
			if begins then length = length_of(other, begins, found.moments) end
		end
		if not begins then return nil end
		local moment, long = begins, length
		local guests, reminders, i_am = {}, {}, nil
		--: is(guests, List(calendars.Guest)); is(reminders, List(calendars.Reminder)); is(i_am, Optional(calendars.Guest))
		for i, one in ipairs(fields.all(component, "ATTENDEE")) do
			local own = guest(one)
			guests[i] = own
			if own.is_me then i_am = own end
		end
		for _, one in ipairs(fields.inner(component, "VALARM")) do
			local seconds = seconds_before(one)
			if seconds then reminders[#reminders + 1] = { seconds_before = seconds } end
		end
		local organizer = fields.first(component, "ORGANIZER")
		local replace, remove = found.card.replace, found.card.remove
		local is_single = not found.rule and #found.extra == 0

		-- This one time with something else in it: itself, or beside the whole.
		local function change_this(edit, is_answer, told)
			--: is(edit, Function({ Component }, {}))
			--: is(is_answer, Boolean)
			--: is(told, results.Told(Event))
			if not replace then return not_now(told, "it can only be read") end
			local own = fields.copy(component)
			local whole
			if other or not is_single then
				if not other then
					for _, name in ipairs({ "RRULE", "RDATE", "EXDATE" }) do own[name] = nil end
					set_time(own, moment, long)
					fields.put(own, "RECURRENCE-ID", fields.moment(moment))
				end
				edit(own)
				local others = {}
				--: is(others, Map(Number, Component))
				for key, one in pairs(found.others) do others[key] = one end
				others[at] = own
				whole = put_events(found, master, others)
			else
				edit(own)
				whole = put_events(found, own, found.others)
			end
			stamp(own, false, is_answer)
			local begins_now = fields.first(own, "DTSTART")
			local now = begins_now and found.moments(begins_now)[1]
			add_zone(whole, now or moment)
			return replace(text_of(whole), tell(not other and is_single and now and now.clock or at, told))
		end
		--: is_function(change_this, { Function({ Component }, {}), Boolean, results.Told(Event) }, { Running })

		local change = replace and function(changes, told)
			--: is(changes, EventChanges)
			--: is(told, results.Told(Event))
			local when = changes.when
			local to, new_length, why = moment, long, nil
			if when then
				local new, own_length, own_why = start_of(when)
				if not new then return not_now(told, own_why or "") end
				to, new_length, why = new, own_length, own_why
			end
			if why then return not_now(told, why) end
			return change_this(function(own)
				if when then set_time(own, to, new_length) end
				apply(own, changes)
			end, false, told)
		end or nil
		local remove_this = replace and remove and function(told)
			--: is(told, results.Told(results.Nothing))
			local whole_start = start
			if is_single and not other or not master or not whole_start then return remove(told) end
			local own, others, left_out = fields.copy(master), {}, {}
			--: is(others, Map(Number, Component)); is(left_out, List(Number))
			for i, one in ipairs(found.left_out) do left_out[i] = one end
			left_out[#left_out + 1] = at
			put_moments(own, "EXDATE", left_out, whole_start)
			stamp(own, false, false)
			for key, one in pairs(found.others) do if key ~= at then others[key] = one end end
			return replace(text_of(put_events(found, own, others)), function(result) if result.is == "done" then told(results.nothing) else told(result) end end)
		end or nil
		local answer = replace and i_am and function(said, told)
			--: is(said, calendars.Answer)
			--: is(told, results.Told(Event))
			return change_this(function(own) set_answer(own, said, mine) end, true, told)
		end or nil
		return { key = (is_single and next(found.others) == nil and ONCE or ("%.0f"):format(at)) .. " " .. found.card.key, icalendar = found.card.text, title = fields.text(component, "SUMMARY"),
 when = when_of(moment, long), place = fields.text(component, "LOCATION"), notes = fields.text(component, "DESCRIPTION"), link = fields.text(component, "URL"),
			labels = fields.texts(component, "CATEGORIES"), is_busy = fields.text(component, "TRANSP"):upper() ~= "TRANSPARENT", is_canceled = fields.text(component, "STATUS"):upper() == "CANCELLED", guests = guests,
			organizer = organizer and guest(organizer) or nil, reminders = reminders, series = series_of(found, at), change = change, remove = remove_this, answer = answer }
	end
	--: is_function(make, { Read, Optional(Number) }, { Optional(Event) })

	local add = cards.add
	local function look(told) return cards.list({ component = "VEVENT", from_unix_seconds = nil, before_unix_seconds = nil }, told) end
	--: is_function(look, { results.Told(List(card.Card)) }, { Running })
	local calendar = { name = options.name, list_events = function(period, told)
		local function unix_of(clock) return zones.unix_seconds(here, clock) end
		return cards.list({ component = "VEVENT", from_unix_seconds = period.from_unix_seconds, before_unix_seconds = period.before_unix_seconds }, function(listed)
			if listed.is ~= "done" then return told(listed) end
			local all, losses, starts = {}, {}, {}
			--: is(all, List(Event)); is(losses, List(results.Loss)); is(starts, Map(Event, Number))
			for _, one in ipairs(listed.value) do
				local found = read(one)
				if not found or #fields.inner(found.whole, "VEVENT") == 0 then
					if not found then losses[#losses + 1] = { what = one.key, why = "it isn't a calendar" } end
					continue
				end
				local problem, master = found.problem, found.master
				if problem then losses[#losses + 1] = { what = one.key, content = master and fields.text(master, "SUMMARY") or nil, why = problem } end
				local wanted = {}
				--: is(wanted, Set(Number))
				-- A day more on both sides, as it's by the clocks of its zone.
				for _, clock in ipairs(clocks_of(found, period.from_unix_seconds - found.length - 2 * 86400, period.before_unix_seconds + 2 * 86400)) do wanted[clock] = true end
				for clock in pairs(found.others) do wanted[clock] = true end
				for _, clock in ipairs(sorted_set(wanted)) do
					local event = make(found, clock)
					if event then
						local from, to = calendars.times_of(event.when, unix_of)
						if from < period.before_unix_seconds and (to > period.from_unix_seconds or from == to and from >= period.from_unix_seconds) then
							all[#all + 1] = event
							starts[event] = from
						end
					end
				end
			end
			table.sort(all, function(a, b)
				local x, y = starts[a] or 0, starts[b] or 0
				if x ~= y then return x < y end
				return a.title < b.title
			end)
			told(results.with_losses(all, losses))
		end)
	end, find_one = function(key, told)
		local which, own = key:match("^(%S+) (.*)$")
		return cards.find_one(own or "", function(got)
			if got.is ~= "done" then return told(got) end
			local there = got.value
			if not there then return told(results.done(nil)) end
			local found, clock = read(there), tonumber(which or "")
			if not found then return told(results.failed("it isn't a calendar")) end
			-- One that has begun to repeat since is told as its first time.
			if clock and not found.others[clock] and not clocks_of(found, clock, clock + 1)[1] then return told(results.done(nil)) end
			told(results.done(make(found, clock)))
		end)
	end, add_event = add and function(event, told)
		--: is(event, calendars.NewEvent)
		--: is(told, results.Told(Event))
		local start, length, why = start_of(event.when)
		if not start then return not_now(told, why or "") end
		local own, whole, uid = {}, {}, new_uid()
		--: is(own, Component); is(whole, Component)
		fields.put(own, "UID", fields.property(uid, nil))
		stamp(own, true, false)
		set_time(own, start, length)
		apply(own, { title = event.title, place = event.place, notes = event.notes, link = event.link, labels = event.labels, is_busy = event.is_busy, guests = event.guests, reminders = event.reminders })
		local rule = event.repeats
		local problem = rule and set_rule(own, rule, start)
		if problem then return not_now(told, problem) end
		fields.put(whole, "VERSION", fields.property("2.0", nil))
		fields.put(whole, "PRODID", fields.property("-//everything//calendars//EN", nil))
		fields.put_inner(whole, "VEVENT", { own })
		add_zone(whole, start)
		return add({ uid = uid, text = text_of(whole) }, tell(start.clock, told))
	end or nil, follow_changes = function(follower)
		return card.followed(tools, options.poll_ms, cards, { started = follower.started, interrupted = follower.interrupted, heard = function(changed)
			local found = read(changed.card)
			local event = found and make(found, nil)
			if not event then return end
			if changed.is == "added" then follower.heard({ is = "added", event = event }) elseif changed.is == "changed" then follower.heard({ is = "changed", event = event }) else follower.heard({ is = "removed", event = event }) end
		end })
	end, remove_with_all_events = cards.remove_all } --: is(calendar, calendars.Calendar)
	local function first_of(own)
		--: is(own, card.Card)
		local found = read(own)
		return found and make(found, nil)
	end
	--: is_function(first_of, { card.Card }, { Optional(Event) })
	calendars.sources[calendar] = card.source({ tools = tools, poll_ms = options.poll_ms, cards = cards, make = first_of, find_one = function(key, told)
		return cards.find_one(key, function(got)
			if got.is ~= "done" then return told(got) end
			told(results.done(got.value and first_of(got.value)))
		end)
	end, properties_of = function(event) return calendars.properties_of(event, function(clock) return zones.unix_seconds(options.here, clock) end) end })
	return { calendar = calendar, event_of
 = function(own, clock)
		local found = read(own)
		return found and make(found, clock)
	end }
end
--: is_function(M.of, { Options }, { Kept })
function M.calendar(options) return M.of(options).calendar end
--: is_function(M.calendar, { Options }, { calendars.Calendar })

return M
