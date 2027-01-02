-- Reads what one package manager has installed in one place, such as the system or a person's own Flatpak installation. It can't change anything.
local failures = require("failures")
local results = require("results")

local M = {}

-- "requested": a person asked for it. "dependency": it's only there because another package needs it.
--: PackageInstallationReason = OneOf("requested", "dependency")
-- installed_package_id: the same in every list for the same package, and different from that of every other package of this reader.
-- package_installation_reason: nil if nobody knows. is_installation_reason_guessed: the package manager doesn't record it, and this is the likely one.
-- package_origin_name: the repository or remote that it came from, for display.
-- package_paths: directories and files that belong only to this package. Empty if its files are in directories that it shares with others.
-- package_settings_directory_path: nil if the package manager doesn't know where the package keeps its settings.
-- required_package_ids: the packages that it needs directly.
-- launched_program_path: set if the package is only a single program.
-- package_desktop_entry_path: its .desktop file, if that isn't below package_paths.
--: InstalledPackage = {
--:   installed_package_id = results.Key(String), package_name = String, installed_package_version = Optional(String), package_summary = Optional(String),
--:   installed_package_size_bytes = Optional(Number), package_installed_at_unix_seconds = Optional(Number),
--:   package_installation_reason = Optional(PackageInstallationReason), is_installation_reason_guessed = Boolean, package_origin_name = Optional(String),
--:   package_paths = List(String), package_settings_directory_path = Optional(String), required_package_ids = List(String),
--:   launched_program_path = Optional(String), package_desktop_entry_path = Optional(String),
--: }
-- installed_packages_state_id: differs from that of another list if anything was installed, removed or updated in between.
-- unreadable_package_losses: what couldn't be read, and is missing from installed_packages.
--: InstalledPackageList = { installed_packages = List(InstalledPackage), installed_packages_state_id = String, unreadable_package_losses = List(results.DataLoss) }
--: InstalledPackageReadError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.PermissionDenied, failures.RequestRejected)

local InstalledPackageReader = {} --: is_interface(InstalledPackageReader)
-- For display, such as "Flatpak".
InstalledPackageReader.package_manager_name = {} --: is_interface_field(InstalledPackageReader.package_manager_name, String)
function InstalledPackageReader.list_installed_packages()
	--: returns(InstalledPackageList, Nil)
	--: returns(Nil, InstalledPackageReadError)
end
-- Returns the package ID for each of the paths that belongs to a package. The others are missing from the map. The paths have to be without links.
function InstalledPackageReader.find_package_ids_by_owned_path(owned_file_paths)
	--: is(owned_file_paths, List(String))
	--: returns(Map(String, String), Nil)
	--: returns(Nil, InstalledPackageReadError)
end
-- Returns the new state's ID as soon as it differs from known_state_id, which is at once if something has changed since that list was read.
function InstalledPackageReader.await_installed_packages_change(known_state_id)
	--: is(known_state_id, String)
	--: returns(String, Nil)
	--: returns(Nil, InstalledPackageReadError)
end

M.InstalledPackageReader = InstalledPackageReader
M.installed_package_reader_function_effects = {
	[InstalledPackageReader.list_installed_packages] = { changes_nothing_observable = true },
	[InstalledPackageReader.find_package_ids_by_owned_path] = { changes_nothing_observable = true },
	[InstalledPackageReader.await_installed_packages_change] = { changes_nothing_observable = true },
}
--: is(M.installed_package_reader_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
