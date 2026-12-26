-- What apps call the note of a day: "2026-12-26", "Dec 26th, 2026".
--
--   day_names.moment(format), day_names.java(format) -> a Names, or nil and why: formats of Moment.js (Obsidian) and of Java (Logseq), in English
--     write(day), read(text) -> the Day whose name that is, or nil
--   day_names.clock(unix_time, offset_seconds) -> a Clock, which is what notes need of the time. offset_seconds(unix_seconds): how far clocks here are ahead of UTC then
--     now() -> unix_seconds; at(unix_seconds) -> Day, hour, minute, as clocks show it here; from(day, hour, minute) -> unix_seconds
local days = require("times.days")

local M = {}

--: Clock = { now = Function({}, { Number }), at = Function({ Number }, { days.Day, Number, Number }), from = Function({ days.Day, Number, Number }, { Number }) }
--: Names = { write = Function({ days.Day }, { String }), read = Function({ String }, { Optional(days.Day) }) }
-- sets: which part of the day it says, or ""
--: Token = { write = Function({ days.Day }, { String }), pattern = String, sets = OneOf("year", "month", "day", ""), of = Map(String, Number) }

function M.clock(unix_time, offset_seconds)
	--: is(unix_time, Function({}, { Number })); is(offset_seconds, Function({ Number }, { Number }))
	return { now = unix_time, at = function(unix_seconds)
		local day, hour, minute = days.parts(math.floor(unix_seconds + offset_seconds(unix_seconds)))
		return day, hour, minute
	end, from = function(day, hour, minute)
		local clock = days.clock(day, hour, minute, 0)
		-- What it's ahead there is asked at about that time, and then once more.
		return clock - offset_seconds(clock - offset_seconds(clock))
	end }
end
--: is_function(M.clock, { Function({}, { Number }), Function({ Number }, { Number }) }, { Clock })

local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local WEEKDAYS = { "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday" }
local NONE = {} --: is(NONE, Map(String, Number))

local function number_of(names, length)
	--: is(names, List(String)); is(length, Number)
	local all = {}
	--: is(all, Map(String, Number))
	for i, one in ipairs(names) do all[one:sub(1, length)] = i end
	return all
end
local function weekday(day)
	--: is(day, days.Day)
	return WEEKDAYS[days.weekday(days.number(day))] or ""
end
--: is_function(weekday, { days.Day }, { String })
local function ordinal(day)
	--: is(day, days.Day)
	local last = day.day % 10
	local ends = day.day >= 11 and day.day <= 13 and "th" or last == 1 and "st" or last == 2 and "nd" or last == 3 and "rd" or "th"
	return day.day .. ends
end
--: is_function(ordinal, { days.Day }, { String })

local YEAR = { write = function(day) return ("%04d"):format(day.year) end, pattern = "(%d%d%d%d)", sets = "year", of = NONE } --: is(YEAR, Token)
local MONTH_2 = { write = function(day) return ("%02d"):format(day.month) end, pattern = "(%d%d)", sets = "month", of = NONE } --: is(MONTH_2, Token)
local MONTH_1 = { write = function(day) return tostring(day.month) end, pattern = "(%d%d?)", sets = "month", of = NONE } --: is(MONTH_1, Token)
local MONTH_LONG = { write = function(day) return MONTHS[day.month] or "" end, pattern = "(%a+)", sets = "month", of = number_of(MONTHS, 99) } --: is(MONTH_LONG, Token)
local MONTH_SHORT = { write = function(day) return (MONTHS[day.month] or ""):sub(1, 3) end, pattern = "(%a%a%a)", sets = "month", of = number_of(MONTHS, 3) } --: is(MONTH_SHORT, Token)
local DAY_2 = { write = function(day) return ("%02d"):format(day.day) end, pattern = "(%d%d)", sets = "day", of = NONE } --: is(DAY_2, Token)
local DAY_1 = { write = function(day) return tostring(day.day) end, pattern = "(%d%d?)", sets = "day", of = NONE } --: is(DAY_1, Token)
local ORDINAL = { write = ordinal, pattern = "(%d%d?)%a%a", sets = "day", of = NONE } --: is(ORDINAL, Token)
local WEEKDAY_LONG = { write = weekday, pattern = "%a+", sets = "", of = NONE } --: is(WEEKDAY_LONG, Token)
local WEEKDAY_SHORT = { write = function(day) return weekday(day):sub(1, 3) end, pattern = "%a%a%a", sets = "", of = NONE } --: is(WEEKDAY_SHORT, Token)

local MOMENT = { YYYY = YEAR, MMMM = MONTH_LONG, MMM = MONTH_SHORT, MM = MONTH_2, M = MONTH_1, DD = DAY_2, D = DAY_1, Do = ORDINAL, dddd = WEEKDAY_LONG, ddd = WEEKDAY_SHORT }
--: is(MOMENT, Map(String, Token))
local JAVA = { yyyy = YEAR, MMMM = MONTH_LONG, MMM = MONTH_SHORT, MM = MONTH_2, M = MONTH_1, dd = DAY_2, d = DAY_1, ["do"] = ORDINAL, EEEE = WEEKDAY_LONG, EEE = WEEKDAY_SHORT, EE = WEEKDAY_SHORT, E = WEEKDAY_SHORT }
--: is(JAVA, Map(String, Token))

local function literal(text)
	--: is(text, String)
	return { write = function() return text end, pattern = (text:gsub("%p", "%%%0")), sets = "", of = NONE }
end
--: is_function(literal, { String }, { Token })

local function names(format, known, quote)
	--: is(format, String); is(known, Map(String, Token)); is(quote, String)
	local all, at, has = {}, 1, {}
	--: is(all, List(Token)); is(has, Set(String))
	while at <= #format do
		local quoted, after = nil, nil
		--: is(quoted, Optional(String)); is(after, Optional(Number))
		if quote == "[" then quoted, after = format:match("^%[([^%]]*)%]()", at) else quoted, after = format:match("^'([^']*)'()", at) end
		if quoted and after then
			all[#all + 1] = literal(quoted)
			at = after
		else
			local letters = format:match("^%a+", at)
			if letters then
				local found = nil
				--: is(found, Optional(String))
				for length = math.min(4, #letters), 1, -1 do
					local one = letters:sub(1, length)
					if not found and known[one] and (length == #letters or letters:sub(length + 1, length + 1) ~= letters:sub(length, length)) then found = one end
				end
				local token = found and known[found]
				if not found or not token then return nil, ("%q isn't supported in the names of daily notes"):format(letters) end
				all[#all + 1] = token
				if token.sets ~= "" then has[token.sets] = true end
				at = at + #found
			else
				all[#all + 1] = literal(format:sub(at, at))
				at = at + 1
			end
		end
	end
	if not has.year or not has.month or not has.day then return nil, "the format for the names of daily notes doesn't contain the full date" end
	local patterns, sets = {}, {}
	--: is(patterns, List(String)); is(sets, List(Token))
	for i, one in ipairs(all) do
		patterns[i] = one.pattern
		if one.sets ~= "" then sets[#sets + 1] = one end
	end
	local pattern = "^" .. table.concat(patterns) .. "$"
	local function write(day)
		--: is(day, days.Day)
		local out = {}
		--: is(out, List(String))
		for i, one in ipairs(all) do out[i] = one.write(day) end
		return table.concat(out)
	end
	--: is_function(write, { days.Day }, { String })
	return { write = write, read = function(text)
		local day, found = { year = 0, month = 0, day = 0 }, { text:match(pattern) } --: is(day, days.Day)
		for i, one in ipairs(sets) do
			local said = found[i]
			local number = said and (tonumber(said) or one.of[tostring(said)]) or 0
			if one.sets == "year" then day.year = number elseif one.sets == "month" then day.month = number else day.day = number end
		end
		-- The day of the week has to be right, too.
		return days.is_real(day) and write(day) == text and day or nil
	end }, nil
end
--: is_function(names, { String, Map(String, Token), String }, { Optional(Names), Optional(String) })

function M.moment(format)
	--: is(format, String)
	return names(format, MOMENT, "[")
end
--: is_function(M.moment, { String }, { Optional(Names), Optional(String) })
function M.java(format)
	--: is(format, String)
	return names(format, JAVA, "'")
end
--: is_function(M.java, { String }, { Optional(Names), Optional(String) })

return M
