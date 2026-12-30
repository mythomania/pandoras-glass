-- What happens again and again: every second Tuesday, the last working day of each month (RFC 5545, section 3.3.10).
--
--   Repeats: each `every` of a `unit`, which are days, weeks and so on. All lists can be empty: nothing is said about it then, and it's as at the first time.
--     times: how often, with the first; last_clock: none begins later (days.lua). nil: without an end, unless the other is there
--     weekdays: 1 for Monday to 7. nth: only the nth of these in the month, or in the year; -1: the last. days_of_month, days_of_year, weeks_of_year, positions:
--       from 1 on, or from -1 back from the end. positions: only these of all that a period would have
--     week_starts_on: 1 for Monday
--
--   repeats.simple(unit, every) -> a Repeats that says no more than that
--   repeats.clocks(rule, first, from, before) -> the Clocks at which it begins, from <= clock < before, in order, and whether it gave up, as nothing comes up any more.
--     first: the first time, which is always one. Not all of them, if they are more than MOST
local days = require("times.days")

local M = {}

--: RecurrenceUnit = OneOf("second", "minute", "hour", "day", "week", "month", "year")
--: RecurrenceWeekday = { weekday = Number, nth = Optional(Number) }
--: RecurrenceRule = { unit = RecurrenceUnit, interval = Number, occurrence_count = Optional(Number), last_clock = Optional(Number), months = List(Number), weeks_of_year = List(Number), days_of_year = List(Number), days_of_month = List(Number), weekdays = List(RecurrenceWeekday), hours = List(Number), minutes = List(Number), seconds = List(Number), positions = List(Number), week_starts_on = Number }

M.MAX_OCCURRENCES = 10000
-- After so many periods in a row without anything there won't be anything: February 29 comes within 8 years, and one that is a certain weekday within 40.
local MAX_EMPTY_PERIODS = 20000

function M.create_rule(unit, interval)
	--: is(unit, RecurrenceUnit)
	--: is(interval, Number)
	--: returns(RecurrenceRule)
	return { unit = unit, interval = interval, occurrence_count = nil, last_clock = nil, months = {}, weeks_of_year = {}, days_of_year = {}, days_of_month = {}, weekdays = {}, hours = {}, minutes = {}, seconds = {}, positions = {}, week_starts_on = 1 }
end

local function set_from_list(numbers)
	--: is(numbers, List(Number))
	--: returns(Set(Number))
	local number_set = {}
	--: is(number_set, Set(Number))
	for _, number in ipairs(numbers) do number_set[number] = true end
	return number_set
end

-- Which week of its year a day is in, and how many weeks that year has. The first week is the one that has four days of the year.
local function get_week_of_year(day_number, week_starts_on)
	--: is(day_number, Number)
	--: is(week_starts_on, Number)
	--: returns(Number, Number)
	local function get_first_week_start(year)
		--: is(year, Number)
		--: returns(Number)
		local january_1 = days.day_number_from_day({ year = year, month = 1, day = 1 })
		local days_into_week = (days.weekday_from_day_number(january_1) - week_starts_on) % 7
		return days_into_week <= 3 and january_1 - days_into_week or january_1 + 7 - days_into_week
	end
	local year = days.day_from_day_number(day_number).year
	if day_number < get_first_week_start(year) then year = year - 1 elseif day_number >= get_first_week_start(year + 1) then year = year + 1 end
	return math.floor((day_number - get_first_week_start(year)) / 7) + 1, (get_first_week_start(year + 1) - get_first_week_start(year)) / 7
end

-- Whether a day fits all that the rule says about days.
local function create_day_filter(rule, first_clock)
	--: is(rule, RecurrenceRule)
	--: is(first_clock, Number)
	--: returns(Function({ Number }, { Boolean }))
	local first_day = days.date_and_time_from_clock(first_clock)
	local months, days_of_month, days_of_year, weeks_of_year = set_from_list(rule.months), set_from_list(rule.days_of_month), set_from_list(rule.days_of_year), set_from_list(rule.weeks_of_year)
	local weekdays = rule.weekdays
	local unit = rule.unit
	if #rule.days_of_month == 0 and #rule.days_of_year == 0 and #weekdays == 0 then
		if #rule.weeks_of_year > 0 or unit == "week" then weekdays = { { weekday = days.weekday_from_day_number(math.floor(first_clock / 86400)), nth = nil } }
		elseif unit == "year" then
			days_of_month = { [first_day.day] = true }
			if #rule.months == 0 then months = { [first_day.month] = true } end
		elseif unit == "month" then days_of_month = { [first_day.day] = true } end
	end
	local counts_within_month = unit == "month" or unit == "year" and #rule.months > 0
	return function(day_number)
		--: is(day_number, Number)
		local day = days.day_from_day_number(day_number)
		if next(months) and not months[day.month] then return false end
		local month_length = days.get_days_in_month(day.year, day.month)
		if next(days_of_month) and not days_of_month[day.day] and not days_of_month[day.day - month_length - 1] then return false end
		local january_1 = days.day_number_from_day({ year = day.year, month = 1, day = 1 })
		local year_length = days.day_number_from_day({ year = day.year + 1, month = 1, day = 1 }) - january_1
		local day_of_year = day_number - january_1 + 1
		if next(days_of_year) and not days_of_year[day_of_year] and not days_of_year[day_of_year - year_length - 1] then return false end
		if next(weeks_of_year) then
			local week_of_year, week_count = get_week_of_year(day_number, rule.week_starts_on)
			if not weeks_of_year[week_of_year] and not weeks_of_year[week_of_year - week_count - 1] then return false end
		end
		if #weekdays == 0 then return true end
		local weekday = days.weekday_from_day_number(day_number)
		for _, rule_weekday in ipairs(weekdays) do
			if rule_weekday.weekday == weekday then
				local nth = rule_weekday.nth
				if not nth or unit ~= "month" and unit ~= "year" then return true end
				local day_position, period_length = counts_within_month and day.day or day_of_year, counts_within_month and month_length or year_length
				if nth > 0 and math.ceil(day_position / 7) == nth or nth < 0 and math.ceil((period_length - day_position + 1) / 7) == -nth then return true end
			end
		end
		return false
	end
end

local function sorted_copy(numbers)
	--: is(numbers, List(Number))
	--: returns(List(Number))
	local sorted_numbers = {}
	--: is(sorted_numbers, List(Number))
	for _, number in ipairs(numbers) do sorted_numbers[#sorted_numbers + 1] = number end
	table.sort(sorted_numbers)
	return sorted_numbers
end

function M.list_occurrence_clocks(rule, first_clock, start_clock, end_clock)
	--: is(rule, RecurrenceRule)
	--: is(first_clock, Number)
	--: is(start_clock, Number)
	--: is(end_clock, Number)
	--: returns(List(Number), Boolean)
	local clocks, occurrence_count, empty_period_count = {}, 0, 0
	--: is(clocks, List(Number))
	local unit, interval = rule.unit, math.max(1, math.floor(rule.interval))
	local is_matching_day = create_day_filter(rule, first_clock)
	local start_day, hour, minute, second = days.date_and_time_from_clock(first_clock)
	local hours, minutes, seconds = sorted_copy(rule.hours), sorted_copy(rule.minutes), sorted_copy(rule.seconds)
	local hour_set, minute_set, second_set = set_from_list(hours), set_from_list(minutes), set_from_list(seconds)
	if #hours == 0 then hours = { hour } end
	if #minutes == 0 then minutes = { minute } end
	if #seconds == 0 then seconds = { second } end
	local first_day = math.floor(first_clock / 86400)

	-- Periods before `from` are only gone through where all have to be counted.
	local function count_skipped_periods(period_seconds)
		--: is(period_seconds, Number)
		--: returns(Number)
		if rule.occurrence_count or start_clock <= first_clock then return 0 end
		return math.max(0, math.floor((start_clock - first_clock) / period_seconds / interval) - 1)
	end

	local is_finished = false
	local function add_period(period_clocks)
		--: is(period_clocks, List(Number))
		--: returns()
		if #rule.positions > 0 then
			local seen, selected_clocks = {}, {}
			--: is(seen, Set(Number)); is(selected_clocks, List(Number))
			for _, position in ipairs(rule.positions) do
				local clock = period_clocks[position > 0 and position or #period_clocks + position + 1]
				if clock and not seen[clock] then
					seen[clock] = true
					selected_clocks[#selected_clocks + 1] = clock
				end
			end
			table.sort(selected_clocks)
			period_clocks = selected_clocks
		end
		empty_period_count = #period_clocks == 0 and empty_period_count + 1 or 0
		for _, clock in ipairs(period_clocks) do
			local last_clock, max_occurrence_count = rule.last_clock, rule.occurrence_count
			if last_clock and clock > last_clock or max_occurrence_count and occurrence_count >= max_occurrence_count or clock >= end_clock or #clocks >= M.MAX_OCCURRENCES then
				is_finished = true
				return
			end
			if clock > first_clock then
				occurrence_count = occurrence_count + 1
				if clock >= start_clock then clocks[#clocks + 1] = clock end
			end
		end
	end
	-- The first is there whatever the rule says.
	occurrence_count = 1
	if first_clock >= start_clock and first_clock < end_clock then clocks[1] = first_clock end

	local function list_clocks_in_days(start_day_number, end_day_number)
		--: is(start_day_number, Number)
		--: is(end_day_number, Number)
		--: returns(List(Number))
		local period_clocks = {}
		--: is(period_clocks, List(Number))
		for day_number = start_day_number, end_day_number do
			if is_matching_day(day_number) then
				for _, h in ipairs(hours) do for _, m in ipairs(minutes) do for _, s in ipairs(seconds) do period_clocks[#period_clocks + 1] = day_number * 86400 + h * 3600 + m * 60 + s end end end
			end
		end
		return period_clocks
	end

	-- Each step: when the period begins, and what it has.
	local read_next_period
	if unit == "year" then
		local year = start_day.year + count_skipped_periods(366 * 86400) * interval
		read_next_period = function()
			local start_day_number = days.day_number_from_day({ year = year, month = 1, day = 1 })
			local period_clocks = list_clocks_in_days(start_day_number, days.day_number_from_day({ year = year, month = 12, day = 31 }))
			year = year + interval
			return start_day_number * 86400, period_clocks
		end
	elseif unit == "month" then
		local month_number = start_day.year * 12 + start_day.month - 1 + count_skipped_periods(31 * 86400) * interval
		read_next_period = function()
			local year, month = math.floor(month_number / 12), month_number % 12 + 1
			local start_day_number = days.day_number_from_day({ year = year, month = month, day = 1 })
			local period_clocks = list_clocks_in_days(start_day_number, start_day_number + days.get_days_in_month(year, month) - 1)
			month_number = month_number + interval
			return start_day_number * 86400, period_clocks
		end
	elseif unit == "week" then
		local week_start = first_day - (days.weekday_from_day_number(first_day) - rule.week_starts_on) % 7 + count_skipped_periods(7 * 86400) * interval * 7
		read_next_period = function()
			local start_day_number = week_start
			week_start = week_start + 7 * interval
			return start_day_number * 86400, list_clocks_in_days(start_day_number, start_day_number + 6)
		end
	elseif unit == "day" then
		local day_number = first_day + count_skipped_periods(86400) * interval
		read_next_period = function()
			local start_day_number = day_number
			day_number = day_number + interval
			return start_day_number * 86400, list_clocks_in_days(start_day_number, start_day_number)
		end
	else
		local unit_seconds = unit == "hour" and 3600 or unit == "minute" and 60 or 1
		local unit_start = first_clock - first_clock % unit_seconds + count_skipped_periods(unit_seconds) * unit_seconds * interval
		read_next_period = function()
			local period_start, period_clocks = unit_start, {}
			--: is(period_clocks, List(Number))
			local _, h, m, s = days.date_and_time_from_clock(period_start)
			local is_matching = is_matching_day(math.floor(period_start / 86400)) and (not next(hour_set) or hour_set[h] == true)
			if unit ~= "hour" then is_matching = is_matching and (not next(minute_set) or minute_set[m] == true) end
			if unit == "second" then is_matching = is_matching and (not next(second_set) or second_set[s] == true) end
			if is_matching then
				if unit == "hour" then for _, matching_minute in ipairs(minutes) do for _, matching_second in ipairs(seconds) do period_clocks[#period_clocks + 1] = period_start + matching_minute * 60 + matching_second end end
				elseif unit == "minute" then for _, matching_second in ipairs(seconds) do period_clocks[#period_clocks + 1] = period_start + matching_second end
				else period_clocks[1] = period_start end
			end
			unit_start = unit_start + unit_seconds * interval
			-- On to the next day, hour or minute that can have one.
			local skip_seconds = not is_matching_day(math.floor(period_start / 86400)) and 86400 or next(hour_set) and not hour_set[h] and 3600 or unit == "second" and next(minute_set) and not minute_set[m] and 60 or nil
			if skip_seconds then
				local next_start = period_start - period_start % skip_seconds + skip_seconds
				if next_start > unit_start then unit_start = unit_start + math.ceil((next_start - unit_start) / (unit_seconds * interval)) * unit_seconds * interval end
			end
			return period_start, period_clocks
		end
	end
	--: is(read_next_period, Function({}, { Number, List(Number) }))
	while not is_finished and empty_period_count < MAX_EMPTY_PERIODS do
		local period_start, period_clocks = read_next_period()
		if period_start >= end_clock then break end
		add_period(period_clocks)
	end
	return clocks, empty_period_count >= MAX_EMPTY_PERIODS
end

return M
