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
--: ExternalQuestionSource = {
--:   await_external_questions = Function({ Optional(Number) }, { ExternalQuestionList, Nil }, { Nil, failures.AccessRevoked }),
--:   open_external_question = Function({ ExternalQuestionId }, { True, Nil }, { Nil, failures.AccessRevoked }),
--: }
-- What the app hands out of its questions. list_open_external_questions(): Returns those that wait for the person.
--: ExternalQuestionAccess = {
--:   list_open_external_questions = Function({}, { List(ListedExternalQuestion) }), bring_external_question_to_front = Function({ ExternalQuestionId }, {}),
--: }
-- What a constructor needs to be given to follow these questions.
--: ExternalQuestionSourceDependency = { external_question_source = ExternalQuestionSource }

return {}
