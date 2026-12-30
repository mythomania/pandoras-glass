-- Days of the Gregorian calendar, and clocks on the wall: what a clock shows in some place, without which place.
--
--   Day: month: 1 to 12
--   Clock: a number: the seconds from 1970-01-01 00:00 to what the clock shows, as if there were no zones. It isn't a time: time_zones.lua makes one of it
--
--   days.number(day) -> days since 1970-01-01. days.from_number(number) -> a Day
--   days.clock(day, hour, minute, second) -> a Clock. days.parts(clock) -> Day, hour, minute, second
--   days.weekday(number) -> 1 for Monday to 7 for Sunday
--   days.in_month(year, month) -> how many days it has
--   days.is_real(day) -> whether there is such a day
local http = require("net.http")

local M = {}

--: Day = { year = Number, month = Number, day = Number }

local floor = math.floor

function M.day_number_from_day(day)
	--: is(day, Day)
	--: returns(Number)
	return http.days(day.year, day.month, day.day)
end

-- Howard Hinnant, "chrono-Compatible Low-Level Date Algorithms", civil_from_days.
function M.day_from_day_number(day_number)
	--: is(day_number, Number)
	--: returns(Day)
	local shifted_day_number = day_number + 719468
	local era = floor(shifted_day_number / 146097)
	local day_of_era = shifted_day_number - era * 146097
	local year_of_era = floor((day_of_era - floor(day_of_era / 1460) + floor(day_of_era / 36524) - floor(day_of_era / 146096)) / 365)
	local day_of_year = day_of_era - (365 * year_of_era + floor(year_of_era / 4) - floor(year_of_era / 100))
	local shifted_month = floor((5 * day_of_year + 2) / 153)
	local month = shifted_month < 10 and shifted_month + 3 or shifted_month - 9
	return { year = year_of_era + era * 400 + (month <= 2 and 1 or 0), month = month, day = day_of_year - floor((153 * shifted_month + 2) / 5) + 1 }
end

function M.clock_from_date_and_time(day, hour, minute, second)
	--: is(day, Day)
	--: is(hour, Number); is(minute, Number); is(second, Number)
	--: returns(Number)
	return M.day_number_from_day(day) * 86400 + hour * 3600 + minute * 60 + second
end

function M.date_and_time_from_clock(clock)
	--: is(clock, Number)
	--: returns(Day, Number, Number, Number)
	local day_number = floor(clock / 86400)
	local remaining_seconds = clock - day_number * 86400
	return M.day_from_day_number(day_number), floor(remaining_seconds / 3600), floor(remaining_seconds / 60) % 60, remaining_seconds % 60
end

-- 1970-01-01 was a Thursday.
function M.weekday_from_day_number(day_number)
	--: is(day_number, Number)
	--: returns(Number)
	return (day_number + 3) % 7 + 1
end

function M.get_days_in_month(year, month)
	--: is(year, Number)
	--: is(month, Number)
	--: returns(Number)
	if month == 2 then return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0) and 29 or 28 end
	return (month == 4 or month == 6 or month == 9 or month == 11) and 30 or 31
end

function M.is_valid_day(day)
	--: is(day, Day)
	--: returns(Boolean)
	return day.month >= 1 and day.month <= 12 and day.month % 1 == 0 and day.day >= 1 and day.day % 1 == 0 and day.day <= M.get_days_in_month(day.year, day.month)
end

return M
