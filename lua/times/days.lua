-- Days of the Gregorian calendar, and clocks on the wall: what a clock shows in some place, without which place.
--
--   Day: month: 1 to 12
--   Clock: a number: the seconds from 1970-01-01 00:00 to what the clock shows, as if there were no zones. It isn't a time: zones.lua makes one of it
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

function M.number(day)
	--: is(day, Day)
	return http.days(day.year, day.month, day.day)
end
--: is_function(M.number, { Day }, { Number })

-- Howard Hinnant, "chrono-Compatible Low-Level Date Algorithms", civil_from_days.
function M.from_number(number)
	--: is(number, Number)
	local z = number + 719468
	local era = floor(z / 146097)
	local of_era = z - era * 146097
	local year_of_era = floor((of_era - floor(of_era / 1460) + floor(of_era / 36524) - floor(of_era / 146096)) / 365)
	local of_year = of_era - (365 * year_of_era + floor(year_of_era / 4) - floor(year_of_era / 100))
	local shifted = floor((5 * of_year + 2) / 153)
	local month = shifted < 10 and shifted + 3 or shifted - 9
	return { year = year_of_era + era * 400 + (month <= 2 and 1 or 0), month = month, day = of_year - floor((153 * shifted + 2) / 5) + 1 }
end
--: is_function(M.from_number, { Number }, { Day })

function M.clock(day, hour, minute, second)
	--: is(day, Day)
	return M.number(day) * 86400 + hour * 3600 + minute * 60 + second
end
--: is_function(M.clock, { Day, Number, Number, Number }, { Number })

function M.parts(clock)
	--: is(clock, Number)
	local number = floor(clock / 86400)
	local left = clock - number * 86400
	return M.from_number(number), floor(left / 3600), floor(left / 60) % 60, left % 60
end
--: is_function(M.parts, { Number }, { Day, Number, Number, Number })

-- 1970-01-01 was a Thursday.
function M.weekday(number) return (number + 3) % 7 + 1 end
--: is_function(M.weekday, { Number }, { Number })

function M.in_month(year, month)
	--: is(year, Number)
	--: is(month, Number)
	if month == 2 then return year % 4 == 0 and (year % 100 ~= 0 or year % 400 == 0) and 29 or 28 end
	return (month == 4 or month == 6 or month == 9 or month == 11) and 30 or 31
end
--: is_function(M.in_month, { Number, Number }, { Number })

function M.is_real(day)
	--: is(day, Day)
	return day.month >= 1 and day.month <= 12 and day.month % 1 == 0 and day.day >= 1 and day.day % 1 == 0 and day.day <= M.in_month(day.year, day.month)
end
--: is_function(M.is_real, { Day }, { Boolean })

return M
