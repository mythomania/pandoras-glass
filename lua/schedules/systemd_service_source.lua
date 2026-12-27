-- systemd_service_source(tools, service) -> the schedules.service_sources Source of the services that one systemd looks after. service: org.freedesktop.systemd1 on a bus, the system's or
-- a user's, as for running.systemd_units
--
-- All of it is asked in two calls, and the time of each unit that runs in one more, so nothing is loaded that systemd hasn't loaded. While it's followed, systemd tells what
-- changes (org.freedesktop.systemd1(5)): PropertiesChanged of every unit through one rule, UnitNew and UnitRemoved. A bus lets a connection have a few hundred rules, so not one per unit.
--   UnitRemoved: systemd has forgotten the unit, which it does with one that doesn't run. If it has a file, it's still a service, stopped; otherwise it's gone
--   UnitFilesChanged and Reloading: what is enabled, or what the files say, can be other for any unit, and UnitFileState tells nobody: the follower is told to list again
local bus_outcomes = require("services.bus_outcomes")
local calls = require("dbus.calls")
local manager = require("dbus.made.org_freedesktop_systemd1_Manager")
local messages = require("dbus.messages")
local results = require("results")
local services = require("dbus.service")
local sources = require("schedules.service_sources")
local systemd_service = require("schedules.systemd_service")
local systemd_units = require("running.systemd_units")
local unit_made = require("dbus.made.org_freedesktop_systemd1_Unit")

-- path: of its object while systemd has it loaded. active, sub: its ActiveState and SubState; nil: nobody said yet. has_file: whether a file describes it
--: Known = {
--:   seen = sources.Seen,
--:   path = Optional(String),
--:   active = Optional(String),
--:   sub = Optional(String),
--:   has_file = Boolean,
--: }

local PATH = "/org/freedesktop/systemd1"
local PROPERTIES = "org.freedesktop.DBus.Properties"
local ENDING = ".service"
local PATTERNS = { "*" .. ENDING }
local OPTIONS = { within = bus_outcomes.WITHIN_MS }
--: is(OPTIONS, services.Options)
-- How many units are asked for their time at once.
local AT_ONCE = 16
-- Changes of files come several at a time.
local SETTLED_MS = 200

local function is_service(id)
	--: is(id, String)
	return id:sub(-#ENDING) == ENDING
end
--: is_function(is_service, { String }, { Boolean })

return function(tools, service)
	--: is(tools, results.Tools)
	--: is(service, services.Service)
	local made = systemd_service.new(tools, service)
	local units, object = made.units, service.object(PATH)
	-- By the unit's name, with its ending; and the name of each object.
	local known, names = {}, {} --: is(known, Map(String, Known)); is(names, Map(String, String))
	local followers = {} --: is(followers, List(results.Follower(sources.Seens)))
	local stops = {} --: is(stops, List(Function({}, {})))
	-- What was told while a list was on its way, which may or may not have it: it's taken again by what was listed, in its order, so the last word counts.
	local listing, told_meanwhile = 0, {} --: is(listing, Number); is(told_meanwhile, List(Function({}, {})))
	local function note(again)
		--: is(again, Function({}, {}))
		if listing > 0 then told_meanwhile[#told_meanwhile + 1] = again end
		again()
	end
	--: is_function(note, { Function({}, {}) }, {})

	local function tell(seens)
		--: is(seens, sources.Seens)
		for _, follower in ipairs({ unpack(followers) }) do follower.heard(seens) end
	end
	--: is_function(tell, { sources.Seens }, {})
	local function tell_missed()
		for _, follower in ipairs({ unpack(followers) }) do
			follower.interrupted("systemd read its files again")
			follower.started({ can_have_missed_some = true })
		end
	end
	--: is_function(tell_missed, {}, {})

	-- Takes what is said of a unit, each nil where nothing is said, and tells if the service is another then.
	local function take(own, active, sub, since)
		--: is(own, Known); is(active, Optional(String)); is(sub, Optional(String)); is(since, Optional(Number))
		own.active, own.sub = active or own.active, sub or own.sub
		local before = own.seen
		local phase = systemd_service.phase_of(own.active or "", own.sub or "")
		-- A time that came without a state is that of the state before, where the state is another.
		local time = since or phase == before.phase and before.since_unix_seconds or nil
		if phase == before.phase and time == before.since_unix_seconds then return end
		own.seen = { service = before.service, phase = phase, since_unix_seconds = time, starts = before.starts }
		tell({ seen = { own.seen }, gone = {} })
	end
	--: is_function(take, { Known, Optional(String), Optional(String), Optional(Number) }, {})

	local function hear_unit(got)
		--: is(got, Optional(messages.Got))
		local path = got and got.message.path
		if not got or not path or got.message.signature ~= "sa{sv}as" then return end
		local from = got.body
		if from:s() ~= unit_made.NAME then return end
		local active, sub, since = nil, nil, nil --: is(active, Optional(String)); is(sub, Optional(String)); is(since, Optional(Number))
		calls.each_property(from, function(name, signature)
			if name == "ActiveState" and signature == "s" then active = from:s()
			elseif name == "SubState" and signature == "s" then sub = from:s()
			elseif name == "StateChangeTimestamp" and signature == "t" then since = systemd_units.seconds(from:t())
			else return false end
			return true
		end)
		note(function()
			local own = known[names[path] or ""]
			if own then take(own, active, sub, since) end
		end)
	end

	-- A unit that systemd has loaded, and that no file and no list told of: one that was made while it runs, or of a pattern ("getty@tty1.service").
	local function add(id, path)
		--: is(id, String); is(path, String)
		local steps = results.steps()
		units.look(steps, id, function() end, function(unit)
			if known[id] or names[path] ~= id then return end
			local file_state = unit.UnitFileState
			local own = { seen = { service = made.of({ name = id, about = unit.Description ~= id and unit.Description or nil, is_active = unit.ActiveState == "active", file_state = file_state }), phase = nil, since_unix_seconds = nil, starts = systemd_service.starts(file_state) },
				path = path, active = nil, sub = nil, has_file = false }
			--: is(own, Known)
			known[id] = own
			take(own, unit.ActiveState, unit.SubState, systemd_units.seconds(unit.StateChangeTimestamp))
			-- Nothing was told where systemd says nothing of its state.
			if not own.active then tell({ seen = { own.seen }, gone = {} }) end
		end)
	end
	--: is_function(add, { String, String }, {})

	local function begin()
		stops = {
			object.at(PATH .. "/unit").hear_below(PROPERTIES, "PropertiesChanged", function(got) hear_unit(got) end),
			manager.hear.UnitNew(object, function(signal)
				if not signal or not is_service(signal.id) then return end
				note(function()
					names[signal.unit] = signal.id
					local own = known[signal.id]
					if own then own.path = signal.unit else add(signal.id, signal.unit) end
				end)
			end),
			manager.hear.UnitRemoved(object, function(signal)
				if not signal then return end
				note(function()
					local own = known[signal.id]
					if not own or names[signal.unit] ~= signal.id then return end
					names[signal.unit], own.path = nil, nil
					if own.has_file then return take(own, "inactive", "dead", nil) end
					known[signal.id] = nil
					tell({ seen = {}, gone = { own.seen.service.name } })
				end)
			end),
			manager.hear.UnitFilesChanged(object, function(signal) if signal then tools.wake(tell_missed, tools.now_ms() + SETTLED_MS) end end),
			manager.hear.Reloading(object, function(signal) if signal and not signal.active then tools.wake(tell_missed, tools.now_ms() + SETTLED_MS) end end),
		}
	end
	--: is_function(begin, {}, {})

	local own = { list = function(told)
		--: is(told, results.Told(List(sources.Seen)))
		local steps, is_over = results.steps(), false
		listing = listing + 1
		local function fail(trouble)
			--: is(trouble, results.Trouble)
			if is_over then return end
			is_over, listing = true, listing - 1
			if listing == 0 then told_meanwhile = {} end
			told(trouble)
		end
		--: is_function(fail, { results.Trouble }, {})
		units.list_loaded(steps, PATTERNS, fail, function(loaded)
			bus_outcomes.ask(steps, false, function(done) return manager.call.ListUnitFilesByPatterns(object, {}, PATTERNS, OPTIONS, done) end, fail, function(files)
				local all, paths, running = {}, {}, {} --: is(all, Map(String, Known)); is(paths, Map(String, String)); is(running, List(Known))
				local order = {} --: is(order, List(String))
				for _, one in ipairs(loaded) do
					-- "not-found": only something else has its name in it.
					if one.item3 ~= "not-found" then
						local id = one.item1
						local own = { seen = { service = made.of({ name = id, about = one.item2 ~= id and one.item2 or nil, is_active = one.item4 == "active", file_state = nil }), phase = systemd_service.phase_of(one.item4, one.item5),
							since_unix_seconds = nil, starts = nil }, path = one.item7, active = one.item4, sub = one.item5, has_file = false }
						--: is(own, Known)
						all[id], paths[one.item7], order[#order + 1] = own, id, id
						if own.seen.phase == "running" then running[#running + 1] = own end
					end
				end
				for _, one in ipairs(files.unit_files) do
					local id = one.item1:match("[^/]*$") or ""
					local own = all[id]
					if own then
						-- The Service was made before its file's state was known, which decides whether it has at_start.
						own.has_file, own.seen = true, { service = made.of({ name = id, about = own.seen.service.about, is_active = own.active == "active", file_state = one.item2 }), phase = own.seen.phase, since_unix_seconds = nil, starts = systemd_service.starts(one.item2) }
					-- A pattern for units is no unit, and another name of a unit isn't another unit.
					elseif not id:find("@.", 1, true) and one.item2 ~= "alias" then
						all[id], order[#order + 1] = { seen = { service = made.of({ name = id, about = nil, is_active = false, file_state = one.item2 }), phase = "stopped", since_unix_seconds = nil, starts = systemd_service.starts(one.item2) },
							path = nil, active = "inactive", sub = "dead", has_file = true }, id
					end
				end
				local function finish()
					if is_over then return end
					is_over, listing = true, listing - 1
					known, names = all, paths
					local again = told_meanwhile
					if listing == 0 then told_meanwhile = {} end
					for _, one in ipairs(again) do one() end
					local seens = {} --: is(seens, List(sources.Seen))
					for i, id in ipairs(order) do
						local own = all[id]
						if own then seens[i] = own.seen end
					end
					told(results.done(seens))
				end
				--: is_function(finish, {}, {})
				local at, left = 1, #running
				local go_on = function() end
				go_on = function()
					local own = running[at]
					local path = own and own.path
					if not own or not path then return end
					at = at + 1
					unit_made.read.StateChangeTimestamp(service.object(path), OPTIONS, function(time)
						local seen = own.seen
						own.seen = { service = seen.service, phase = seen.phase, since_unix_seconds = systemd_units.seconds(time), starts = seen.starts }
						left = left - 1
						if left == 0 then finish() else go_on() end
					end)
				end
				if left == 0 then return finish() end
				for _ = 1, AT_ONCE do go_on() end
			end)
		end)
		return { stop = function()
			if is_over then return end
			steps.running.stop()
			fail({ is = "stopped" })
		end }
	end, follow = function(follower)
		--: is(follower, results.Follower(sources.Seens))
		followers[#followers + 1] = follower
		follower.started({ can_have_missed_some = false })
		if #followers == 1 then begin() end
		return { stop = function()
			for i, one in ipairs(followers) do
				if one == follower then
					table.remove(followers, i)
					break
				end
			end
			if #followers > 0 then return end
			tools.wake(tell_missed, nil)
			for _, stop in ipairs(stops) do stop() end
			stops = {}
		end }
	end }
	--: is(own, sources.Source)
	return own
end
