-- The list of installed software, for the app. The packages are read in a process of its own (pdog.startup.installed_software_worker).
--
--   installed_software(start_worker_process, get_environment_variable, event_loop, home_folder_path) -> { listed() } or nil where the system can't start such a process. listed(): the list, made when it's first asked for
--: local worker_processes = require("worker_process")
local delay_timers = require("timers.event_loop_delay_timer")
local failures = require("failures")
local revocable_access = require("revocable_access")
local remote_listings = require("packages.remote_installed_software_listing")
local results = require("results")

--: Software = { running_at = String, listed = Function({}, { remote_listings.InstalledSoftwareListingWithKnownRows }) }

-- A worker process gets none of the environment, so what it reads of it is handed over as arguments, each NAME=VALUE.
local WORKER_ENVIRONMENT_NAMES = { "PDOG_SYSTEM_ROOT", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_DATA_DIRS", "PATH", "USER" }

return function(start_worker_process, get_environment_variable, event_loop, home_folder_path)
	--: is(start_worker_process, Optional(worker_processes.StartWorkerProcess)); is(get_environment_variable, Function({ String }, { Optional(String) })); is(event_loop, results.EventLoop); is(home_folder_path, String)
	--: returns(Optional(Software))
	if not start_worker_process then return nil end
	local made = nil --: is(made, Optional(remote_listings.InstalledSoftwareListingWithKnownRows))
	local software = { running_at = "programs", listed = function()
		local known = made
		if known then return known end
		local listing = remote_listings.create_remote_installed_software_listing({
			app_event_loop = event_loop, delay_timer = revocable_access.wrap_constructor_with_revocable_proxy(revocable_access.create_revocable_access(failures.access_revoked), delay_timers.create_event_loop_delay_timer)({ program_event_loop = event_loop }),
			start_listing_process = function()
				local worker_arguments = { home_folder_path } --: is(worker_arguments, List(String))
				for _, variable_name in ipairs(WORKER_ENVIRONMENT_NAMES) do
					local variable_value = get_environment_variable(variable_name)
					if variable_value then worker_arguments[#worker_arguments + 1] = variable_name .. "=" .. variable_value end
				end
				return start_worker_process("start=pdog.startup.installed_software_worker", worker_arguments)
			end,
		})
		made = listing
		return listing
	end } --: is(software, Software)
	return software
end
