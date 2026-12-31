-- The birthdays of the people in an address book, as a calendar that can only be read.
--
--   birthdays(book, here) -> a calendar.Calendar. here: a times.time_zones' Zone. On February 29 somebody is celebrated only in the years that have one
local calendars = require("calendars.calendar")
local days = require("times.days")
local people = require("people.people")
local results = require("results")
local zones = require("times.time_zones")

--: local Event = calendars.Event

-- nil if there is none in that year.
local function birthday_in(person, year)
	--: is(person, people.Person); is(year, Number)
	--: returns(Optional(Event))
	local birthday = person.birthday
	if not birthday then return nil end
	local born, day = birthday.year, { year = year, month = birthday.month, day = birthday.day } --: is(day, days.Day)
	if born and year < born or not days.is_valid_day(day) then return nil end
	return { key = year .. " " .. person.key, icalendar = nil, title = person.name, when = { discriminator = "days", first_day = day, last_day = day }, place = "", notes = born and tostring(year - born) or "", link = "", labels = {}, is_busy = false, is_canceled = false, guests = {},
		organizer = nil, reminders = {}, series = nil, change = nil, remove = nil, answer = nil }
end

return function(book, here)
	--: is(book, people.AddressBook)
	--: is(here, zones.TimeZone)
	return { name = book.name, list_events = function(period, told)
		--: is(period, calendars.Period)
		--: is(told, results.ResultCallback(results.WithDataLosses(List(Event))))

		return results.list_all_with_data_losses(book.list_people, function(listed)
			--: is(listed, results.Result(results.WithDataLosses(List(people.Person))))
			if listed.discriminator ~= "done" then return told(listed) end
			local first, last = days.date_and_time_from_clock(zones.clock_from_unix_seconds(here, period.from_unix_seconds)), days.date_and_time_from_clock(zones.clock_from_unix_seconds(here, period.before_unix_seconds - 1))
			local all, starts = {}, {}
			--: is(all, List(Event)); is(starts, Map(Event, Number))
			for _, person in ipairs(listed.value.value) do
				for year = first.year, last.year do
					local event, birthday = birthday_in(person, year), person.birthday
					if not event or not birthday then continue end
					local clock = days.day_number_from_day({ year = year, month = birthday.month, day = birthday.day }) * 86400
					local from, to = zones.unix_seconds_from_clock(here, clock), zones.unix_seconds_from_clock(here, clock + 86400)
					if from < period.before_unix_seconds and to > period.from_unix_seconds then
						all[#all + 1] = event
						starts[event] = from
					end
				end
			end
			table.sort(all, function(a, b) return (starts[a] or 0) < (starts[b] or 0) end)
			told(results.success_with_data_losses(all, listed.value.data_losses))
		end)
	end, find_one = function(key, told)
		--: is(key, String); is(told, results.ResultCallback(Optional(Event)))
		local year, own = key:match("^(%d+) (.*)$")
		return book.find_one(own or "", function(found)
			if found.discriminator ~= "done" then return told(found) end
			local person = found.value
			told(results.success(person and birthday_in(person, tonumber(year or "") or 0)))
		end)
	end }
end
