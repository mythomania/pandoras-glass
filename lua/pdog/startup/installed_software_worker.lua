-- The process that reads the installed packages of this computer (docs/software.md) and keeps their joined list, so that reading doesn't block the app. It is
-- started by pdog.startup.installed_software as start=pdog.startup.installed_software_worker PARENT HOME [NAME=VALUE]..., the latter being variables of the app's
-- environment, and this is the place that knows which package managers
-- there are and where each keeps its records. Nothing here changes anything, and no program of a package manager is run.
-- PDOG_SYSTEM_ROOT: a path that stands before the system's own directories (/run/current-system, /nix, /var/lib, /lib, /etc), as --root of dpkg, pacman and apk:
-- the software of a system that is mounted there is listed instead of this one's. A person's own directories stay those of the environment.
local apk_readers = require("packages.apk_installed_package_reader")
local condition_variables = require("coroutine_condition_variable")
local databases = require("linux.databases")
local delay_timers = require("timers.event_loop_delay_timer")
local dpkg_readers = require("packages.dpkg_installed_package_reader")
local failures = require("failures")
local flatpak_readers = require("packages.flatpak_installed_package_reader")
local icon_files = require("applications.icon_files")
local installed_package_readers = require("packages.installed_package_reader")
local listing_servers = require("packages.installed_software_listing_server")
local listings = require("packages.installed_software_listing")
local nix_readers = require("packages.nix_installed_package_reader")
local nixos_configuration = require("packages.nixos_configuration_package_names")
local pacman_readers = require("packages.pacman_installed_package_reader")
local process_names = require("pdog.startup.process_names")
--: local single_instance = require("pdog.startup.single_instance")
local restricted_file_reader_implementations = require("files.file_system_restricted_file_reader")
local results = require("results")
local revocable_access = require("revocable_access")
local rows = require("packages.installed_software_rows")
--: local libraries = require("library_process.libraries")
--: local sqlite = require("tables.sqlite")
local unmanaged_readers = require("packages.unmanaged_program_installed_package_reader")
local worker_processes = require("worker_process")

-- proc_pid_stat(5): starttime, the 22nd field, after the name, which can have anything in it. With the number, it is the key of the list of running programs
-- (processes.process_rows).
local STAT = "^.*%) %a %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ %d+ %d+ %d+ %d+ %d+ %d+ %d+ %d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ (%d+)"

return function(outside)
	--: is(outside, single_instance.Outside)
	--: returns(Boolean)
	local parent, home = outside.arguments[1], outside.arguments[2]
	local open_worker_context = outside.open_worker_context
	if not parent or not home or not open_worker_context then return false end
	local context = open_worker_context(parent, process_names.name("pdog/startup/installed_software_worker"), databases.create_database_opener)
	if not context then return false end
	local files = context.files
	local environment = {} --: is(environment, Map(String, String))
	for i = 3, #outside.arguments do
		local variable_name, variable_value = (outside.arguments[i] or ""):match("^([%w_]+)=(.*)$")
		if variable_name and variable_value then environment[variable_name] = variable_value end
	end
	local function getenv(variable_name)
		--: is(variable_name, String)
		--: returns(Optional(String))
		return environment[variable_name]
	end
	local root = (getenv("PDOG_SYSTEM_ROOT") or ""):gsub("/+$", "")
	local event_loop = { now_ms = context.now_ms, schedule = context.schedule } --: is(event_loop, results.EventLoop)

	local function find_directory_variable(name, otherwise)
		--: is(name, String); is(otherwise, String)
		--: returns(String)
		local named = getenv(name)
		return named and named ~= "" and named or home .. otherwise
	end
	local data_home, config_home = find_directory_variable("XDG_DATA_HOME", "/.local/share"), find_directory_variable("XDG_CONFIG_HOME", "/.config")
	local data_directories = { data_home } --: is(data_directories, List(String))
	for one in (getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"):gmatch("[^:]+") do if one:sub(1, 1) == "/" then data_directories[#data_directories + 1] = (one:gsub("(.)/+$", "%1")) end end
	-- Where Flatpak puts what its apps show the desktop, also where the environment doesn't name it.
	data_directories[#data_directories + 1], data_directories[#data_directories + 2] = data_home .. "/flatpak/exports/share", root .. "/var/lib/flatpak/exports/share"

	local function find_program_path(name)
		--: is(name, String)
		--: returns(Optional(String))
		if name:find("/", 1, true) then return nil end
		for directory in (getenv("PATH") or ""):gmatch("[^:]+") do if files.find_file_type(directory .. "/" .. name) == "file" then return directory .. "/" .. name end end
		return nil
	end

	local listed_package_readers = {} --: is(listed_package_readers, List(listings.ListedPackageReader))
	local function create_restricted_file_reader(access, readable_directory_paths)
		--: is(access, revocable_access.RevocableAccess); is(readable_directory_paths, List(String))
		return revocable_access.wrap_constructor_with_revocable_proxy(access, restricted_file_reader_implementations.create_file_system_restricted_file_reader)({ readable_file_system = files, readable_directory_paths = readable_directory_paths })
	end
	local function create_delay_timer(access)
		--: is(access, revocable_access.RevocableAccess)
		return revocable_access.wrap_constructor_with_revocable_proxy(access, delay_timers.create_event_loop_delay_timer)({ program_event_loop = event_loop })
	end
	-- create(access): the reader, with everything that it uses under this access.
	local function add_reader(package_reader_key, software_change_requirements, create)
		--: is(package_reader_key, String); is(software_change_requirements, rows.SoftwareChangeRequirements)
		--: is(create, Function({ revocable_access.RevocableAccess }, { installed_package_readers.InstalledPackageReader }))
		--: returns()
		local access = revocable_access.create_revocable_access(failures.access_revoked)
		listed_package_readers[#listed_package_readers + 1] = { package_reader_key = package_reader_key, installed_package_reader = create(access), package_manager_change_requirements = software_change_requirements }
	end
	local function same_for_all_changes(requirement)
		--: is(requirement, rows.ChangeRequirement)
		--: returns(rows.SoftwareChangeRequirements)
		return { installation_requirement = requirement, removal_requirement = requirement, update_requirement = requirement }
	end

	local database_path, open_database = root .. "/nix/var/nix/db/db.sqlite", context.open_worker_database
	if open_database and files.find_file_type(database_path) then
		local database_client = open_database(database_path)
		local nix_paths = { root .. "/nix/store", root .. "/nix/var/nix", root .. "/run/current-system", root .. "/etc/profiles", root .. "/etc/static", root .. "/etc/nixos", home .. "/.nix-profile", home .. "/.local/state/nix" }
		-- docs/software.md: what is installed on NixOS follows from the configuration, which is edited and built as root.
		local declared = same_for_all_changes({ needs_administrator_rights = true, edited_declaration_name = "the NixOS configuration", needed_restart = nil })
		local user = getenv("USER")
		local configuration_access = revocable_access.create_revocable_access(failures.access_revoked)
		local configuration_file_reader = create_restricted_file_reader(configuration_access, nix_paths)
		-- What the configuration names, read when the system's packages are listed, which come first.
		local configuration = nil --: is(configuration, Optional(nixos_configuration.Names))
		local function find_system_package_names(built_unix_seconds)
			--: is(built_unix_seconds, Optional(Number))
			--: returns(Optional(Set(String)))
			configuration = nixos_configuration.read_nixos_configuration_package_names({ restricted_file_reader = configuration_file_reader, system_root_path = root, built_unix_seconds = built_unix_seconds })
			local names = configuration
			return names and names.system or nil
		end
		local function find_user_package_names()
			--: returns(Optional(Set(String)))
			local names = configuration
			return names and user and names.package_names_by_user[user] or nil
		end
		local function add_nix_reader(package_reader_key, requirements, package_manager_name, installed_top_path, environment_path, find_names, package_origin_name)
			--: is(package_reader_key, String); is(requirements, rows.SoftwareChangeRequirements); is(package_manager_name, String); is(installed_top_path, String)
			--: is(environment_path, Optional(String)); is(find_names, Optional(Function({ Optional(Number) }, { Optional(Set(String)) }))); is(package_origin_name, String)
			--: returns()
			add_reader(package_reader_key, requirements, function(access)
				return revocable_access.wrap_constructor_with_revocable_proxy(access, nix_readers.create_nix_installed_package_reader)({
					restricted_file_reader = create_restricted_file_reader(access, nix_paths), delay_timer = create_delay_timer(access), nix_database_client = database_client, reader_package_manager_name = package_manager_name,
					system_root_path = root, nix_store_path = "/nix/store", installed_top_path = installed_top_path, environment_path = environment_path, find_configured_package_names = find_names,
					default_package_origin_name = package_origin_name,
				})
			end)
		end
		if files.find_file_type(root .. "/run/current-system/sw") then
			add_nix_reader("nix-system", declared, "NixOS", root .. "/run/current-system", root .. "/run/current-system/sw", find_system_package_names, "NixOS configuration")
		end
		local user_environment_path = user and root .. "/etc/profiles/per-user/" .. user
		if user_environment_path and files.find_file_type(user_environment_path) then
			add_nix_reader("nix-user", declared, "NixOS-user", user_environment_path, user_environment_path, find_user_package_names, "NixOS configuration")
		end
		-- A person's profile is in their home directory, whatever the root is; what it links to is in the store.
		if files.realpath(home .. "/.nix-profile") then
			add_nix_reader("nix-profile", same_for_all_changes({ needs_administrator_rights = false, edited_declaration_name = nil, needed_restart = nil }), "Nix-profile", home .. "/.nix-profile", nil, nil, "Nix profile")
		end
	end
	local function add_flatpak_reader(package_reader_key, package_manager_name, installation_path, is_system)
		--: is(package_reader_key, String); is(package_manager_name, String); is(installation_path, String); is(is_system, Boolean)
		--: returns()
		local resolved_path = files.realpath(installation_path)
		if not resolved_path or files.find_file_type(resolved_path) ~= "dir" then return end
		-- The system's installation is changed through flatpak's helper, which asks polkit. A running app keeps its version until it's started again.
		add_reader(package_reader_key, same_for_all_changes({ needs_administrator_rights = is_system, edited_declaration_name = nil, needed_restart = "program" }), function(access)
			return revocable_access.wrap_constructor_with_revocable_proxy(access, flatpak_readers.create_flatpak_installed_package_reader)({
				restricted_file_reader = create_restricted_file_reader(access, { resolved_path, home .. "/.var/app" }), delay_timer = create_delay_timer(access), reader_package_manager_name = package_manager_name,
				flatpak_installation_path = resolved_path, home_directory_path = home,
			})
		end)
	end
	add_flatpak_reader("flatpak-system", "Flatpak-system", root .. "/var/lib/flatpak", true)
	add_flatpak_reader("flatpak-user", "Flatpak-user", data_home .. "/flatpak", false)
	-- apt(8), dpkg(1), pacman(8), apk(8): changes are made as root.
	local as_root = same_for_all_changes({ needs_administrator_rights = true, edited_declaration_name = nil, needed_restart = nil })
	if files.find_file_type(root .. "/var/lib/dpkg/status") then
		add_reader("dpkg", as_root, function(access)
			return revocable_access.wrap_constructor_with_revocable_proxy(access, dpkg_readers.create_dpkg_installed_package_reader)({
				restricted_file_reader = create_restricted_file_reader(access, { root .. "/var/lib/dpkg", root .. "/var/lib/apt" }), delay_timer = create_delay_timer(access), system_root_path = root,
				dpkg_admin_directory_path = root .. "/var/lib/dpkg", apt_extended_states_path = root .. "/var/lib/apt/extended_states",
			})
		end)
	end
	if files.find_file_type(root .. "/var/lib/pacman/local") == "dir" then
		add_reader("pacman", as_root, function(access)
			return revocable_access.wrap_constructor_with_revocable_proxy(access, pacman_readers.create_pacman_installed_package_reader)({
				restricted_file_reader = create_restricted_file_reader(access, { root .. "/var/lib/pacman" }), delay_timer = create_delay_timer(access), system_root_path = root,
				pacman_database_directory_path = root .. "/var/lib/pacman",
			})
		end)
	end
	-- apk-tools 3 moved the database below /usr; older ones have it in /lib.
	for _, apk_database_path in ipairs({ "/usr/lib/apk/db/installed", "/lib/apk/db/installed" }) do
		if files.find_file_type(root .. apk_database_path) then
			add_reader("apk", as_root, function(access)
				return revocable_access.wrap_constructor_with_revocable_proxy(access, apk_readers.create_apk_installed_package_reader)({
					restricted_file_reader = create_restricted_file_reader(access, { root .. "/usr/lib/apk", root .. "/lib/apk", root .. "/etc/apk" }), delay_timer = create_delay_timer(access), system_root_path = root,
					apk_database_path = root .. apk_database_path, apk_world_path = root .. "/etc/apk/world",
				})
			end)
			break
		end
	end
	-- Nothing installs these but copying a file, and nothing knows of newer versions. They are where a person puts programs of their own, and not where a package
	-- manager puts its packages.
	add_reader("files", { installation_requirement = nil, removal_requirement = { needs_administrator_rights = false, edited_declaration_name = nil, needed_restart = nil }, update_requirement = nil }, function(access)
		return revocable_access.wrap_constructor_with_revocable_proxy(access, unmanaged_readers.create_unmanaged_program_installed_package_reader)({
			restricted_file_reader = create_restricted_file_reader(access, { data_home .. "/applications", home, "/opt", "/usr/local", "/srv", "/mnt", "/media", "/run/media" }), delay_timer = create_delay_timer(access),
			desktop_entry_directory_paths = { data_home .. "/applications" }, home_directory_path = home, find_program_path = find_program_path,
		})
	end)

	-- For the menu's entries, their icons and the settings directories: what the entries link to, wherever packages and a person's programs are.
	local menu_paths = { home, data_home, config_home, root .. "/nix/store", root .. "/run/current-system", root .. "/etc", root .. "/usr", root .. "/var/lib/flatpak", "/opt", "/usr/share" } --: is(menu_paths, List(String))
	for _, directory in ipairs(data_directories) do menu_paths[#menu_paths + 1] = directory end
	local menu_access = revocable_access.create_revocable_access(failures.access_revoked)
	local menu_file_reader = create_restricted_file_reader(menu_access, menu_paths)

	local desktop_entry_directory_paths, is_listed_directory = {}, {} --: is(desktop_entry_directory_paths, List(String)); is(is_listed_directory, Set(String))
	for _, directory in ipairs(data_directories) do
		local path = directory .. "/applications"
		if not is_listed_directory[path] and files.find_file_type(path) == "dir" then desktop_entry_directory_paths[#desktop_entry_directory_paths + 1], is_listed_directory[path] = path, true end
	end

	local icons = icon_files.new({ data_folders = data_directories, list = function(path)
		--: is(path, String)
		return (menu_file_reader.list_directory_entry_names(path))
	end, read_file = function(path)
		--: is(path, String)
		return (menu_file_reader.read_restricted_file_bytes(path))
	end, find_file_type = function(path)
		--: is(path, String)
		local status = menu_file_reader.find_restricted_file_status(path)
		if not status then return nil end
		return status.is_restricted_path_directory and "dir" or "file"
	end })

	local function list_running_processes()
		--: returns(List(listings.RunningSoftwareProcess))
		local all = {} --: is(all, List(listings.RunningSoftwareProcess))
		for _, one in ipairs(files.list_directory("/proc") or {}) do
			local number = one.name:match("^%d+$")
			-- Only of this person's own processes can the program file be asked for.
			local program = number and files.realpath("/proc/" .. number .. "/exe")
			local began = number and program and (files.read_file("/proc/" .. number .. "/stat") or ""):match(STAT)
			if number and program and began then all[#all + 1] = { process_row_key = number .. "-" .. began, running_process_name = program:match("[^/]+$") or program, program_file_path = program } end
		end
		return all
	end

	local installed_software_listing = listings.create_installed_software_listing({
		listing_event_loop = event_loop, create_condition_variable = condition_variables.create_condition_variable, listed_package_readers = listed_package_readers, restricted_file_reader = menu_file_reader,
		desktop_entry_directory_paths = desktop_entry_directory_paths, find_icon_file_path = function(icon_name)
			--: is(icon_name, String)
			return icons.find_icon_path({ icon = icon_name, ids = {} })
		end, list_running_processes = list_running_processes, settings_parent_directory_paths = { config_home },
	})
	local is_client_gone = false --: is(is_client_gone, Boolean)
	listing_servers.start_installed_software_listing_server({ installed_software_listing = installed_software_listing, client_stream = context.parent_stream, on_client_gone = function() is_client_gone = true end })
	while not is_client_gone do context.wait(-1) end
	return true
end
