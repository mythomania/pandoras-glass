-- The sources of installed software that this computer has (docs/software.md), and their joined list. This is the place that knows which sources there are and where
-- each keeps its records; nothing here changes anything.
--
--   software({ sys, home }) -> { listed() } or nil where the system has no way to read them. listed(): software.installed_software's result, made when it's first asked for
--
-- What each source is handed: a way to read files and folders (software.software_source's Disk, over the files of this computer), and for Nix the store's database, opened
-- for reading in a process of its own (linux.databases). No program of a package manager is run.
-- PDOG_SYSTEM_ROOT: a path that stands before the system's own folders (/run/current-system, /nix, /var/lib, /lib, /etc), as --root of dpkg, pacman and apk:
-- the software of a system that is mounted there is listed instead of this one's. A person's own folders stay those of the environment.
local abilities = require("computer.platform_interface")
local icon_files = require("applications.icon_files")
local listed = require("software.installed_software")
local nixos_configuration = require("software.nixos_configuration")
local results = require("results")
local software = require("software.software_source")

local RUNNING_AT = "programs"
-- proc_pid_stat(5): starttime, the 22nd field, after the name, which can have anything in it. With the number, it is the key of the list of running programs
-- (processes.process_rows).
local STAT = "^.*%) %a %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ %d+ %d+ %d+ %d+ %d+ %d+ %d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ %-?%d+ (%d+)"

--: Software = { running_at = String, listed = Function({}, { listed.InstalledSoftwareList }) }
--: Options = { sys = abilities.Computer, home = String }

return function(o)
	--: is(o, Options)
	local sys, getenv = o.sys, o.sys.getenv
	local files = sys.files
	local open_database = sys.open_database
	if not open_database then return nil end
	local root = (getenv("PDOG_SYSTEM_ROOT") or ""):gsub("/+$", "")
	local home = o.home
	local tools = { now_ms = sys.now_ms, schedule = sys.schedule } --: is(tools, results.EventLoop)
	local disk = { read_file = function(path) return (files.read_file(path)) end, read_beginning = function(path, count)
		local file = files.open_file_for_reading(path)
		if not file then return nil end
		local bytes = file:read(count)
		file:close()
		return bytes
	end, list = function(path)
		local all = files.list_directory(path)
		if not all then return nil end
		local names = {}
		for i, one in ipairs(all) do names[i] = one.name end
		return names
	end, find_file_type = function(path) return files.find_file_type(path) end, size = function(path)
		local stat = files.stat(path)
		return stat and stat.size
	end, read_modified_unix_seconds = function(path)
		local stat = files.stat(path)
		return stat and stat.mtime
	end, real = function(path) return (files.realpath(path)) end, origin = function(path)
		for _, one in ipairs(files.list_extended_attributes(path) or {}) do if one.name == "xdg.origin.url" or one.name == "user.xdg.origin.url" then return one.text end end
		return nil
	end } --: is(disk, software.Disk)

	local function folder(name, otherwise)
		--: is(name, String); is(otherwise, String)
		--: returns(String)
		local named = getenv(name)
		return named and named ~= "" and named or home .. otherwise
	end
	local data_home, config_home = folder("XDG_DATA_HOME", "/.local/share"), folder("XDG_CONFIG_HOME", "/.config")
	local data_folders = { data_home }
	for one in (getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"):gmatch("[^:]+") do if one:sub(1, 1) == "/" then data_folders[#data_folders + 1] = (one:gsub("(.)/+$", "%1")) end end

	local function find_program(name)
		--: is(name, String)
		--: returns(Optional(String))
		if name:find("/", 1, true) then return nil end
		for place in (getenv("PATH") or ""):gmatch("[^:]+") do if files.find_file_type(place .. "/" .. name) == "file" then return place .. "/" .. name end end
		return nil
	end

	local function sources()
		local all = {} --: is(all, List(software.Source))
		local database = root .. "/nix/var/nix/db/db.sqlite"
		if files.find_file_type(database) then
			local ask = open_database(database)
			local nix = require("software.nix")
			-- docs/software.md: what is installed on NixOS follows from the configuration, which is edited and built as root.
			local declared = { privileges = true, declaration = "the NixOS configuration", restart = nil } --: is(declared, software.ChangeRequirements)
			local user = getenv("USER")
			-- What the configuration names, read once for each time the sources are listed: the system's source asks first.
			local configuration = nil --: is(configuration, Optional(nixos_configuration.Names))
			local function named_by(of_user)
				--: is(of_user, Optional(String))
				return function(built_unix_seconds)
					if not of_user then configuration = nixos_configuration.read({ disk = disk, root = root, built_unix_seconds = built_unix_seconds }) end
					local names = configuration
					if not names then return nil end
					if not of_user then return names.system end
					return names.package_names_by_user[of_user]
				end
			end
			local free = { privileges = false, declaration = nil, restart = nil } --: is(free, software.ChangeRequirements)
			if files.find_file_type(root .. "/run/current-system/sw") then
				all[#all + 1] = nix({ event_loop = tools, disk = disk, ask = ask, id = "nix-system", name = "NixOS", root = root, store = "/nix/store", top = root .. "/run/current-system", environment = root .. "/run/current-system/sw", named = named_by(nil),
					origin = "NixOS configuration", install = declared, remove = declared, update = declared })
			end
			local per_user = user and "/etc/profiles/per-user/" .. user
			if per_user and files.find_file_type(root .. per_user) then
				all[#all + 1] = nix({ event_loop = tools, disk = disk, ask = ask, id = "nix-user", name = "NixOS-user", root = root, store = "/nix/store", top = root .. per_user, environment = root .. per_user, named = user and named_by(user) or nil,
					origin = "NixOS configuration", install = declared, remove = declared, update = declared })
			end
			-- A person's profile is in their home folder, whatever the root is; what it links to is in the store.
			local profile = files.realpath(home .. "/.nix-profile")
			if profile then
				all[#all + 1] = nix({ event_loop = tools, disk = disk, ask = ask, id = "nix-profile", name = "Nix-profile", root = root, store = "/nix/store", top = profile, environment = nil,
					origin = "Nix profile", install = free, remove = free, update = free })
			end
		end
		local flatpak = require("software.flatpak")
		if files.find_file_type(root .. "/var/lib/flatpak") == "dir" then
			all[#all + 1] = flatpak({ event_loop = tools, disk = disk, id = "flatpak-system", name = "Flatpak-system", installation_folder_path = files.realpath(root .. "/var/lib/flatpak") or root .. "/var/lib/flatpak", home_folder_path = home, is_system = true })
		end
		if files.find_file_type(data_home .. "/flatpak") == "dir" then
			all[#all + 1] = flatpak({ event_loop = tools, disk = disk, id = "flatpak-user", name = "Flatpak-user", installation_folder_path = files.realpath(data_home .. "/flatpak") or data_home .. "/flatpak", home_folder_path = home, is_system = false })
		end
		if files.find_file_type(root .. "/var/lib/dpkg/status") then
			all[#all + 1] = require("software.dpkg")({ event_loop = tools, disk = disk, root = root, admin = "/var/lib/dpkg", states = "/var/lib/apt/extended_states" })
		end
		if files.find_file_type(root .. "/var/lib/pacman/local") == "dir" then
			all[#all + 1] = require("software.pacman")({ event_loop = tools, disk = disk, root = root, database = "/var/lib/pacman" })
		end
		-- apk-tools 3 moved the database below /usr; older ones have it in /lib.
		for _, database in ipairs({ "/usr/lib/apk/db/installed", "/lib/apk/db/installed" }) do
			if files.find_file_type(root .. database) then
				all[#all + 1] = require("software.apk")({ event_loop = tools, disk = disk, root = root, database = database, world = "/etc/apk/world" })
				break
			end
		end
		all[#all + 1] = require("software.unmanaged_apps")({ event_loop = tools, disk = disk, folders = { data_home .. "/applications" }, home_folder_path = home, find_program = find_program })
		return all
	end

	local function running()
		local all = {} --: is(all, List(listed.Process))
		for _, one in ipairs(files.list_directory("/proc") or {}) do
			local pid = one.name:match("^%d+$")
			-- Only of this person's own processes can the program file be asked for.
			local program = pid and files.realpath("/proc/" .. pid .. "/exe")
			local began = pid and program and (files.read_file("/proc/" .. pid .. "/stat") or ""):match(STAT)
			if pid and program and began then all[#all + 1] = { key = pid .. "-" .. began, name = program:match("[^/]+$") or program, program = program } end
		end
		return all
	end

	local icons = nil --: is(icons, Optional(icon_files.Icons))
	local function icon(name)
		--: is(name, String)
		local found = icons
		if not found then
			local folders = { unpack(data_folders) }
			-- Where Flatpak puts what its apps show the desktop, also where the environment doesn't name it.
			folders[#folders + 1], folders[#folders + 2] = data_home .. "/flatpak/exports/share", root .. "/var/lib/flatpak/exports/share"
			found = icon_files.new({ data_folders = folders, list = disk.list, read_file = disk.read_file, find_file_type = disk.find_file_type })
			icons = found
		end
		return found.find_icon_path({ icon = name, ids = {} })
	end

	local made = nil --: is(made, Optional(listed.InstalledSoftwareList))
	local made = { running_at = RUNNING_AT, listed = function()
		if made then return made end
		local entry_folders, has = {}, {} --: is(entry_folders, List(String)); is(has, Set(String))
		local folders = { unpack(data_folders) }
		folders[#folders + 1], folders[#folders + 2] = data_home .. "/flatpak/exports/share", root .. "/var/lib/flatpak/exports/share"
		for _, folder in ipairs(folders) do
			local path = folder .. "/applications"
			if not has[path] and files.find_file_type(path) == "dir" then entry_folders[#entry_folders + 1], has[path] = path, true end
		end
		local all = listed.listing({ event_loop = tools, sources = sources(), disk = disk, entry_folders = entry_folders, icon = icon, list_running_processes = running, settings_folders = { config_home } })
		made = all
		return all
	end } --: is(made, Software)
	return made
end
