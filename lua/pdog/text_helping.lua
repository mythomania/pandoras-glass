-- What LanguageAssistants (writing.language_assistant) say about a text, for who is far from them, such as a web page.
--
--   TextHelping: each brings all of the text, as it may not be saved yet, and the name of the file. Places are bytes from 0, up to and without the second one.
--     list_problems(text, told): in the order of the text. list_fixes(place, told): what mends the problems at that byte
--     complete(place, told): how it could go on there. explain(place, told): what there is to say about it; {}: nothing
--   Choice: changes: what has to change for it, sorted, all in the text that was sent
--   Part: a paragraph, read from Markdown (documents.short_markdown). kind: "text", "heading", "code" or "line". how: "plain", "strong", "emphasized", "code" or "link", which has no address
-- pdog.helping_texts has it.
local results = require("results")

--: local Running = results.Operation
--: Kind = OneOf("mistake", "doubt", "hint")
--: NewText = { name = String, text = results.Content(String) }
--: Place = { name = String, text = results.Content(String), at_byte = Number }
--: Change = { from_byte = Number, to_byte = Number, text = results.Content(String) }
--: Run = { text = results.Content(String), how = String }
--: Part = { kind = String, depth = Number, sign = results.Content(String), runs = List(Run) }
--: Choice = { label = results.Content(String), about = List(Part), changes = List(Change) }
--: Problem = { from_byte = Number, to_byte = Number, kind = Kind, message = results.Content(String) }
--: Problems = { problems = List(Problem) }
--: Choices = { choices = List(Choice) }
--: Explanation = { about = List(Part) }
local TextHelping = {} --: is_interface(TextHelping)
function TextHelping.list_problems(checked_text, on_text_helping_list_problems_result)
	--: is(checked_text, NewText)
	--: is(on_text_helping_list_problems_result, results.ResultCallback(Problems))
	--: returns(Running)
end
function TextHelping.list_fixes(text_position, on_text_helping_list_fixes_result)
	--: is(text_position, Place)
	--: is(on_text_helping_list_fixes_result, results.ResultCallback(Choices))
	--: returns(Running)
end
function TextHelping.complete(text_position, on_text_helping_complete_result)
	--: is(text_position, Place)
	--: is(on_text_helping_complete_result, results.ResultCallback(Choices))
	--: returns(Running)
end
function TextHelping.explain(text_position, on_text_helping_explain_result)
	--: is(text_position, Place)
	--: is(on_text_helping_explain_result, results.ResultCallback(Explanation))
	--: returns(Running)
end

local text_helping_interface_function_effects = {
	[TextHelping.list_problems] = { changes_nothing_observable = true },
	[TextHelping.list_fixes] = { changes_nothing_observable = true },
	[TextHelping.complete] = { changes_nothing_observable = true },
	[TextHelping.explain] = { changes_nothing_observable = true },
}
--: is(text_helping_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { TextHelping = TextHelping, text_helping_interface_function_effects = text_helping_interface_function_effects }
