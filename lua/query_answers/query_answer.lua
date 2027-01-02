-- Reading a typed text as something else than words to search for: a calculation, a conversion (docs/launcher.md).
--
--   Reading: read(text) -> what the text is when read this way; nothing if it isn't that. It only computes: it asks nobody and waits for nothing
--   Answer: a value worked out from the text. text: the value, as people write it. note: what it's the answer to, or where it's from

--: Answer = { discriminator = "answer", text = String, secondary_text = String }
local AnswerProvider = {} --: is_interface(AnswerProvider)
function AnswerProvider.read(query_text)
	--: is(query_text, String)
	--: returns(List(Answer))
end

return { AnswerProvider = AnswerProvider }
