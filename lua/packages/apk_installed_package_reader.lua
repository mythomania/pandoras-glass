-- Implements packages.installed_package_reader for apk (Alpine Linux), reading its database without running it.
--
-- Read: the installed database, paragraphs of lines "X:value" with an empty line between packages (Alpine wiki, "Apk spec", Installed Database V2): P the name, V the
-- version, T the description, U the project's address, I the installed size in bytes, t when it was built (not when it was installed, which apk doesn't keep), o the
-- package that it was built from, D what it needs and p what it provides, both separated by spaces, F a folder and R a file in the folder named last. A dependency can be
-- a package's name, "so:" and a library or "cmd:" and a command that some package provides, each with an optional version after "<", ">", "=" or "~"; one that begins
-- with "!" is a conflict. The world file has what a person asked for, one name per line with an optional version (apk-world(5)); everything else is there for those.
local installed_package_readers = require("packages.installed_package_reader")
local reader_support = require("packages.installed_package_reader_support")
local restricted_file_readers = require("files.restricted_file_reader")
local delay_timers = require("timers.delay_timer")

local M = {}

-- restricted_file_reader: has to read the two files.
-- system_root_path: "" or a path that stands before the paths in apk's records, as apk's --root. The two other paths include it.
-- apk_database_path: usually "/lib/apk/db/installed" or "/usr/lib/apk/db/installed". apk_world_path: usually "/etc/apk/world".
--: ApkInstalledPackageReaderDependencies = {
--:   restricted_file_reader = restricted_file_readers.RestrictedFileReader, delay_timer = delay_timers.DelayTimer, system_root_path = String,
--:   apk_database_path = String, apk_world_path = String,
--: }
--: extends(ApkInstalledPackageReaderDependencies, restricted_file_readers.RestrictedFileReaderDependency)
--: extends(ApkInstalledPackageReaderDependencies, delay_timers.DelayTimerDependency)
--: extends(ApkInstalledPackageReaderDependencies, reader_support.SystemRootPathDependency)

function M.create_apk_installed_package_reader(dependencies)
	--: is(dependencies, ApkInstalledPackageReaderDependencies)
	--: returns(installed_package_readers.InstalledPackageReader)
	local restricted_file_reader, database_path, world_path = dependencies.restricted_file_reader, dependencies.apk_database_path, dependencies.apk_world_path
	local system_root_path = dependencies.system_root_path
	local owner_ids = {} --: is(owner_ids, Map(String, String))
	local has_listed = false

	local function find_state_id()
		--: returns(String, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		return reader_support.describe_path_states(restricted_file_reader, { database_path, world_path })
	end

	local function list_installed_packages()
		--: returns(installed_package_readers.InstalledPackageList, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		local state_id, state_error = find_state_id()
		if not state_id then return nil, state_error end
		local text, read_error = restricted_file_reader.read_restricted_file_bytes(database_path)
		if not text then return nil, reader_support.convert_file_read_error(read_error, database_path) end
		local requested = nil --: is(requested, Optional(Set(String)))
		local world = restricted_file_reader.read_restricted_file_bytes(world_path)
		if world then
			local named = {} --: is(named, Set(String))
			for line in world:gmatch("[^\n]+") do
				local name = line:match("^%s*([^<>=~%s]+)")
				if name then named[name] = true end
			end
			requested = named
		end
		local all, needed, by_name = {}, {}, {} --: is(all, List(installed_package_readers.InstalledPackage)); is(needed, List(String)); is(by_name, Map(String, String))
		local now, directory = nil, "" --: is(now, Optional(installed_package_readers.InstalledPackage))
		owner_ids = {}
		for line in (text .. "\n"):gmatch("([^\n]*)\n") do
			local field, value = line:sub(1, 1), line:sub(3)
			if line == "" then now = nil
			elseif field == "P" then
				local reason = nil --: is(reason, Optional(installed_package_readers.PackageInstallationReason))
				if requested then reason = requested[value] and "requested" or "dependency" end
				local new = { installed_package_id = value, package_name = value, installed_package_version = nil, package_summary = nil, installed_package_size_bytes = nil, package_installed_at_unix_seconds = nil,
					package_installation_reason = reason, is_installation_reason_guessed = false, package_origin_name = nil, package_paths = {}, package_settings_directory_path = nil, required_package_ids = {},
					launched_program_path = nil, package_desktop_entry_path = nil } --: is(new, installed_package_readers.InstalledPackage)
				local place = #all + 1
				all[place], needed[place], by_name[value] = new, "", value
				now = all[place]
			elseif not now then continue
			elseif field == "V" then now.installed_package_version = value
			elseif field == "T" then now.package_summary = value
			elseif field == "U" then now.package_origin_name = value
			elseif field == "I" then now.installed_package_size_bytes = tonumber(value)
			elseif field == "D" then needed[#all] = value
			elseif field == "p" then
				for provided in value:gmatch("%S+") do
					local name = provided:match("^[^<>=~]+")
					if name then by_name[name] = by_name[name] or now.installed_package_id end
				end
			elseif field == "F" then directory = value
			elseif field == "R" then owner_ids["/" .. (directory ~= "" and directory .. "/" or "") .. value] = now.installed_package_id end
		end
		for i, package in ipairs(all) do
			local is_required = {} --: is(is_required, Set(String))
			for one in (needed[i] or ""):gmatch("%S+") do
				local required_id = one:sub(1, 1) ~= "!" and by_name[one:match("^[^<>=~]+") or ""] or nil
				if required_id and required_id ~= package.installed_package_id and not is_required[required_id] then package.required_package_ids[#package.required_package_ids + 1], is_required[required_id] = required_id, true end
			end
		end
		has_listed = true
		local list = { installed_packages = all, installed_packages_state_id = state_id, unreadable_package_losses = {} } --: is(list, installed_package_readers.InstalledPackageList)
		return list, nil
	end

	return {
		package_manager_name = "apk",
		list_installed_packages = list_installed_packages,
		find_package_ids_by_owned_path = function(owned_file_paths)
			--: is(owned_file_paths, List(String))
			if not has_listed then
				local list, list_error = list_installed_packages()
				if not list then return nil, list_error end
			end
			local found = {} --: is(found, Map(String, String))
			for _, owned_path in ipairs(owned_file_paths) do
				found[owned_path] = owner_ids[owned_path:sub(1, #system_root_path) == system_root_path and owned_path:sub(#system_root_path + 1) or owned_path]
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
