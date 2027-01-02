-- What helps while a text is edited: problems and their fixes, completions, definitions, references and explanations. Language servers
-- (writing.language_client), programs that check a file (writing.external_checker) and the app's own checks implement it.
--
-- All byte offsets are from 0, and the byte at end_byte isn't part of a range. relative_path is the path of a file in the folder that the
-- assistant was created for, with "/" as separator. The file needn't exist.
local results = require("results")

local M = {}

-- content: The text to check, which can differ from the content of the file.
--: TextToOpen = { relative_path = String, content = results.Content(String) }
-- Replaces a range of a file. All edits of a list refer to the files as they are before the first one.
--: FileEdit = { relative_path = String, start_byte = Number, end_byte = Number, new_text = results.Content(String) }
--: TextEdit = { start_byte = Number, end_byte = Number, new_text = results.Content(String) }
-- line_number: From 1. line_text: The line in which the range starts. name_text: The text of the range. Both can be
-- cut off if they're long.
--: SourceExcerpt = { line_number = Number, line_text = results.Content(String), name_text = results.Content(String) }
-- source_excerpt: nil if the assistant doesn't have the text.
--: FileTextRange = { relative_path = String, start_byte = Number, end_byte = Number, source_excerpt = Optional(SourceExcerpt) }
--: ProblemFix = { title = results.Content(String), file_edits = List(FileEdit) }
-- "mistake": an error. "doubt": possibly an error. "hint": could be improved.
--: DiagnosticSeverity = OneOf("mistake", "doubt", "hint")
-- Another place that explains a problem. relation_description: What it has to do with the problem, for the user.
--: RelatedLocation = { related_location = FileTextRange, relation_description = results.Content(String) }
-- list_fixes(callback): Each fix solves the problem by itself.
local TextProblem = {} --: is_interface(TextProblem)
TextProblem.start_byte = {} --: is_interface_field(TextProblem.start_byte, Number)
TextProblem.end_byte = {} --: is_interface_field(TextProblem.end_byte, Number)
TextProblem.diagnostic_severity = {} --: is_interface_field(TextProblem.diagnostic_severity, DiagnosticSeverity)
TextProblem.message = {} --: is_interface_field(TextProblem.message, results.Content(String))
TextProblem.related_locations = {} --: is_interface_field(TextProblem.related_locations, Optional(List(RelatedLocation)))
function TextProblem.list_fixes(on_text_problem_list_fixes_result)
	--: is(on_text_problem_list_fixes_result, results.ResultCallback(List(ProblemFix)))
	--: returns(results.Operation)
end
-- label, explanation: For the user. explanation is Markdown.
--: Completion = { label = results.Content(String), explanation = Optional(results.Content(String)), file_edits = List(FileEdit) }
--: RenameRequest = { byte_offset = Number, new_name = results.Content(String) }
-- One version of a text. Doesn't change files. All functions return "not now" without retry_after_ms if the assistant has lost the text,
-- for example because a server has ended. The text has to be opened again then. Functions that an assistant doesn't support are nil.
--
-- content: nil if the assistant doesn't keep the text as one string.
-- list_problems(callback): In the order of the text. Returns "not now" while the assistant is still checking. Some assistants can't tell
-- that there are no problems, and keep returning "not now".
-- replace_content(content, callback): Returns an OpenText with the new content. Requests to the previous one fail from then on. If this
-- fails, the text is closed.
-- apply_text_edits(edits, callback): Like replace_content. The edits are sorted, don't overlap, and all refer to the previous content.
-- complete(byte_offset, callback): Returns what can be inserted there.
-- find_definitions(byte_offset, callback): Returns where the thing whose name is at this place is defined.
-- find_references(byte_offset, callback): Returns where its name is, including the definition.
-- explain(byte_offset, callback): Returns Markdown, or "" if there is nothing to say.
-- rename(request, callback): Returns the edits that rename the thing at this place everywhere.
local OpenText = {} --: is_interface(OpenText)
OpenText.relative_path = {} --: is_interface_field(OpenText.relative_path, String)
OpenText.content = {} --: is_interface_field(OpenText.content, Optional(results.Content(String)))
function OpenText.list_problems(on_open_text_list_problems_result)
	--: is(on_open_text_list_problems_result, results.ResultCallback(List(TextProblem)))
	--: returns(results.Operation)
end
function OpenText.replace_content(new_text_content, on_open_text_replace_content_result)
	--: is(new_text_content, results.Content(String))
	--: is(on_open_text_replace_content_result, results.ResultCallback(OpenText))
	--: returns(results.Operation)
end
OpenText.apply_text_edits = {} --: is_interface_field(OpenText.apply_text_edits, Optional(Function({ List(TextEdit), results.ResultCallback(OpenText) }, { results.Operation })))
function OpenText.close(on_open_text_close_result)
	--: is(on_open_text_close_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
OpenText.complete = {} --: is_interface_field(OpenText.complete, Optional(Function({ Number, results.ResultCallback(List(Completion)) }, { results.Operation })))
OpenText.find_definitions = {} --: is_interface_field(OpenText.find_definitions, Optional(Function({ Number, results.ResultCallback(List(FileTextRange)) }, { results.Operation })))
OpenText.find_references = {} --: is_interface_field(OpenText.find_references, Optional(Function({ Number, results.ResultCallback(List(FileTextRange)) }, { results.Operation })))
OpenText.explain = {} --: is_interface_field(OpenText.explain, Optional(Function({ Number, results.ResultCallback(results.Content(String)) }, { results.Operation })))
OpenText.rename = {} --: is_interface_field(OpenText.rename, Optional(Function({ RenameRequest, results.ResultCallback(List(FileEdit)) }, { results.Operation })))
-- close(callback): Also closes all texts.
local LanguageAssistant = {} --: is_interface(LanguageAssistant)
function LanguageAssistant.open(text_to_open, on_language_assistant_open_result)
	--: is(text_to_open, TextToOpen)
	--: is(on_language_assistant_open_result, results.ResultCallback(OpenText))
	--: returns(results.Operation)
end
function LanguageAssistant.close(on_language_assistant_close_result)
	--: is(on_language_assistant_close_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end

-- Returns the content with those edits that are for this file, or nil and an error message if they overlap or are outside of the content.
function M.apply_file_edits(content, relative_path, file_edits)
	--: is(content, String); is(relative_path, String); is(file_edits, List(FileEdit))
	--: returns(Optional(String), Optional(String))
	local own_edits, index_by_edit = {}, {}
	--: is(own_edits, List(FileEdit)); is(index_by_edit, Map(FileEdit, Number))
	for i, file_edit in ipairs(file_edits) do if file_edit.relative_path == relative_path then own_edits[#own_edits + 1], index_by_edit[file_edit] = file_edit, i end end
	table.sort(own_edits, function(first, second)
		if first.start_byte ~= second.start_byte then return first.start_byte < second.start_byte end
		if first.end_byte ~= second.end_byte then return first.end_byte < second.end_byte end
		return (index_by_edit[first] or 0) < (index_by_edit[second] or 0)
	end)
	local parts, copied_byte_count = {}, 0
	--: is(parts, List(String))
	for _, file_edit in ipairs(own_edits) do
		if file_edit.start_byte < copied_byte_count then return nil, "two of these edits overlap" end
		if file_edit.end_byte > #content or file_edit.end_byte < file_edit.start_byte then return nil, "a change is about a place that isn't in this text" end
		parts[#parts + 1] = content:sub(copied_byte_count + 1, file_edit.start_byte)
		parts[#parts + 1] = file_edit.new_text
		copied_byte_count = file_edit.end_byte
	end
	return table.concat(parts) .. content:sub(copied_byte_count + 1), nil
end

M.TextProblem, M.OpenText, M.LanguageAssistant = TextProblem, OpenText, LanguageAssistant
M.language_assistant_interface_function_effects = {
	[TextProblem.list_fixes] = { changes_nothing_observable = true },
	[OpenText.replace_content] = { is_safe_to_repeat = true },
	[OpenText.apply_text_edits] = { is_safe_to_repeat = true },
	[OpenText.close] = { is_safe_to_repeat = true },
	[OpenText.complete] = { changes_nothing_observable = true },
	[OpenText.find_definitions] = { changes_nothing_observable = true },
	[OpenText.find_references] = { changes_nothing_observable = true },
	[OpenText.explain] = { changes_nothing_observable = true },
	[OpenText.rename] = { changes_nothing_observable = true },
	[LanguageAssistant.close] = { is_safe_to_repeat = true },
}
--: is(M.language_assistant_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
