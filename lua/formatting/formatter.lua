-- Formats Lua source code in a style (formatting.style).
--
-- The result is always the same program: it's parsed again, and its syntax tree, annotations, comments and bytecode are compared with the
-- original. Formatting it a second time also has to change nothing.
local comparing = require("formatting.same_program")
local edits = require("text.source_edits")
local layout = require("formatting.layout")
local places = require("formatting.grammar_positions")
local programs = require("formatting.flat_syntax_tree")
local spelling = require("formatting.spelling")
local styles = require("formatting.style")

local M = {}

-- compile_to_bytecode(source): Returns LuaJIT's bytecode without line numbers and names, or nil and an error message.
--: FormatterOptions = { syntax_tree_reader = programs.SyntaxTreeReader, compile_to_bytecode = Function({ String }, { Optional(String), Optional(String) }) }
-- list_edits(source): Returns the edits that format it, in the order of the text, and the formatted text. As they are separate, an editor
-- can keep the selection. Returns nil and an error message if the source can't be formatted.
--: Formatter = { list_edits = Function({ String }, { Optional(List(edits.Edit)), String }) }

-- One respelling can make another one possible. The formatter gives up after this many rounds.
local MAX_RESPELLING_ROUNDS = 8

-- Returns nil and the faults of the style if it has any.
function M.create_formatter(options, style)
	--: is(options, FormatterOptions); is(style, styles.Style)
	--: returns(Optional(Formatter), List(styles.StyleFault))
	local grammar, read_syntax_tree = options.syntax_tree_reader.grammar, options.syntax_tree_reader.read
	local faults = styles.find_faults(style, places.create_style_questions(grammar, spelling.ANSWERS_BY_CHOICE))
	if #faults > 0 then return nil, faults end
	local token_kinds = programs.token_kinds_by_name(grammar)
	local lay_out, respell = layout.compile_layout(style, grammar, places.get_allowed_gaps(), spelling.layout_options_from_style(style)), spelling.compile_spelling(style, grammar)

	-- Returns the edits and the formatted text, or nil and an error message. syntax_tree: That of `source`.
	local function format(source, syntax_tree)
		--: is(source, String); is(syntax_tree, programs.FlatSyntaxTree)
		--: returns(Optional(List(edits.Edit)), String)
		local current_tree = syntax_tree
		local combined_edits, text = {}, source --: is(combined_edits, List(edits.Edit))
		for round = 1, MAX_RESPELLING_ROUNDS + 1 do
			local spelling_edits = respell(current_tree)
			if #spelling_edits == 0 then break end
			if round > MAX_RESPELLING_ROUNDS then return nil, "its spellings don't come to an end" end
			local composed_edits, respelled_text = edits.compose(source, combined_edits, spelling_edits), edits.apply(text, spelling_edits)
			if not composed_edits or not respelled_text then return nil, "the edits of its spellings overlap" end
			combined_edits, text = composed_edits, respelled_text
			local next_tree, syntax_error = read_syntax_tree(text, false)
			if not next_tree then return nil, "respelled, it can't be read: " .. (syntax_error and syntax_error.message or "") end
			current_tree = next_tree
		end
		local gap_edits, problems = lay_out(current_tree)
		if #problems > 0 then return nil, table.concat(problems, "; ") end
		if #gap_edits == 0 then return combined_edits, text end
		local composed_edits, formatted_text = edits.compose(source, combined_edits, gap_edits), edits.apply(text, gap_edits)
		if not composed_edits or not formatted_text then return nil, "the edits of its gaps overlap" end
		return composed_edits, formatted_text
	end

	local function difference(source, formatted_source, tree, formatted_tree)
		--: is(source, String); is(formatted_source, String); is(tree, programs.FlatSyntaxTree); is(formatted_tree, programs.FlatSyntaxTree)
		--: returns(Optional(String))
		local tree_difference = comparing.find_difference(tree, formatted_tree, token_kinds)
		if tree_difference then return tree_difference end
		local bytecode, error_message = options.compile_to_bytecode(source)
		local formatted_bytecode, formatted_error_message = options.compile_to_bytecode(formatted_source)
		if not bytecode or not formatted_bytecode then return "LuaJIT doesn't compile it: " .. (error_message or formatted_error_message or "") end
		if bytecode ~= formatted_bytecode then return "its bytecode would be another one" end
		return nil
	end

	return { list_edits = function(source)
		--: is(source, String)
		local tree, syntax_error = read_syntax_tree(source, true)
		if not tree then return nil, "it can't be read: " .. (syntax_error and syntax_error.message or "") end
		local edits_to_apply, formatted_source = format(source, tree)
		if not edits_to_apply or formatted_source == source then return edits_to_apply, formatted_source end
		local formatted_tree = read_syntax_tree(formatted_source, true)
		if not formatted_tree then return nil, "formatted, it couldn't be read any more" end
		local difference_message = difference(source, formatted_source, tree, formatted_tree)
		if difference_message then return nil, "formatted, " .. difference_message end
		local edits_of_second_run, second_result = format(formatted_source, formatted_tree)
		if not edits_of_second_run or second_result ~= formatted_source then return nil, "formatting it twice would change it twice" end
		return edits_to_apply, formatted_source
	end }, {}
end

return M
