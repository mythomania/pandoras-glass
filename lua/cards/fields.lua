-- What calendars, tasks and people have in common in how it's written (net.content_lines): properties with their parameters, and times.
--
--   A Component is what content_lines reads one as. Nothing here changes one but put, put_all and copy's result.
--   fields.first(component, name), fields.all(component, name) -> Property: { value, parameters }, one or all of them
--   fields.text(component, name) -> its text, or "". fields.texts(component, name) -> all, also those that share a line
--   fields.parameter(property, name) -> its text, or ""
--   fields.property(value, parameters), fields.put(component, name, property or nil), fields.put_all(component, name, properties)
--   fields.inner(component, name) -> the components of this name in it. fields.copy(component)
--
--   Moment: what a time in a calendar is: clock (times.days), is_day, and the Zone: nil: by the clock on the wall
--   fields.moments(zones_of, calendar) -> read(property) -> all Moments in it, or {} if it has none that can be read. calendar: for zones that it brings along
--   fields.moment(moment) -> the Property
--   fields.unix_seconds(moment, here): here: the Zone where one is, for days and for the clock on the wall
--   fields.seconds(text) -> of a duration such as "-PT15M", or nil. fields.duration(seconds) -> the text
--   fields.zone(zone) -> the component VTIMEZONE of a Zone, or nil if nobody knows its rule
local days = require("times.days")
local json = require("web.json")
local repeats = require("times.repeats")
local rules = require("times.rules")
local schema = require("net.schema")
local zones = require("times.zones")

local M = {}

--: local Json = json.Json
--: local Component = schema.Fields
--: Property = { value = Json, parameters = schema.Fields }
--: Moment = { clock = Number, is_day = Boolean, zone = Optional(zones.Zone) }
--: ZonesOf = Function({ String }, { Optional(zones.Zone) })

local NONE = {}
--: is(NONE, schema.Fields)

local function object(fields)
	--: is(fields, schema.Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { schema.Fields }, { Json })

function M.all(component, name)
	--: is(component, Component)
	--: is(name, String)
	local all, own = {}, component[name]
	--: is(all, List(Property))
	for _, one in ipairs(schema.items(own) or (own ~= nil and { own } or {})) do
		local given = schema.fields(one)
		local value = given and given.value
		if given and value ~= nil then all[#all + 1] = { value = value, parameters = schema.fields(given.parameters) or NONE } end
	end
	return all
end
--: is_function(M.all, { Component, String }, { List(Property) })
function M.first(component, name) return M.all(component, name)[1] end
--: is_function(M.first, { Component, String }, { Optional(Property) })

local function plain(value)
	--: is(value, Json)
	if type(value) == "string" then return value end
	if type(value) == "number" then return json.number(value) end
	local items, parts = schema.items(value), {}
	--: is(parts, List(String))
	for _, one in ipairs(items or {}) do parts[#parts + 1] = plain(one) end
	return table.concat(parts, ",")
end
--: is_function(plain, { Json }, { String })
M.plain = plain

function M.text(component, name)
	--: is(component, Component)
	--: is(name, String)
	local own = M.first(component, name)
	return own and plain(own.value) or ""
end
--: is_function(M.text, { Component, String }, { String })
function M.texts(component, name)
	--: is(component, Component)
	--: is(name, String)
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(M.all(component, name)) do
		for _, each in ipairs(schema.items(one.value) or { one.value }) do
			local text = plain(each)
			if text ~= "" then all[#all + 1] = text end
		end
	end
	return all
end
--: is_function(M.texts, { Component, String }, { List(String) })
function M.parameter(property, name)
	--: is(property, Property)
	--: is(name, String)
	local own = property.parameters[name]
	return own ~= nil and plain(own) or ""
end
--: is_function(M.parameter, { Property, String }, { String })
function M.list(texts)
	--: is(texts, List(String))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(texts) do items[i] = one end
	return { is = "list", items = items }
end
--: is_function(M.list, { List(String) }, { Json })

function M.property(value, parameters)
	--: is(value, Json)
	--: is(parameters, Optional(Map(String, String)))
	local own = {}
	--: is(own, schema.Fields)
	for name, text in pairs(parameters or {}) do if text ~= "" then own[name] = text end end
	return { value = value, parameters = own }
end
--: is_function(M.property, { Json, Optional(Map(String, String)) }, { Property })
function M.put_all(component, name, properties)
	--: is(component, Component)
	--: is(name, String)
	--: is(properties, List(Property))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(properties) do
		local own = { value = one.value } --: is(own, schema.Fields)
		if next(one.parameters) then own.parameters = object(one.parameters) end
		items[i] = object(own)
	end
	if #items == 0 then component[name] = nil else component[name] = { is = "list", items = items } end
end
function M.put(component, name, property)
	--: is(component, Component)
	--: is(name, String)
	--: is(property, Optional(Property))
	M.put_all(component, name, property and { property } or {})
end
-- With the parameters that it had, such as its language.
function M.put_text(component, name, text)
	--: is(component, Component)
	--: is(name, String)
	--: is(text, String)
	local before = M.first(component, name)
	M.put(component, name, text ~= "" and { value = text, parameters = before and before.parameters or NONE } or nil)
end

function M.inner(component, name)
	--: is(component, Component)
	--: is(name, String)
	local all = {}
	--: is(all, List(Component))
	for _, one in ipairs(schema.items(component[name]) or {}) do
		local own = schema.fields(one)
		if own then all[#all + 1] = own end
	end
	return all
end
--: is_function(M.inner, { Component, String }, { List(Component) })
function M.put_inner(component, name, inner)
	--: is(component, Component)
	--: is(name, String)
	--: is(inner, List(Component))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(inner) do items[i] = object(one) end
	if #items == 0 then component[name] = nil else component[name] = { is = "list", items = items } end
end

local function copied(value)
	--: is(value, Json)
	local fields, items = schema.fields(value), schema.items(value)
	if fields then return object(M.copy(fields)) end
	if not items then return value end
	local own = {}
	--: is(own, List(Json))
	for i, one in ipairs(items) do own[i] = copied(one) end
	return { is = "list", items = own }
end
--: is_function(copied, { Json }, { Json })
function M.copy(component)
	--: is(component, Component)
	local own = {}
	--: is(own, Component)
	for name, value in pairs(component) do own[name] = copied(value) end
	return own
end
--: is_function(M.copy, { Component }, { Component })

-- "20260102T100000", "20260102", and of vCards also "2026-01-02". The clock, whether it's only a day, and whether it's UTC.
local function clock_of(text)
	--: is(text, String)
	local year, month, day, rest = text:match("^(%d%d%d%d)%-?(%d%d)%-?(%d%d)(.*)$")
	if not year or not month or not day or not rest then return nil, false, false end
	local own = { year = tonumber(year) or 0, month = tonumber(month) or 0, day = tonumber(day) or 0 } --: is(own, days.Day)
	if not days.is_real(own) then return nil, false, false end
	if rest == "" then return days.clock(own, 0, 0, 0), true, false end
	local hour, minute, second, zone = rest:match("^T(%d%d):?(%d%d):?(%d%d)(Z?)$")
	if not hour or not minute or not second then return nil, false, false end
	return days.clock(own, tonumber(hour) or 0, tonumber(minute) or 0, math.min(tonumber(second) or 0, 59)), false, zone == "Z"
end
--: is_function(clock_of, { String }, { Optional(Number), Boolean, Boolean })
M.clock_of = clock_of

function M.written(clock, is_day)
	--: is(clock, Number)
	--: is(is_day, Boolean)
	local day, hour, minute, second = days.parts(clock)
	local text = ("%04d%02d%02d"):format(day.year, day.month, day.day)
	return is_day and text or text .. ("T%02d%02d%02d"):format(hour, minute, second)
end
--: is_function(M.written, { Number, Boolean }, { String })

function M.moment(moment)
	--: is(moment, Moment)
	local text, zone = M.written(moment.clock, moment.is_day), moment.zone
	if moment.is_day then return M.property(text, { VALUE = "DATE" }) end
	if not zone then return M.property(text, nil) end
	if zone.name == "UTC" then return M.property(text .. "Z", nil) end
	return M.property(text, { TZID = zone.name })
end
--: is_function(M.moment, { Moment }, { Property })

function M.unix_seconds(moment, here)
	--: is(moment, Moment)
	--: is(here, zones.Zone)
	return zones.unix_seconds(moment.zone or here, moment.clock)
end
--: is_function(M.unix_seconds, { Moment, zones.Zone }, { Number })

local function offset_of(text)
	--: is(text, String)
	local sign, hours, minutes, seconds = text:match("^([+-])(%d%d)(%d%d)(%d*)$")
	if not hours or not minutes then return nil end
	return ((tonumber(hours) or 0) * 3600 + (tonumber(minutes) or 0) * 60 + (tonumber(seconds or "") or 0)) * (sign == "-" and -1 or 1)
end
--: is_function(offset_of, { String }, { Optional(Number) })

-- The words of an RRULE.
function M.words(property)
	--: is(property, Property)
	local words = {}
	--: is(words, rules.Words)
	for name, value in pairs(schema.fields(property.value) or NONE) do words[name] = plain(value) end
	return words
end
--: is_function(M.words, { Property }, { rules.Words })

-- A zone that a calendar describes itself, as Outlook's are called "W. Europe Standard Time" (RFC 5545, section 3.6.5).
--: Onset = { at = Number, offset = Number }
local function described(name, component)
	--: is(name, String)
	--: is(component, Component)
	local parts, first_offset = {}, nil
	--: is(parts, List(Component)); is(first_offset, Optional(Number))
	for _, kind in ipairs({ "STANDARD", "DAYLIGHT" }) do for _, one in ipairs(M.inner(component, kind)) do parts[#parts + 1] = one end end
	local onsets, until_, earliest = {}, nil, nil
	--: is(onsets, List(Onset)); is(until_, Optional(Number)); is(earliest, Optional(Number))
	for _, one in ipairs(parts) do
		local start, from = clock_of(M.text(one, "DTSTART")), offset_of(M.text(one, "TZOFFSETFROM"))
		if start and from and (not earliest or start < earliest) then earliest, first_offset = start, from end
	end
	if not first_offset then return nil end
	local function fill(last)
		--: is(last, Number)
		onsets, until_ = {}, last
		for _, one in ipairs(parts) do
			local start, from, to = clock_of(M.text(one, "DTSTART")), offset_of(M.text(one, "TZOFFSETFROM")), offset_of(M.text(one, "TZOFFSETTO"))
			if start and from and to then
				local rule = M.first(one, "RRULE")
				local own = rule and rules.read(M.words(rule), function(text)
					local clock, _, is_utc = clock_of(text)
					return clock and is_utc and clock + from or clock
				end)
				local clocks = own and repeats.clocks(own, start, start, last) or { start }
				for _, extra in ipairs(M.texts(one, "RDATE")) do
					local clock = clock_of(extra)
					if clock then clocks[#clocks + 1] = clock end
				end
				for _, clock in ipairs(clocks) do
					local onset = { at = clock - from, offset = to } --: is(onset, Onset)
					onsets[#onsets + 1] = onset
				end
			end
		end
		table.sort(onsets, function(a, b)
			--: is(a, Onset); is(b, Onset)
			return a.at < b.at
		end)
	end
	return zones.changing(name, first_offset, function(at)
		--: is(at, Number)
		if not until_ or at + 86400 >= until_ then fill(at + 5 * 366 * 86400) end
		local found = nil
		--: is(found, Optional(Number))
		for _, one in ipairs(onsets) do if one.at <= at then found = one.offset else break end end
		return found
	end)
end
--: is_function(described, { String, Component }, { Optional(zones.Zone) })

function M.moments(zones_of, calendar)
	--: is(zones_of, ZonesOf)
	--: is(calendar, Component)
	local known = {}
	--: is(known, Map(String, zones.Zone))
	local function zone(name)
		--: is(name, String)
		local own = known[name]
		-- Some put something before it: "/freeassociation.sourceforge.net/Europe/Berlin".
		own = own or zones_of(name) or zones_of(name:match("^/.*/([^/]+/[^/]+)$") or "")
		if not own then
			for _, one in ipairs(M.inner(calendar, "VTIMEZONE")) do if M.text(one, "TZID") == name then own = own or described(name, one) end end
		end
		if own then known[name] = own end
		return own
	end
	--: is_function(zone, { String }, { Optional(zones.Zone) })
	return function(property)
		--: is(property, Property)
		local all, id = {}, M.parameter(property, "TZID")
		--: is(all, List(Moment))
		for _, one in ipairs(schema.items(property.value) or { property.value }) do
			-- A period, as an RDATE can be: only when it begins.
			local clock, is_day, is_utc = clock_of(plain(one):match("^[^/]*") or "")
			if clock then all[#all + 1] = { clock = clock, is_day = is_day, zone = is_utc and zones.utc or not is_day and id ~= "" and zone(id) or nil } end
		end
		return all
	end
end
--: is_function(M.moments, { ZonesOf, Component }, { Function({ Property }, { List(Moment) }) })

function M.seconds(text)
	--: is(text, String)
	local sign, rest = text:match("^([+-]?)P(.*)$")
	if not rest then return nil end
	local all = 0
	for count, unit in rest:gmatch("(%d+)([WDHMS])") do
		--: is(unit, String)
		all = all + (tonumber(count) or 0) * (unit == "W" and 604800 or unit == "D" and 86400 or unit == "H" and 3600 or unit == "M" and 60 or 1)
	end
	return sign == "-" and -all or all
end
--: is_function(M.seconds, { String }, { Optional(Number) })
function M.duration(seconds)
	--: is(seconds, Number)
	local size = math.floor(math.abs(seconds) + 0.5)
	local day, hour, minute, second = math.floor(size / 86400), math.floor(size / 3600) % 24, math.floor(size / 60) % 60, size % 60
	local time = (hour > 0 and hour .. "H" or "") .. (minute > 0 and minute .. "M" or "") .. (second > 0 and second .. "S" or "")
	if day == 0 and time == "" then return "PT0S" end
	return (seconds < 0 and "-" or "") .. "P" .. (day > 0 and day .. "D" or "") .. (time ~= "" and "T" .. time or "")
end
--: is_function(M.duration, { Number }, { String })

local WEEKDAYS = { "MO", "TU", "WE", "TH", "FR", "SA", "SU" }
local function offset_text(seconds)
	--: is(seconds, Number)
	local size = math.abs(seconds)
	return ("%s%02d%02d"):format(seconds < 0 and "-" or "+", math.floor(size / 3600), math.floor(size / 60) % 60)
end
function M.zone(zone)
	--: is(zone, zones.Zone)
	local rule = zone.rule and zones.rule(zone.rule)
	if not rule then return nil end
	local own = {}
	--: is(own, Component)
	M.put(own, "TZID", M.property(zone.name, nil))
	local function half(to, from)
		--: is(to, zones.Half)
		--: is(from, zones.Half)
		local part, begins = {}, to.begins
		--: is(part, Component)
		M.put(part, "TZOFFSETFROM", M.property(offset_text(from.offset_seconds), nil))
		M.put(part, "TZOFFSETTO", M.property(offset_text(to.offset_seconds), nil))
		if not begins then
			M.put(part, "DTSTART", M.property("19700101T000000", nil))
			return part
		end
		local clock = begins.clock_seconds
		-- A rule can say 24:00 or later, or a time on the day before: that is another day, which can't be written as an nth weekday any more.
		if clock < 0 or clock >= 86400 then clock = math.max(0, math.min(86399, clock)) end
		local weekday = { weekday = begins.weekday, nth = begins.nth } --: is(weekday, repeats.RepeatedDay)
		local simple = repeats.simple("year", 1)
		simple.months, simple.weekdays = { begins.month }, { weekday }
		-- The first that fits, from 1970 on.
		local first = repeats.clocks(simple, clock, 86400, 800 * 86400)[1] or clock
		M.put(part, "DTSTART", M.property(M.written(first, false), nil))
		local words = { FREQ = "YEARLY", BYMONTH = ("%d"):format(begins.month), BYDAY = begins.nth .. (WEEKDAYS[begins.weekday] or "SU") }
		M.put(part, "RRULE", M.rule(words))
		return part
	end
	--: is_function(half, { zones.Half, zones.Half }, { Component })
	local summer = rule.summer
	if summer then M.put_inner(own, "DAYLIGHT", { half(summer, rule.standard) }) end
	M.put_inner(own, "STANDARD", { half(rule.standard, summer or rule.standard) })
	return own
end
--: is_function(M.zone, { zones.Zone }, { Optional(Component) })
function M.rule(words)
	--: is(words, rules.Words)
	local own = {}
	--: is(own, schema.Fields)
	for name, text in pairs(words) do own[name] = text end
	return { value = object(own), parameters = NONE }
end
--: is_function(M.rule, { rules.Words }, { Property })

return M
