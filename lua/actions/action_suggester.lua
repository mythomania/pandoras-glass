-- Suggests actions that a person may want next, such as for a row of buttons. Each implementation goes by something else, such as by what was used recently.
local failures = require("failures")
local results = require("results")

local M = {}

-- suggestion_reason: one sentence for the person, saying why the action is suggested.
--: ActionSuggestion = { suggested_action_id = String, suggestion_reason = String }

local ActionSuggester = {} --: is_interface(ActionSuggester)
-- The most relevant first, each action once.
function ActionSuggester.suggest_actions()
	--: returns(List(ActionSuggestion), Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.ActionSuggester = ActionSuggester
M.action_suggester_function_effects = { [ActionSuggester.suggest_actions] = { changes_nothing_observable = true } }
--: is(M.action_suggester_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
