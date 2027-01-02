-- Where programs come from, and what is installed from there: a package manager with one place that it installs into.
--
--   ProgramSource:
--     list_installed(told): what somebody asked for, not what came along because something else needs it
--     search(words, told): what can be had. No words: everything, if it can be listed
--     plan_updates(told): newer versions of all that is installed
--     list_earlier(told): how it was before, the newest first, with a plan to go back. nil where nothing is kept
--   Installed: version: nil if nobody knows. size_bytes: with what only it needs, nil if nobody knows. plan_update: of this one alone, nil if that can't be. If it was removed since, its plan_removal has nothing to do
--   Available: is_installed: nil if nobody knows
local plans = require("change_plans.change_plan")
local results = require("results")

--: local Running = results.Operation
local Installed = {} --: is_interface(Installed)
Installed.name = {} --: is_interface_field(Installed.name, String)
Installed.version = {} --: is_interface_field(Installed.version, Optional(String))
Installed.size_bytes = {} --: is_interface_field(Installed.size_bytes, Optional(Number))
function Installed.plan_removal(on_installed_plan_removal_result)
	--: is(on_installed_plan_removal_result, results.ResultCallback(plans.ChangePlan))
	--: returns(Running)
end
Installed.plan_update = {} --: is_interface_field(Installed.plan_update, Optional(Function({ results.ResultCallback(plans.ChangePlan) }, { Running })))
local Available = {} --: is_interface(Available)
Available.name = {} --: is_interface_field(Available.name, String)
Available.version = {} --: is_interface_field(Available.version, Optional(String))
Available.about = {} --: is_interface_field(Available.about, Optional(String))
Available.is_installed = {} --: is_interface_field(Available.is_installed, Optional(Boolean))
function Available.plan_installation(on_available_plan_installation_result)
	--: is(on_available_plan_installation_result, results.ResultCallback(plans.ChangePlan))
	--: returns(Running)
end
local ProgramSource = {} --: is_interface(ProgramSource)
function ProgramSource.list_installed(on_program_source_list_installed_result)
	--: is(on_program_source_list_installed_result, results.ResultCallback(List(Installed)))
	--: returns(Running)
end
function ProgramSource.search(program_search_text, on_program_source_search_result)
	--: is(program_search_text, String)
	--: is(on_program_source_search_result, results.ResultCallback(results.ListPage(Available)))
	--: returns(Running)
end
function ProgramSource.plan_updates(on_program_source_plan_updates_result)
	--: is(on_program_source_plan_updates_result, results.ResultCallback(plans.ChangePlan))
	--: returns(Running)
end
ProgramSource.list_earlier = {} --: is_interface_field(ProgramSource.list_earlier, Optional(Function({ results.ResultCallback(List(plans.RestorableState)) }, { Running })))

local package_source_interface_function_effects = {
	[ProgramSource.list_installed] = { changes_nothing_observable = true },
	[ProgramSource.search] = { changes_nothing_observable = true },
	[ProgramSource.list_earlier] = { changes_nothing_observable = true },
}
--: is(package_source_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Installed = Installed, Available = Available, ProgramSource = ProgramSource, package_source_interface_function_effects = package_source_interface_function_effects }
