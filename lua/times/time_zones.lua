-- Time zones: which time it is when a clock on the wall somewhere shows something, and the other way around.
--
--   Zone: name: as in the IANA database ("Europe/Berlin"), or as whoever made it up calls it
--     offset_seconds(unix_seconds) -> how far its clocks are ahead of UTC then
--     rule: how it changes from now on, as POSIX writes it ("CET-1CEST,M3.5.0,M10.5.0/3"), or nil if nobody knows
--
--   zones.utc
--   zones.of(read) -> a function that gives the Zone of a name, or nil. read(name) -> the content of its file in the IANA database (TZif), or nil
--   zones.read(name, bytes) -> a Zone, from such a file (RFC 9636), or nil and why not
--   zones.fixed(name, offset_seconds) -> a Zone whose clocks never change
--   zones.changing(name, first_offset, changes) -> a Zone. changes(unix_seconds) -> its offset, or nil before the first change
--   zones.clock(zone, unix_seconds) -> what its clocks show then (days.lua)
--   zones.unix_seconds(zone, clock) -> when they show that. If they do so twice, it's the first time; if never, as if they hadn't been changed yet (RFC 5545, section 3.3.5)
--   zones.rule(text) -> { standard, summer }, or nil if it's none: summer: nil without one. Each has an offset_seconds, and, with summer, `begins`: { month, nth, weekday, clock_seconds }:
--     the nth (-1: last) such weekday (1 for Monday) of the month. clock_seconds: from midnight on, by the clock before it changes
local days = require("times.days")

local M = {}

--: TimeZone = { name = String, get_offset_seconds = Function({ Number }, { Number }), posix_tz_string = Optional(String) }
--: TransitionRule = { month = Number, nth = Number, weekday = Number, clock_seconds = Number }
--: Observance = { offset_seconds = Number, start_rule = Optional(TransitionRule) }
--: PosixTimeZoneRule = { standard_time = Observance, daylight_time = Optional(Observance) }

function M.create_fixed_zone(name, offset_seconds)
	--: is(name, String)
	--: is(offset_seconds, Number)
	--: returns(TimeZone)
	return { name = name, get_offset_seconds = function() return offset_seconds end, posix_tz_string = nil }
end
M.utc = { name = "UTC", get_offset_seconds = function() return 0 end, posix_tz_string = "UTC0" } --: is(M.utc, TimeZone)

function M.create_changing_zone(name, initial_offset_seconds, find_offset_seconds)
	--: is(name, String)
	--: is(initial_offset_seconds, Number)
	--: is(find_offset_seconds, Function({ Number }, { Optional(Number) }))
	--: returns(TimeZone)
	return { name = name, get_offset_seconds = function(unix_seconds) return find_offset_seconds(unix_seconds) or initial_offset_seconds end, posix_tz_string = nil }
end

function M.clock_from_unix_seconds(zone, unix_seconds)
	--: is(zone, TimeZone)
	--: is(unix_seconds, Number)
	--: returns(Number)
	return unix_seconds + zone.get_offset_seconds(unix_seconds)
end

function M.unix_seconds_from_clock(zone, clock)
	--: is(zone, TimeZone)
	--: is(clock, Number)
	--: returns(Number)
	local offset_before, offset_after = zone.get_offset_seconds(clock - 86400), zone.get_offset_seconds(clock + 86400)
	if zone.get_offset_seconds(clock - offset_before) == offset_before then return clock - offset_before end
	if zone.get_offset_seconds(clock - offset_after) == offset_after then return clock - offset_after end
	return clock - offset_before
end

-- "-1", "3:30", "<+0330>-3:30": hours and what may follow.
local function parse_duration(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local sign, hours, minutes, seconds = text:match("^([+-]?)(%d+):?(%d*):?(%d*)$")
	if not hours then return nil end
	local total_seconds = (tonumber(hours) or 0) * 3600 + (tonumber(minutes or "") or 0) * 60 + (tonumber(seconds or "") or 0)
	return sign == "-" and -total_seconds or total_seconds
end

local function parse_transition_rule(text)
	--: is(text, String)
	--: returns(Optional(TransitionRule))
	local month, nth, weekday, time_text = text:match("^M(%d+)%.(%d)%.(%d)(.*)$")
	if not month or not nth or not weekday or not time_text then return nil end
	local clock_seconds = 7200
	if time_text ~= "" then clock_seconds = parse_duration(time_text:sub(2)) or 7200 end
	local week_number, weekday_number = tonumber(nth) or 1, tonumber(weekday) or 0
	return { month = tonumber(month) or 1, nth = week_number == 5 and -1 or week_number, weekday = weekday_number == 0 and 7 or weekday_number, clock_seconds = clock_seconds }
end

function M.parse_posix_tz(text)
	--: is(text, String)
	--: returns(Optional(PosixTimeZoneRule))
	local remaining_text = text:match("^<[^>]+>(.*)$") or text:match("^%a+(.*)$")
	local standard_text, daylight_part = (remaining_text or ""):match("^([+-]?[%d:]+)(.*)$")
	local offset_seconds = parse_duration(standard_text or "")
	if not offset_seconds or not daylight_part then return nil end
	if daylight_part == "" then return { standard_time = { offset_seconds = -offset_seconds, start_rule = nil }, daylight_time = nil } end
	local daylight_text = daylight_part:match("^<[^>]+>(.*)$") or daylight_part:match("^%a+(.*)$")
	local daylight_offset_text, start_text, end_text = (daylight_text or ""):match("^([^,]*),([^,]+),([^,]+)$")
	local start_rule, end_rule = parse_transition_rule(start_text or ""), parse_transition_rule(end_text or "")
	if not daylight_offset_text or not start_rule or not end_rule then return nil end
	local daylight_offset_seconds = daylight_offset_text ~= "" and parse_duration(daylight_offset_text) or offset_seconds - 3600
	return { standard_time = { offset_seconds = -offset_seconds, start_rule = end_rule }, daylight_time = { offset_seconds = -(daylight_offset_seconds or 0), start_rule = start_rule } }
end

-- When it begins in that year, by the clock before.
local function get_transition_clock(transition_rule, year)
	--: is(transition_rule, TransitionRule)
	--: is(year, Number)
	--: returns(Number)
	local month_length = days.get_days_in_month(year, transition_rule.month)
	local first_day_number = days.day_number_from_day({ year = year, month = transition_rule.month, day = 1 })
	local day = 1 + (transition_rule.weekday - days.weekday_from_day_number(first_day_number)) % 7
	if transition_rule.nth == -1 then day = day + 28 <= month_length and day + 28 or day + 21 else day = day + 7 * (transition_rule.nth - 1) end
	return (first_day_number + day - 1) * 86400 + transition_rule.clock_seconds
end

local function create_offset_function(rule)
	--: is(rule, PosixTimeZoneRule)
	--: returns(Function({ Number }, { Number }))
	local daylight_time, standard_time = rule.daylight_time, rule.standard_time
	local start_rule, end_rule = daylight_time and daylight_time.start_rule, standard_time.start_rule
	if not daylight_time or not start_rule or not end_rule then return function() return standard_time.offset_seconds end end
	return function(unix_seconds)
		--: is(unix_seconds, Number)
		local year = days.date_and_time_from_clock(unix_seconds + standard_time.offset_seconds).year
		local start_unix_seconds, end_unix_seconds = get_transition_clock(start_rule, year) - standard_time.offset_seconds, get_transition_clock(end_rule, year) - daylight_time.offset_seconds
		local is_daylight_time
		if start_unix_seconds < end_unix_seconds then is_daylight_time = unix_seconds >= start_unix_seconds and unix_seconds < end_unix_seconds else is_daylight_time = unix_seconds >= start_unix_seconds or unix_seconds < end_unix_seconds end
		return is_daylight_time and daylight_time.offset_seconds or standard_time.offset_seconds
	end
end

local function read_signed_integer(bytes, position, byte_count)
	--: is(bytes, String)
	--: is(position, Number)
	--: is(byte_count, Number)
	--: returns(Number)
	local value = bytes:byte(position) or 0
	if value >= 128 then value = value - 256 end
	for i = position + 1, position + byte_count - 1 do value = value * 256 + (bytes:byte(i) or 0) end
	return value
end

function M.parse_tzif(name, bytes)
	--: is(name, String)
	--: is(bytes, String)
	--: returns(Optional(TimeZone), Optional(String))
	-- The first part has times of 32 bits, for programs that know no other.
	local function read_header_counts(header_position)
		--: is(header_position, Number)
		--: returns(Number, Number, Number, Number, Number, Number)
		local header_counts = {}
		--: is(header_counts, List(Number))
		for i = 1, 6 do header_counts[i] = read_signed_integer(bytes, header_position + 16 + i * 4, 4) end
		return header_counts[1] or 0, header_counts[2] or 0, header_counts[3] or 0, header_counts[4] or 0, header_counts[5] or 0, header_counts[6] or 0
	end
	if bytes:sub(1, 4) ~= "TZif" then return nil, "not a TZif file" end
	local header_position, time_size = 1, 4
	local utc_indicator_count, standard_indicator_count, leap_second_count, transition_count, type_count, abbreviation_byte_count = read_header_counts(header_position)
	if (bytes:byte(5) or 0) >= 0x32 then
		header_position, time_size = header_position + 44 + transition_count * 5 + type_count * 6 + abbreviation_byte_count + leap_second_count * 8 + standard_indicator_count + utc_indicator_count, 8
		utc_indicator_count, standard_indicator_count, leap_second_count, transition_count, type_count, abbreviation_byte_count = read_header_counts(header_position)
	end
	if #bytes < header_position + 43 + transition_count * (time_size + 1) + type_count * 6 or type_count == 0 then return nil, "the file is incomplete" end
	local transition_unix_seconds, offsets = {}, {}
	--: is(transition_unix_seconds, List(Number)); is(offsets, List(Number))
	local transitions_position = header_position + 44
	local types_position = transitions_position + transition_count * (time_size + 1)
	for i = 1, transition_count do
		transition_unix_seconds[i] = read_signed_integer(bytes, transitions_position + (i - 1) * time_size, time_size)
		offsets[i] = read_signed_integer(bytes, types_position + (bytes:byte(transitions_position + transition_count * time_size + i - 1) or 0) * 6, 4)
	end
	local initial_offset_seconds = read_signed_integer(bytes, types_position, 4)
	local footer = time_size == 8 and bytes:sub(types_position + type_count * 6 + abbreviation_byte_count + leap_second_count * 12 + standard_indicator_count + utc_indicator_count):match("^\n([^\n]*)\n") or nil
	local rule = footer and M.parse_posix_tz(footer)
	local get_later_offset_seconds = rule and create_offset_function(rule)
	local last_transition_unix_seconds = transition_unix_seconds[#transition_unix_seconds]
	return { name = name, posix_tz_string = footer, get_offset_seconds = function(unix_seconds)
		if get_later_offset_seconds and (not last_transition_unix_seconds or unix_seconds >= last_transition_unix_seconds) then return get_later_offset_seconds(unix_seconds) end
		local low_index, high_index = 0, #transition_unix_seconds
		while low_index < high_index do
			local middle_index = math.ceil((low_index + high_index) / 2)
			if (transition_unix_seconds[middle_index] or 0) <= unix_seconds then low_index = middle_index else high_index = middle_index - 1 end
		end
		return offsets[low_index] or initial_offset_seconds
	end }
end

function M.create_zone_finder(read_zone_file)
	--: is(read_zone_file, Function({ String }, { Optional(String) }))
	--: returns(Function({ String }, { Optional(TimeZone) }))
	local zone_cache = {}
	--: is(zone_cache, Map(String, TimeZone))
	return function(name)
		--: is(name, String)
		if name == "UTC" or name == "Etc/UTC" then return M.utc end
		local cached_zone = zone_cache[name]
		if cached_zone then return cached_zone end
		-- Calendars from strangers have names, and `read` can be the disk.
		if not name:find("^%a[%w+_/-]*$") or name:find("//", 1, true) then return nil end
		local bytes = read_zone_file(name)
		local zone = bytes and M.parse_tzif(name, bytes) or nil
		zone_cache[name] = zone
		return zone
	end
end

return M
