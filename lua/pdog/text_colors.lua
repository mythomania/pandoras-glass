-- What stands where in a text (writing.syntax_highlighter), for who is far from the grammars, such as a web page.
--
--   TextColors:
--     read(what, told): all of a text at once. language, around: as for writing.syntax_highlighter. The text comes along, as it may not be saved yet
--     outline(what, told): the names of what the text defines instead (writing.outlines), called by their kind
--   Colors: names: of the marks, each once. places: three numbers for each mark: its first byte (from 0), the one after its last, and which of the names (from 1)
-- pdog.coloring_texts has it.
local results = require("results")

--: local Running = results.Operation
--: TextAnalysisRequest = { language = String, host_language = Optional(String), text = results.Content(String) }
--: Colors = { names = List(String), token_ranges = List(Number) }
local TextColors = {} --: is_interface(TextColors)
function TextColors.read(text_analysis_request, on_text_colors_read_result)
	--: is(text_analysis_request, TextAnalysisRequest)
	--: is(on_text_colors_read_result, results.ResultCallback(Colors))
	--: returns(Running)
end
function TextColors.outline(text_analysis_request, on_text_colors_outline_result)
	--: is(text_analysis_request, TextAnalysisRequest)
	--: is(on_text_colors_outline_result, results.ResultCallback(Colors))
	--: returns(Running)
end

local text_colors_interface_function_effects = {
	[TextColors.read] = { changes_nothing_observable = true },
	[TextColors.outline] = { changes_nothing_observable = true },
}
--: is(text_colors_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { TextColors = TextColors, text_colors_interface_function_effects = text_colors_interface_function_effects }
