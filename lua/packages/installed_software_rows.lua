-- The installed software of this computer from all package managers, as a list (search.item_list): a row for each program or package, also where several package
-- managers or a desktop entry know the same one. packages.installed_software_listing has the rules for joining them.
--
--   InstalledSoftwareListing: as search.item_list's, of these rows. It tells what changed when software is installed, removed or updated
--   InstalledSoftwareRow: key, name, properties: as search.item_list's. name: what the desktop's menu calls it, where it has one entry there, and the package's name
--     otherwise. A row has no functions: nothing here changes what is installed. It has an address all the same, as what a list tells by its key does (web.codec)
--   Properties, of which a row has those that are known:
--     package: the name that its package manager has for it. version. source: the package manager's name; one for each that has it. size_bytes. installed: a time
--     installed_as: "requested": a person asked for it. "dependency": other software needs it. "unknown": the package manager keeps no record of which.
--     installed_as_guessed: that "requested" is what is likely, not what is written down anywhere. note: what it is. origin: where it came from. icon: the path of its
--     icon's file
--     And of a row that was asked for by its key (find_row_by_key), as they take more reading:
--     settings: where it keeps its settings. settings_guessed: that this directory was only found by its name
--   The other fields are empty in the rows of a list, and filled in a row that was asked for by its key:
--     installed_file_paths: where its files are. required_software: what it needs. dependent_software: what needs it. running_processes: its processes, with the keys
--     that the list of running programs has. software_change_requirements: what installing, removing and updating it would take with its package manager
local listing = require("search.item_list")
local property = require("search.property")
local results = require("results")

--: local Operation = results.Operation
--: SoftwareReference = { software_row_key = String, software_name = String }
--: RunningProcessReference = { process_row_key = String, running_process_name = String }
-- needs_administrator_rights. edited_declaration_name: what has to be edited because the installed software follows from it, such as "the NixOS configuration".
-- needed_restart: what has to be started again for the change to count: "program", "session" or "computer". nil: nothing.
--: ChangeRequirement = { needs_administrator_rights = Boolean, edited_declaration_name = Optional(String), needed_restart = Optional(String) }
-- A nil field: the change can't be done through this package manager at all.
--: SoftwareChangeRequirements = { installation_requirement = Optional(ChangeRequirement), removal_requirement = Optional(ChangeRequirement), update_requirement = Optional(ChangeRequirement) }
--: InstalledSoftwareRow = {
--:   key = results.Key(String),
--:   name = String,
--:   properties = List(property.Property),
--:   installed_file_paths = List(String),
--:   required_software = List(SoftwareReference),
--:   dependent_software = List(SoftwareReference),
--:   running_processes = List(RunningProcessReference),
--:   software_change_requirements = Optional(SoftwareChangeRequirements),
--: }
--: extends(InstalledSoftwareRow, listing.Row)
--: InstalledSoftwareChanges = {
--:   changed_rows = List(InstalledSoftwareRow),
--:   removed_keys = List(String),
--: }
local InstalledSoftwareListing = {} --: is_interface(InstalledSoftwareListing)
function InstalledSoftwareListing.list(on_software_listing_list_result)
	--: is(on_software_listing_list_result, results.ResultCallback(results.ListPage(InstalledSoftwareRow)))
	--: returns(Operation)
end
function InstalledSoftwareListing.find_row_by_key(software_row_key, on_software_listing_find_row_by_key_result)
	--: is(software_row_key, results.Key(String))
	--: is(on_software_listing_find_row_by_key_result, results.ResultCallback(Optional(InstalledSoftwareRow)))
	--: returns(Operation)
end
InstalledSoftwareListing.subscribe_to_changes = {} --: is_interface_field(InstalledSoftwareListing.subscribe_to_changes, Optional(Function({ results.EventListener(InstalledSoftwareChanges) }, { Operation })))

local installed_software_rows_interface_function_effects = {
	[InstalledSoftwareListing.list] = { changes_nothing_observable = true },
	[InstalledSoftwareListing.find_row_by_key] = { changes_nothing_observable = true },
	[InstalledSoftwareListing.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(installed_software_rows_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

--: InstalledSoftwareListingDependency = { installed_software_listing = InstalledSoftwareListing }

return { InstalledSoftwareListing = InstalledSoftwareListing, installed_software_rows_interface_function_effects = installed_software_rows_interface_function_effects }
