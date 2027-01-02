-- A state that is written down somewhere, and something real that is to be like that: a computer that NixOS makes, servers of a cloud, files that a
-- playbook puts somewhere. What is written down is changed where it is, as files; this is about making it real.
--
--   Declared:
--     plan(told): what would have to change so that all is as it's written down now. Nothing is changed. It fails with what is wrong if it makes no sense as it's written
--     list_earlier(told): what was made real before, the newest first, each with a plan to go back to it. What is written down stays as it is, so the next
--       plan leads away from there again. nil where nothing is kept
local plans = require("change_plans.change_plan")
local results = require("results")

local Declared = {} --: is_interface(Declared)
function Declared.plan(on_declared_plan_result)
	--: is(on_declared_plan_result, results.ResultCallback(plans.ChangePlan))
	--: returns(results.Operation)
end
Declared.list_earlier = {} --: is_interface_field(Declared.list_earlier, Optional(Function({ results.ResultCallback(List(plans.RestorableState)) }, { results.Operation })))

local declared_interface_function_effects = {
	[Declared.list_earlier] = { changes_nothing_observable = true },
}
--: is(declared_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Declared = Declared, declared_interface_function_effects = declared_interface_function_effects }
