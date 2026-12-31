-- From lua/writing/language_assistant.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local language_assistant = require("writing.language_assistant")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Completion.explanation", "Completion.label", "Fix.title", "NewText.content", "OpenText.change", "OpenText.content", "OpenText.explain", "Problem.message", "RelatedPlace.how_related", "Renaming.new_name", "SeenPlace.line_text", "SeenPlace.name_text", "TextChange.text", "TextEdit.text")
--: NewText = { name = String, content = call_observer.ObservedContent }
--: TextChange = { name = String, from_byte = Number, to_byte = Number, text = call_observer.ObservedContent }
--: TextEdit = { from_byte = Number, to_byte = Number, text = call_observer.ObservedContent }
--: SeenPlace = { line_number = Number, line_text = call_observer.ObservedContent, name_text = call_observer.ObservedContent }
--: TextPlace = { name = String, from_byte = Number, to_byte = Number, source_excerpt = Optional(SeenPlace) }
--: Fix = { title = call_observer.ObservedContent, changes = List(TextChange) }
--: RelatedPlace = { related_place = TextPlace, how_related = call_observer.ObservedContent }
--: Problem = { from_byte = Number, to_byte = Number, diagnostic_severity = language_assistant.ProblemKind, message = call_observer.ObservedContent, related_places = Optional(List(RelatedPlace)), list_fixes = Function({ results.ResultCallback(List(language_assistant.Fix)) }, { results.Operation }) }
--: Completion = { label = call_observer.ObservedContent, explanation = Optional(call_observer.ObservedContent), changes = List(TextChange) }
--: Renaming = { at_byte = Number, new_name = call_observer.ObservedContent }
--: OpenText = { name = String, content = call_observer.ObservedContent, list_problems = Function({ results.ResultCallback(List(language_assistant.Problem)) }, { results.Operation }), change = Function({ results.Content(String), results.ResultCallback(language_assistant.OpenText) }, { results.Operation }), edit = Optional(Function({ List(language_assistant.TextEdit), results.ResultCallback(language_assistant.OpenText) }, { results.Operation })), close = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }), complete = Optional(Function({ Number, results.ResultCallback(List(language_assistant.Completion)) }, { results.Operation })), find_definitions = Optional(Function({ Number, results.ResultCallback(List(language_assistant.TextPlace)) }, { results.Operation })), find_uses = Optional(Function({ Number, results.ResultCallback(List(language_assistant.TextPlace)) }, { results.Operation })), explain = Optional(Function({ Number, results.ResultCallback(results.Content(String)) }, { results.Operation })), rename = Optional(Function({ language_assistant.Renaming, results.ResultCallback(List(language_assistant.TextChange)) }, { results.Operation })) }
--: Problem_list_fixes = { does = "language_assistant.Problem.list_fixes", on = Problem, result = Optional(results.Result(List(Fix))) }
--: OpenText_list_problems = { does = "language_assistant.OpenText.list_problems", on = OpenText, result = Optional(results.Result(List(Problem))) }
--: OpenText_change = { does = "language_assistant.OpenText.change", on = OpenText, given = call_observer.ObservedContent, result = Optional(results.Result(OpenText)) }
--: OpenText_edit = { does = "language_assistant.OpenText.edit", on = OpenText, given = List(TextEdit), result = Optional(results.Result(OpenText)) }
--: OpenText_close = { does = "language_assistant.OpenText.close", on = OpenText, result = Optional(results.Result(results.NoValue)) }
--: OpenText_complete = { does = "language_assistant.OpenText.complete", on = OpenText, given = Number, result = Optional(results.Result(List(Completion))) }
--: OpenText_find_definitions = { does = "language_assistant.OpenText.find_definitions", on = OpenText, given = Number, result = Optional(results.Result(List(TextPlace))) }
--: OpenText_find_uses = { does = "language_assistant.OpenText.find_uses", on = OpenText, given = Number, result = Optional(results.Result(List(TextPlace))) }
--: OpenText_explain = { does = "language_assistant.OpenText.explain", on = OpenText, given = Number, result = Optional(results.Result(call_observer.ObservedContent)) }
--: OpenText_rename = { does = "language_assistant.OpenText.rename", on = OpenText, given = Renaming, result = Optional(results.Result(List(TextChange))) }
--: LanguageAssistant_open = { does = "language_assistant.LanguageAssistant.open", on = language_assistant.LanguageAssistant, given = NewText, result = Optional(results.Result(OpenText)) }
--: LanguageAssistant_close = { does = "language_assistant.LanguageAssistant.close", on = language_assistant.LanguageAssistant, result = Optional(results.Result(results.NoValue)) }
--: Call = OneOf(Problem_list_fixes, OpenText_list_problems, OpenText_change, OpenText_edit, OpenText_close, OpenText_complete, OpenText_find_definitions, OpenText_find_uses, OpenText_explain, OpenText_rename, LanguageAssistant_open, LanguageAssistant_close)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Problem = Optional(Function({ Problem }, {})), OpenText = Optional(Function({ OpenText }, {})), LanguageAssistant = Optional(Function({ language_assistant.LanguageAssistant }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Problem_originals = weak_map() --: is(Problem_originals, Map(language_assistant.Problem, language_assistant.Problem))
local OpenText_originals = weak_map() --: is(OpenText_originals, Map(language_assistant.OpenText, language_assistant.OpenText))
local LanguageAssistant_originals = weak_map() --: is(LanguageAssistant_originals, Map(language_assistant.LanguageAssistant, language_assistant.LanguageAssistant))
local Problem_whole = weak_map() --: is(Problem_whole, Map(Problem, language_assistant.Problem))
local OpenText_whole = weak_map() --: is(OpenText_whole, Map(OpenText, language_assistant.OpenText))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.NewText(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.NewText, NewText))
	local function create_observed_value(value)
		--: is(value, language_assistant.NewText)
		--: returns(NewText)
		local own = { name = value.name, content = call_observer.create_content_wrapper(keeps(watcher, "NewText.content")).create_observed_value(value.content) } --: is(own, NewText)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewText(value)
	--: is(value, NewText)
	--: returns(String)
	return call_observer.format_record("NewText", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
end

function kinds.TextChange(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.TextChange, TextChange))
	local function create_observed_value(value)
		--: is(value, language_assistant.TextChange)
		--: returns(TextChange)
		local own = { name = value.name, from_byte = value.from_byte, to_byte = value.to_byte, text = call_observer.create_content_wrapper(keeps(watcher, "TextChange.text")).create_observed_value(value.text) } --: is(own, TextChange)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextChange(value)
	--: is(value, TextChange)
	--: returns(String)
	return call_observer.format_record("TextChange", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.TextEdit(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.TextEdit, TextEdit))
	local function create_observed_value(value)
		--: is(value, language_assistant.TextEdit)
		--: returns(TextEdit)
		local own = { from_byte = value.from_byte, to_byte = value.to_byte, text = call_observer.create_content_wrapper(keeps(watcher, "TextEdit.text")).create_observed_value(value.text) } --: is(own, TextEdit)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextEdit(value)
	--: is(value, TextEdit)
	--: returns(String)
	return call_observer.format_record("TextEdit", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.SeenPlace(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.SeenPlace, SeenPlace))
	local function create_observed_value(value)
		--: is(value, language_assistant.SeenPlace)
		--: returns(SeenPlace)
		local own = { line_number = value.line_number, line_text = call_observer.create_content_wrapper(keeps(watcher, "SeenPlace.line_text")).create_observed_value(value.line_text), name_text = call_observer.create_content_wrapper(keeps(watcher, "SeenPlace.name_text")).create_observed_value(value.name_text) } --: is(own, SeenPlace)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.SeenPlace(value)
	--: is(value, SeenPlace)
	--: returns(String)
	return call_observer.format_record("SeenPlace", call_observer.format_field("line_number", call_observer.text_from_number(value.line_number)) .. call_observer.format_field("line_text", call_observer.text_from_content(value.line_text)) .. call_observer.format_field("name_text", call_observer.text_from_content(value.name_text)))
end

function kinds.TextPlace(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.TextPlace, TextPlace))
	local function create_observed_value(value)
		--: is(value, language_assistant.TextPlace)
		--: returns(TextPlace)
		local own = { name = value.name, from_byte = value.from_byte, to_byte = value.to_byte, source_excerpt = call_observer.create_optional_wrapper(kinds.SeenPlace(watcher)).create_observed_value(value.source_excerpt) } --: is(own, TextPlace)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.TextPlace(value)
	--: is(value, TextPlace)
	--: returns(String)
	return call_observer.format_record("TextPlace", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("source_excerpt", call_observer.create_optional_formatter(texts.SeenPlace)(value.source_excerpt)))
end

function kinds.Fix(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.Fix, Fix))
	local function create_observed_value(value)
		--: is(value, language_assistant.Fix)
		--: returns(Fix)
		local own = { title = call_observer.create_content_wrapper(keeps(watcher, "Fix.title")).create_observed_value(value.title), changes = call_observer.create_list_wrapper(kinds.TextChange(watcher)).create_observed_value(value.changes) } --: is(own, Fix)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Fix(value)
	--: is(value, Fix)
	--: returns(String)
	return call_observer.format_record("Fix", call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("changes", call_observer.create_list_formatter(texts.TextChange)(value.changes)))
end

function kinds.ProblemKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.ProblemKind, language_assistant.ProblemKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ProblemKind(value)
	--: is(value, language_assistant.ProblemKind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.RelatedPlace(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.RelatedPlace, RelatedPlace))
	local function create_observed_value(value)
		--: is(value, language_assistant.RelatedPlace)
		--: returns(RelatedPlace)
		local own = { related_place = kinds.TextPlace(watcher).create_observed_value(value.related_place), how_related = call_observer.create_content_wrapper(keeps(watcher, "RelatedPlace.how_related")).create_observed_value(value.how_related) } --: is(own, RelatedPlace)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.RelatedPlace(value)
	--: is(value, RelatedPlace)
	--: returns(String)
	return call_observer.format_record("RelatedPlace", call_observer.format_field("related_place", texts.TextPlace(value.related_place)) .. call_observer.format_field("how_related", call_observer.text_from_content(value.how_related)))
end

function kinds.Problem(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.Problem, Problem))
	local function create_observed_value(value)
		--: is(value, language_assistant.Problem)
		--: returns(Problem)
		local own = { from_byte = value.from_byte, to_byte = value.to_byte, diagnostic_severity = value.diagnostic_severity, message = call_observer.create_content_wrapper(keeps(watcher, "Problem.message")).create_observed_value(value.message), related_places = call_observer.create_optional_wrapper(call_observer.create_list_wrapper(kinds.RelatedPlace(watcher))).create_observed_value(value.related_places), list_fixes = value.list_fixes } --: is(own, Problem)
		if keeps(watcher, "Problem.message") and keeps(watcher, "RelatedPlace.how_related") and keeps(watcher, "SeenPlace.line_text") and keeps(watcher, "SeenPlace.name_text") then Problem_whole[own] = value end
		return own
	end
	local function unwrap(value)
		--: is(value, language_assistant.Problem)
		--: returns(language_assistant.Problem)
		return Problem_originals[value] or value
	end
	local function wrap(value)
		--: is(value, language_assistant.Problem)
		--: returns(language_assistant.Problem)
		local own_list_fixes = value.list_fixes
		local kept = {} --: is(kept, List(language_assistant.Problem))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			diagnostic_severity = value.diagnostic_severity,
			message = value.message,
			related_places = value.related_places,
			list_fixes = call_observer.wrap_async_function(own_list_fixes, call_observer.create_list_wrapper(kinds.Fix(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.Problem.list_fixes", on = on(), result = result } --: is(call, Problem_list_fixes)
				return call
			end),
		} --: is(wrapped, language_assistant.Problem)
		kept[1] = wrapped
		Problem_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = create_observed_value }
end
function texts.Problem(value)
	--: is(value, Problem)
	--: returns(String)
	return call_observer.format_record("Problem", call_observer.format_field("from_byte", call_observer.text_from_number(value.from_byte)) .. call_observer.format_field("to_byte", call_observer.text_from_number(value.to_byte)) .. call_observer.format_field("diagnostic_severity", texts.ProblemKind(value.diagnostic_severity)) .. call_observer.format_field("message", call_observer.text_from_content(value.message)) .. call_observer.format_field("related_places", call_observer.create_optional_formatter(call_observer.create_list_formatter(texts.RelatedPlace))(value.related_places)))
end
function walks.Problem(value, visitor)
	--: is(value, Problem)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Problem
	if take then take(value) end
end

function kinds.Completion(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.Completion, Completion))
	local function create_observed_value(value)
		--: is(value, language_assistant.Completion)
		--: returns(Completion)
		local own = { label = call_observer.create_content_wrapper(keeps(watcher, "Completion.label")).create_observed_value(value.label), explanation = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Completion.explanation"))).create_observed_value(value.explanation), changes = call_observer.create_list_wrapper(kinds.TextChange(watcher)).create_observed_value(value.changes) } --: is(own, Completion)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Completion(value)
	--: is(value, Completion)
	--: returns(String)
	return call_observer.format_record("Completion", call_observer.format_field("label", call_observer.text_from_content(value.label)) .. call_observer.format_field("explanation", call_observer.create_optional_formatter(call_observer.text_from_content)(value.explanation)) .. call_observer.format_field("changes", call_observer.create_list_formatter(texts.TextChange)(value.changes)))
end

function kinds.Renaming(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.Renaming, Renaming))
	local function create_observed_value(value)
		--: is(value, language_assistant.Renaming)
		--: returns(Renaming)
		local own = { at_byte = value.at_byte, new_name = call_observer.create_content_wrapper(keeps(watcher, "Renaming.new_name")).create_observed_value(value.new_name) } --: is(own, Renaming)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Renaming(value)
	--: is(value, Renaming)
	--: returns(String)
	return call_observer.format_record("Renaming", call_observer.format_field("at_byte", call_observer.text_from_number(value.at_byte)) .. call_observer.format_field("new_name", call_observer.text_from_content(value.new_name)))
end

function kinds.OpenText(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(language_assistant.OpenText, OpenText))
	local function create_observed_value(value)
		--: is(value, language_assistant.OpenText)
		--: returns(OpenText)
		local own = { name = value.name, content = call_observer.create_content_wrapper(keeps(watcher, "OpenText.content")).create_observed_value(value.content), list_problems = value.list_problems, change = value.change, edit = value.edit, close = value.close, complete = value.complete, find_definitions = value.find_definitions, find_uses = value.find_uses, explain = value.explain, rename = value.rename } --: is(own, OpenText)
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
		local own_change = value.change
		local own_edit = value.edit
		local own_close = value.close
		local own_complete = value.complete
		local own_find_definitions = value.find_definitions
		local own_find_uses = value.find_uses
		local own_explain = value.explain
		local own_rename = value.rename
		local kept = {} --: is(kept, List(language_assistant.OpenText))
		local function on() return create_observed_value(kept[1] or value) end
		local wrapped = {
			name = value.name,
			content = value.content,
			list_problems = call_observer.wrap_async_function(own_list_problems, call_observer.create_list_wrapper(kinds.Problem(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.list_problems", on = on(), result = result } --: is(call, OpenText_list_problems)
				return call
			end),
			change = function(given, told)
			local given_noted = call_observer.create_content_wrapper(keeps(watcher, "OpenText.change")).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change(call_observer.create_content_wrapper(keeps(watcher, "OpenText.change")).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.change", on = on(), given = given_noted, result = result } --: is(call, OpenText_change)
				return call
			end)(told)
		end,
			edit = own_edit and function(given, told)
			local given_noted = call_observer.create_list_wrapper(kinds.TextEdit(watcher)).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_edit(call_observer.create_list_wrapper(kinds.TextEdit(watcher)).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.edit", on = on(), given = given_noted, result = result } --: is(call, OpenText_edit)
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
			return call_observer.wrap_async_function(function(own_told) return own_find_definitions(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.TextPlace(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.find_definitions", on = on(), given = given_noted, result = result } --: is(call, OpenText_find_definitions)
				return call
			end)(told)
		end or nil,
			find_uses = own_find_uses and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_find_uses(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.TextPlace(watcher)), watcher.began, function(result)
				local call = { does = "language_assistant.OpenText.find_uses", on = on(), given = given_noted, result = result } --: is(call, OpenText_find_uses)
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
			local given_noted = kinds.Renaming(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(kinds.Renaming(watcher).unwrap(given), own_told) end, call_observer.create_list_wrapper(kinds.TextChange(watcher)), watcher.began, function(result)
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
	return call_observer.format_record("OpenText", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)))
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
			local given_noted = kinds.NewText(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open(kinds.NewText(watcher).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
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

function M.Problem(value, watcher)
	--: is(value, language_assistant.Problem)
	--: is(watcher, Watcher)
	--: returns(language_assistant.Problem)
	return kinds.Problem(watcher).wrap(value)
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

function M.whole_Problem(value)
	--: is(value, Problem)
	--: returns(Optional(language_assistant.Problem))
	return Problem_whole[value]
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
	if call.does == "language_assistant.Problem.list_fixes" then
		walks.Problem(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.list_problems" then
		walks.OpenText(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Problem))(call.result, visitor)
	elseif call.does == "language_assistant.OpenText.change" then
		walks.OpenText(call.on, visitor)
		call_observer.walk_result(walks.OpenText)(call.result, visitor)
	elseif call.does == "language_assistant.OpenText.edit" then
		walks.OpenText(call.on, visitor)
		call_observer.walk_result(walks.OpenText)(call.result, visitor)
	elseif call.does == "language_assistant.OpenText.close" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.complete" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.find_definitions" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "language_assistant.OpenText.find_uses" then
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
	if call.does == "language_assistant.Problem.list_fixes" then
		return texts.Problem(call.on) .. ": list_fixes()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Fix))(call.result)
	elseif call.does == "language_assistant.OpenText.list_problems" then
		return texts.OpenText(call.on) .. ": list_problems()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Problem))(call.result)
	elseif call.does == "language_assistant.OpenText.change" then
		return texts.OpenText(call.on) .. ": change(" .. call_observer.text_from_content(call.given) .. ")" .. call_observer.create_result_formatter(texts.OpenText)(call.result)
	elseif call.does == "language_assistant.OpenText.edit" then
		return texts.OpenText(call.on) .. ": edit(" .. call_observer.create_list_formatter(texts.TextEdit)(call.given) .. ")" .. call_observer.create_result_formatter(texts.OpenText)(call.result)
	elseif call.does == "language_assistant.OpenText.close" then
		return texts.OpenText(call.on) .. ": close()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "language_assistant.OpenText.complete" then
		return texts.OpenText(call.on) .. ": complete(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Completion))(call.result)
	elseif call.does == "language_assistant.OpenText.find_definitions" then
		return texts.OpenText(call.on) .. ": find_definitions(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.TextPlace))(call.result)
	elseif call.does == "language_assistant.OpenText.find_uses" then
		return texts.OpenText(call.on) .. ": find_uses(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.TextPlace))(call.result)
	elseif call.does == "language_assistant.OpenText.explain" then
		return texts.OpenText(call.on) .. ": explain(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_content)(call.result)
	elseif call.does == "language_assistant.OpenText.rename" then
		return texts.OpenText(call.on) .. ": rename(" .. texts.Renaming(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.TextChange))(call.result)
	elseif call.does == "language_assistant.LanguageAssistant.open" then
		return texts.LanguageAssistant(call.on) .. ": open(" .. texts.NewText(call.given) .. ")" .. call_observer.create_result_formatter(texts.OpenText)(call.result)
	else
		return texts.LanguageAssistant(call.on) .. ": close()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
