-- What a page on the web says for programs about when something happens (schema.org's Event), such as a concert, for a calendar.
--
--   on_pages(page) -> a list of calendar.NewEvents, to be added to any Calendar. What has no time that can be understood isn't among them. Without an end, it ends when it begins
local calendars = require("calendars.calendar")
local days = require("times.days")
local facts = require("pages.facts")
local pages = require("pages.page")
local times = require("services.times")

local function day_of(text)
	--: is(text, String)
	local year, month, day = text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)")
	if not year or not month or not day then return nil end
	local own = { year = tonumber(year) or 0, month = tonumber(month) or 0, day = tonumber(day) or 0 } --: is(own, days.Day)
	if own.month < 1 or own.month > 12 or own.day < 1 or own.day > days.in_month(own.year, own.month) then return nil end
	return own
end
--: is_function(day_of, { String }, { Optional(days.Day) })

-- ISO 8601: a time says how far its clock is from UTC, or nothing, and then it's by the clocks there.
local function when_of(from_text, to_text)
	--: is(from_text, String)
	--: is(to_text, String)
	local first, last = day_of(from_text), day_of(to_text)
	if not first or not last then return nil end
	if not from_text:find("T") then
		if days.number(last) < days.number(first) then last = first end
		return { is = "days", first_day = first, last_day = last }
	end
	local function clock_of(text, day)
		--: is(text, String); is(day, days.Day)
		local hour, minute = text:match("T(%d%d):?(%d%d)")
		return days.clock(day, tonumber(hour or "") or 0, tonumber(minute or "") or 0, 0)
	end
	--: is_function(clock_of, { String, days.Day }, { Number })
	-- With seconds and a colon, as RFC 3339 wants it.
	local function seconds_of(text)
		--: is(text, String)
		local head, zone = text:match("^(.-T%d%d:%d%d[%d:.]*)([Z+-].*)$")
		if not head or not zone then return nil end
		if not head:find("T%d%d:%d%d:%d%d") then head = head .. ":00" end
		return times.seconds(head .. zone:gsub("^([+-]%d%d):?(%d%d)$", "%1:%2"))
	end
	--: is_function(seconds_of, { String }, { Optional(Number) })
	local from, to = seconds_of(from_text), seconds_of(to_text)
	if from then return { is = "times", from_unix_seconds = from, to_unix_seconds = math.max(from, to or from), zone_name = nil } end
	local clock = clock_of(from_text, first)
	return { is = "wall clock", from_clock = clock, to_clock = to_text:find("T") and math.max(clock, clock_of(to_text, last)) or clock }
end
--: is_function(when_of, { String, String }, { Optional(calendars.When) })

local function on_pages(page)
	--: is(page, pages.Page)
	local all = {}
	--: is(all, List(calendars.NewEvent))
	local function look(fact)
		--: is(fact, facts.Fact)
		local is_event = false
		for _, one in ipairs(fact.kinds) do if one:find("Event$") or one == "Festival" then is_event = true end end
		local from, title = facts.text(fact, "startDate"), facts.text(fact, "name")
		local when = is_event and from and when_of(from, facts.text(fact, "endDate") or from)
		if when and title then
			local event, place = calendars.new(title, when), facts.thing(fact, "location")
			local names = {}
			--: is(names, List(String))
			if place then
				local address = facts.thing(place, "address")
				names[1] = facts.text(place, "name")
				names[#names + 1] = facts.text(place, "address") or address and facts.text(address, "streetAddress")
				names[#names + 1] = address and facts.text(address, "addressLocality")
			else names[1] = facts.text(fact, "location") end
			event.place, event.notes, event.link = table.concat(names, ", "), facts.text(fact, "description") or "", facts.text(fact, "url") or page.address
			all[#all + 1] = event
		end
		for _, one in ipairs(fact.properties) do if one.is == "thing" then look(one.thing) else continue end end
	end
	--: is_function(look, { facts.Fact }, {})
	for _, one in ipairs(page.facts) do look(one) end
	return all
end
--: is_function(on_pages, { pages.Page }, { List(calendars.NewEvent) })

return on_pages
