-- The questions of other programs (pdog.external_questions), as the notifications about them need them. They exist once, in the app, so this only
-- returns data.
local condition_variables = require("condition_variable")
local external_question_notifications = require("pdog.external_question_notifications")
local external_questions = require("pdog.external_questions")

local M = {}

-- list_open_questions(): Those that wait for the person. describe_question_asker(question): Returns who asks, as a line of text.
-- bring_question_to_front(question): Brings its window to the front.
--: ExternalQuestionAccess = {
--:   list_open_questions = Function({}, { List(external_questions.Ask) }), describe_question_asker = Function({ external_questions.Ask }, { String }),
--:   bring_question_to_front = Function({ external_questions.Ask }, {}),
--: }
--: ExternalQuestionSourceDependencies = { external_question_access = ExternalQuestionAccess, create_condition_variable = Function({}, { condition_variables.ConditionVariable }) }
--: extends(ExternalQuestionSourceDependencies, condition_variables.ConditionVariableDependency)

-- Also returns a function to call when the questions, or what is known about them, may have changed.
function M.create_external_question_source(dependencies)
	--: is(dependencies, ExternalQuestionSourceDependencies)
	--: returns(external_question_notifications.ExternalQuestionSource, Function({}, {}))
	local question_access = dependencies.external_question_access
	local question_list_version, question_list_change = 0, dependencies.create_condition_variable()
	local ids_by_question, last_number = weak_map(), 0 --: is(ids_by_question, Map(external_questions.Ask, external_question_notifications.ExternalQuestionId))
	local source = { await_external_questions = function(known_version)
		while known_version == question_list_version do question_list_change.wait_for_change() end
		local listed_questions = {} --: is(listed_questions, List(external_question_notifications.ListedExternalQuestion))
		for index, question in ipairs(question_access.list_open_questions()) do
			local question_id = ids_by_question[question]
			if not question_id then
				last_number = last_number + 1
				local new_id = { external_question_number = last_number } --: is(new_id, external_question_notifications.ExternalQuestionId)
				question_id, ids_by_question[question] = new_id, new_id
			end
			listed_questions[index] = { external_question_id = question_id, asker_description = question_access.describe_question_asker(question), question_text = question.how.question, questioned_thing_name = question.name,
				was_question_window_in_front = question.was_seen, only_shows_thing = question.how.shows }
		end
		return { question_list_version = question_list_version, listed_external_questions = listed_questions }, nil
	end, open_external_question = function(question_id)
		for _, question in ipairs(question_access.list_open_questions()) do if ids_by_question[question] == question_id then question_access.bring_question_to_front(question) end end
		return true, nil
	end } --: is(source, external_question_notifications.ExternalQuestionSource)
	return source, function()
		question_list_version = question_list_version + 1
		question_list_change.resume_waiting_tasks()
	end
end

return M
