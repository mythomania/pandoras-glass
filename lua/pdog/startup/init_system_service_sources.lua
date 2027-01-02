-- The init systems of this computer, as the sources of schedules.listed_services.
--
--   init_system_service_sources(get_folder, file_system, event_loop, get_current_unix_seconds, get_environment_variable, installed_programs, create_command_runner, connect_dbus) -> list(), which gives the sources; nil on a system without D-Bus, as the init systems that this knows are Linux's.
--     get_folder(path): a folder of the disk
-- systemd: org.freedesktop.systemd1 on the system's bus and on the session's, where the user's own systemd is. Calls that change a system service allow polkit to ask
--   for a password, which it does with the desktop's own dialog.
-- runit: the program `sv` and the folder of services, which `sv` and the files' permissions let this user change or not.
local file_systems = require("files.file_system")
local results = require("results")
local installed_programs_module = require("commands.installed_programs")
local process_runner = require("commands.process_runner")
local service = require("dbus.service")
local abilities = require("computer.platform_interface")
local folders = require("folders.folder")
local listed_services = require("schedules.listed_services")
local runit_services = require("schedules.runit_services")
local service_sources_of = require("schedules.service_sources")

-- org.freedesktop.systemd1(5): the methods of the manager that polkit decides about, of those that schedules.systemd_service calls.
local ASKS = { StartUnit = true, StopUnit = true, RestartUnit = true, EnableUnitFiles = true, DisableUnitFiles = true, Reload = true } --: is(ASKS, Set(String))
-- sd_booted(3): systemd is the init system where this folder is.
local SYSTEMD_RUNS = "/run/systemd/system"
-- Where runsvdir(8) is started with the system's services by those that start with runit: Void Linux, Artix, and Debian's package runit-run.
local RUNIT_FOLDERS = { "/var/service", "/run/runit/service", "/etc/service" }

return function(get_folder, file_system, event_loop, get_current_unix_seconds, get_environment_variable, installed_programs, create_command_runner, connect_dbus)
	--: is(get_folder, Function({ String }, { folders.Folder }))
	--: is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(get_current_unix_seconds, Function({}, { Number })); is(get_environment_variable, Function({ String }, { Optional(String) })); is(installed_programs, Optional(installed_programs_module.InstalledPrograms)); is(create_command_runner, Optional(Function({ Optional(String) }, { process_runner.ProgramOpener }))); is(connect_dbus, Optional(Function({ OneOf("session", "system") }, { service.Bus })))
	--: returns(Optional(Function({}, { List(listed_services.ScopedServiceSource) })))
	if not connect_dbus then return nil end
	return function()
		--: returns(List(listed_services.ScopedServiceSource))
		local tools = { now_ms = event_loop.now_ms, schedule = event_loop.schedule, now_unix_seconds = get_current_unix_seconds } --: is(tools, runit_services.EventLoopWithUnixTime)
		local sources = {} --: is(sources, List(listed_services.ScopedServiceSource))
		local function add_source(scope, source)
			--: is(scope, String); is(source, service_sources_of.Source)
			--: returns()
			sources[#sources + 1] = { scope = scope, source = source }
		end
		local bus = connect_dbus
		if bus and file_system.status(SYSTEMD_RUNS) then
			local systemd = require("schedules.systemd_service_source")
			add_source("system", systemd(tools, require("dbus.interactive_authorization")(bus("system").service("org.freedesktop.systemd1"), ASKS)))
			add_source("user", systemd(tools, bus("session").service("org.freedesktop.systemd1")))
		end
		local installed, commands_in = installed_programs, create_command_runner
		local sv = installed and require("commands.installed_programs").find_program_path(installed, "sv")
		if sv and commands_in then
			local commands = commands_in(nil)
			local program = commands.open(sv)
			local taken = {} --: is(taken, Set(String))
			local function add(scope, path)
				--: is(scope, String); is(path, String)
				--: returns(Boolean)
				if not program or taken[path] or file_system.find_file_type(path) ~= "dir" then return false end
				taken[path] = true
				add_source(scope, service_sources_of.of_services(runit_services({ event_loop = tools, program = program, service_folder_location = commands.create_path_capability(path, "write"), folder = get_folder(path) })))
				return true
			end
			for _, path in ipairs(RUNIT_FOLDERS) do if add("system", path) then break end end
			-- sv(8): SVDIR names the folder of the services that it means, which is how a person's own runsvdir is used.
			local own = get_environment_variable("SVDIR")
			if own and own:sub(1, 1) == "/" then add("user", (own:gsub("(.)/+$", "%1"))) end
		end
		return sources
	end
end
