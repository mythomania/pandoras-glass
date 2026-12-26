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

--: Unit = OneOf("second", "minute", "hour", "day", "week", "month", "year")
--: RepeatedDay = { weekday = Number, nth = Optional(Number) }
--: Repeats = { unit = Unit, every = Number, times = Optional(Number), last_clock = Optional(Number), months = List(Number), weeks_of_year = List(Number), days_of_year = List(Number), days_of_month = List(Number), weekdays = List(RepeatedDay), hours = List(Number), minutes = List(Number), seconds = List(Number), positions = List(Number), week_starts_on = Number }
--: Is = Function({ Number }, { Boolean })

M.MOST = 10000
-- After so many periods in a row without anything there won't be anything: February 29 comes within 8 years, and one that is a certain weekday within 40.
local MOST_EMPTY = 20000

function M.simple(unit, every)
	--: is(unit, Unit)
	--: is(every, Number)
	return { unit = unit, every = every, times = nil, last_clock = nil, months = {}, weeks_of_year = {}, days_of_year = {}, days_of_month = {}, weekdays = {}, hours = {}, minutes = {}, seconds = {}, positions = {}, week_starts_on = 1 }
end
--: is_function(M.simple, { Unit, Number }, { Repeats })

local function set(list)
	--: is(list, List(Number))
	local own = {}
	--: is(own, Set(Number))
	for _, one in ipairs(list) do own[one] = true end
	return own
end
--: is_function(set, { List(Number) }, { Set(Number) })

-- Which week of its year a day is in, and how many weeks that year has. The first week is the one that has four days of the year.
local function week(number, starts_on)
	--: is(number, Number)
	--: is(starts_on, Number)
	local function first_of(year)
		--: is(year, Number)
		local january = days.number({ year = year, month = 1, day = 1 })
		local into = (days.weekday(january) - starts_on) % 7
		return into <= 3 and january - into or january + 7 - into
	end
	--: is_function(first_of, { Number }, { Number })
	local year = days.from_number(number).year
	if number < first_of(year) then year = year - 1 elseif number >= first_of(year + 1) then year = year + 1 end
	return math.floor((number - first_of(year)) / 7) + 1, (first_of(year + 1) - first_of(year)) / 7
end
--: is_function(week, { Number, Number }, { Number, Number })

-- Whether a day fits all that the rule says about days.
local function day_test(rule, first)
	--: is(rule, Repeats)
	--: is(first, Number)
	local start = days.parts(first)
	local months, of_month, of_year, weeks = set(rule.months), set(rule.days_of_month), set(rule.days_of_year), set(rule.weeks_of_year)
	local weekdays = rule.weekdays
	local unit = rule.unit
	if #rule.days_of_month == 0 and #rule.days_of_year == 0 and #weekdays == 0 then
		if #rule.weeks_of_year > 0 or unit == "week" then weekdays = { { weekday = days.weekday(math.floor(first / 86400)), nth = nil } }
		elseif unit == "year" then
			of_month = { [start.day] = true }
			if #rule.months == 0 then months = { [start.month] = true } end
		elseif unit == "month" then of_month = { [start.day] = true } end
	end
	local in_month = unit == "month" or unit == "year" and #rule.months > 0
	return function(number)
		--: is(number, Number)
		local day = days.from_number(number)
		if next(months) and not months[day.month] then return false end
		local length = days.in_month(day.year, day.month)
		if next(of_month) and not of_month[day.day] and not of_month[day.day - length - 1] then return false end
		local january = days.number({ year = day.year, month = 1, day = 1 })
		local year_length = days.number({ year = day.year + 1, month = 1, day = 1 }) - january
		local yearday = number - january + 1
		if next(of_year) and not of_year[yearday] and not of_year[yearday - year_length - 1] then return false end
		if next(weeks) then
			local own, all = week(number, rule.week_starts_on)
			if not weeks[own] and not weeks[own - all - 1] then return false end
		end
		if #weekdays == 0 then return true end
		local weekday = days.weekday(number)
		for _, one in ipairs(weekdays) do
			if one.weekday == weekday then
				local nth = one.nth
				if not nth or unit ~= "month" and unit ~= "year" then return true end
				local at, of = in_month and day.day or yearday, in_month and length or year_length
				if nth > 0 and math.ceil(at / 7) == nth or nth < 0 and math.ceil((of - at + 1) / 7) == -nth then return true end
			end
		end
		return false
	end
end
--: is_function(day_test, { Repeats, Number }, { Is })

local function sorted(list)
	--: is(list, List(Number))
	local own = {}
	--: is(own, List(Number))
	for _, one in ipairs(list) do own[#own + 1] = one end
	table.sort(own)
	return own
end
--: is_function(sorted, { List(Number) }, { List(Number) })

function M.clocks(rule, first, from, before)
	--: is(rule, Repeats)
	--: is(first, Number)
	--: is(from, Number)
	--: is(before, Number)
	local found, count, empty = {}, 0, 0
	--: is(found, List(Number))
	local unit, every = rule.unit, math.max(1, math.floor(rule.every))
	local fits = day_test(rule, first)
	local start, hour, minute, second = days.parts(first)
	local hours, minutes, seconds = sorted(rule.hours), sorted(rule.minutes), sorted(rule.seconds)
	local hour_set, minute_set, second_set = set(hours), set(minutes), set(seconds)
	if #hours == 0 then hours = { hour } end
	if #minutes == 0 then minutes = { minute } end
	if #seconds == 0 then seconds = { second } end
	local first_day = math.floor(first / 86400)

	-- Periods before `from` are only gone through where all have to be counted.
	local function skipped(length)
		--: is(length, Number)
		if rule.times or from <= first then return 0 end
		return math.max(0, math.floor((from - first) / length / every) - 1)
	end
	--: is_function(skipped, { Number }, { Number })

	local is_over = false
	local function take(own)
		--: is(own, List(Number))
		if #rule.positions > 0 then
			local some, chosen = {}, {}
			--: is(some, Set(Number)); is(chosen, List(Number))
			for _, position in ipairs(rule.positions) do
				local one = own[position > 0 and position or #own + position + 1]
				if one and not some[one] then
					some[one] = true
					chosen[#chosen + 1] = one
				end
			end
			table.sort(chosen)
			own = chosen
		end
		empty = #own == 0 and empty + 1 or 0
		for _, clock in ipairs(own) do
			local last, times = rule.last_clock, rule.times
			if last and clock > last or times and count >= times or clock >= before or #found >= M.MOST then
				is_over = true
				return
			end
			if clock > first then
				count = count + 1
				if clock >= from then found[#found + 1] = clock end
			end
		end
	end
	--: is_function(take, { List(Number) }, {})
	-- The first is there whatever the rule says.
	count = 1
	if first >= from and first < before then found[1] = first end

	local function of_days(from_day, to_day)
		--: is(from_day, Number)
		--: is(to_day, Number)
		local own = {}
		--: is(own, List(Number))
		for number = from_day, to_day do
			if fits(number) then
				for _, h in ipairs(hours) do for _, m in ipairs(minutes) do for _, s in ipairs(seconds) do own[#own + 1] = number * 86400 + h * 3600 + m * 60 + s end end end
			end
		end
		return own
	end
	--: is_function(of_days, { Number, Number }, { List(Number) })

	-- Each step: when the period begins, and what it has.
	local step
	if unit == "year" then
		local at = start.year + skipped(366 * 86400) * every
		step = function()
			local begins = days.number({ year = at, month = 1, day = 1 })
			local own = of_days(begins, days.number({ year = at, month = 12, day = 31 }))
			at = at + every
			return begins * 86400, own
		end
	elseif unit == "month" then
		local at = start.year * 12 + start.month - 1 + skipped(31 * 86400) * every
		step = function()
			local year, month = math.floor(at / 12), at % 12 + 1
			local begins = days.number({ year = year, month = month, day = 1 })
			local own = of_days(begins, begins + days.in_month(year, month) - 1)
			at = at + every
			return begins * 86400, own
		end
	elseif unit == "week" then
		local at = first_day - (days.weekday(first_day) - rule.week_starts_on) % 7 + skipped(7 * 86400) * every * 7
		step = function()
			local begins = at
			at = at + 7 * every
			return begins * 86400, of_days(begins, begins + 6)
		end
	elseif unit == "day" then
		local at = first_day + skipped(86400) * every
		step = function()
			local begins = at
			at = at + every
			return begins * 86400, of_days(begins, begins)
		end
	else
		local length = unit == "hour" and 3600 or unit == "minute" and 60 or 1
		local at = first - first % length + skipped(length) * length * every
		step = function()
			local begins, own = at, {}
			--: is(own, List(Number))
			local _, h, m, s = days.parts(begins)
			local is_right = fits(math.floor(begins / 86400)) and (not next(hour_set) or hour_set[h] == true)
			if unit ~= "hour" then is_right = is_right and (not next(minute_set) or minute_set[m] == true) end
			if unit == "second" then is_right = is_right and (not next(second_set) or second_set[s] == true) end
			if is_right then
				if unit == "hour" then for _, own_m in ipairs(minutes) do for _, own_s in ipairs(seconds) do own[#own + 1] = begins + own_m * 60 + own_s end end
				elseif unit == "minute" then for _, own_s in ipairs(seconds) do own[#own + 1] = begins + own_s end
				else own[1] = begins end
			end
			at = at + length * every
			-- On to the next day, hour or minute that can have one.
			local rest = not fits(math.floor(begins / 86400)) and 86400 or next(hour_set) and not hour_set[h] and 3600 or unit == "second" and next(minute_set) and not minute_set[m] and 60 or nil
			if rest then
				local next_ = begins - begins % rest + rest
				if next_ > at then at = at + math.ceil((next_ - at) / (length * every)) * length * every end
			end
			return begins, own
		end
	end
	--: is(step, Function({}, { Number, List(Number) }))
	while not is_over and empty < MOST_EMPTY do
		local begins, own = step()
		if begins >= before then break end
		take(own)
	end
	return found, empty >= MOST_EMPTY
end
--: is_function(M.clocks, { Repeats, Number, Number, Number }, { List(Number), Boolean })

return M
