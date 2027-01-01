-- Dates in the Gregorian calendar, and local times without a time zone.
-- A clock value is the number of seconds from 1970-01-01 00:00 to a local date and time, as if there were no time zones. It isn't a point
-- in time: times.time_zones converts it.
-- A day number is the number of days since 1970-01-01.
local http = require("net.http")

local M = {}

-- month: 1 to 12.
--: Day = { year = Number, month = Number, day = Number }

local floor = math.floor

function M.day_number_from_day(day)
	--: is(day, Day)
	--: returns(Number)
	return http.unix_day_from_date(day.year, day.month, day.day)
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

-- Returns the day, hour, minute and second.
function M.date_and_time_from_clock(clock)
	--: is(clock, Number)
	--: returns(Day, Number, Number, Number)
	local day_number = floor(clock / 86400)
	local remaining_seconds = clock - day_number * 86400
	return M.day_from_day_number(day_number), floor(remaining_seconds / 3600), floor(remaining_seconds / 60) % 60, remaining_seconds % 60
end

-- Returns 1 for Monday to 7 for Sunday. 1970-01-01 was a Thursday.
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

-- Returns whether this day exists.
function M.is_valid_day(day)
	--: is(day, Day)
	--: returns(Boolean)
	return day.month >= 1 and day.month <= 12 and day.month % 1 == 0 and day.day >= 1 and day.day % 1 == 0 and day.day <= M.get_days_in_month(day.year, day.month)
end

return M
