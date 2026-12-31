-- Converts recurrence rules (times.recurrence) from and to the parts of an iCalendar RRULE (RFC 5545, section 3.3.10), such as { FREQ =
-- "MONTHLY", BYDAY = "-1FR" }.
local recurrence = require("times.recurrence")

local M = {}

--: RecurrenceRuleParts = Map(String, String)

local UNITS = { SECONDLY = "second", MINUTELY = "minute", HOURLY = "hour", DAILY = "day", WEEKLY = "week", MONTHLY = "month", YEARLY = "year" }
--: is(UNITS, Map(String, recurrence.RecurrenceUnit))
local WEEKDAYS = { "MO", "TU", "WE", "TH", "FR", "SA", "SU" }
local WEEKDAY_NUMBERS = {}
--: is(WEEKDAY_NUMBERS, Map(String, Number))
for i, name in ipairs(WEEKDAYS) do WEEKDAY_NUMBERS[name] = i end

local function parse_numbers(text, min_value, max_value, is_signed)
	--: is(text, Optional(String))
	--: is(min_value, Number)
	--: is(max_value, Number)
	--: is(is_signed, Boolean)
	--: returns(List(Number))
	local parsed_numbers = {}
	--: is(parsed_numbers, List(Number))
	for number_text in (text or ""):gmatch("[^,]+") do
		--: is(number_text, String)
		local number = tonumber(number_text:match("^[+-]?%d+$") or "")
		local absolute_value = number and math.abs(number)
		if not number or not absolute_value or absolute_value < min_value or absolute_value > max_value or number < 0 and not is_signed then error("not a number that fits: " .. number_text, 0) end
		parsed_numbers[#parsed_numbers + 1] = number
	end
	return parsed_numbers
end

-- Returns the rule, or nil and the error. clock_from_text(text): Converts the value of UNTIL to a clock value (times.days), or returns nil
-- if it's invalid.
function M.rule_from_parts(rule_parts, clock_from_text)
	--: is(rule_parts, RecurrenceRuleParts)
	--: is(clock_from_text, Function({ String }, { Optional(Number) }))
	--: returns(Optional(recurrence.RecurrenceRule), Optional(String))
	local is_success, rule_or_error = pcall(function()
		local unit = UNITS[(rule_parts.FREQ or ""):upper()]
		if not unit then error("it doesn't specify how often it repeats", 0) end
		local interval, count, until_text = tonumber(rule_parts.INTERVAL or "1"), tonumber(rule_parts.COUNT or ""), rule_parts.UNTIL
		if not interval or interval < 1 or interval % 1 ~= 0 then error("not an interval: " .. (rule_parts.INTERVAL or ""), 0) end
		if rule_parts.COUNT and (not count or count < 1 or count % 1 ~= 0) then error("not a number of times: " .. rule_parts.COUNT, 0) end
		local week_start = rule_parts.WKST
		if week_start and not WEEKDAY_NUMBERS[week_start:upper()] then error("not a day of the week: " .. week_start, 0) end
		local last_clock = until_text and clock_from_text(until_text)
		if until_text and not last_clock then error("not a time: " .. until_text, 0) end
		local weekdays = {}
		--: is(weekdays, List(recurrence.RecurrenceWeekday))
		for weekday_text in (rule_parts.BYDAY or ""):gmatch("[^,]+") do
			--: is(weekday_text, String)
			local nth, name = weekday_text:match("^([+-]?%d*)(%a%a)$")
			local weekday = WEEKDAY_NUMBERS[(name or ""):upper()]
			if not nth or not weekday then error("not a day of the week: " .. weekday_text, 0) end
			weekdays[#weekdays + 1] = { weekday = weekday, nth = tonumber(nth) }
		end
		local rule = { unit = unit, interval = interval, occurrence_count = count, last_clock = last_clock, months = parse_numbers(rule_parts.BYMONTH, 1, 12, false), weeks_of_year = parse_numbers(rule_parts.BYWEEKNO, 1, 53, true),
			days_of_year = parse_numbers(rule_parts.BYYEARDAY, 1, 366, true), days_of_month = parse_numbers(rule_parts.BYMONTHDAY, 1, 31, true), weekdays = weekdays, hours = parse_numbers(rule_parts.BYHOUR, 0, 23, false),
			minutes = parse_numbers(rule_parts.BYMINUTE, 0, 59, false), seconds = parse_numbers(rule_parts.BYSECOND, 0, 60, false), set_positions = parse_numbers(rule_parts.BYSETPOS, 1, 366, true), week_starts_on = WEEKDAY_NUMBERS[(rule_parts.WKST or "MO"):upper()] or 1 }
		--: is(rule, recurrence.RecurrenceRule)
		return rule
	end)
	if not is_success then return nil, rule_or_error end
	return rule_or_error, nil
end

-- text_from_clock(clock): Returns the value of UNTIL. It's omitted if the rule has an occurrence_count, because RFC 5545 doesn't allow
-- both.
function M.parts_from_rule(rule, text_from_clock)
	--: is(rule, recurrence.RecurrenceRule)
	--: is(text_from_clock, Function({ Number }, { String }))
	--: returns(RecurrenceRuleParts)
	local rule_parts = {}
	--: is(rule_parts, RecurrenceRuleParts)
	for name, unit in pairs(UNITS) do if unit == rule.unit then rule_parts.FREQ = name end end
	if rule.interval ~= 1 then rule_parts.INTERVAL = ("%d"):format(rule.interval) end
	local occurrence_count, last_clock = rule.occurrence_count, rule.last_clock
	if occurrence_count then rule_parts.COUNT = ("%d"):format(occurrence_count) elseif last_clock then rule_parts.UNTIL = text_from_clock(last_clock) end
	local function add(name, values)
		--: is(name, String)
		--: is(values, List(Number))
		--: returns()
		if #values > 0 then rule_parts[name] = table.concat(values, ",") end
	end
	add("BYMONTH", rule.months)
	add("BYWEEKNO", rule.weeks_of_year)
	add("BYYEARDAY", rule.days_of_year)
	add("BYMONTHDAY", rule.days_of_month)
	add("BYHOUR", rule.hours)
	add("BYMINUTE", rule.minutes)
	add("BYSECOND", rule.seconds)
	add("BYSETPOS", rule.set_positions)
	local weekdays = {}
	--: is(weekdays, List(String))
	for _, weekday in ipairs(rule.weekdays) do
		local nth = weekday.nth
		weekdays[#weekdays + 1] = (nth and ("%d"):format(nth) or "") .. (WEEKDAYS[weekday.weekday] or "MO")
	end
	if #weekdays > 0 then rule_parts.BYDAY = table.concat(weekdays, ",") end
	if rule.week_starts_on ~= 1 then rule_parts.WKST = WEEKDAYS[rule.week_starts_on] or "MO" end
	return rule_parts
end

return M
