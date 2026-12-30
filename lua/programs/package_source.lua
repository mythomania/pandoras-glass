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
--: Installed = { name = String, version = Optional(String), size_bytes = Optional(Number), plan_removal = Function({ results.ResultCallback(plans.ChangePlan) }, { Running }), plan_update = Optional(Function({ results.ResultCallback(plans.ChangePlan) }, { Running })) }
--: Available = { name = String, version = Optional(String), about = Optional(String), is_installed = Optional(Boolean), plan_installation = Function({ results.ResultCallback(plans.ChangePlan) }, { Running }) }
--: ProgramSource = { list_installed = results.ReadOnly(Function({ results.ResultCallback(List(Installed)) }, { Running })), search = results.ReadOnly(Function({ String, results.ResultCallback(results.ListPage(Available)) }, { Running })), plan_updates = Function({ results.ResultCallback(plans.ChangePlan) }, { Running }), list_earlier = Optional(results.ReadOnly(Function({ results.ResultCallback(List(plans.RestorableState)) }, { Running }))) }

return {}
