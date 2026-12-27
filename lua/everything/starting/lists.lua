-- The lists that aren't folders (docs/lists.md): this and everything.starting.ways are the places that know which there are. Each has an address, a line in `begins` that hands out
-- its listing (finding.listing), and an action that opens it. Its Way is in everything.starting.ways, what it shows in everything.list_kinds, and its types are among those of everything.start.
--
--   lists({ sys, sounds, software, folder, interval_ms, open, reach, shipped, written, say, notify, notifies_drives }) -> { begins, tools, sources, history, named, mount_image, watch_drives }. history: the record of the windows' steps (everything.history).
--     named(places) -> places, with what the window of each list is called, and what it shows when it's empty (shipped.list_empty), added by its address (everything.program's `places`) folder(path): a folder of the disk. interval_ms(): between two times of looking, for those that measure.
--     say(text): tells the person something. notify(text, clicked): the same in a notice of its own, which does clicked() when it's pressed. notifies_drives(): whether the settings want a notice for a connected drive
--     mount_image(path, told): shows a disk image file as a drive and mounts it: told(the path of its folder), or told(nil, why). nil: not on this computer
--     watch_drives(): from then on, a drive that is connected gets a notice that opens it. nil: not on this computer
--     sounds: nil, or everything.starting.sound_connections' `listed`: what gives and takes sound as a list
--     trash: files.trash' Trash, which is a list if it can be listed
--     software: nil, or what everything.starting.software gives: the installed software of all sources as a list
--     open(at, title): shows what is at an address. shipped: everything.shipped. written(name, value): as everything.words writes a value
--     begins: by address, as web.reaching has them. tools: actions that need no window, by the ids that everything.shipped has
--     sources: of the search window (everything.sources), one for each list that shipped.sources names by the list's address: its rows, found by their names
--
-- Services: the list is handed the init systems that this computer has, each with what its own rules let this user do. Nothing here can become another user.
--   systemd: org.freedesktop.systemd1 on the system's bus and on the session's, where the user's own systemd is. Calls that change a system service allow polkit to ask
--     for a password, which it does with the desktop's own dialog.
--   runit: the program `sv` and the folder of services, which `sv` and the files' permissions let this user change or not.
--
-- Drives: the list is handed UDisks on the system's bus (linux.drives), which lets this user mount, unmount and eject what polkit allows them: usually what is plugged in, and
--   with the desktop's password dialog what is built in. It can show a file as a disk, for reading only. Nothing here formats or partitions.
local PROGRAMS = "programs"
local SERVICES = "services"
local SOUNDS = "sounds"
local DRIVES = "drives"
-- How long between two looks at the free space of the drives, while their list is open.
local DRIVES_AGAIN_MS = 10000
local HISTORY = require("everything.history").AT
local SOFTWARE = "software"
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

return function(o)
	local begins, tools, sources = {}, {}, {}
	-- What the window of each list is called, by its address: a window that a new start restores has nothing else to be called by.
	local titles = {}
	local function add_tool(id, at, title)
		titles[at] = title
		tools[#tools + 1] = { id = id, run = function() o.open(at, title) end }
	end
	-- list(told): the listing's. said: what one row is. shows: the parts that tell rows with the same name apart.
	local function add_source(at, kind, said, shows, list)
		local named = o.shipped.sources[at]
		if not named then return end
		local rows_at = o.reach.way_of(at, "list", nil) .. "/"
		sources[#sources + 1] = require("everything.listing_source")({ id = at, label = named.label, scope = named.scope, said = said, kind = kind, shows = shows, written = o.written, list = list,
			row_of = function(row) return row end, at_of = function(key) return rows_at .. key end, open = o.open })
	end
	local rows = o.sys.process_rows
	if rows then
		-- Made when it's first asked for, as it opens files of its own.
		local listing
		local function programs()
			listing = listing or rows(o.interval_ms)
			return listing
		end
		begins[PROGRAMS] = function(side) return require("running.program_rows_carried").Listing(side).write(programs(), PROGRAMS) end
		add_tool("running_programs", PROGRAMS, "Running programs")
		add_source(PROGRAMS, require("everything.list_kinds").programs, "Running program", { "process_number" }, function(told) return programs().list(told) end)
	end
	-- Only linux.system has buses, and the init systems that this knows are Linux's.
	if o.sys.bus then
		-- Made when it's first asked for, as it connects to the buses.
		local listing
		begins[SERVICES] = function(side)
			listing = listing or require("schedules.listed_services")({ tools = { now_ms = o.sys.now_ms, wake = o.sys.wake }, sources = service_sources(o), none = "Can't list services: no systemd or runit found." })
			local carried = require("schedules.service_rows_carried")
			return carried.Listing(side).write(listing, SERVICES)
		end
		add_tool("services", SERVICES, "Services")
	end
	local sounds = o.sounds
	if sounds then
		begins[SOUNDS] = function(side) return require("everything.sound_rows_carried").Listing(side).write(sounds.listing(), SOUNDS) end
		add_tool("sounds", SOUNDS, "Audio apps and devices")
		add_source(SOUNDS, require("everything.list_kinds").sounds, "Audio", { "app" }, function(told) return sounds.listing().list(told) end)
	end
	local software = o.software
	if software then
		begins[SOFTWARE] = function(side) return require("software.software_rows_carried").Listing(side).write(software.listed().listing, SOFTWARE) end
		add_tool("installed_software", SOFTWARE, "Installed software")
		-- From what was read last: every typed text would otherwise read all sources again.
		add_source(SOFTWARE, require("everything.list_kinds").software, "Installed", { "version", "source" }, function(told) return software.listed().list_known(told) end)
	end
	-- The trash, on a system whose trash can be listed (files.trash): a place like a folder, shown by everything.ways.trash.
	local trashed = o.trash and require("files.listed_trash").new({ trash = o.trash, at = o.folder, tools = { now_ms = o.sys.now_ms, wake = o.sys.wake } })
	if trashed then
		local place = require("everything.trash_place")
		begins[place.PLACE] = function(side) return require("files.trashed_carried").Listing(side).write(trashed, place.PLACE) end
		tools[#tools + 1] = { id = "trash", run = function() o.open(place.PLACE, place.TITLE) end }
	end
	-- The steps of all windows. The windows are handed the same record (everything.program's `history`), which is why it's made here and given back.
	local history = require("everything.history").new({ tools = { now_ms = o.sys.now_ms, wake = o.sys.wake }, unix_time = o.sys.unix_time })
	begins[HISTORY] = function(side) return require("everything.history_rows_carried").Listing(side).write(history.listing(), HISTORY) end
	add_tool("history", HISTORY, require("everything.history").TITLE)
	add_source(HISTORY, require("everything.list_kinds").history, "Step", { "thing", "state" }, function(told) return history.listing().list(told) end)
	-- Only linux.system has drives.
	local mount_image, watch_drives = nil, nil
	if o.sys.drives then
		-- Made when it's first asked for, as it connects to the system's bus.
		local made
		local function drives()
			made = made or require("disks.listed_drives")({ tools = { now_ms = o.sys.now_ms, wake = o.sys.wake }, disks = o.sys.drives(o.folder), again_ms = DRIVES_AGAIN_MS, said = o.say })
			return made
		end
		begins[DRIVES] = function(side) return require("disks.drive_rows_carried").Listing(side).write(drives().listing, DRIVES) end
		add_tool("drives", DRIVES, "Drives")
		add_source(DRIVES, require("everything.list_kinds").drives, "Drive", { "mounted_at" }, function(told) return drives().listing.list(told) end)
		mount_image = function(path, told)
			local mount = drives().mount_image
			if not mount then return told(nil, "Can't mount “" .. (path:match("[^/]*$") or path) .. "”: not supported on this computer.") end
			mount(path, function(result)
				if result.is == "done" then return told(result.value, "") end
				told(nil, require("results").why(result))
			end)
		end
		watch_drives = function()
			local rows_at = o.reach.way_of(DRIVES, "list", nil) .. "/"
			drives().watch_new(function(key, name)
				if o.notifies_drives() then o.notify("“" .. name .. "” connected. Click to open.", function() o.open(rows_at .. key, name) end) end
			end)
		end
	end
	return { begins = begins, tools = tools, sources = sources, history = history, mount_image = mount_image, watch_drives = watch_drives, named = function(places)
		for at, title in pairs(titles) do places[at] = { name = title, empty = o.shipped.list_empty[at] } end
		return places
	end }
end
