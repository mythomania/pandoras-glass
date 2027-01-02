-- What the implementations of packages.installed_package_reader share: turning the errors of reading files into theirs, and noticing changes by
-- looking at the files that a package manager writes when it changes something.
local delay_timers = require("timers.delay_timer")
local failures = require("failures")
local installed_package_readers = require("packages.installed_package_reader")
local restricted_file_readers = require("files.restricted_file_reader")

local M = {}

-- What the constructors of readers share.
--: SystemRootPathDependency = { system_root_path = String }
--: PackageManagerNameDependency = { reader_package_manager_name = String }
--: HomeDirectoryPathDependency = { home_directory_path = String }
--: DesktopEntryDirectoryPathsDependency = { desktop_entry_directory_paths = List(String) }

-- Between two looks for a change. A look reads the status of a few files.
local CHANGE_CHECK_INTERVAL_MS = 2000

-- needed_path: what couldn't be read.
function M.convert_file_read_error(read_error, needed_path)
	--: is(read_error, restricted_file_readers.RestrictedFileReadError); is(needed_path, String)
	--: returns(installed_package_readers.InstalledPackageReadError)
	if read_error.discriminator == "access revoked" then return failures.access_revoked end
	if read_error.discriminator == "permission denied" then return failures.permission_denied end
	local message = read_error.discriminator == "request rejected" and read_error.rejection_message or needed_path .. " not found"
	return { discriminator = "request rejected", rejection_message = message }
end

-- Differs if any of the files or directories was written, replaced, made or removed.
function M.describe_path_states(restricted_file_reader, watched_paths)
	--: is(restricted_file_reader, restricted_file_readers.RestrictedFileReader); is(watched_paths, List(String))
	--: returns(String, Nil)
	--: returns(Nil, installed_package_readers.InstalledPackageReadError)
	local path_states = {} --: is(path_states, List(String))
	for i, watched_path in ipairs(watched_paths) do
		local status, read_error = restricted_file_reader.find_restricted_file_status(watched_path)
		if status then path_states[i] = ("%.9f %.0f"):format(status.file_modified_at_unix_seconds, status.file_size_bytes)
		elseif read_error and read_error.discriminator == "access revoked" then return nil, failures.access_revoked
		else path_states[i] = "absent" end
	end
	return table.concat(path_states, ";"), nil
end

-- InstalledPackageReader.await_installed_packages_change, for a reader that can tell its current state's ID at little cost.
function M.await_state_id_change(delay_timer, find_state_id, known_state_id)
	--: is(delay_timer, delay_timers.DelayTimer); is(known_state_id, String)
	--: is(find_state_id, Function({}, { String, Nil }, { Nil, installed_package_readers.InstalledPackageReadError }))
	--: returns(String, Nil)
	--: returns(Nil, installed_package_readers.InstalledPackageReadError)
	while true do
		local state_id, state_error = find_state_id()
		if not state_id then return nil, state_error end
		if state_id ~= known_state_id then return state_id, nil end
		local has_waited, wait_error = delay_timer.wait_for_duration(CHANGE_CHECK_INTERVAL_MS)
		if not has_waited then return nil, wait_error end
	end
end

return M
