-- Implements packages.installed_package_reader for one Flatpak installation, reading its directory without running flatpak.
--
-- Read, for each `app/ID/ARCH/BRANCH/active` and `runtime/ID/ARCH/BRANCH/active`, which is a link to the folder of the commit that is in use (flatpak's
-- common/flatpak-dir.c):
--   `metadata`: a key file (flatpak-metadata(5)). [Application] or [Runtime] `runtime` is the runtime that it needs, as ID/ARCH/BRANCH. [ExtensionOf] `ref` is what an
--     extension belongs to
--   `deploy`: a serialized GVariant of type (ssasta{sv}): the remote that it came from, the commit, the subpaths, the installed size in bytes as a big-endian number,
--     and more by name, of which `appdata-name`, `appdata-summary` and `appdata-version` are what its AppStream data says of it (flatpak-dir.c, flatpak_deploy_data_*)
--   `repo/config` of the installation: [remote "NAME"] `url`
-- An app keeps its data and settings in `~/.var/app/ID` (flatpak(1)). Flatpak has no record of what a person asked for: apps count as asked for, and a runtime or
-- extension as pulled in if something installed here needs it; of the others nobody says. Since when: the time of the commit's folder.
-- An app here can use a runtime of another installation, which this doesn't see.
local installed_package_readers = require("packages.installed_package_reader")
local reader_support = require("packages.installed_package_reader_support")
local restricted_file_readers = require("files.restricted_file_reader")
local delay_timers = require("timers.delay_timer")

local M = {}

-- restricted_file_reader: has to read the installation's directory and the apps' directories in ".var/app" of the home directory.
-- package_manager_name: tells the system's installation from a person's own.
-- flatpak_installation_path: "/var/lib/flatpak" for the system's, "$XDG_DATA_HOME/flatpak" for a person's own (flatpak(1)), without links.
-- home_directory_path: of the person whose app settings are shown.
--: FlatpakInstalledPackageReaderDependencies = {
--:   restricted_file_reader = restricted_file_readers.RestrictedFileReader, delay_timer = delay_timers.DelayTimer, reader_package_manager_name = String, home_directory_path = String,
--:   flatpak_installation_path = String,
--: }
--: extends(FlatpakInstalledPackageReaderDependencies, restricted_file_readers.RestrictedFileReaderDependency)
--: extends(FlatpakInstalledPackageReaderDependencies, delay_timers.DelayTimerDependency)
--: extends(FlatpakInstalledPackageReaderDependencies, reader_support.PackageManagerNameDependency)
--: extends(FlatpakInstalledPackageReaderDependencies, reader_support.HomeDirectoryPathDependency)
--: Deployed = {
--:   flatpak_remote_name = Optional(String),
--:   deployed_size_bytes = Optional(Number),
--:   deployed_display_texts = Map(String, String),
--: }

-- GVariant, as the specification "GVariant Serialisation" has it, for the one type of `deploy`. Numbers of the format are little-endian here, as on the computers that
-- flatpak writes this file on; where a container's members end is written at its end, in numbers as wide as its size needs.
local function number(bytes, at, wide)
	--: is(bytes, String); is(at, Number); is(wide, Number)
	--: returns(Number)
	local value = 0
	for i = wide, 1, -1 do value = value * 256 + (bytes:byte(at + i - 1) or 0) end
	return value
end
local function wide_of(size)
	--: is(size, Number)
	--: returns(Number)
	return size <= 0xff and 1 or size <= 0xffff and 2 or size <= 0xffffffff and 4 or 8
end
local function text_at(bytes, from, to)
	--: is(bytes, String); is(from, Number); is(to, Number)
	--: returns(String)
	return (bytes:sub(from, to):match("^[^%z]*")) or ""
end
local function aligned(at)
	--: is(at, Number)
	--: returns(Number)
	return math.ceil(at / 8) * 8
end

local function deployed(bytes)
	--: is(bytes, String)
	--: returns(Deployed)
	local own = { flatpak_remote_name = nil, deployed_size_bytes = nil, deployed_display_texts = {} } --: is(own, Deployed)
	local size = #bytes
	local wide = wide_of(size)
	if size < 3 * wide + 8 then return own end
	-- The ends of the two texts and of the list of subpaths, counted from the beginning.
	local origin_end, commit_end, subpaths_end = number(bytes, size - wide + 1, wide), number(bytes, size - 2 * wide + 1, wide), number(bytes, size - 3 * wide + 1, wide)
	if origin_end > commit_end or commit_end > subpaths_end or subpaths_end > size then return own end
	own.flatpak_remote_name = text_at(bytes, 1, origin_end)
	local size_at = aligned(subpaths_end)
	local high, low = 0, 0
	for i = 1, 4 do high, low = high * 256 + (bytes:byte(size_at + i) or 0), low * 256 + (bytes:byte(size_at + 4 + i) or 0) end
	own.deployed_size_bytes = high * 2 ^ 32 + low
	-- The entries by name: a list whose members end where the numbers at its end say; each is a text, a value, and where the text ends.
	local from, to = size_at + 8, size - 3 * wide
	local length = to - from
	if length <= 0 then return own end
	local step = wide_of(length)
	local last = number(bytes, to - step + 1, step)
	if last > length or (length - last) % step ~= 0 then return own end
	local count, begins = (length - last) / step, 0
	for i = 1, count do
		local ends = number(bytes, from + last + (i - 1) * step + 1, step)
		if ends < begins or ends > last then break end
		local entry = bytes:sub(from + begins + 1, from + ends)
		local key_wide = wide_of(#entry)
		local key_end = number(entry, #entry - key_wide + 1, key_wide)
		local key = text_at(entry, 1, key_end)
		-- A value is its bytes, a zero byte and its type; only texts ("s") are taken.
		local value = entry:sub(aligned(key_end) + 1, #entry - key_wide)
		if value:sub(-2) == "\0s" then own.deployed_display_texts[key] = text_at(value, 1, #value - 2) end
		begins = aligned(ends)
	end
	return own
end

-- The keys of a key file, as "Group.key".
local function keys_of(text)
	--: is(text, String)
	--: returns(Map(String, String))
	local all, group = {}, "" --: is(all, Map(String, String))
	for line in text:gmatch("[^\r\n]+") do
		local named = line:match("^%s*%[(.*)%]%s*$")
		if named then group = named
		else
			local key, value = line:match("^%s*([^=#%s][^=]-)%s*=%s*(.-)%s*$")
			if key and value then all[group .. "." .. key] = value end
		end
	end
	return all
end

function M.create_flatpak_installed_package_reader(dependencies)
	--: is(dependencies, FlatpakInstalledPackageReaderDependencies)
	--: returns(installed_package_readers.InstalledPackageReader)
	local restricted_file_reader, installation_path = dependencies.restricted_file_reader, dependencies.flatpak_installation_path
	-- By the directory of a commit: the ID of what is deployed there.
	local owner_ids = {} --: is(owner_ids, Map(String, String))
	local has_listed = false

	local function find_state_id()
		--: returns(String, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		-- flatpak writes ".changed" after every change to an installation (flatpak_dir_mark_changed in common/flatpak-dir.c).
		return reader_support.describe_path_states(restricted_file_reader, { installation_path .. "/.changed", installation_path .. "/app", installation_path .. "/runtime" })
	end

	local function list_names(directory_path)
		--: is(directory_path, String)
		--: returns(List(String))
		local names = restricted_file_reader.list_directory_entry_names(directory_path) or {}
		table.sort(names)
		return names
	end

	local function list_installed_packages()
		--: returns(installed_package_readers.InstalledPackageList, Nil)
		--: returns(Nil, installed_package_readers.InstalledPackageReadError)
		local state_id, state_error = find_state_id()
		if not state_id then return nil, state_error end
		local installation_status, status_error = restricted_file_reader.find_restricted_file_status(installation_path)
		if not installation_status then return nil, reader_support.convert_file_read_error(status_error, installation_path) end
		local remotes = keys_of(restricted_file_reader.read_restricted_file_bytes(installation_path .. "/repo/config") or "")
		local all, needed, extends, has = {}, {}, {}, {}
		--: is(all, List(installed_package_readers.InstalledPackage)); is(needed, List(String)); is(extends, List(String)); is(has, Map(String, installed_package_readers.InstalledPackage))
		owner_ids = {}
		for _, kind in ipairs({ "app", "runtime" }) do
			for _, app_id in ipairs(list_names(installation_path .. "/" .. kind)) do
				for _, architecture in ipairs(list_names(installation_path .. "/" .. kind .. "/" .. app_id)) do
					if architecture == "current" then continue end
					for _, branch in ipairs(list_names(installation_path .. "/" .. kind .. "/" .. app_id .. "/" .. architecture)) do
						local package_id = kind .. "/" .. app_id .. "/" .. architecture .. "/" .. branch
						local directory = restricted_file_reader.resolve_path_links(installation_path .. "/" .. package_id .. "/active")
						if not directory then continue end
						local said, data = keys_of(restricted_file_reader.read_restricted_file_bytes(directory .. "/metadata") or ""), deployed(restricted_file_reader.read_restricted_file_bytes(directory .. "/deploy") or "")
						local origin = data.flatpak_remote_name
						local address = origin and remotes['remote "' .. origin .. '".url']
						local settings_path = nil --: is(settings_path, Optional(String))
						local reason = nil --: is(reason, Optional(installed_package_readers.PackageInstallationReason))
						if kind == "app" then
							local path = dependencies.home_directory_path .. "/.var/app/" .. app_id
							local settings_status = restricted_file_reader.find_restricted_file_status(path)
							if settings_status and settings_status.is_restricted_path_directory then settings_path = path end
							reason = "requested"
						end
						local directory_status = restricted_file_reader.find_restricted_file_status(directory)
						local new = { installed_package_id = package_id, package_name = app_id, installed_package_version = data.deployed_display_texts["appdata-version"] or branch,
							package_summary = data.deployed_display_texts["appdata-summary"] or data.deployed_display_texts["appdata-name"], installed_package_size_bytes = data.deployed_size_bytes,
							package_installed_at_unix_seconds = directory_status and math.floor(directory_status.file_modified_at_unix_seconds) or nil, package_installation_reason = reason, is_installation_reason_guessed = false,
							package_origin_name = origin and (address and origin .. " (" .. address .. ")" or origin) or nil, package_paths = { directory }, package_settings_directory_path = settings_path,
							required_package_ids = {}, launched_program_path = nil, package_desktop_entry_path = nil } --: is(new, installed_package_readers.InstalledPackage)
						all[#all + 1], has[package_id], owner_ids[directory] = new, new, package_id
						needed[#all] = "runtime/" .. (said["Application.runtime"] or said["Runtime.runtime"] or "")
						extends[#all] = said["ExtensionOf.ref"] or ""
					end
				end
			end
		end
		for i, package in ipairs(all) do
			local runtime = has[needed[i] or ""]
			if runtime and runtime ~= package then
				package.required_package_ids[#package.required_package_ids + 1] = runtime.installed_package_id
				if runtime.package_installation_reason == nil then runtime.package_installation_reason = "dependency" end
			end
			-- What an extension belongs to is what uses it.
			local base = has[extends[i] or ""]
			if base and base ~= package then
				base.required_package_ids[#base.required_package_ids + 1] = package.installed_package_id
				if package.package_installation_reason == nil then package.package_installation_reason = "dependency" end
			end
		end
		has_listed = true
		local list = { installed_packages = all, installed_packages_state_id = state_id, unreadable_package_losses = {} } --: is(list, installed_package_readers.InstalledPackageList)
		return list, nil
	end

	return {
		package_manager_name = dependencies.reader_package_manager_name,
		list_installed_packages = list_installed_packages,
		find_package_ids_by_owned_path = function(owned_file_paths)
			--: is(owned_file_paths, List(String))
			if not has_listed then
				local list, list_error = list_installed_packages()
				if not list then return nil, list_error end
			end
			local found = {} --: is(found, Map(String, String))
			for _, owned_path in ipairs(owned_file_paths) do
				-- INSTALLATION/KIND/ID/ARCH/BRANCH/COMMIT, and what is in it.
				local directory = owned_path:sub(1, #installation_path + 1) == installation_path .. "/" and owned_path:sub(#installation_path + 2):match("^[^/]+/[^/]+/[^/]+/[^/]+/[^/]+")
				if directory then found[owned_path] = owner_ids[installation_path .. "/" .. directory] end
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
