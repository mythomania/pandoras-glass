-- All that somebody has on a server that speaks CalDAV and CardDAV: calendars, lists of tasks and address books.
--
--   accounts.calendars(options) -> a calendar.CalendarAccount. accounts.tasks(options) -> a task.TaskAccount
--     options: { tools, connection, path, format, zones_of, here, poll_ms, my_addresses }: calendars.kept's. path: where to ask, such as "/"
--   accounts.address_books({ tools, connection, path, format, poll_ms }) -> a people.AddressBookAccount
-- A collection that has events and tasks is a calendar and a list of tasks, too.
local calendars = require("calendars.calendar")
local content_lines = require("net.content_lines")
local fields = require("cards.fields")
local dav_cards = require("cards.dav")
local hash = require("web.hash")
local kept_books = require("people.kept")
local kept_calendars = require("calendars.kept")
local kept_tasks = require("tasks.kept")
local people = require("people.people")
local results = require("results")
local services = require("net.service")
local tasks = require("tasks.task")
local zones = require("times.zones")

local M = {}

--: local Running = results.Running
--: extends(kept_calendars.Tools, kept_tasks.Tools)
--: Options = { tools = kept_calendars.Tools, connection = services.Connection, path = String, format = content_lines.Format, zones_of = fields.ZonesOf, here = zones.Zone, poll_ms = Number, my_addresses = List(String) }
--: BookOptions = { tools = kept_books.Tools, connection = services.Connection, path = String, format = content_lines.Format, poll_ms = Number }

local function list(place, component, told)
	--: is(place, dav_cards.Place)
	--: is(component, String)
	--: is(told, results.Told(List(dav_cards.Collection)))
	local steps = results.steps()
	steps.now(dav_cards.home(place, function(home)
		if home.is ~= "done" then return told(home) end
		steps.now(dav_cards.collections({ connection = place.connection, path = home.value, kind = place.kind }, function(listed)
			if listed.is ~= "done" then return told(listed) end
			local some = {}
			--: is(some, List(dav_cards.Collection))
			for _, one in ipairs(listed.value) do
				local components = one.components
				-- A server that says nothing takes all (RFC 4791, section 5.2.3).
				if not components or not next(components) or components[component] then some[#some + 1] = one end
			end
			told(results.done(some))
		end))
	end))
	return steps.running
end
--: is_function(list, { dav_cards.Place, String, results.Told(List(dav_cards.Collection)) }, { Running })
local function add(place, random, component, name, told)
	--: is(place, dav_cards.Place)
	--: is(random, Function({ Number }, { String }))
	--: is(component, String)
	--: is(name, String)
	--: is(told, results.Told(String))
	local steps = results.steps()
	steps.now(dav_cards.home(place, function(home)
		if home.is ~= "done" then return told(home) end
		steps.now(dav_cards.add_collection({ connection = place.connection, path = home.value, kind = place.kind, component = component, name = name, folder_name = hash.hex(random(8)) }, told))
	end))
	return steps.running
end
--: is_function(add, { dav_cards.Place, Function({ Number }, { String }), String, String, results.Told(String) }, { Running })

function M.calendars(options)
	--: is(options, Options)
	local place = { connection = options.connection, path = options.path, kind = "calendar" } --: is(place, dav_cards.Place)
	local function make(path, name)
		--: is(path, String)
		--: is(name, String)
		return kept_calendars.calendar({ tools = options.tools, cards = dav_cards.cards({ tools = options.tools, connection = options.connection, path = path, kind = "calendar" }), format = options.format, zones_of = options.zones_of,
			here = options.here, name = name, poll_ms = options.poll_ms, my_addresses = options.my_addresses })
	end
	--: is_function(make, { String, String }, { calendars.Calendar })
	return { list_calendars = function(told)
		return list(place, "VEVENT", function(listed)
			if listed.is ~= "done" then return told(listed) end
			local all = {}
			--: is(all, List(calendars.Calendar))
			for i, one in ipairs(listed.value) do all[i] = make(one.path, one.name) end
			told(results.done(all))
		end)
	end, add_calendar = function(name, told)
		return add(place, options.tools.random, "VEVENT", name, function(added) if added.is == "done" then told(results.done(make(added.value, name))) else told(added) end end)
	end }
end
--: is_function(M.calendars, { Options }, { calendars.CalendarAccount })

function M.tasks(options)
	--: is(options, Options)
	local place = { connection = options.connection, path = options.path, kind = "calendar" } --: is(place, dav_cards.Place)
	local function make(path, name)
		--: is(path, String)
		--: is(name, String)
		return kept_tasks.task_list({ tools = options.tools, cards = dav_cards.cards({ tools = options.tools, connection = options.connection, path = path, kind = "calendar" }), format = options.format, zones_of = options.zones_of,
			here = options.here, name = name, poll_ms = options.poll_ms })
	end
	--: is_function(make, { String, String }, { tasks.TaskList })
	return { list_task_lists = function(told)
		return list(place, "VTODO", function(listed)
			if listed.is ~= "done" then return told(listed) end
			local all = {}
			--: is(all, List(tasks.TaskList))
			for i, one in ipairs(listed.value) do all[i] = make(one.path, one.name) end
			told(results.done(all))
		end)
	end, add_task_list = function(name, told)
		return add(place, options.tools.random, "VTODO", name, function(added) if added.is == "done" then told(results.done(make(added.value, name))) else told(added) end end)
	end }
end
--: is_function(M.tasks, { Options }, { tasks.TaskAccount })

function M.address_books(options)
	--: is(options, BookOptions)
	local place = { connection = options.connection, path = options.path, kind = "contacts" } --: is(place, dav_cards.Place)
	local function make(path, name)
		--: is(path, String)
		--: is(name, String)
		return kept_books.address_book({ tools = options.tools, cards = dav_cards.cards({ tools = options.tools, connection = options.connection, path = path, kind = "contacts" }), format = options.format, name = name, poll_ms = options.poll_ms })
	end
	--: is_function(make, { String, String }, { people.AddressBook })
	return { list_address_books = function(told)
		return list(place, "", function(listed)
			if listed.is ~= "done" then return told(listed) end
			local all = {}
			--: is(all, List(people.AddressBook))
			for i, one in ipairs(listed.value) do all[i] = make(one.path, one.name) end
			told(results.done(all))
		end)
	end, add_address_book = function(name, told)
		return add(place, options.tools.random, "", name, function(added) if added.is == "done" then told(results.done(make(added.value, name))) else told(added) end end)
	end }
end
--: is_function(M.address_books, { BookOptions }, { people.AddressBookAccount })

return M
