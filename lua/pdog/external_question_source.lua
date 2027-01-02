-- The questions that other programs ask the person through this one (docs/asking.md), for whoever only tells the person about them.
local failures = require("failures")

-- external_question_id: Each question has its own record.
--: ExternalQuestionId = { external_question_number = Number }
-- asker_description: who asks, as a line of text. question_text: nil if the program only wants the thing to be looked at.
-- questioned_thing_name: what it asks about. was_question_window_in_front: whether the person has seen it.
-- only_shows_thing: whoever asked doesn't wait for the person.
--: ListedExternalQuestion = {
--:   external_question_id = ExternalQuestionId, asker_description = String, question_text = Optional(String), questioned_thing_name = String,
--:   was_question_window_in_front = Boolean, only_shows_thing = Boolean,
--: }
--: ExternalQuestionList = { question_list_version = Number, listed_external_questions = List(ListedExternalQuestion) }
-- await_external_questions(known_version): Returns those that wait for the person, once the version isn't this one. nil: at once.
-- open_external_question(id): Brings its window to the front.
local ExternalQuestionSource = {} --: is_interface(ExternalQuestionSource)
function ExternalQuestionSource.await_external_questions(known_question_list_version)
	--: is(known_question_list_version, Optional(Number))
	--: returns(ExternalQuestionList, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
function ExternalQuestionSource.open_external_question(external_question_id)
	--: is(external_question_id, ExternalQuestionId)
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
-- What the app hands out of its questions. list_open_external_questions(): Returns those that wait for the person.
local ExternalQuestionAccess = {} --: is_interface(ExternalQuestionAccess)
function ExternalQuestionAccess.list_open_external_questions()
	--: returns(List(ListedExternalQuestion))
end
function ExternalQuestionAccess.bring_external_question_to_front(external_question_id)
	--: is(external_question_id, ExternalQuestionId)
	--: returns()
end
-- What a constructor needs to be given to follow these questions.
--: ExternalQuestionSourceDependency = { external_question_source = ExternalQuestionSource }

return {}
