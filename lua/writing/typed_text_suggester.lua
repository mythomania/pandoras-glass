-- Suggests replacements while a person types, such as emoji for the start of a shortcode. Emoji shortcodes (writing.emoji_shortcode_suggester) implement it. Unlike a
-- writing.language_assistant it is only given the end of the caret's line, so it costs nothing until something is typed, and no more in a longer text.
--
-- What calls it decides where nothing is suggested, such as in code.
local failures = require("failures")
local results = require("results")
local typed_text_replacers = require("writing.typed_text_replacer")

local M = {}

--: TypedTextSuggesterError = OneOf(failures.AccessRevoked)
-- suggestion_label: what is shown. It starts with the bytes that are replaced, which the shown suggestions are filtered by while more is typed.
--: TypedTextSuggestion = { suggestion_label = String, typed_text_replacement = typed_text_replacers.TypedTextReplacement }

local TypedTextSuggester = {} --: is_interface(TypedTextSuggester)
-- line_text_before_caret: as for writing.typed_text_replacer. Returns the suggestions in the order in which they're shown.
function TypedTextSuggester.propose_typed_text_suggestions(line_text_before_caret)
	--: is(line_text_before_caret, String)
	--: returns(List(TypedTextSuggestion), Nil)
	--: returns(Nil, TypedTextSuggesterError)
end

M.TypedTextSuggester = TypedTextSuggester
M.typed_text_suggester_function_effects = {
	[TypedTextSuggester.propose_typed_text_suggestions] = { changes_nothing_observable = true },
}
--: is(M.typed_text_suggester_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
