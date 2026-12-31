-- From lua/writing/language_assistant.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local language_assistant = require("writing.language_assistant")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Completion.explanation", "Completion.label", "FileEdit.new_text", "OpenText.content", "OpenText.explain", "OpenText.replace_content", "ProblemFix.title", "RelatedLocation.relation_description", "RenameRequest.new_name", "SourceExcerpt.line_text", "SourceExcerpt.name_text", "TextEdit.new_text", "TextProblem.message", "TextToOpen.content")
--: TextToOpen = { relative_path = String, content = call_observer.ObservedContent }
--: FileEdit = { relative_path = String, start_byte = Number, end_byte = Number, new_text = call_observer.ObservedContent }
--: TextEdit = { start_byte = Number, end_byte = Number, new_text = call_observer.ObservedContent }
--: SourceExcerpt = { line_number = Number, line_text = call_observer.ObservedContent, name_text = call_observer.ObservedContent }
--: FileTextRange = { relative_path = String, start_byte = Number, end_byte = Number, source_excerpt = Optional(SourceExcerpt) }
--: ProblemFix = { title = call_observer.ObservedContent, file_edits = List(FileEdit) }
--: RelatedLocation = { related_location = FileTextRange, relation_description = call_observer.ObservedContent }
--: TextProblem = { start_byte = Number, end_byte = Number, diagnostic_severity = language_assistant.DiagnosticSeverity, message = call_observer.ObservedContent, related_locations = Optional(List(RelatedLocation)), list_fixes = Function({ results.ResultCallback(List(language_assistant.ProblemFix)) }, { results.Operation }) }
--: Completion = { label = call_observer.ObservedContent, explanation = Optional(call_observer.ObservedContent), file_edits = List(FileEdit) }
--: RenameRequest = { byte_offset = Number, new_name = call_observer.ObservedContent }
--: OpenText = { relative_path = String, content = call_observer.ObservedContent, list_problems = Function({ results.ResultCallback(List(language_assistant.TextProblem)) }, { results.Operation }), replace_content = Function({ results.Content(String), results.ResultCallback(language_assistant.OpenText) }, { results.Operation }), apply_text_edits = Optional(Function({ List(language_assistant.TextEdit), results.ResultCallback(language_assistant.OpenText) }, { results.Operation })), close = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }), complete = Optional(Function({ Number, results.ResultCallback(List(language_assistant.Completion)) }, { results.Operation })), find_definitions = Optional(Function({ Number, results.ResultCallback(List(language_assistant.FileTextRange)) }, { results.Operation })), find_references = Optional(Function({ Number, results.ResultCallback(List(language_assistant.FileTextRange)) }, { results.Operation })), explain = Optional(Function({ Number, results.ResultCallback(results.Content(String)) }, { results.Operation })), rename = Optional(Function({ language_assistant.RenameRequest, results.ResultCallback(List(language_assistant.FileEdit)) }, { results.Operation })) }
--: TextProblem_list_fixes = { does = "language_assistant.TextProblem.list_fixes", on = TextProblem, result = Optional(results.Result(List(ProblemFix))) }
--: OpenText_list_problems = { does = "language_assistant.OpenText.list_problems", on = OpenText, result = Optional(results.Result(List(TextProblem))) }
--: OpenText_replace_content = { does = "language_assistant.OpenText.replace_content", on = OpenText, given = call_observer.ObservedContent, result = Optional(results.Result(OpenText)) }
--: OpenText_apply_text_edits = { does = "language_assistant.OpenText.apply_text_edits", on = OpenText, given = List(TextEdit), result = Optional(results.Result(OpenText)) }
--: OpenText_close = { does = "language_assistant.OpenText.close", on = OpenText, result = Optional(results.Result(results.NoValue)) }
--: OpenText_complete = { does = "language_assistant.OpenText.complete", on = OpenText, given = Number, result = Optional(results.Result(List(Completion))) }
--: OpenText_find_definitions = { does = "language_assistant.OpenText.find_definitions", on = OpenText, given = Number, result = Optional(results.Result(List(FileTextRange))) }
--: OpenText_find_references = { does = "language_assistant.OpenText.find_references", on = OpenText, given = Number, result = Optional(results.Result(List(FileTextRange))) }
--: OpenText_explain = { does = "language_assistant.OpenText.explain", on = OpenText, given = Number, result = Optional(results.Result(call_observer.ObservedContent)) }
--: OpenText_rename = { does = "language_assistant.OpenText.rename", on = OpenText, given = RenameRequest, result = Optional(results.Result(List(FileEdit))) }
--: LanguageAssistant_open = { does = "language_assistant.LanguageAssistant.open", on = language_assistant.LanguageAssistant, given = TextToOpen, result = Optional(results.Result(OpenText)) }
--: LanguageAssistant_close = { does = "language_assistant.LanguageAssistant.close", on = language_assistant.LanguageAssistant, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(TextProblem_list_fixes, OpenText_list_problems, OpenText_replace_content, OpenText_apply_text_edits, OpenText_close, OpenText_complete, OpenText_find_definitions, OpenText_find_references, OpenText_explain, OpenText_rename, LanguageAssistant_open, LanguageAssistant_close)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { TextProblem = Optional(Function({ TextProblem }, {})), OpenText = Optional(Function({ OpenText }, {})), LanguageAssistant = Optional(Function({ language_assistant.LanguageAssistant }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local TextProblem_originals = weak_map() --: is(TextProblem_originals, Map(language_assistant.TextProblem, language_assistant.TextProblem))
local OpenText_originals = weak_map() --: is(OpenText_originals, Map(language_assistant.OpenText, language_assistant.OpenText))
local LanguageAssistant_originals = weak_map() --: is(LanguageAssistant_originals, Map(language_assistant.LanguageAssistant, language_assistant.LanguageAssistant))
local TextProblem_whole = weak_map() --: is(TextProblem_whole, Map(TextProblem, language_assistant.TextProblem))
local OpenText_whole = weak_map() --: is(OpenText_whole, Map(OpenText, language_assistant.OpenText))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.TextToOpen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.TextToOpen, TextToOpen))
	local function create_observed_value(value)
		--: is(value, language_assistant.TextToOpen)
		--: returns(TextToOpen)
		local own = { relative_path = value.relative_path, content = call_observer.create_content_wrapper(keeps(watcher, "TextToOpen.content")).create_observed_value(value.content) } --: is(own, TextToOpen)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextToOpen(value)
	--: is(value, TextToOpen)
	--: returns(String)
	return call_observer.format_record("TextToOpen", call_observer.format_field("relative_path", call_observer.quote_text(value.relative_path)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.FileEdit(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.FileEdit, FileEdit))
	local function create_observed_value(value)
		--: is(value, language_assistant.FileEdit)
		--: returns(FileEdit)
		local own = { relative_path = value.relative_path, start_byte = value.start_byte, end_byte = value.end_byte, new_text = call_observer.create_content_wrapper(keeps(watcher, "FileEdit.new_text")).create_observed_value(value.new_text) } --: is(own, FileEdit)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FileEdit(value)
	--: is(value, FileEdit)
	--: returns(String)
	return call_observer.format_record("FileEdit", call_observer.format_field("relative_path", call_observer.quote_text(value.relative_path)) .. call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("new_text", call_observer.text_from_content(value.new_text)))
end

function kinds.TextEdit(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.TextEdit, TextEdit))
	local function create_observed_value(value)
		--: is(value, language_assistant.TextEdit)
		--: returns(TextEdit)
		local own = { start_byte = value.start_byte, end_byte = value.end_byte, new_text = call_observer.create_content_wrapper(keeps(watcher, "TextEdit.new_text")).create_observed_value(value.new_text) } --: is(own, TextEdit)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextEdit(value)
	--: is(value, TextEdit)
	--: returns(String)
	return call_observer.format_record("TextEdit", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("new_text", call_observer.text_from_content(value.new_text)))
end

function kinds.SourceExcerpt(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.SourceExcerpt, SourceExcerpt))
	local function create_observed_value(value)
		--: is(value, language_assistant.SourceExcerpt)
		--: returns(SourceExcerpt)
		local own = { line_number = value.line_number, line_text = call_observer.create_content_wrapper(keeps(watcher, "SourceExcerpt.line_text")).create_observed_value(value.line_text), name_text = call_observer.create_content_wrapper(keeps(watcher, "SourceExcerpt.name_text")).create_observed_value(value.name_text) } --: is(own, SourceExcerpt)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SourceExcerpt(value)
	--: is(value, SourceExcerpt)
	--: returns(String)
	return call_observer.format_record("SourceExcerpt", call_observer.format_field("line_number", call_observer.text_from_number(value.line_number)) .. call_observer.format_field("line_text", call_observer.text_from_content(value.line_text)) .. call_observer.format_field("name_text", call_observer.text_from_content(value.name_text)))
end

function kinds.FileTextRange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.FileTextRange, FileTextRange))
	local function create_observed_value(value)
		--: is(value, language_assistant.FileTextRange)
		--: returns(FileTextRange)
		local own = { relative_path = value.relative_path, start_byte = value.start_byte, end_byte = value.end_byte, source_excerpt = call_observer.create_optional_wrapper(kinds.SourceExcerpt(watcher)).create_observed_value(value.source_excerpt) } --: is(own, FileTextRange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FileTextRange(value)
	--: is(value, FileTextRange)
	--: returns(String)
	return call_observer.format_record("FileTextRange", call_observer.format_field("relative_path", call_observer.quote_text(value.relative_path)) .. call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("source_excerpt", call_observer.create_optional_formatter(texts.SourceExcerpt)(value.source_excerpt)))
end

function kinds.ProblemFix(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.ProblemFix, ProblemFix))
	local function create_observed_value(value)
		--: is(value, language_assistant.ProblemFix)
		--: returns(ProblemFix)
		local own = { title = call_observer.create_content_wrapper(keeps(watcher, "ProblemFix.title")).create_observed_value(value.title), file_edits = call_observer.create_list_wrapper(kinds.FileEdit(watcher)).create_observed_value(value.file_edits) } --: is(own, ProblemFix)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ProblemFix(value)
	--: is(value, ProblemFix)
	--: returns(String)
	return call_observer.format_record("ProblemFix", call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("file_edits", call_observer.create_list_formatter(texts.FileEdit)(value.file_edits)))
end

function kinds.DiagnosticSeverity(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.DiagnosticSeverity, language_assistant.DiagnosticSeverity))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DiagnosticSeverity(value)
	--: is(value, language_assistant.DiagnosticSeverity)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.RelatedLocation(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.RelatedLocation, RelatedLocation))
	local function create_observed_value(value)
		--: is(value, language_assistant.RelatedLocation)
		--: returns(RelatedLocation)
		local own = { related_location = kinds.FileTextRange(watcher).create_observed_value(value.related_location), relation_description = call_observer.create_content_wrapper(keeps(watcher, "RelatedLocation.relation_description")).create_observed_value(value.relation_description) } --: is(own, RelatedLocation)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RelatedLocation(value)
	--: is(value, RelatedLocation)
	--: returns(String)
	return call_observer.format_record("RelatedLocation", call_observer.format_field("related_location", texts.FileTextRange(value.related_location)) .. call_observer.format_field("relation_description", call_observer.text_from_content(value.relation_description)))
end

function kinds.TextProblem(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.TextProblem, TextProblem))
	local function create_observed_value(value)
		--: is(value, language_assistant.TextProblem)
		--: returns(TextProblem)
		local own = { start_byte = value.start_byte, end_byte = value.end_byte, diagnostic_severity = value.diagnostic_severity, message = call_observer.create_content_wrapper(keeps(watcher, "TextProblem.message")).create_observed_value(value.message), related_locations = call_observer.create_optional_wrapper(call_observer.create_list_wrapper(kinds.RelatedLocation(watcher))).create_observed_value(value.related_locations), list_fixes = value.list_fixes } --: is(own, TextProblem)
		if keeps(watcher, "RelatedLocation.relation_description") and keeps(watcher, "SourceExcerpt.line_text") and keeps(watcher, "SourceExcerpt.name_text") and keeps(watcher, "TextProblem.message") then TextProblem_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, language_assistant.TextProblem)
		--: returns(language_assistant.TextProblem)
		return TextProblem_originals[value] or value
	end
	local function wrap(value)
		--: is(value, language_assistant.TextProblem)
		--: returns(language_assistant.TextProblem)
		local own_list_fixes = value.list_fixes
		local kept = {} --: is(kept, List(language_assistant.TextProblem))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			start_byte = value.start_byte,
			end_byte = value.end_byte,
			diagnostic_severity = value.diagnostic_severity,
			message = value.message,
			related_locations = value.related_locations,
			list_fixes = call_observer.wrap_async_function(own_list_fixes, call_observer.create_list_wrapper(kinds.ProblemFix(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.TextProblem.list_fixes", on = on(), result = result } --: is(call, TextProblem_list_fixes)
				return call
			end),
		} --: is(wrapped, language_assistant.TextProblem)
		kept[1] = wrapped
		TextProblem_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.TextProblem(value)
	--: is(value, TextProblem)
	--: returns(String)
	return call_observer.format_record("TextProblem", call_observer.format_field("start_byte", call_observer.text_from_number(value.start_byte)) .. call_observer.format_field("end_byte", call_observer.text_from_number(value.end_byte)) .. call_observer.format_field("diagnostic_severity", texts.DiagnosticSeverity(value.diagnostic_severity)) .. call_observer.format_field("message", call_observer.text_from_content(value.message)) .. call_observer.format_field("related_locations", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.RelatedLocation))(value.related_locations)))
end
function walks.TextProblem(value, visitor)
	--: is(value, TextProblem)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.TextProblem
	if take then take(value) end
end

function kinds.Completion(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.Completion, Completion))
	local function create_observed_value(value)
		--: is(value, language_assistant.Completion)
		--: returns(Completion)
		local own = { label = call_observer.create_content_wrapper(keeps(watcher, "Completion.label")).create_observed_value(value.label), explanation = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Completion.explanation"))).create_observed_value(value.explanation), file_edits = call_observer.create_list_wrapper(kinds.FileEdit(watcher)).create_observed_value(value.file_edits) } --: is(own, Completion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Completion(value)
	--: is(value, Completion)
	--: returns(String)
	return call_observer.format_record("Completion", call_observer.format_field("label", call_observer.text_from_content(value.label)) .. call_observer.format_field("explanation", call_observer.create_optional_formatter(call_observer.text_from_content)(value.explanation)) .. call_observer.format_field("file_edits", call_observer.create_list_formatter(texts.FileEdit)(value.file_edits)))
end

function kinds.RenameRequest(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.RenameRequest, RenameRequest))
	local function create_observed_value(value)
		--: is(value, language_assistant.RenameRequest)
		--: returns(RenameRequest)
		local own = { byte_offset = value.byte_offset, new_name = call_observer.create_content_wrapper(keeps(watcher, "RenameRequest.new_name")).create_observed_value(value.new_name) } --: is(own, RenameRequest)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RenameRequest(value)
	--: is(value, RenameRequest)
	--: returns(String)
	return call_observer.format_record("RenameRequest", call_observer.format_field("byte_offset", call_observer.text_from_number(value.byte_offset)) .. call_observer.format_field("new_name", call_observer.text_from_content(value.new_name)))
end

function kinds.OpenText(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.OpenText, OpenText))
	local function create_observed_value(value)
		--: is(value, language_assistant.OpenText)
		--: returns(OpenText)
		local own = { relative_path = value.relative_path, content = call_observer.create_content_wrapper(keeps(watcher, "OpenText.content")).create_observed_value(value.content), list_problems = value.list_problems, replace_content = value.replace_content, apply_text_edits = value.apply_text_edits, close = value.close, complete = value.complete, find_definitions = value.find_definitions, find_references = value.find_references, explain = value.explain, rename = value.rename } --: is(own, OpenText)
		if keeps(watcher, "OpenText.content") then OpenText_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, language_assistant.OpenText)
		--: returns(language_assistant.OpenText)
		return OpenText_originals[value] or value
	end
	local function wrap(value)
		--: is(value, language_assistant.OpenText)
		--: returns(language_assistant.OpenText)
		local own_list_problems = value.list_problems
		local own_replace_content = value.replace_content
		local own_apply_text_edits = value.apply_text_edits
		local own_close = value.close
		local own_complete = value.complete
		local own_find_definitions = value.find_definitions
		local own_find_references = value.find_references
		local own_explain = value.explain
		local own_rename = value.rename
		local kept = {} --: is(kept, List(language_assistant.OpenText))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			relative_path = value.relative_path,
			content = value.content,
			list_problems = call_observer.wrap_async_function(own_list_problems, call_observer.create_list_wrapper(kinds.TextProblem(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.list_problems", on = on(), result = result } --: is(call, OpenText_list_problems)
				return call
			end),
			replace_content = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "OpenText.replace_content")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_replace_content(call_observer.create_content_wrapper(keeps(watcher, "OpenText.replace_content")).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.replace_content", on = on(), given = given_noted, result = result } --: is(call, OpenText_replace_content)
				return call
			end)(told)
		end,
			apply_text_edits = own_apply_text_edits and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.TextEdit(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_apply_text_edits(call_observer.create_list_wrapper(kinds.TextEdit(watcher)).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.apply_text_edits", on = on(), given = given_noted, result = result } --: is(call, OpenText_apply_text_edits)
				return call
			end)(told)
		end or nil,
			close = call_observer.wrap_async_function(own_close, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.close", on = on(), result = result } --: is(call, OpenText_close)
				return call
			end),
			complete = own_complete and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_complete(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.Completion(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.complete", on = on(), given = given_noted, result = result } --: is(call, OpenText_complete)
				return call
			end)(told)
		end or nil,
			find_definitions = own_find_definitions and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_definitions(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.FileTextRange(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.find_definitions", on = on(), given = given_noted, result = result } --: is(call, OpenText_find_definitions)
				return call
			end)(told)
		end or nil,
			find_references = own_find_references and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_references(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.FileTextRange(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.find_references", on = on(), given = given_noted, result = result } --: is(call, OpenText_find_references)
				return call
			end)(told)
		end or nil,
			explain = own_explain and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_explain(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.create_content_wrapper(keeps(watcher, "OpenText.explain")), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.explain", on = on(), given = given_noted, result = result } --: is(call, OpenText_explain)
				return call
			end)(told)
		end or nil,
			rename = own_rename and function(given, told)
			local given_noted = kinds.RenameRequest(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(kinds.RenameRequest(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.FileEdit(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.rename", on = on(), given = given_noted, result = result } --: is(call, OpenText_rename)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, language_assistant.OpenText)
		kept[1] = wrapped
		OpenText_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.OpenText(value)
	--: is(value, OpenText)
	--: returns(String)
	return call_observer.format_record("OpenText", call_observer.format_field("relative_path", call_observer.quote_text(value.relative_path)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end
function walks.OpenText(value, visitor)
	--: is(value, OpenText)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.OpenText
	if take then take(value) end
end

function kinds.LanguageAssistant(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.LanguageAssistant, language_assistant.LanguageAssistant))
	local function unwrap(value)
		--: is(value, language_assistant.LanguageAssistant)
		--: returns(language_assistant.LanguageAssistant)
		return LanguageAssistant_originals[value] or value
	end
	local function wrap(value)
		--: is(value, language_assistant.LanguageAssistant)
		--: returns(language_assistant.LanguageAssistant)
		local own_open = value.open
		local own_close = value.close
		local kept = {} --: is(kept, List(language_assistant.LanguageAssistant))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kinds.TextToOpen(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open(kinds.TextToOpen(watcher).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "language_assistant.LanguageAssistant.open", on = on(), given = given_noted, result = result } --: is(call, LanguageAssistant_open)
				return call
			end)(told)
		end,
			close = call_observer.wrap_async_function(own_close, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "language_assistant.LanguageAssistant.close", on = on(), result = result } --: is(call, LanguageAssistant_close)
				return call
			end),
		} --: is(wrapped, language_assistant.LanguageAssistant)
		kept[1] = wrapped
		LanguageAssistant_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.LanguageAssistant(_)
	--: is(_, language_assistant.LanguageAssistant)
	--: returns(String)
	return "LanguageAssistant"
end
function walks.LanguageAssistant(value, visitor)
	--: is(value, language_assistant.LanguageAssistant)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.LanguageAssistant
	if take then take(value) end
end

function M.TextProblem(value, watcher)
	--: is(value, language_assistant.TextProblem)
	--: is(watcher, Watcher)
	--: returns(language_assistant.TextProblem)
	return kinds.TextProblem(watcher).wrap(value)
end

function M.OpenText(value, watcher)
	--: is(value, language_assistant.OpenText)
	--: is(watcher, Watcher)
	--: returns(language_assistant.OpenText)
	return kinds.OpenText(watcher).wrap(value)
end

function M.LanguageAssistant(value, watcher)
	--: is(value, language_assistant.LanguageAssistant)
	--: is(watcher, Watcher)
	--: returns(language_assistant.LanguageAssistant)
	return kinds.LanguageAssistant(watcher).wrap(value)
end

function M.whole_TextProblem(value)
	--: is(value, TextProblem)
	--: returns(Optional(language_assistant.TextProblem))
	return TextProblem_whole[value]
end

function M.whole_OpenText(value)
	--: is(value, OpenText)
	--: returns(Optional(language_assistant.OpenText))
	return OpenText_whole[value]
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "language_assistant.TextProblem.list_fixes" then
		walks.TextProblem(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.list_problems" then
		walks.OpenText(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.TextProblem))(call.result, visitor)
	elseif call.does == "language_assistant.OpenText.replace_content" then
		walks.OpenText(call.on, visitor)
		call_observer.walk_result(walks.OpenText)(call.result, visitor)
	elseif call.does == "language_assistant.OpenText.apply_text_edits" then
		walks.OpenText(call.on, visitor)
		call_observer.walk_result(walks.OpenText)(call.result, visitor)
	elseif call.does == "language_assistant.OpenText.close" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.complete" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.find_definitions" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.find_references" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.explain" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.rename" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.LanguageAssistant.open" then
		walks.LanguageAssistant(call.on, visitor)
		call_observer.walk_result(walks.OpenText)(call.result, visitor)
	else
		walks.LanguageAssistant(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "language_assistant.TextProblem.list_fixes" then
		return texts.TextProblem(call.on) .. ": list_fixes()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.ProblemFix))(call.result)
	elseif call.does == "language_assistant.OpenText.list_problems" then
		return texts.OpenText(call.on) .. ": list_problems()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.TextProblem))(call.result)
	elseif call.does == "language_assistant.OpenText.replace_content" then
		return texts.OpenText(call.on) .. ": replace_content(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.OpenText)(call.result)
	elseif call.does == "language_assistant.OpenText.apply_text_edits" then
		return texts.OpenText(call.on) .. ": apply_text_edits(" .. call_observer.create_list_formatter(texts.TextEdit)(call.given) .. ")" .. call_observer.create_result_formatter(texts.OpenText)(call.result)
	elseif call.does == "language_assistant.OpenText.close" then
		return texts.OpenText(call.on) .. ": close()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "language_assistant.OpenText.complete" then
		return texts.OpenText(call.on) .. ": complete(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Completion))(call.result)
	elseif call.does == "language_assistant.OpenText.find_definitions" then
		return texts.OpenText(call.on) .. ": find_definitions(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.FileTextRange))(call.result)
	elseif call.does == "language_assistant.OpenText.find_references" then
		return texts.OpenText(call.on) .. ": find_references(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.FileTextRange))(call.result)
	elseif call.does == "language_assistant.OpenText.explain" then
		return texts.OpenText(call.on) .. ": explain(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "language_assistant.OpenText.rename" then
		return texts.OpenText(call.on) .. ": rename(" .. texts.RenameRequest(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.FileEdit))(call.result)
	elseif call.does == "language_assistant.LanguageAssistant.open" then
		return texts.LanguageAssistant(call.on) .. ": open(" .. texts.TextToOpen(call.given) .. ")" .. call_observer.create_result_formatter(texts.OpenText)(call.result)
	else
		return texts.LanguageAssistant(call.on) .. ": close()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
