-- Implements pdog.external_question_source with the questions that the app has. They exist once, so this only returns data.
local condition_variables = require("condition_variable")
local external_question_sources = require("pdog.external_question_source")

local M = {}

--: AppExternalQuestionSourceDependencies = { external_question_access = external_question_sources.ExternalQuestionAccess, create_condition_variable = Function({}, { condition_variables.ConditionVariable }) }
--: is_data_type(AppExternalQuestionSourceDependencies)
--: extends(AppExternalQuestionSourceDependencies, condition_variables.ConditionVariableDependency)

-- Also returns a function to call when the questions, or what is known about them, may have changed.
function M.create_app_external_question_source(dependencies)
	--: is(dependencies, AppExternalQuestionSourceDependencies)
	--: returns(external_question_sources.ExternalQuestionSource, Function({}, {}))
	local question_list_version, question_list_change = 0, dependencies.create_condition_variable()
	local external_question_source = { await_external_questions = function(known_version)
		while known_version == question_list_version do question_list_change.wait_for_change() end
		return { question_list_version = question_list_version, listed_external_questions = dependencies.external_question_access.list_open_external_questions() }, nil
	end, open_external_question = function(question_id)
		dependencies.external_question_access.bring_external_question_to_front(question_id)
		return true, nil
	end } --: is(external_question_source, external_question_sources.ExternalQuestionSource)
	return external_question_source, function()
		question_list_version = question_list_version + 1
		question_list_change.resume_waiting_tasks()
	end
end

return M
