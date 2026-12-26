-- The birthdays of the people in an address book, as a calendar that can only be read.
--
--   birthdays(book, here) -> a calendar.Calendar. here: a times.zones' Zone. On February 29 somebody is celebrated only in the years that have one
local calendars = require("calendars.calendar")
local days = require("times.days")
local people = require("people.people")
local results = require("results")
local zones = require("times.zones")

--: local Event = calendars.Event

return function(book, here)
	--: is(book, people.AddressBook)
	--: is(here, zones.Zone)
	return { name = book.name, list_events = function(period, told)
		--: is(period, calendars.Period)
		--: is(told, results.Told(results.WithLosses(List(Event))))

		return results.list_all_with_losses(book.list_people, function(listed)
			--: is(listed, results.Result(results.WithLosses(List(people.Person))))
			if listed.is ~= "done" then return told(listed) end
			local first, last = days.parts(zones.clock(here, period.from_unix_seconds)), days.parts(zones.clock(here, period.before_unix_seconds - 1))
			local all, starts = {}, {}
			--: is(all, List(Event)); is(starts, Map(Event, Number))
			for _, person in ipairs(listed.value.value) do
				local birthday = person.birthday
				if birthday then
					local born = birthday.year
					for year = born and math.max(born, first.year) or first.year, last.year do
						local day = { year = year, month = birthday.month, day = birthday.day } --: is(day, days.Day)
						if days.is_real(day) then
							local clock = days.number(day) * 86400
							local from, to = zones.unix_seconds(here, clock), zones.unix_seconds(here, clock + 86400)
							if from < period.before_unix_seconds and to > period.from_unix_seconds then
								local event = { icalendar = nil, title = person.name, when = { is = "days", first_day = day, last_day = day }, place = "", notes = born and tostring(year - born) or "", link = "", labels = {}, is_busy = false, is_canceled = false, guests = {},
									organizer = nil, reminders = {}, series = nil, change = nil, remove = nil, answer = nil } --: is(event, Event)
								all[#all + 1] = event
								starts[event] = from
							end
						end
					end
				end
			end
			table.sort(all, function(a, b) return (starts[a] or 0) < (starts[b] or 0) end)
			told(results.with_losses(all, listed.value.losses))
		end)
	end }
end
