-- Implements packages.installed_package_reader for pacman (Arch Linux and what comes from it), reading its local database without running it.
--
-- Read: `local/NAME-VERSION/desc` and `local/NAME-VERSION/files` in the database folder. Both are texts of sections: a line "%NAME%", then its values, one per line, then an
-- empty line (libalpm's be_local.c writes and reads them; alpm-local-db(7) of newer pacman documents the layout). %SIZE% is in bytes, %INSTALLDATE% in seconds since 1970,
-- %REASON% is 1 for a package that was installed for another one and missing or 0 for one that was asked for (pacman(8), --asdeps and --asexplicit).
-- %DEPENDS% names a package or something that one provides, with an optional version after "<", ">" or "=". %FILES% in `files` has the paths without the first "/";
-- those of folders end with "/".
local results = require("results")
local installed_package_readers = require("packages.installed_package_reader")
local reader_support = require("packages.installed_package_reader_support")
local restricted_file_readers = require("files.restricted_file_reader")
local delay_timers = require("timers.delay_timer")

local M = {}

-- restricted_file_reader: has to read pacman_database_directory_path.
-- system_root_path: "" or a path that stands before the paths in pacman's records, as pacman's --root. pacman_database_directory_path includes it;
-- it is usually "/var/lib/pacman".
--: PacmanInstalledPackageReaderDependencies = {
--:   restricted_file_reader = restricted_file_readers.RestrictedFileReader, delay_timer = delay_timers.DelayTimer, system_root_path = String,
--:   pacman_database_directory_path = String,
--: }
--: extends(PacmanInstalledPackageReaderDependencies, restricted_file_readers.RestrictedFileReaderDependency)
--: extends(PacmanInstalledPackageReaderDependencies, delay_timers.DelayTimerDependency)
--: extends(PacmanInstalledPackageReaderDependencies, reader_support.SystemRootPathDependency)

-- The sections of a desc or files text, each as the list of its lines.
local function sections(text)
	--: is(text, String)
	--: returns(Map(String, List(String)))
	local all, now = {}, nil --: is(all, Map(String, List(String))); is(now, Optional(List(String)))
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local name = line:match("^%%(.+)%%$")
		if name then
			all[name] = {}
			now = all[name]
		elseif line == "" then now = nil
		elseif now then now[#now + 1] = line end
	end
	return all
end

local function find_first_line(all_sections, name)
	--: is(all_sections, Map(String, List(String))); is(name, String)
	--: returns(Optional(String))
	local lines = all_sections[name]
	return lines and lines[1] or nil
end

function M.create_pacman_installed_package_reader(dependencies)
	--: is(dependencies, PacmanInstalledPackageReaderDependencies)
	--: returns(installed_package_readers.InstalledPackageReader)
	local restricted_file_reader, database_directory_path = dependencies.restricted_file_reader, dependencies.pacman_database_directory_path
	local system_root_path, local_directory_path = dependencies.system_root_path, database_directory_path .. "/local"
	local owner_ids = nil --: is(owner_ids, Optional(Map(String, String)))
	local package_directory_paths = {} --: is(package_directory_paths, Map(String, String))
	local has_listed = false

	local function find_state_id()
		--: returns(String, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		-- The database's directory too: pacman makes and removes db.lck there for every change, also one that only rewrites a desc file (-D).
		return reader_support.describe_path_states(restricted_file_reader, { database_directory_path, local_directory_path })
	end

	local function list_installed_packages()
		--: returns(installed_package_readers.InstalledPackageList, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		local state_id, state_error = find_state_id()
		if not state_id then return nil, state_error end
		local names, list_error = restricted_file_reader.list_directory_entry_names(local_directory_path)
		if not names then return nil, reader_support.convert_file_read_error(list_error, local_directory_path) end
		local all, read_all, by_name, losses = {}, {}, {}, {}
		--: is(all, List(installed_package_readers.InstalledPackage)); is(read_all, List(Map(String, List(String)))); is(by_name, Map(String, String)); is(losses, List(results.DataLoss))
		package_directory_paths = {}
		table.sort(names)
		for _, directory_name in ipairs(names) do
			local directory_path = local_directory_path .. "/" .. directory_name
			local status = restricted_file_reader.find_restricted_file_status(directory_path)
			if not status or not status.is_restricted_path_directory then continue end
			local text = restricted_file_reader.read_restricted_file_bytes(directory_path .. "/desc")
			local one = text and sections(text)
			local name = one and find_first_line(one, "NAME")
			if not one or not name then
				losses[#losses + 1] = { lost_item_description = directory_name, identifying_content = nil, reason = "it has no readable desc file", changes_missing_since_unix_seconds = nil }
				continue
			end
			local reason = "requested" --: is(reason, installed_package_readers.PackageInstallationReason)
			if find_first_line(one, "REASON") == "1" then reason = "dependency" end
			package_directory_paths[name] = directory_path
			by_name[name] = name
			for _, provided in ipairs(one.PROVIDES or {}) do
				local virtual = provided:match("^[^<>=]+")
				if virtual then by_name[virtual] = by_name[virtual] or name end
			end
			all[#all + 1] = { installed_package_id = name, package_name = name, installed_package_version = find_first_line(one, "VERSION"), package_summary = find_first_line(one, "DESC"),
				installed_package_size_bytes = tonumber(find_first_line(one, "SIZE") or ""), package_installed_at_unix_seconds = tonumber(find_first_line(one, "INSTALLDATE") or ""),
				package_installation_reason = reason, is_installation_reason_guessed = false, package_origin_name = find_first_line(one, "PACKAGER"), package_paths = {}, package_settings_directory_path = nil,
				required_package_ids = {}, launched_program_path = nil, package_desktop_entry_path = nil }
			read_all[#all] = one
		end
		for i, package in ipairs(all) do
			local one, is_required = read_all[i], {} --: is(is_required, Set(String))
			for _, needed in ipairs(one and one.DEPENDS or {}) do
				local required_id = by_name[needed:match("^[^<>=]+") or ""]
				if required_id and required_id ~= package.installed_package_id and not is_required[required_id] then package.required_package_ids[#package.required_package_ids + 1], is_required[required_id] = required_id, true end
			end
		end
		owner_ids, has_listed = nil, true
		local list = { installed_packages = all, installed_packages_state_id = state_id, unreadable_package_losses = losses } --: is(list, installed_package_readers.InstalledPackageList)
		return list, nil
	end

	return {
		package_manager_name = "pacman",
		list_installed_packages = list_installed_packages,
		find_package_ids_by_owned_path = function(owned_file_paths)
			--: is(owned_file_paths, List(String))
			if not has_listed then
				local list, list_error = list_installed_packages()
				if not list then return nil, list_error end
			end
			local known = owner_ids
			if not known then
				local new = {} --: is(new, Map(String, String))
				for package_id, directory_path in pairs(package_directory_paths) do
					local files_text = restricted_file_reader.read_restricted_file_bytes(directory_path .. "/files")
					for _, line in ipairs(sections(files_text or "").FILES or {}) do
						-- A directory belongs to every package that puts something into it.
						if line:sub(-1) ~= "/" then new["/" .. line] = package_id end
					end
				end
				known, owner_ids = new, new
			end
			local found = {} --: is(found, Map(String, String))
			for _, owned_path in ipairs(owned_file_paths) do
				local inside = owned_path:sub(1, #system_root_path) == system_root_path and owned_path:sub(#system_root_path + 1) or owned_path
				found[owned_path] = known[inside]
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
