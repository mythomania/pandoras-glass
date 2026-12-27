-- The lists that aren't folders (docs/lists.md): this and everything.starting.ways are the places that know which there are. Each has an address, a line in `begins` that hands out
-- its listing (finding.listing), and an action that opens it. Its Way is in everything.starting.ways, what it shows in everything.list_kinds, and its types are among those of everything.start.
--
--   lists({ sys, folder, interval_ms, open }) -> { begins, tools }. folder(path): a folder of the disk. interval_ms(): between two times of looking, for those that measure. open(at, title): shows what is at an address
--     begins: by address, as web.reaching has them. tools: actions that need no window, by the ids that everything.shipped has
--
-- Services: the list is handed the init systems that this computer has, each with what its own rules let this user do. Nothing here can become another user.
--   systemd: org.freedesktop.systemd1 on the system's bus and on the session's, where the user's own systemd is. Calls that change a system service allow polkit to ask
--     for a password, which it does with the desktop's own dialog.
--   runit: the program `sv` and the folder of services, which `sv` and the files' permissions let this user change or not.
local PROGRAMS = "programs"
local SERVICES = "services"
-- org.freedesktop.systemd1(5): the methods of the manager that polkit decides about, of those that schedules.systemd_service calls.
local ASKS = { StartUnit = true, StopUnit = true, RestartUnit = true, EnableUnitFiles = true, DisableUnitFiles = true, Reload = true }
-- sd_booted(3): systemd is the init system where this folder is.
local SYSTEMD_RUNS = "/run/systemd/system"
-- Where runsvdir(8) is started with the system's services by those that start with runit: Void Linux, Artix, and Debian's package runit-run.
local RUNIT_FOLDERS = { "/var/service", "/run/runit/service", "/etc/service" }

-- The init systems of this computer, as the sources of schedules.listed_services.
local function service_sources(o)
	local sys = o.sys
	local tools = { now_ms = sys.now_ms, wake = sys.wake, unix_time = sys.unix_time }
	local sources = {}
	if sys.files.status(SYSTEMD_RUNS) then
		local systemd = require("schedules.systemd_service_source")
		sources[#sources + 1] = { scope = "system", source = systemd(tools, require("dbus.asking")(sys.bus("system").service("org.freedesktop.systemd1"), ASKS)) }
		sources[#sources + 1] = { scope = "user", source = systemd(tools, sys.bus("session").service("org.freedesktop.systemd1")) }
	end
	local sv = sys.installed and sys.commands and require("commands.installed").find(sys.installed, "sv")
	if sv then
		local commands = sys.commands(nil)
		local program = commands.open(sv)
		local taken = {}
		local function add(scope, path)
			if not program or taken[path] or sys.files.kind(path) ~= "dir" then return false end
			taken[path] = true
			sources[#sources + 1] = { scope = scope, source = require("schedules.service_sources").of_services(require("schedules.runit_services")({ tools = tools, program = program, place = commands.place(path, "write"), folder = o.folder(path) })) }
			return true
		end
		for _, path in ipairs(RUNIT_FOLDERS) do if add("system", path) then break end end
		-- sv(8): SVDIR names the folder of the services that it means, which is how a person's own runsvdir is used.
		for one in (sys.files.read_file("/proc/self/environ") or ""):gmatch("[^%z]+") do
			local own = one:match("^SVDIR=(/.*)")
			if own then add("user", (own:gsub("(.)/+$", "%1"))) end
		end
	end
	return sources
end

-- The listing, with each row that changed also written where the list has it (web.carried, at the address `at`). What is done to a row goes to that address, which would otherwise lead
-- to the row as it was listed, with the functions that it had then: a service that was started since would have no `stop_service` there. It costs writing each changed row twice.
local function keep_current(listing, row, side, at)
	local follow = listing.follow_changes
	return { list = listing.list, find_one = listing.find_one, follow_changes = follow and function(follower)
		return follow({ started = follower.started, interrupted = follower.interrupted, heard = function(changes)
			for _, one in ipairs(changes.rows) do row.write(one, side.step(at .. "/list", one.key, 0)) end
			follower.heard(changes)
		end })
	end or nil }
end

return function(o)
	local begins, tools = {}, {}
	local rows = o.sys.process_rows
	if rows then
		-- Made when it's first asked for, as it opens files of its own.
		local listing
		begins[PROGRAMS] = function(side)
			listing = listing or rows(o.interval_ms)
			return require("running.program_rows_carried").Listing(side).write(listing, PROGRAMS)
		end
		tools[#tools + 1] = { id = "running_programs", run = function() o.open(PROGRAMS, "Running programs") end }
	end
	-- Only linux.system has buses, and the init systems that this knows are Linux's.
	if o.sys.bus then
		-- Made when it's first asked for, as it connects to the buses.
		local listing
		begins[SERVICES] = function(side)
			listing = listing or require("schedules.listed_services")({ tools = { now_ms = o.sys.now_ms, wake = o.sys.wake }, sources = service_sources(o), none = "Can't list services: no systemd or runit found." })
			local carried = require("schedules.service_rows_carried")
			return carried.Listing(side).write(keep_current(listing, carried.Row(side), side, SERVICES), SERVICES)
		end
		tools[#tools + 1] = { id = "services", run = function() o.open(SERVICES, "Services") end }
	end
	return { begins = begins, tools = tools }
end
