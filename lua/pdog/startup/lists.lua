-- The lists that aren't folders (docs/lists.md): this and pdog.startup.viewers are the places that know which there are. Each has an address, a line in `begins` that hands out
-- its listing (search.item_list), and an action that opens it. Its Way is in pdog.startup.viewers, what it shows in pdog.list_types, and its types are among those of pdog.startup.main.
--
--   lists({ sys, sounds, software, folder, interval_ms, open, reach, written, say, notify, notifies_drives }) -> { begins, tools, sources, history, named, mount_image, watch_drives }. history: the record of the windows' steps (pdog.history).
--     named(places) -> places, with what the window of each list is called, and what it shows when it's empty (shipped.list_empty), added by its address (pdog.program's `places`) folder(path): a folder of the disk. interval_ms(): between two times of looking, for those that measure.
--     say(text): tells the person something. notify(text, clicked): the same in a notice of its own, which does clicked() when it's pressed. notifies_drives(): whether the settings want a notice for a connected drive
--     mount_image(path, told): shows a disk image file as a drive and mounts it: told(the path of its folder), or told(nil, why). nil: not on this computer
--     watch_drives(): from then on, a drive that is connected gets a notice that opens it. nil: not on this computer
--     sounds: nil, or pdog.startup.sound_connections' `listed`: what gives and takes sound as a list
--     trash: files.trash' Trash, which is a list if it can be listed
--     software: nil, or what pdog.startup.installed_software gives: the installed software of all sources as a list
--     extension_list: extensions.listed_extensions': the extensions of other programs as a list. nil: no such program was found
--     open(at, title): shows what is at an address. written(name, value): as pdog.display_text writes a value
--     begins: by address, as web.resource_server has them. tools: actions that need no window, by the ids that pdog.default_configuration has
--     sources: of the search window (pdog.palette_sources), one for each list that shipped.sources names by the list's address: its rows, found by their names
--
-- Services: the list is handed the init systems that this computer has, each with what its own rules let this user do. Nothing here can become another user.
--   systemd: org.freedesktop.systemd1 on the system's bus and on the session's, where the user's own systemd is. Calls that change a system service allow polkit to ask
--     for a password, which it does with the desktop's own dialog.
--   runit: the program `sv` and the folder of services, which `sv` and the files' permissions let this user change or not.
--
-- Drives: the list is handed UDisks on the system's bus (linux.local_disks), which lets this user mount, unmount and eject what polkit allows them: usually what is plugged in, and
--   with the desktop's password dialog what is built in. It can show a file as a disk, for reading only. Nothing here formats or partitions.
local abilities = require("computer.platform_interface")
local arranging = require("pdog.list_sorting")
local carried = require("web.codec")
local drive_rows = require("disks.drive_rows")
local extensions_of = require("extensions.listed_extensions")
local folders = require("folders.folder")
local histories = require("pdog.history")
local history_rows = require("pdog.history_rows")
local listing = require("search.item_list")
local list_kinds = require("pdog.list_types")
local drive_list = require("disks.drive_list")
local listed_services = require("schedules.listed_services")
local listing_source = require("pdog.listing_source")
local program_rows = require("processes.program_rows")
local programs = require("pdog.program")
local reaching = require("pdog.resource_client")
local results = require("results")
local runit_services = require("schedules.runit_services")
local saved_searches = require("pdog.saved_searches")
local service_rows = require("schedules.service_rows")
local service_sources_of = require("schedules.service_sources")
local shipped = require("pdog.default_configuration")
local software_rows = require("packages.installed_software_rows")
local softwares = require("pdog.startup.installed_software")
local sound_connections = require("pdog.startup.sound_connections")
local sound_rows = require("pdog.sound_rows")
local sources_of = require("pdog.palette_sources")
local trashes = require("files.trash")

--: Options = {
--:   sys = abilities.Computer,
--:   sounds = Optional(sound_connections.Sounds),
--:   software = Optional(softwares.Software),
--:   extension_list = Optional(extensions_of.ExtensionsOfAll),
--:   trash = trashes.Trash,
--:   folder = Function({ String }, { folders.Folder }),
--:   interval_ms = Function({}, { Number }),
--:   open = Function({ String, String }, {}),
--:   reach = reaching.ResourceClient,
--:   written = arranging.PropertyFormatter,
--:   say = Function({ String }, {}),
--:   notify = Function({ String, Function({}, {}) }, {}),
--:   notifies_drives = Function({}, { Boolean }),
--: }
--: is_data_type(Options)

local PROGRAMS = "programs"
local SERVICES = "services"
local SOUNDS = "sounds"
local DRIVES = "drives"
-- How long between two looks at the free space of the drives, while their list is open.
local DRIVES_AGAIN_MS = 10000
local HISTORY = histories.AT
local SOFTWARE = "software"
-- org.freedesktop.systemd1(5): the methods of the manager that polkit decides about, of those that schedules.systemd_service calls.
local ASKS = { StartUnit = true, StopUnit = true, RestartUnit = true, EnableUnitFiles = true, DisableUnitFiles = true, Reload = true } --: is(ASKS, Set(String))
-- sd_booted(3): systemd is the init system where this folder is.
local SYSTEMD_RUNS = "/run/systemd/system"
-- Where runsvdir(8) is started with the system's services by those that start with runit: Void Linux, Artix, and Debian's package runit-run.
local RUNIT_FOLDERS = { "/var/service", "/run/runit/service", "/etc/service" }

-- The init systems of this computer, as the sources of schedules.listed_services.
local function service_sources(o)
	--: is(o, Options)
	--: returns(List(listed_services.ScopedServiceSource))
	local sys = o.sys
	local tools = { now_ms = sys.now_ms, schedule = sys.schedule, now_unix_seconds = sys.now_unix_seconds } --: is(tools, runit_services.EventLoopWithUnixTime)
	local sources = {} --: is(sources, List(listed_services.ScopedServiceSource))
	local function add_source(scope, source)
		--: is(scope, String); is(source, service_sources_of.Source)
		--: returns()
		sources[#sources + 1] = { scope = scope, source = source }
	end
	local bus = sys.connect_dbus
	if bus and sys.files.status(SYSTEMD_RUNS) then
		local systemd = require("schedules.systemd_service_source")
		add_source("system", systemd(tools, require("dbus.interactive_authorization")(bus("system").service("org.freedesktop.systemd1"), ASKS)))
		add_source("user", systemd(tools, bus("session").service("org.freedesktop.systemd1")))
	end
	local installed, commands_in = sys.installed_programs, sys.create_command_runner
	local sv = installed and require("commands.installed_programs").find_program_path(installed, "sv")
	if sv and commands_in then
		local commands = commands_in(nil)
		local program = commands.open(sv)
		local taken = {} --: is(taken, Set(String))
		local function add(scope, path)
			--: is(scope, String); is(path, String)
			--: returns(Boolean)
			if not program or taken[path] or sys.files.find_file_type(path) ~= "dir" then return false end
			taken[path] = true
			add_source(scope, service_sources_of.of_services(runit_services({ event_loop = tools, program = program, service_folder_location = commands.create_path_capability(path, "write"), folder = o.folder(path) })))
			return true
		end
		for _, path in ipairs(RUNIT_FOLDERS) do if add("system", path) then break end end
		-- sv(8): SVDIR names the folder of the services that it means, which is how a person's own runsvdir is used.
		local own = sys.getenv("SVDIR")
		if own and own:sub(1, 1) == "/" then add("user", (own:gsub("(.)/+$", "%1"))) end
	end
	return sources
end

return function(o)
	--: is(o, Options)
	local begins, tools, sources = {}, {}, {} --: is(begins, Map(String, Function({ carried.Endpoint }, { String }))); is(tools, List(programs.General)); is(sources, List(sources_of.Source))
	-- What the window of each list is called, by its address: a window that a new start restores has nothing else to be called by.
	local titles = {} --: is(titles, Map(String, String))
	local function add_tool(id, at, title)
		--: is(id, String); is(at, String); is(title, String)
		--: returns()
		titles[at] = title
		tools[#tools + 1] = { id = id, run = function() o.open(at, title) end }
	end
	-- list(told): the listing's. said: what one row is. shows: the parts that tell rows with the same name apart. row_of(row): the same row, as one of any list
	local function add_source(at, kind, said, shows, list, row_of)
		--: is(at, String); is(kind, arranging.Kind); is(said, String); is(shows, List(String))
		--: is(list, Function({ results.ResultCallback(results.ListPage(T)) }, { results.Operation }))
		--: is(row_of, Function({ T }, { listing.Row }))
		--: returns()
		local named = shipped.sources[at]
		if not named then return end
		local rows_at = o.reach.create_read_result_address(at, "list", nil) .. "/"
		sources[#sources + 1] = listing_source.new({ id = at, label = named.label, scope = named.scope, said = said, kind = kind, shows = shows, written = o.written, list = list,
			row_of = row_of, at_of = function(key) return rows_at .. key end, open = o.open })
	end
	local rows = o.sys.create_process_listing
	if rows then
		-- Made when it's first asked for, as it opens files of its own.
		local listing = nil --: is(listing, Optional(program_rows.Listing))
		local function programs()
			local made = listing or rows(o.interval_ms)
			listing = made
			return made
		end
		begins[PROGRAMS] = function(side) return require("processes.program_rows_codec").Listing(side).write(programs(), PROGRAMS) end
		add_tool("running_programs", PROGRAMS, "Running programs")
		local function list_programs(told)
			--: is(told, results.ResultCallback(results.ListPage(program_rows.Row)))
			return programs().list(told)
		end
		add_source(PROGRAMS, list_kinds.programs, "Running program", { "process_number" }, list_programs, function(row) return row end)
	end
	-- Only linux.system has buses, and the init systems that this knows are Linux's.
	if o.sys.connect_dbus then
		-- Made when it's first asked for, as it connects to the buses.
		local listing = nil --: is(listing, Optional(service_rows.Listing))
		begins[SERVICES] = function(side)
			local made = listing or listed_services({ event_loop = { now_ms = o.sys.now_ms, schedule = o.sys.schedule }, sources = service_sources(o), none = "Can't list services: no systemd or runit found." })
			listing = made
			return require("schedules.service_rows_codec").Listing(side).write(made, SERVICES)
		end
		add_tool("services", SERVICES, "Services")
	end
	local sounds = o.sounds
	if sounds then
		begins[SOUNDS] = function(side) return require("pdog.sound_rows_codec").Listing(side).write(sounds.listing(), SOUNDS) end
		add_tool("sounds", SOUNDS, "Audio apps and devices")
		local function list_sounds(told)
			--: is(told, results.ResultCallback(results.ListPage(sound_rows.Row)))
			return sounds.listing().list(told)
		end
		add_source(SOUNDS, list_kinds.sounds, "Audio", { "app" }, list_sounds, function(row) return row end)
	end
	local software = o.software
	if software then
		begins[SOFTWARE] = function(side) return require("packages.installed_software_rows_codec").InstalledSoftwareListing(side).write(software.listed().installed_software_listing, SOFTWARE) end
		add_tool("installed_software", SOFTWARE, "Installed software")
		-- From what was read last: every typed text would otherwise read all sources again.
		local function list_software(told)
			--: is(told, results.ResultCallback(results.ListPage(software_rows.InstalledSoftwareRow)))
			return software.listed().list_last_received_rows(told)
		end
		add_source(SOFTWARE, list_kinds.software, "Installed", { "version", "source" }, list_software, function(row) return row end)
	end
	-- It's no source of the search window: what is typed there would start each of these programs.
	local extensions = o.extension_list
	if extensions then
		local starting = require("pdog.startup.extensions")
		begins[starting.AT] = function(side) return require("search.item_list_codec").Listing(side).write(extensions.rows_of_all, starting.AT) end
		add_tool("app_extensions", starting.AT, starting.TITLE)
	end
	-- The trash, on a system whose trash can be listed (files.trash): a place like a folder, shown by pdog.viewers.trash.
	local trashed = require("files.trash_list").create_trash_listing({ trash = o.trash, get_folder = o.folder, event_loop = { now_ms = o.sys.now_ms, schedule = o.sys.schedule } })
	if trashed then
		local place = require("pdog.trash_actions")
		begins[place.PLACE] = function(side) return require("files.trash_rows_codec").TrashListing(side).write(trashed, place.PLACE) end
		tools[#tools + 1] = { id = "trash", run = function() o.open(place.PLACE, place.TITLE) end }
	end
	-- The steps of all windows. The windows are handed the same record (pdog.program's `history`), which is why it's made here and given back.
	local history = histories.new({ tools = { now_ms = o.sys.now_ms, schedule = o.sys.schedule }, now_unix_seconds = o.sys.now_unix_seconds })
	begins[HISTORY] = function(side) return require("pdog.history_rows_codec").Listing(side).write(history.listing(), HISTORY) end
	add_tool("history", HISTORY, histories.TITLE)
	local function list_steps(told)
		--: is(told, results.ResultCallback(results.ListPage(history_rows.Row)))
		--: returns(results.Operation)
		return history.listing().list(told)
	end
	add_source(HISTORY, list_kinds.history, "Step", { "thing", "state" }, list_steps, function(row) return row end)
	-- Only linux.system has drives.
	local mount_image, watch_drives = nil, nil --: is(mount_image, Optional(Function({ String, Function({ Optional(String), String }, {}) }, {}))); is(watch_drives, Optional(Function({}, {})))
	local disks_here = o.sys.open_disks
	if disks_here then
		-- Made when it's first asked for, as it connects to the system's bus.
		local known = nil --: is(known, Optional(drive_list.DriveListService))
		local function drives()
			local made = known or drive_list.create_drive_list_service({ event_loop = { now_ms = o.sys.now_ms, schedule = o.sys.schedule }, disks = disks_here(o.folder), drive_check_interval_ms = DRIVES_AGAIN_MS, show_message = o.say })
			known = made
			return made
		end
		begins[DRIVES] = function(side) return require("disks.drive_rows_codec").Listing(side).write(drives().listing, DRIVES) end
		add_tool("drives", DRIVES, "Drives")
		local function list_drives(told)
			--: is(told, results.ResultCallback(results.ListPage(drive_rows.Row)))
			return drives().listing.list(told)
		end
		add_source(DRIVES, list_kinds.drives, "Drive", { "mounted_at" }, list_drives, function(row) return row end)
		mount_image = function(path, told)
			local mount = drives().mount_image_read_only
			if not mount then return told(nil, "Can't mount “" .. (path:match("[^/]*$") or path) .. "”: not supported on this computer.") end
			mount(path, function(result)
				--: is(result, results.Result(String))
				if result.discriminator == "done" then return told(result.value, "") end
				told(nil, results.error_message_from_result(result))
			end)
		end
		watch_drives = function()
			local rows_at = o.reach.create_read_result_address(DRIVES, "list", nil) .. "/"
			drives().subscribe_to_new_volumes(function(key, name)
				if o.notifies_drives() then o.notify("“" .. name .. "” connected. Click to open.", function() o.open(rows_at .. key, name) end) end
			end)
		end
	end
	return { begins = begins, tools = tools, sources = sources, history = history, mount_image = mount_image, watch_drives = watch_drives, named = function(places)
		--: is(places, Map(String, saved_searches.Place))
		for at, title in pairs(titles) do places[at] = { name = title, empty = shipped.list_empty[at] } end
		return places
	end }
end
