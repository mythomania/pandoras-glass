-- What web.line has to know of its pages after a start, and which devices are let in, in a program's own store (docs/store.md,
-- "A program's own store").
--
--   line_records.new(own) -> records, web.line's Records. To be made before anything is changed after a start, as it finds out from the
--     last change whether the one that a page sent last was still done. So all that is handed out has to be stored in this store, by this
--     one process
--   line_records.devices(own) -> those that were kept, for web.devices; line_records.keep(own, list): all that are let in now
local devices_of = require("web.devices")
local lines = require("web.line")
local owns = require("example.own")
local things = require("things.store")

--: extends(lines.End, things.Ended)

local M = {}

function M.devices(own)
	--: is(own, owns.Own)
	local list, places = {}, {}
	--: is(list, devices_of.Saved)
	--: is(places, Map(devices_of.Device, Number))
	for _, thing in ipairs(own.program.named("devices").parts()) do
		local id, since, says, hash = thing.text("device"), thing.number("since"), thing.text("says"), thing.text("hash")
		if id and since and says and hash then
			local one = { id = id, since = since, says = says, hash = hash }
			--: is(one, devices_of.Device)
			list[#list + 1], places[one] = one, thing.number("place") or 0
		end
	end
	table.sort(list, function(a, b)
		--: is(a, devices_of.Device)
		--: is(b, devices_of.Device)
		local one, other = places[a] or 0, places[b] or 0
		if one == other then return a.id < b.id end
		return one < other
	end)
	return list
end
--: is_function(M.devices, { owns.Own }, { devices_of.Saved })

function M.keep(own, list)
	--: is(own, owns.Own)
	--: is(list, devices_of.Saved)
	local devices, still = own.program.named("devices"), {}
	--: is(still, Map(String, Boolean))
	for i, one in ipairs(list) do
		local thing = own.program.named("device " .. one.id)
		still[thing.id] = true
		own:put(thing, { kind = "device", gone = false, device = one.id, since = one.since, says = one.says, hash = one.hash, place = i }, devices)
	end
	for _, thing in ipairs(devices.parts()) do
		if not still[thing.id] then own:forget(thing) end
	end
end

-- One answer in a line, as JSON has no line breaks of its own.
local function written(answers)
	--: is(answers, Map(Number, String))
	local numbers, list = {}, {}
	--: is(numbers, List(Number))
	--: is(list, List(String))
	for n in pairs(answers) do numbers[#numbers + 1] = n end
	table.sort(numbers)
	for i, n in ipairs(numbers) do list[i] = ("%d %s"):format(n, answers[n] or "") end
	return table.concat(list, "\n")
end
--: is_function(written, { Map(Number, String) }, { String })

local function read(thing)
	--: is(thing, things.Thing)
	local answers = {}
	--: is(answers, Map(Number, String))
	for number, answer in (thing.text("answers") or ""):gmatch("(%d+) ([^\n]+)") do
		local n = tonumber(number)
		if n then answers[n] = answer end
	end
	local last = thing.number("last") or 0
	return { noted = last, last = last, known = thing.number("known") or 0, seen = thing.number("seen") or 0, is_open = false, answers = answers }
end
--: is_function(read, { things.Thing }, { lines.Page })

function M.new(own)
	--: is(own, owns.Own)
	local program = own.program
	local pages = program.named("pages")
	local function device_of(device)
		--: is(device, String)
		return program.named("pages of " .. device)
	end
	local function page_of(device, id)
		--: is(device, String)
		--: is(id, String)
		return program.named("page " .. id .. " of " .. device)
	end
	-- What it is when its turn comes: a change before it that waited has ended then. If the page has begun another one meanwhile, up to there:
	-- it was told how those ended, and what is noted of that other one comes after this.
	local function put(device, id, page, ended)
		--: is(device, String)
		--: is(id, String)
		--: is(page, lines.Page)
		--: is(ended, Function({}, {}))
		local thing, on = page_of(device, id), device_of(device)
		own:change(program, {}, function()
			local last = page.is_open and page.last - 1 or page.last
			local fields = { kind = "page", gone = false, page = id, last = last, begun = not page.is_open and last or nil, known = page.known, seen = page.seen, answers = written(page.answers) }
			--: is(fields, owns.Fields)
			for name, value in pairs(fields) do thing.set(name, value) end
			thing.set_link("of", on)
			on.set("kind", "pages")
			on.set("gone", false)
			on.set("device", device)
			on.set_link("of", pages)
		end, function() ended() end)
	end
	-- What ended the last time that the program did.
	local newest = own.person.log(nil, 1)[1]
	for _, device in ipairs(pages.parts()) do
		for _, thing in ipairs(device.parts()) do
			local page, begun, is_newest = read(thing), thing.number("begun") or 0, false
			if begun > page.last then
				for _, id in ipairs(newest and newest.things() or {}) do is_newest = is_newest or id == thing.id end
				-- Between the note and what was done nothing else is ever stored.
				if not is_newest then page.last, page.noted, page.answers[begun] = begun, begun, lines.done(begun) end
				put(device.text("device") or "", thing.text("page") or "", page, function() end)
			end
		end
	end
	return {
		pages = function(device)
			local all = {}
			--: is(all, Map(String, lines.Page))
			for _, thing in ipairs(device_of(device).parts()) do
				local id = thing.text("page")
				if id then all[id] = read(thing) end
			end
			return all
		end,
		begins = function(device, id, n, ended)
			own:change(program, {}, function() page_of(device, id).set("begun", n) end, ended)
		end,
		put = put,
		forget = function(device, id)
			if id then return own:forget(page_of(device, id)) end
			for _, thing in ipairs(device_of(device).parts()) do own:forget(thing) end
			own:forget(device_of(device))
		end,
	}
end
--: is_function(M.new, { owns.Own }, { lines.Records })

return M
