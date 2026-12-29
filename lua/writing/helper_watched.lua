-- From lua/writing/helper.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local helper = require("writing.helper")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Completion.explanation", "Completion.label", "Fix.title", "NewText.content", "OpenText.change", "OpenText.content", "OpenText.explain", "Problem.message", "RelatedPlace.how_related", "Renaming.new_name", "SeenPlace.line_text", "SeenPlace.name_text", "TextChange.text", "TextEdit.text")
--: NewText = { name = String, content = watching.Content }
--: TextChange = { name = String, from_byte = Number, to_byte = Number, text = watching.Content }
--: TextEdit = { from_byte = Number, to_byte = Number, text = watching.Content }
--: SeenPlace = { line_number = Number, line_text = watching.Content, name_text = watching.Content }
--: TextPlace = { name = String, from_byte = Number, to_byte = Number, seen_place = Optional(SeenPlace) }
--: Fix = { title = watching.Content, changes = List(TextChange) }
--: RelatedPlace = { related_place = TextPlace, how_related = watching.Content }
--: Problem = { from_byte = Number, to_byte = Number, kind = helper.ProblemKind, message = watching.Content, related_places = Optional(List(RelatedPlace)), list_fixes = Function({ results.Told(List(helper.Fix)) }, { results.Running }) }
--: Completion = { label = watching.Content, explanation = Optional(watching.Content), changes = List(TextChange) }
--: Renaming = { at_byte = Number, new_name = watching.Content }
--: OpenText = { name = String, content = watching.Content, list_problems = Function({ results.Told(List(helper.Problem)) }, { results.Running }), change = Function({ results.Content(String), results.Told(helper.OpenText) }, { results.Running }), edit = Optional(Function({ List(helper.TextEdit), results.Told(helper.OpenText) }, { results.Running })), close = Function({ results.Told(results.Nothing) }, { results.Running }), complete = Optional(Function({ Number, results.Told(List(helper.Completion)) }, { results.Running })), find_definitions = Optional(Function({ Number, results.Told(List(helper.TextPlace)) }, { results.Running })), find_uses = Optional(Function({ Number, results.Told(List(helper.TextPlace)) }, { results.Running })), explain = Optional(Function({ Number, results.Told(results.Content(String)) }, { results.Running })), rename = Optional(Function({ helper.Renaming, results.Told(List(helper.TextChange)) }, { results.Running })) }
--: Problem_list_fixes = { does = "helper.Problem.list_fixes", on = Problem, result = Optional(results.Result(List(Fix))) }
--: OpenText_list_problems = { does = "helper.OpenText.list_problems", on = OpenText, result = Optional(results.Result(List(Problem))) }
--: OpenText_change = { does = "helper.OpenText.change", on = OpenText, given = watching.Content, result = Optional(results.Result(OpenText)) }
--: OpenText_edit = { does = "helper.OpenText.edit", on = OpenText, given = List(TextEdit), result = Optional(results.Result(OpenText)) }
--: OpenText_close = { does = "helper.OpenText.close", on = OpenText, result = Optional(results.Result(results.Nothing)) }
--: OpenText_complete = { does = "helper.OpenText.complete", on = OpenText, given = Number, result = Optional(results.Result(List(Completion))) }
--: OpenText_find_definitions = { does = "helper.OpenText.find_definitions", on = OpenText, given = Number, result = Optional(results.Result(List(TextPlace))) }
--: OpenText_find_uses = { does = "helper.OpenText.find_uses", on = OpenText, given = Number, result = Optional(results.Result(List(TextPlace))) }
--: OpenText_explain = { does = "helper.OpenText.explain", on = OpenText, given = Number, result = Optional(results.Result(watching.Content)) }
--: OpenText_rename = { does = "helper.OpenText.rename", on = OpenText, given = Renaming, result = Optional(results.Result(List(TextChange))) }
--: Helper_open = { does = "helper.Helper.open", on = helper.Helper, given = NewText, result = Optional(results.Result(OpenText)) }
--: Helper_close = { does = "helper.Helper.close", on = helper.Helper, result = Optional(results.Result(results.Nothing)) }
--: Call = OneOf(Problem_list_fixes, OpenText_list_problems, OpenText_change, OpenText_edit, OpenText_close, OpenText_complete, OpenText_find_definitions, OpenText_find_uses, OpenText_explain, OpenText_rename, Helper_open, Helper_close)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { Problem = Optional(Function({ Problem }, {})), OpenText = Optional(Function({ OpenText }, {})), Helper = Optional(Function({ helper.Helper }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Problem_originals = weak_map() --: is(Problem_originals, Map(helper.Problem, helper.Problem))
local OpenText_originals = weak_map() --: is(OpenText_originals, Map(helper.OpenText, helper.OpenText))
local Helper_originals = weak_map() --: is(Helper_originals, Map(helper.Helper, helper.Helper))
local Problem_whole = weak_map() --: is(Problem_whole, Map(Problem, helper.Problem))
local OpenText_whole = weak_map() --: is(OpenText_whole, Map(OpenText, helper.OpenText))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.NewText(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.NewText)
		local own = { name = value.name, content = watching.content(keeps(watcher, "NewText.content")).note(value.content) } --: is(own, NewText)
		return own
	end
	--: is_function(note, { helper.NewText }, { NewText })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewText, { Watcher }, { watching.Kind(helper.NewText, NewText) })
function texts.NewText(value)
	--: is(value, NewText)
	return watching.fields("NewText", watching.field("name", watching.quoted(value.name)) .. watching.field("content", watching.content_text(value.content)))
end

function kinds.TextChange(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.TextChange)
		local own = { name = value.name, from_byte = value.from_byte, to_byte = value.to_byte, text = watching.content(keeps(watcher, "TextChange.text")).note(value.text) } --: is(own, TextChange)
		return own
	end
	--: is_function(note, { helper.TextChange }, { TextChange })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextChange, { Watcher }, { watching.Kind(helper.TextChange, TextChange) })
function texts.TextChange(value)
	--: is(value, TextChange)
	return watching.fields("TextChange", watching.field("name", watching.quoted(value.name)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.TextEdit(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.TextEdit)
		local own = { from_byte = value.from_byte, to_byte = value.to_byte, text = watching.content(keeps(watcher, "TextEdit.text")).note(value.text) } --: is(own, TextEdit)
		return own
	end
	--: is_function(note, { helper.TextEdit }, { TextEdit })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextEdit, { Watcher }, { watching.Kind(helper.TextEdit, TextEdit) })
function texts.TextEdit(value)
	--: is(value, TextEdit)
	return watching.fields("TextEdit", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.SeenPlace(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.SeenPlace)
		local own = { line_number = value.line_number, line_text = watching.content(keeps(watcher, "SeenPlace.line_text")).note(value.line_text), name_text = watching.content(keeps(watcher, "SeenPlace.name_text")).note(value.name_text) } --: is(own, SeenPlace)
		return own
	end
	--: is_function(note, { helper.SeenPlace }, { SeenPlace })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.SeenPlace, { Watcher }, { watching.Kind(helper.SeenPlace, SeenPlace) })
function texts.SeenPlace(value)
	--: is(value, SeenPlace)
	return watching.fields("SeenPlace", watching.field("line_number", watching.number_text(value.line_number)) .. watching.field("line_text", watching.content_text(value.line_text)) .. watching.field("name_text", watching.content_text(value.name_text)))
end

function kinds.TextPlace(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.TextPlace)
		local own = { name = value.name, from_byte = value.from_byte, to_byte = value.to_byte, seen_place = watching.optional(kinds.SeenPlace(watcher)).note(value.seen_place) } --: is(own, TextPlace)
		return own
	end
	--: is_function(note, { helper.TextPlace }, { TextPlace })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextPlace, { Watcher }, { watching.Kind(helper.TextPlace, TextPlace) })
function texts.TextPlace(value)
	--: is(value, TextPlace)
	return watching.fields("TextPlace", watching.field("name", watching.quoted(value.name)) .. watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("seen_place", watching.optional_text(texts.SeenPlace)(value.seen_place)))
end

function kinds.Fix(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.Fix)
		local own = { title = watching.content(keeps(watcher, "Fix.title")).note(value.title), changes = watching.list(kinds.TextChange(watcher)).note(value.changes) } --: is(own, Fix)
		return own
	end
	--: is_function(note, { helper.Fix }, { Fix })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Fix, { Watcher }, { watching.Kind(helper.Fix, Fix) })
function texts.Fix(value)
	--: is(value, Fix)
	return watching.fields("Fix", watching.field("title", watching.content_text(value.title)) .. watching.field("changes", watching.list_text(texts.TextChange)(value.changes)))
end

function kinds.ProblemKind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ProblemKind, { Watcher }, { watching.Kind(helper.ProblemKind, helper.ProblemKind) })
function texts.ProblemKind(value)
	--: is(value, helper.ProblemKind)
	return watching.quoted(value)
end

function kinds.RelatedPlace(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.RelatedPlace)
		local own = { related_place = kinds.TextPlace(watcher).note(value.related_place), how_related = watching.content(keeps(watcher, "RelatedPlace.how_related")).note(value.how_related) } --: is(own, RelatedPlace)
		return own
	end
	--: is_function(note, { helper.RelatedPlace }, { RelatedPlace })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.RelatedPlace, { Watcher }, { watching.Kind(helper.RelatedPlace, RelatedPlace) })
function texts.RelatedPlace(value)
	--: is(value, RelatedPlace)
	return watching.fields("RelatedPlace", watching.field("related_place", texts.TextPlace(value.related_place)) .. watching.field("how_related", watching.content_text(value.how_related)))
end

function kinds.Problem(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.Problem)
		local own = { from_byte = value.from_byte, to_byte = value.to_byte, kind = value.kind, message = watching.content(keeps(watcher, "Problem.message")).note(value.message), related_places = watching.optional(watching.list(kinds.RelatedPlace(watcher))).note(value.related_places), list_fixes = value.list_fixes } --: is(own, Problem)
		if keeps(watcher, "Problem.message") and keeps(watcher, "RelatedPlace.how_related") and keeps(watcher, "SeenPlace.line_text") and keeps(watcher, "SeenPlace.name_text") then Problem_whole[own] = value end
		return own
	end
	--: is_function(note, { helper.Problem }, { Problem })
	local function unwrap(value)
		--: is(value, helper.Problem)
		return Problem_originals[value] or value
	end
	--: is_function(unwrap, { helper.Problem }, { helper.Problem })
	local function wrap(value)
		--: is(value, helper.Problem)
		local own_list_fixes = value.list_fixes
		local kept = {} --: is(kept, List(helper.Problem))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			from_byte = value.from_byte,
			to_byte = value.to_byte,
			kind = value.kind,
			message = value.message,
			related_places = value.related_places,
			list_fixes = watching.called(own_list_fixes, watching.list(kinds.Fix(watcher)), watcher.began, function(result)
				local call = { does = "helper.Problem.list_fixes", on = on(), result = result } --: is(call, Problem_list_fixes)
				return call
			end),
		} --: is(wrapped, helper.Problem)
		kept[1] = wrapped
		Problem_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { helper.Problem }, { helper.Problem })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Problem, { Watcher }, { watching.Kind(helper.Problem, Problem) })
function texts.Problem(value)
	--: is(value, Problem)
	return watching.fields("Problem", watching.field("from_byte", watching.number_text(value.from_byte)) .. watching.field("to_byte", watching.number_text(value.to_byte)) .. watching.field("kind", texts.ProblemKind(value.kind)) .. watching.field("message", watching.content_text(value.message)) .. watching.field("related_places", watching.optional_text(watching.list_text(texts.RelatedPlace))(value.related_places)))
end
function walks.Problem(value, visitor)
	--: is(value, Problem)
	--: is(visitor, Visitor)
	local take = visitor.Problem
	if take then take(value) end
end

function kinds.Completion(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.Completion)
		local own = { label = watching.content(keeps(watcher, "Completion.label")).note(value.label), explanation = watching.optional(watching.content(keeps(watcher, "Completion.explanation"))).note(value.explanation), changes = watching.list(kinds.TextChange(watcher)).note(value.changes) } --: is(own, Completion)
		return own
	end
	--: is_function(note, { helper.Completion }, { Completion })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Completion, { Watcher }, { watching.Kind(helper.Completion, Completion) })
function texts.Completion(value)
	--: is(value, Completion)
	return watching.fields("Completion", watching.field("label", watching.content_text(value.label)) .. watching.field("explanation", watching.optional_text(watching.content_text)(value.explanation)) .. watching.field("changes", watching.list_text(texts.TextChange)(value.changes)))
end

function kinds.Renaming(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.Renaming)
		local own = { at_byte = value.at_byte, new_name = watching.content(keeps(watcher, "Renaming.new_name")).note(value.new_name) } --: is(own, Renaming)
		return own
	end
	--: is_function(note, { helper.Renaming }, { Renaming })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Renaming, { Watcher }, { watching.Kind(helper.Renaming, Renaming) })
function texts.Renaming(value)
	--: is(value, Renaming)
	return watching.fields("Renaming", watching.field("at_byte", watching.number_text(value.at_byte)) .. watching.field("new_name", watching.content_text(value.new_name)))
end

function kinds.OpenText(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, helper.OpenText)
		local own = { name = value.name, content = watching.content(keeps(watcher, "OpenText.content")).note(value.content), list_problems = value.list_problems, change = value.change, edit = value.edit, close = value.close, complete = value.complete, find_definitions = value.find_definitions, find_uses = value.find_uses, explain = value.explain, rename = value.rename } --: is(own, OpenText)
		if keeps(watcher, "OpenText.content") then OpenText_whole[own] = value end
		return own
	end
	--: is_function(note, { helper.OpenText }, { OpenText })
	local function unwrap(value)
		--: is(value, helper.OpenText)
		return OpenText_originals[value] or value
	end
	--: is_function(unwrap, { helper.OpenText }, { helper.OpenText })
	local function wrap(value)
		--: is(value, helper.OpenText)
		local own_list_problems = value.list_problems
		local own_change = value.change
		local own_edit = value.edit
		local own_close = value.close
		local own_complete = value.complete
		local own_find_definitions = value.find_definitions
		local own_find_uses = value.find_uses
		local own_explain = value.explain
		local own_rename = value.rename
		local kept = {} --: is(kept, List(helper.OpenText))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			name = value.name,
			content = value.content,
			list_problems = watching.called(own_list_problems, watching.list(kinds.Problem(watcher)), watcher.began, function(result)
				local call = { does = "helper.OpenText.list_problems", on = on(), result = result } --: is(call, OpenText_list_problems)
				return call
			end),
			change = function(given, told)
			local given_noted = watching.content(keeps(watcher, "OpenText.change")).note(given)
			return watching.called(function(own_told) return own_change(watching.content(keeps(watcher, "OpenText.change")).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "helper.OpenText.change", on = on(), given = given_noted, result = result } --: is(call, OpenText_change)
				return call
			end)(told)
		end,
			edit = own_edit and function(given, told)
			local given_noted = watching.list(kinds.TextEdit(watcher)).note(given)
			return watching.called(function(own_told) return own_edit(watching.list(kinds.TextEdit(watcher)).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "helper.OpenText.edit", on = on(), given = given_noted, result = result } --: is(call, OpenText_edit)
				return call
			end)(told)
		end or nil,
			close = watching.called(own_close, watching.nothing, watcher.began, function(result)
				local call = { does = "helper.OpenText.close", on = on(), result = result } --: is(call, OpenText_close)
				return call
			end),
			complete = own_complete and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_complete(watching.number.unwrap(given), own_told) end, watching.list(kinds.Completion(watcher)), watcher.began, function(result)
				local call = { does = "helper.OpenText.complete", on = on(), given = given_noted, result = result } --: is(call, OpenText_complete)
				return call
			end)(told)
		end or nil,
			find_definitions = own_find_definitions and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_find_definitions(watching.number.unwrap(given), own_told) end, watching.list(kinds.TextPlace(watcher)), watcher.began, function(result)
				local call = { does = "helper.OpenText.find_definitions", on = on(), given = given_noted, result = result } --: is(call, OpenText_find_definitions)
				return call
			end)(told)
		end or nil,
			find_uses = own_find_uses and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_find_uses(watching.number.unwrap(given), own_told) end, watching.list(kinds.TextPlace(watcher)), watcher.began, function(result)
				local call = { does = "helper.OpenText.find_uses", on = on(), given = given_noted, result = result } --: is(call, OpenText_find_uses)
				return call
			end)(told)
		end or nil,
			explain = own_explain and function(given, told)
			local given_noted = watching.number.note(given)
			return watching.called(function(own_told) return own_explain(watching.number.unwrap(given), own_told) end, watching.content(keeps(watcher, "OpenText.explain")), watcher.began, function(result)
				local call = { does = "helper.OpenText.explain", on = on(), given = given_noted, result = result } --: is(call, OpenText_explain)
				return call
			end)(told)
		end or nil,
			rename = own_rename and function(given, told)
			local given_noted = kinds.Renaming(watcher).note(given)
			return watching.called(function(own_told) return own_rename(kinds.Renaming(watcher).unwrap(given), own_told) end, watching.list(kinds.TextChange(watcher)), watcher.began, function(result)
				local call = { does = "helper.OpenText.rename", on = on(), given = given_noted, result = result } --: is(call, OpenText_rename)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, helper.OpenText)
		kept[1] = wrapped
		OpenText_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { helper.OpenText }, { helper.OpenText })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.OpenText, { Watcher }, { watching.Kind(helper.OpenText, OpenText) })
function texts.OpenText(value)
	--: is(value, OpenText)
	return watching.fields("OpenText", watching.field("name", watching.quoted(value.name)) .. watching.field("content", watching.content_text(value.content)))
end
function walks.OpenText(value, visitor)
	--: is(value, OpenText)
	--: is(visitor, Visitor)
	local take = visitor.OpenText
	if take then take(value) end
end

function kinds.Helper(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, helper.Helper)
		return Helper_originals[value] or value
	end
	--: is_function(unwrap, { helper.Helper }, { helper.Helper })
	local function wrap(value)
		--: is(value, helper.Helper)
		local own_open = value.open
		local own_close = value.close
		local kept = {} --: is(kept, List(helper.Helper))
		local function on() return kept[1] or value end
		local wrapped = {
			open = function(given, told)
			local given_noted = kinds.NewText(watcher).note(given)
			return watching.called(function(own_told) return own_open(kinds.NewText(watcher).unwrap(given), own_told) end, kinds.OpenText(watcher), watcher.began, function(result)
				local call = { does = "helper.Helper.open", on = on(), given = given_noted, result = result } --: is(call, Helper_open)
				return call
			end)(told)
		end,
			close = watching.called(own_close, watching.nothing, watcher.began, function(result)
				local call = { does = "helper.Helper.close", on = on(), result = result } --: is(call, Helper_close)
				return call
			end),
		} --: is(wrapped, helper.Helper)
		kept[1] = wrapped
		Helper_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { helper.Helper }, { helper.Helper })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Helper, { Watcher }, { watching.Kind(helper.Helper, helper.Helper) })
function texts.Helper(_)
	--: is(_, helper.Helper)
	return "Helper"
end
function walks.Helper(value, visitor)
	--: is(value, helper.Helper)
	--: is(visitor, Visitor)
	local take = visitor.Helper
	if take then take(value) end
end

function M.Problem(value, watcher)
	--: is(value, helper.Problem)
	--: is(watcher, Watcher)
	return kinds.Problem(watcher).wrap(value)
end
--: is_function(M.Problem, { helper.Problem, Watcher }, { helper.Problem })

function M.OpenText(value, watcher)
	--: is(value, helper.OpenText)
	--: is(watcher, Watcher)
	return kinds.OpenText(watcher).wrap(value)
end
--: is_function(M.OpenText, { helper.OpenText, Watcher }, { helper.OpenText })

function M.Helper(value, watcher)
	--: is(value, helper.Helper)
	--: is(watcher, Watcher)
	return kinds.Helper(watcher).wrap(value)
end
--: is_function(M.Helper, { helper.Helper, Watcher }, { helper.Helper })

function M.whole_Problem(value)
	--: is(value, Problem)
	return Problem_whole[value]
end
--: is_function(M.whole_Problem, { Problem }, { Optional(helper.Problem) })

function M.whole_OpenText(value)
	--: is(value, OpenText)
	return OpenText_whole[value]
end
--: is_function(M.whole_OpenText, { OpenText }, { Optional(helper.OpenText) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "helper.Problem.list_fixes" then
		walks.Problem(call.on, visitor)
	elseif call.does == "helper.OpenText.list_problems" then
		walks.OpenText(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Problem))(call.result, visitor)
	elseif call.does == "helper.OpenText.change" then
		walks.OpenText(call.on, visitor)
		watching.walk_result(walks.OpenText)(call.result, visitor)
	elseif call.does == "helper.OpenText.edit" then
		walks.OpenText(call.on, visitor)
		watching.walk_result(walks.OpenText)(call.result, visitor)
	elseif call.does == "helper.OpenText.close" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "helper.OpenText.complete" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "helper.OpenText.find_definitions" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "helper.OpenText.find_uses" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "helper.OpenText.explain" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "helper.OpenText.rename" then
		walks.OpenText(call.on, visitor)
	elseif call.does == "helper.Helper.open" then
		walks.Helper(call.on, visitor)
		watching.walk_result(walks.OpenText)(call.result, visitor)
	else
		walks.Helper(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "helper.Problem.list_fixes" then
		return texts.Problem(call.on) .. ": list_fixes()" .. watching.result_text(watching.list_text(texts.Fix))(call.result)
	elseif call.does == "helper.OpenText.list_problems" then
		return texts.OpenText(call.on) .. ": list_problems()" .. watching.result_text(watching.list_text(texts.Problem))(call.result)
	elseif call.does == "helper.OpenText.change" then
		return texts.OpenText(call.on) .. ": change(" .. watching.content_text(call.given) .. ")" .. watching.result_text(texts.OpenText)(call.result)
	elseif call.does == "helper.OpenText.edit" then
		return texts.OpenText(call.on) .. ": edit(" .. watching.list_text(texts.TextEdit)(call.given) .. ")" .. watching.result_text(texts.OpenText)(call.result)
	elseif call.does == "helper.OpenText.close" then
		return texts.OpenText(call.on) .. ": close()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "helper.OpenText.complete" then
		return texts.OpenText(call.on) .. ": complete(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.list_text(texts.Completion))(call.result)
	elseif call.does == "helper.OpenText.find_definitions" then
		return texts.OpenText(call.on) .. ": find_definitions(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.list_text(texts.TextPlace))(call.result)
	elseif call.does == "helper.OpenText.find_uses" then
		return texts.OpenText(call.on) .. ": find_uses(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.list_text(texts.TextPlace))(call.result)
	elseif call.does == "helper.OpenText.explain" then
		return texts.OpenText(call.on) .. ": explain(" .. watching.number_text(call.given) .. ")" .. watching.result_text(watching.content_text)(call.result)
	elseif call.does == "helper.OpenText.rename" then
		return texts.OpenText(call.on) .. ": rename(" .. texts.Renaming(call.given) .. ")" .. watching.result_text(watching.list_text(texts.TextChange))(call.result)
	elseif call.does == "helper.Helper.open" then
		return texts.Helper(call.on) .. ": open(" .. texts.NewText(call.given) .. ")" .. watching.result_text(texts.OpenText)(call.result)
	else
		return texts.Helper(call.on) .. ": close()" .. watching.result_text(watching.nothing_text)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
