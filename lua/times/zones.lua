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

--: Zone = { name = String, offset_seconds = Function({ Number }, { Number }), rule = Optional(String) }
--: Beginning = { month = Number, nth = Number, weekday = Number, clock_seconds = Number }
--: Half = { offset_seconds = Number, begins = Optional(Beginning) }
--: Rule = { standard = Half, summer = Optional(Half) }

function M.fixed(name, offset)
	--: is(name, String)
	--: is(offset, Number)
	return { name = name, offset_seconds = function() return offset end, rule = nil }
end
--: is_function(M.fixed, { String, Number }, { Zone })
M.utc = { name = "UTC", offset_seconds = function() return 0 end, rule = "UTC0" } --: is(M.utc, Zone)

function M.changing(name, first_offset, changes)
	--: is(name, String)
	--: is(first_offset, Number)
	--: is(changes, Function({ Number }, { Optional(Number) }))
	return { name = name, offset_seconds = function(at) return changes(at) or first_offset end, rule = nil }
end
--: is_function(M.changing, { String, Number, Function({ Number }, { Optional(Number) }) }, { Zone })

function M.clock(zone, unix_seconds)
	--: is(zone, Zone)
	return unix_seconds + zone.offset_seconds(unix_seconds)
end
--: is_function(M.clock, { Zone, Number }, { Number })

function M.unix_seconds(zone, clock)
	--: is(zone, Zone)
	--: is(clock, Number)
	local before, after = zone.offset_seconds(clock - 86400), zone.offset_seconds(clock + 86400)
	if zone.offset_seconds(clock - before) == before then return clock - before end
	if zone.offset_seconds(clock - after) == after then return clock - after end
	return clock - before
end
--: is_function(M.unix_seconds, { Zone, Number }, { Number })

-- "-1", "3:30", "<+0330>-3:30": hours and what may follow.
local function duration(text)
	--: is(text, String)
	local sign, hours, minutes, seconds = text:match("^([+-]?)(%d+):?(%d*):?(%d*)$")
	if not hours then return nil end
	local all = (tonumber(hours) or 0) * 3600 + (tonumber(minutes or "") or 0) * 60 + (tonumber(seconds or "") or 0)
	return sign == "-" and -all or all
end
--: is_function(duration, { String }, { Optional(Number) })

local function beginning(text)
	--: is(text, String)
	local month, nth, weekday, rest = text:match("^M(%d+)%.(%d)%.(%d)(.*)$")
	if not month or not nth or not weekday or not rest then return nil end
	local clock = 7200
	if rest ~= "" then clock = duration(rest:sub(2)) or 7200 end
	local own, day = tonumber(nth) or 1, tonumber(weekday) or 0
	return { month = tonumber(month) or 1, nth = own == 5 and -1 or own, weekday = day == 0 and 7 or day, clock_seconds = clock }
end
--: is_function(beginning, { String }, { Optional(Beginning) })

function M.rule(text)
	--: is(text, String)
	local rest = text:match("^<[^>]+>(.*)$") or text:match("^%a+(.*)$")
	local standard, after = (rest or ""):match("^([+-]?[%d:]+)(.*)$")
	local offset = duration(standard or "")
	if not offset or not after then return nil end
	if after == "" then return { standard = { offset_seconds = -offset, begins = nil }, summer = nil } end
	local more = after:match("^<[^>]+>(.*)$") or after:match("^%a+(.*)$")
	local own, first, last = (more or ""):match("^([^,]*),([^,]+),([^,]+)$")
	local begins, ends = beginning(first or ""), beginning(last or "")
	if not own or not begins or not ends then return nil end
	local summer = own ~= "" and duration(own) or offset - 3600
	return { standard = { offset_seconds = -offset, begins = ends }, summer = { offset_seconds = -(summer or 0), begins = begins } }
end
--: is_function(M.rule, { String }, { Optional(Rule) })

-- When it begins in that year, by the clock before.
local function clock_of(begins, year)
	--: is(begins, Beginning)
	--: is(year, Number)
	local length = days.in_month(year, begins.month)
	local first = days.number({ year = year, month = begins.month, day = 1 })
	local day = 1 + (begins.weekday - days.weekday(first)) % 7
	if begins.nth == -1 then day = day + 28 <= length and day + 28 or day + 21 else day = day + 7 * (begins.nth - 1) end
	return (first + day - 1) * 86400 + begins.clock_seconds
end
--: is_function(clock_of, { Beginning, Number }, { Number })

local function by_rule(rule)
	--: is(rule, Rule)
	local summer, standard = rule.summer, rule.standard
	local begins, ends = summer and summer.begins, standard.begins
	if not summer or not begins or not ends then return function() return standard.offset_seconds end end
	return function(at)
		--: is(at, Number)
		local year = days.parts(at + standard.offset_seconds).year
		local from, to = clock_of(begins, year) - standard.offset_seconds, clock_of(ends, year) - summer.offset_seconds
		local is_summer
		if from < to then is_summer = at >= from and at < to else is_summer = at >= from or at < to end
		return is_summer and summer.offset_seconds or standard.offset_seconds
	end
end
--: is_function(by_rule, { Rule }, { Function({ Number }, { Number }) })

local function signed(bytes, at, size)
	--: is(bytes, String)
	--: is(at, Number)
	--: is(size, Number)
	local value = bytes:byte(at) or 0
	if value >= 128 then value = value - 256 end
	for i = at + 1, at + size - 1 do value = value * 256 + (bytes:byte(i) or 0) end
	return value
end
--: is_function(signed, { String, Number, Number }, { Number })

function M.read(name, bytes)
	--: is(name, String)
	--: is(bytes, String)
	-- The first part has times of 32 bits, for programs that know no other.
	local function counts(at)
		--: is(at, Number)
		local own = {}
		--: is(own, List(Number))
		for i = 1, 6 do own[i] = signed(bytes, at + 16 + i * 4, 4) end
		return own[1] or 0, own[2] or 0, own[3] or 0, own[4] or 0, own[5] or 0, own[6] or 0
	end
	--: is_function(counts, { Number }, { Number, Number, Number, Number, Number, Number })
	if bytes:sub(1, 4) ~= "TZif" then return nil, "it isn't a file of the time zone database" end
	local at, size = 1, 4
	local is_utc, is_standard, leaps, times, kinds, letters = counts(at)
	if (bytes:byte(5) or 0) >= 0x32 then
		at, size = at + 44 + times * 5 + kinds * 6 + letters + leaps * 8 + is_standard + is_utc, 8
		is_utc, is_standard, leaps, times, kinds, letters = counts(at)
	end
	if #bytes < at + 43 + times * (size + 1) + kinds * 6 or kinds == 0 then return nil, "the file ends too early" end
	local starts, offsets = {}, {}
	--: is(starts, List(Number)); is(offsets, List(Number))
	local body = at + 44
	local infos = body + times * (size + 1)
	for i = 1, times do
		starts[i] = signed(bytes, body + (i - 1) * size, size)
		offsets[i] = signed(bytes, infos + (bytes:byte(body + times * size + i - 1) or 0) * 6, 4)
	end
	local first = signed(bytes, infos, 4)
	local footer = size == 8 and bytes:sub(infos + kinds * 6 + letters + leaps * 12 + is_standard + is_utc):match("^\n([^\n]*)\n") or nil
	local rule = footer and M.rule(footer)
	local later = rule and by_rule(rule)
	local last = starts[#starts]
	return { name = name, rule = footer, offset_seconds = function(when)
		if later and (not last or when >= last) then return later(when) end
		local low, high = 0, #starts
		while low < high do
			local middle = math.ceil((low + high) / 2)
			if (starts[middle] or 0) <= when then low = middle else high = middle - 1 end
		end
		return offsets[low] or first
	end }
end
--: is_function(M.read, { String, String }, { Optional(Zone), Optional(String) })

function M.of(read)
	--: is(read, Function({ String }, { Optional(String) }))
	local known = {}
	--: is(known, Map(String, Zone))
	return function(name)
		--: is(name, String)
		if name == "UTC" or name == "Etc/UTC" then return M.utc end
		local own = known[name]
		if own then return own end
		-- Calendars from strangers have names, and `read` can be the disk.
		if not name:find("^%a[%w+_/-]*$") or name:find("//", 1, true) then return nil end
		local bytes = read(name)
		local zone = bytes and M.read(name, bytes) or nil
		known[name] = zone
		return zone
	end
end
--: is_function(M.of, { Function({ String }, { Optional(String) }) }, { Function({ String }, { Optional(Zone) }) })

return M
