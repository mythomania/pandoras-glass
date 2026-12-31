-- Asking a language model. What it answers is a guess that reads well: nothing here takes it for more, and it can do nothing itself.
--
--   Models: list_models(told): those that can be asked there
--   Model: ask(question, told): the answer in parts, as it's written: Pieces. Whoever has it at some service hears the question, and is paid for it perhaps: the impl says so
--   Question: instructions: how it's to answer, or "". messages: what was said, the first first and the last by the person
--     most_tokens: when it's to stop, in tokens, which are pieces of words; nil: when it's done
--   Piece.discriminator: "text": more of it, to be put behind the one before. "end": the last one: why: "finished", "too long": it stopped in the middle, "refused": it doesn't want to
--
--   model.whole(question_asked, told) -> a Running: the answer as one Answer. question_asked(told): such as a Model's ask with its question
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Text = { discriminator = "text", text = results.Content(String) }
--: Picture = { discriminator = "picture", content_type = String, content = results.Content(String) }
--: Speaker = OneOf("person", "model")
--: MessagePart = OneOf(Text, Picture)
--: Message = { by = Speaker, parts = List(MessagePart) }
--: Question = { instructions = results.Content(String), messages = List(Message), most_tokens = Optional(Number) }
--: Why = OneOf("finished", "too long", "refused")
--: End = { discriminator = "end", why = Why }
--: Piece = OneOf(Text, End)
--: Model = { name = results.Key(String), ask = Function({ Question, results.ResultCallback(results.ListPage(Piece)) }, { Running }) }
--: Models = { list_models = results.ReadOnly(Function({ results.ResultCallback(List(Model)) }, { Running })) }
--: Answer = { text = String, why = Why }

function M.collect_answer(ask, told)
	--: is(ask, Function({ results.ResultCallback(results.ListPage(Piece)) }, { Running }))
	--: is(told, results.ResultCallback(Answer))
	--: returns(Running)
	return results.list_all_ignoring_data_losses(ask, function(result)
		--: is(result, results.Result(List(Piece)))
		if result.discriminator ~= "done" then return told(result) end
		local parts, answer = {}, { text = "", why = "finished" }
		--: is(parts, List(String)); is(answer, Answer)
		for _, one in ipairs(result.value) do if one.discriminator == "text" then parts[#parts + 1] = one.text else answer.why = one.why end end
		answer.text = table.concat(parts)
		told(results.success(answer))
	end)
end

return M
