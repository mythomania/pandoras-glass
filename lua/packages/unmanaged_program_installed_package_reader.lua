-- Implements packages.installed_package_reader for programs that are only files: an AppImage, or a directory that somebody unpacked, with a .desktop file that a person
-- or the program itself put into the menu. No package manager knows of them, so the desktop entry is the only record that they are installed.
--
-- Every entry of type Application whose program exists is listed with launched_program_path and package_desktop_entry_path set. Whoever joins readers leaves out
-- those whose program belongs to a package of another reader, as they are that package's launcher (packages.installed_software_listing).
-- Read: the .desktop files (Desktop Entry Specification 1.5) and, of the program, its size, time and first bytes. An AppImage is an ELF file with "AI" and the type
-- (1 or 2) at byte 8 (AppImage specification, "Image format"); its version is the entry's X-AppImage-Version where that is there.
-- Guesses: the folder of an unpacked program is the one that its file is in, or the one above a folder "bin"; if that would be the home folder or a folder that
-- holds programs of several origins (".local/bin", "bin", "Applications", "Downloads", "Desktop"), the file alone is what is installed. Since when: the file's time.
local delay_timers = require("timers.delay_timer")
local entries = require("programs.desktop_entry")
local failures = require("failures")
local installed_package_readers = require("packages.installed_package_reader")
local reader_support = require("packages.installed_package_reader_support")
local restricted_file_readers = require("files.restricted_file_reader")

local M = {}

-- restricted_file_reader: has to read the desktop entries' directories and the directories where a person's own programs are. A program elsewhere isn't listed.
-- desktop_entry_directory_paths: where such .desktop files are, usually "$XDG_DATA_HOME/applications" alone. home_directory_path: of the person.
-- find_program_path(name) -> the path of a program that an Exec key names without a path, or nil.
--: UnmanagedProgramInstalledPackageReaderDependencies = {
--:   restricted_file_reader = restricted_file_readers.RestrictedFileReader, delay_timer = delay_timers.DelayTimer, desktop_entry_directory_paths = List(String), home_directory_path = String,
--:   find_program_path = Function({ String }, { Optional(String) }),
--: }
--: extends(UnmanagedProgramInstalledPackageReaderDependencies, restricted_file_readers.RestrictedFileReaderDependency)
--: extends(UnmanagedProgramInstalledPackageReaderDependencies, delay_timers.DelayTimerDependency)
--: extends(UnmanagedProgramInstalledPackageReaderDependencies, reader_support.DesktopEntryDirectoryPathsDependency)
--: extends(UnmanagedProgramInstalledPackageReaderDependencies, reader_support.HomeDirectoryPathDependency)
--: is_data_type(UnmanagedProgramInstalledPackageReaderDependencies)

local SHARED = { bin = true, Applications = true, AppImages = true, Downloads = true, Desktop = true, apps = true, Apps = true, opt = true } --: is(SHARED, Set(String))

function M.create_unmanaged_program_installed_package_reader(dependencies)
	--: is(dependencies, UnmanagedProgramInstalledPackageReaderDependencies)
	--: returns(installed_package_readers.InstalledPackageReader)
	local restricted_file_reader = dependencies.restricted_file_reader
	-- By directory or file: the ID of what it is.
	local owner_ids = {} --: is(owner_ids, Map(String, String))
	local program_paths = {} --: is(program_paths, List(String))
	local has_listed = false

	local function list_entry_file_names(directory_path)
		--: is(directory_path, String)
		--: returns(List(String))
		local names = {} --: is(names, List(String))
		for _, name in ipairs(restricted_file_reader.list_directory_entry_names(directory_path) or {}) do
			if name:sub(-8) == ".desktop" then names[#names + 1] = name end
		end
		table.sort(names)
		return names
	end

	local function package_of(file_name, path)
		--: is(file_name, String); is(path, String)
		--: returns(Optional(installed_package_readers.InstalledPackage))
		local own = entries.read(restricted_file_reader.read_restricted_file_bytes(path) or "")
		if own.Type ~= "Application" or own.Hidden == "true" then return nil end
		local words = entries.parse_exec_without_field_codes(own.Exec or "")
		local first = words and words[1]
		if not first then return nil end
		local found = first:sub(1, 1) == "/" and first or dependencies.find_program_path(first)
		if not found then return nil end
		local program = restricted_file_reader.resolve_path_links(found)
		if not program then return nil end
		local status = restricted_file_reader.find_restricted_file_status(program)
		if not status or status.is_restricted_path_directory then return nil end
		local begins = restricted_file_reader.read_first_file_bytes(program, 16)
		local is_image = begins ~= nil and begins:sub(1, 4) == "\127ELF" and begins:sub(9, 10) == "AI"
		local place = program
		if not is_image then
			local folder = program:match("^(.*)/[^/]+$") or ""
			if folder:match("[^/]+$") == "bin" then folder = folder:match("^(.*)/[^/]+$") or "" end
			local last = folder:match("[^/]+$")
			local home = dependencies.home_directory_path
			if folder ~= "" and folder ~= home and last and not SHARED[last] and folder ~= home .. "/.local" then place = folder end
		end
		local origin = restricted_file_reader.find_download_origin_url(program)
		local package = { installed_package_id = file_name, package_name = own.Name or file_name, installed_package_version = own["X-AppImage-Version"], package_summary = own.Comment or own.GenericName,
			installed_package_size_bytes = place == program and status.file_size_bytes or nil, package_installed_at_unix_seconds = math.floor(status.file_modified_at_unix_seconds),
			package_installation_reason = "requested", is_installation_reason_guessed = false, package_origin_name = origin ~= "" and origin or nil, package_paths = { place }, package_settings_directory_path = nil,
			required_package_ids = {}, launched_program_path = program, package_desktop_entry_path = path }
		--: is(package, installed_package_readers.InstalledPackage)
		return package
	end

	local function find_state_id()
		--: returns(String, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		local watched = {} --: is(watched, List(String))
		for _, directory_path in ipairs(dependencies.desktop_entry_directory_paths) do
			watched[#watched + 1] = directory_path
			for _, name in ipairs(list_entry_file_names(directory_path)) do watched[#watched + 1] = directory_path .. "/" .. name end
		end
		for _, program_path in ipairs(program_paths) do watched[#watched + 1] = program_path end
		local path_states, state_error = reader_support.describe_path_states(restricted_file_reader, watched)
		if not path_states then return nil, state_error end
		return table.concat(watched, "\n") .. "\n" .. path_states, nil
	end

	local function list_installed_packages()
		--: returns(installed_package_readers.InstalledPackageList, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		local all, has = {}, {} --: is(all, List(installed_package_readers.InstalledPackage)); is(has, Set(String))
		local programs = {} --: is(programs, List(String))
		owner_ids = {}
		for _, directory_path in ipairs(dependencies.desktop_entry_directory_paths) do
			local status, status_error = restricted_file_reader.find_restricted_file_status(directory_path)
			if not status and status_error and status_error.discriminator == "access revoked" then return nil, failures.access_revoked end
			for _, file_name in ipairs(list_entry_file_names(directory_path)) do
				if has[file_name] then continue end
				has[file_name] = true
				local package = package_of(file_name, directory_path .. "/" .. file_name)
				local place = package and package.package_paths[1]
				if package and place then
					all[#all + 1], owner_ids[place] = package, package.installed_package_id
					programs[#programs + 1] = package.launched_program_path
				end
			end
		end
		-- The state names the programs that were found, so it is taken after reading, unlike that of the other readers.
		program_paths, has_listed = programs, true
		local state_id, state_error = find_state_id()
		if not state_id then return nil, state_error end
		local list = { installed_packages = all, installed_packages_state_id = state_id, unreadable_package_losses = {} } --: is(list, installed_package_readers.InstalledPackageList)
		return list, nil
	end

	return {
		package_manager_name = "Files",
		list_installed_packages = list_installed_packages,
		find_package_ids_by_owned_path = function(owned_file_paths)
			--: is(owned_file_paths, List(String))
			if not has_listed then
				local list, list_error = list_installed_packages()
				if not list then return nil, list_error end
			end
			local found = {} --: is(found, Map(String, String))
			for _, owned_path in ipairs(owned_file_paths) do
				local at = owned_path --: is(at, Optional(String))
				while at and at ~= "" do
					local package_id = owner_ids[at]
					if package_id then
						found[owned_path] = package_id
						break
					end
					at = at:match("^(.*)/[^/]+$")
				end
			end
			return found, nil
		end,
		await_installed_packages_change = function(known_state_id)
			--: is(known_state_id, String)
			return reader_support.await_state_id_change(dependencies.delay_timer, find_state_id, known_state_id)
		end,
	}
end

return M
