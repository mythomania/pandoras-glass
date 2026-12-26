-- A Repeats (repeats.lua) as calendars write it (RFC 5545, section 3.3.10): { FREQ = "MONTHLY", BYDAY = "-1FR" }.
--
--   rules.read(words, clock_of) -> a Repeats, or nil and why not. clock_of(text) -> the Clock of what UNTIL has, or nil
--   rules.write(repeats, until_) -> the words. until_(clock) -> how UNTIL is written
local repeats = require("times.repeats")

local M = {}

--: Words = Map(String, String)

local UNITS = { SECONDLY = "second", MINUTELY = "minute", HOURLY = "hour", DAILY = "day", WEEKLY = "week", MONTHLY = "month", YEARLY = "year" }
--: is(UNITS, Map(String, repeats.Unit))
local WEEKDAYS = { "MO", "TU", "WE", "TH", "FR", "SA", "SU" }
local NUMBERS = {}
--: is(NUMBERS, Map(String, Number))
for i, name in ipairs(WEEKDAYS) do NUMBERS[name] = i end

local function numbers(text, least, most, is_signed)
	--: is(text, Optional(String))
	--: is(least, Number)
	--: is(most, Number)
	--: is(is_signed, Boolean)
	local all = {}
	--: is(all, List(Number))
	for one in (text or ""):gmatch("[^,]+") do
		--: is(one, String)
		local own = tonumber(one:match("^[+-]?%d+$") or "")
		local size = own and math.abs(own)
		if not own or not size or size < least or size > most or own < 0 and not is_signed then error("not a number that fits: " .. one, 0) end
		all[#all + 1] = own
	end
	return all
end
--: is_function(numbers, { Optional(String), Number, Number, Boolean }, { List(Number) })

function M.read(words, clock_of)
	--: is(words, Words)
	--: is(clock_of, Function({ String }, { Optional(Number) }))
	return attempt(function()
		local unit = UNITS[(words.FREQ or ""):upper()]
		if not unit then error("it doesn't specify how often it repeats", 0) end
		local every, count, until_ = tonumber(words.INTERVAL or "1"), tonumber(words.COUNT or ""), words.UNTIL
		if not every or every < 1 or every % 1 ~= 0 then error("not an interval: " .. (words.INTERVAL or ""), 0) end
		local last = until_ and clock_of(until_)
		if until_ and not last then error("not a time: " .. until_, 0) end
		local weekdays = {}
		--: is(weekdays, List(repeats.RepeatedDay))
		for one in (words.BYDAY or ""):gmatch("[^,]+") do
			--: is(one, String)
			local nth, name = one:match("^([+-]?%d*)(%a%a)$")
			local weekday = NUMBERS[(name or ""):upper()]
			if not nth or not weekday then error("not a day of the week: " .. one, 0) end
			weekdays[#weekdays + 1] = { weekday = weekday, nth = tonumber(nth) }
		end
		local own = { unit = unit, every = every, times = count, last_clock = last, months = numbers(words.BYMONTH, 1, 12, false), weeks_of_year = numbers(words.BYWEEKNO, 1, 53, true),
			days_of_year = numbers(words.BYYEARDAY, 1, 366, true), days_of_month = numbers(words.BYMONTHDAY, 1, 31, true), weekdays = weekdays, hours = numbers(words.BYHOUR, 0, 23, false),
			minutes = numbers(words.BYMINUTE, 0, 59, false), seconds = numbers(words.BYSECOND, 0, 60, false), positions = numbers(words.BYSETPOS, 1, 366, true), week_starts_on = NUMBERS[words.WKST or "MO"] or 1 }
		--: is(own, repeats.Repeats)
		return own
	end)
end
--: is_function(M.read, { Words, Function({ String }, { Optional(Number) }) }, { Optional(repeats.Repeats), Optional(String) })

function M.write(rule, until_)
	--: is(rule, repeats.Repeats)
	--: is(until_, Function({ Number }, { String }))
	local words = {}
	--: is(words, Words)
	for name, unit in pairs(UNITS) do if unit == rule.unit then words.FREQ = name end end
	if rule.every ~= 1 then words.INTERVAL = ("%d"):format(rule.every) end
	local times, last = rule.times, rule.last_clock
	if times then words.COUNT = ("%d"):format(times) elseif last then words.UNTIL = until_(last) end
	local function add(name, list)
		--: is(name, String)
		--: is(list, List(Number))
		if #list > 0 then words[name] = table.concat(list, ",") end
	end
	add("BYMONTH", rule.months)
	add("BYWEEKNO", rule.weeks_of_year)
	add("BYYEARDAY", rule.days_of_year)
	add("BYMONTHDAY", rule.days_of_month)
	add("BYHOUR", rule.hours)
	add("BYMINUTE", rule.minutes)
	add("BYSECOND", rule.seconds)
	add("BYSETPOS", rule.positions)
	local weekdays = {}
	--: is(weekdays, List(String))
	for _, one in ipairs(rule.weekdays) do
		local nth = one.nth
		weekdays[#weekdays + 1] = (nth and ("%d"):format(nth) or "") .. (WEEKDAYS[one.weekday] or "MO")
	end
	if #weekdays > 0 then words.BYDAY = table.concat(weekdays, ",") end
	if rule.week_starts_on ~= 1 then words.WKST = WEEKDAYS[rule.week_starts_on] or "MO" end
	return words
end
--: is_function(M.write, { repeats.Repeats, Function({ Number }, { String }) }, { Words })

return M
