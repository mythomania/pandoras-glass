-- The definitions and headings of a text, for an outline. They are captures of separate tree-sitter queries (data/languages/*/outline.scm),
-- and the highlight name is the type of the definition: "function", "method", "heading". Parts in other languages aren't included.
local syntax_highlighter = require("writing.syntax_highlighter")
local languages = require("writing.languages")

local M = {}

-- A type without a label is shown under the name of its capture.
local LABELS = { ["function"] = "Function", method = "Method", constructor = "Constructor", property = "Property", macro = "Macro", class = "Class", struct = "Struct", union = "Union", enum = "Enum", interface = "Interface",
	protocol = "Protocol", trait = "Trait", extension = "Extension", implementation = "Implementation", object = "Object", type = "Type", namespace = "Namespace", module = "Module", heading = "Heading", section = "Section",
	rule = "Rule", table = "Table", view = "View" } --: is(LABELS, Map(String, String))

-- Returns the languages that have an outline query, with that query in place of the ones for highlighting. Create a separate
-- tree-sitter highlighter for them.
function M.list_outline_languages(known_languages)
	--: is(known_languages, List(languages.Language))
	--: returns(List(languages.Language))
	local outline_languages = {} --: is(outline_languages, List(languages.Language))
	for _, language in ipairs(known_languages) do
		local grammar = language.grammar
		local query = grammar and grammar.outline_query_path
		if grammar and query then
			outline_languages[#outline_languages + 1] = { name = language.name, display_name = language.display_name, file_extensions = language.file_extensions, file_names = language.file_names, interpreter_names = language.interpreter_names, aliases = language.aliases, line_comment_marker = language.line_comment_marker, block_comment_markers = language.block_comment_markers,
				grammar = { library_path = grammar.library_path, function_name = grammar.function_name, highlight_query_paths = { query }, first_pattern_wins = false, injection_query_path = "", commonly_injected_languages = {}, is_shipped = grammar.is_shipped }, is_hidden = language.is_hidden, is_template = language.is_template, block_words = language.block_words }
		end
	end
	return outline_languages
end

-- byte_count: The size of the text. callback: Called once, later, with the definitions in the order of the text. It isn't called if the
-- text can't be parsed. Returns a function that cancels the request, or nil if the language has no outline.
function M.request_outline(highlighter, language_name, text, byte_count, callback)
	--: is(highlighter, syntax_highlighter.SyntaxHighlighter); is(language_name, String); is(text, String); is(byte_count, Number); is(callback, Function({ List(syntax_highlighter.HighlightedRange) }, {}))
	--: returns(Optional(Function({}, {})))
	local session = highlighter.open_session(language_name, function(max_byte_count) return byte_count <= max_byte_count and text or nil end, nil)
	if not session then return nil end
	local is_over = false
	local function stop()
		--: returns()
		if is_over then return end
		is_over = true
		session.close()
	end
	session.request_highlights(0, byte_count, function(ranges)
		--: is(ranges, List(syntax_highlighter.HighlightedRange))
		if is_over then return end
		stop()
		callback(ranges)
	end)
	return stop
end

-- Returns the name of this type of definition for the user.
function M.get_definition_type_label(name)
	--: is(name, String)
	--: returns(String)
	return LABELS[name] or name
end

return M
