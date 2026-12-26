-- What a text defines, for a list to go to: functions, classes, headings. By the grammars that color it, with other queries (data/languages/*/outline.scm), whose captures are the names of
-- the definitions, called by their kind: "function", "method", "heading". Parts in other languages aren't looked at.
--
--   outlines.languages(all, kind) -> those of these languages that have such a query, for a writing.tree_colors of its own. kind: files.on_disk's
--   outlines.read(colorer, name, text, bytes, told): bytes: its size. told(marks) later, once, in the order of the text; never if the text can't be read. Returns what stops it, or nil if nothing is known about the language
--   outlines.label(name) -> what people call this kind
local colorers = require("writing.colorer")
local languages = require("writing.languages")

local M = {}

-- One that isn't here is shown as its query calls it.
local LABELS = { ["function"] = "Function", method = "Method", constructor = "Constructor", property = "Property", macro = "Macro", class = "Class", struct = "Struct", union = "Union", enum = "Enum", interface = "Interface",
	protocol = "Protocol", trait = "Trait", extension = "Extension", implementation = "Implementation", object = "Object", type = "Type", namespace = "Namespace", module = "Module", heading = "Heading", section = "Section",
	rule = "Rule", table = "Table", view = "View" } --: is(LABELS, Map(String, String))

function M.languages(all, kind)
	--: is(all, List(languages.Language)); is(kind, Function({ String }, { Optional(String) }))
	local out = {} --: is(out, List(languages.Language))
	for _, one in ipairs(all) do
		local grammar = one.grammar
		local query = grammar and grammar.outline
		if grammar and query and kind(query) == "file" then
			out[#out + 1] = { name = one.name, label = one.label, endings = one.endings, files = one.files, programs = one.programs, also = one.also, line = one.line, around = one.around,
				grammar = { file = grammar.file, symbol = grammar.symbol, queries = { query }, first_wins = false, inner = "", within = {}, is_shipped = grammar.is_shipped }, is_hidden = one.is_hidden, is_template = one.is_template, blocks = one.blocks }
		end
	end
	return out
end
--: is_function(M.languages, { List(languages.Language), Function({ String }, { Optional(String) }) }, { List(languages.Language) })

function M.read(colorer, name, text, bytes, told)
	--: is(colorer, colorers.Colorer); is(name, String); is(text, String); is(bytes, Number); is(told, Function({ List(colorers.Mark) }, {}))
	local colored = colorer.open(name, function(most) return bytes <= most and text or nil end, nil)
	if not colored then return nil end
	local is_over = false
	local function stop()
		if is_over then return end
		is_over = true
		colored.close()
	end
	--: is_function(stop, {}, {})
	colored.ask(0, bytes, function(marks)
		--: is(marks, List(colorers.Mark))
		if is_over then return end
		stop()
		told(marks)
	end)
	return stop
end
--: is_function(M.read, { colorers.Colorer, String, String, Number, Function({ List(colorers.Mark) }, {}) }, { Optional(Function({}, {})) })

function M.label(name)
	--: is(name, String)
	return LABELS[name] or name
end
--: is_function(M.label, { String }, { String })

return M
