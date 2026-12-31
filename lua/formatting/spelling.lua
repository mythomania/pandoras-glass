-- The choices between several spellings of the same program, such as `and` and `&&`, and the edits that write a program in the spellings of
-- a style. lua/annotated_lua/places.lua looks for choices that are missing here.
local edits = require("text.source_edits")
local layout = require("formatting.layout")
local programs = require("formatting.flat_syntax_tree")
local styles = require("formatting.style")

local M = {}

-- The answers that a style can give to each choice. "keep" leaves everything as the author wrote it.
M.ANSWERS_BY_CHOICE = {
	["and"] = { "and", "&&", "keep" },
	["or"] = { "or", "||", "keep" },
	["not"] = { "not", "!", "keep" },
	unequal = { "~=", "!=", "keep" },
	-- LuaJIT accepts `+==` as well as `+=`.
	["compound assignment"] = { "=", "keep" },
	-- "needed": Only where a statement that begins with "(" would continue the previous one.
	semicolons = { "needed", "always", "keep" },
	-- "on one line": Only between two statements on the same line.
	["annotation semicolons"] = { "needed", "always", "on one line", "keep" },
	["table separators"] = { ",", ";", "keep" },
	["last separator"] = { "none", "always", "on lines", "keep" },
	-- "double" and "single": Unless the string contains that quote.
	strings = { "double", "single", "keep" },
	-- Of `[[a]]`. "for escapes": Only where quotes would need a backslash, or the text has several lines.
	["long strings"] = { "for escapes", "keep" },
	-- "upper digits": Hexadecimal digits and the suffixes LL and ULL are in upper case, and all else is in lower case.
	numbers = { "lower", "upper digits", "keep" },
	-- Of `f("a")` and `f({})`.
	["sole argument"] = { "parentheses", "bare", "keep" },
	-- "names": `a.b` and `{ b = 1 }`. "brackets": `a["b"]` and `{ ["b"] = 1 }`.
	keys = { "names", "brackets", "keep" },
	-- "arrow": Where the body only returns one value, and what follows the function would not become a part of that value.
	["short functions"] = { "arrow", "function", "keep" },
	["lone parameter"] = { "bare", "bars", "keep" },
	["no parameters"] = { "||", "| |", "keep" },
	["ends of comments"] = { "trimmed", "keep" },
	["byte order mark"] = { "none", "keep" },
	["line end"] = { "line feed", "carriage return and line feed" },
	indentation = { "tab", "1 space", "2 spaces", "3 spaces", "4 spaces", "8 spaces" },
	["annotation indentation"] = { "tab", "1 space", "2 spaces", "3 spaces", "4 spaces", "8 spaces" },
	["tab width"] = { "2", "3", "4", "8" },
}
--: is(M.ANSWERS_BY_CHOICE, Map(String, List(String)))

local NOWHERE = { inside = "", after = "", before = "" } --: is(NOWHERE, styles.GrammarPosition)
local function get_answer(style, choice)
	--: is(style, styles.Style); is(choice, String)
	--: returns(String)
	local first = styles.list_answer_cases(styles.find_answers(style, choice, NOWHERE, styles.create_tie_numbers()))[1]
	return first and first.answer or "keep"
end

function M.layout_options_from_style(style)
	--: is(style, styles.Style)
	--: returns(layout.LayoutOptions)
	local function get_indentation_unit(choice)
		--: is(choice, String)
		--: returns(String)
		local text = get_answer(style, choice)
		return text == "tab" and "\t" or (" "):rep(tonumber(text:match("^%d+")) or 0)
	end
	return {
		indentation_unit = get_indentation_unit("indentation"), annotation_indentation_unit = get_indentation_unit("annotation indentation"), tab_width = tonumber(get_answer(style, "tab width")) or 4,
		line_end = get_answer(style, "line end") == "line feed" and "\n" or "\r\n", last_separator = get_answer(style, "last separator"), separator_mark = get_answer(style, "table separators") == ";" and ";" or ",", has_semicolons_within_annotation_lines = get_answer(style, "annotation semicolons") == "on one line",
	}
end

local function lowercase_number(text, has_upper_digits)
	--: is(text, String); is(has_upper_digits, Boolean)
	--: returns(String)
	text = text:lower()
	if not has_upper_digits then return text end
	local digits, rest = text:match("^0x([%x_.]*)(.*)$")
	local suffix = rest or text:match("[ul]*$") or ""
	local lowercase_suffix = suffix:find("^[ul]+$") and suffix:upper() or suffix
	if digits then return "0x" .. digits:upper() .. lowercase_suffix end
	return text:sub(1, #text - #suffix) .. lowercase_suffix
end

-- Returns nil if the string already has these quotes or contains one.
local function change_quotes(text, quote)
	--: is(text, String); is(quote, String)
	--: returns(Optional(String))
	local old_quote, content = text:sub(1, 1), text:sub(2, -2)
	if old_quote == quote or content:find(quote, 1, true) then return nil end
	content = content:gsub("\\(.)", function(letter) return letter == old_quote and letter or "\\" .. letter end)
	return quote .. content .. quote
end

-- Returns a function that lists the edits for a syntax tree. The result may have to be parsed and respelled again, until there are no more
-- edits. Only tokens change. The gaps are left to formatting.layout.
function M.compile_spelling(style, grammar)
	--: is(style, styles.Style); is(grammar, programs.Grammar)
	--: returns(Function({ programs.FlatSyntaxTree }, { List(edits.Edit) }))
	local token_kinds_by_name, node_kinds_by_name, fields_by_name = programs.token_kinds_by_name(grammar), {}, {} --: is(node_kinds_by_name, Map(String, Number)); is(fields_by_name, Map(String, Number))
	for number, name in ipairs(grammar.node_kind_names) do node_kinds_by_name[name] = number end
	for number, name in ipairs(grammar.field_names) do fields_by_name[name] = #grammar.token_names + number end
	local function get_token_kind(name)
		--: is(name, String)
		--: returns(Number)
		return token_kinds_by_name[name] or 0
	end
	local function get_node_kind(name)
		--: is(name, String)
		--: returns(Number)
		return node_kinds_by_name[name] or 0
	end
	local function get_field(name)
		--: is(name, String)
		--: returns(Number)
		return fields_by_name[name] or 0
	end
	local WHITESPACE, MARKER, COMMENT, LONG_COMMENT = get_token_kind("whitespace"), get_token_kind("annotation_line"), get_token_kind("comment"), get_token_kind("long_comment")
	local OPENED, CLOSED, END = get_token_kind("annotation"), get_token_kind("annotation_end"), get_token_kind("end_of_source")
	local STRING, LONG_STRING, NUMBER, MARK = get_token_kind("string"), get_token_kind("long_string"), get_token_kind("number"), get_token_kind("byte_order_mark")
	local OPEN, CLOSE, OPEN_BRACKET, CLOSE_BRACKET = get_token_kind("("), get_token_kind(")"), get_token_kind("["), get_token_kind("]")
	local COMMA, SEMICOLON, PERIOD, SAFE, BAR, BARS, ARROW, DO = get_token_kind(","), get_token_kind(";"), get_token_kind("."), get_token_kind("?."), get_token_kind("|"), get_token_kind("||"), get_token_kind("->"), get_token_kind("do")
	local EQUAL, UNEQUAL, RETURNS = get_token_kind("=="), get_token_kind("~="), get_token_kind("return")
	local CALL, METHOD_CALL, INDEX, ITEM, TABLE, TEXT = get_node_kind("Call"), get_node_kind("MethodCall"), get_node_kind("Index"), get_node_kind("Item"), get_node_kind("Table"), get_node_kind("String")
	local FUNCTION, RETURN, ANNOTATION, DECLARATION, COMPOUND = get_node_kind("Function"), get_node_kind("Return"), get_node_kind("Annotation"), get_node_kind("FunctionDecl"), get_node_kind("CompoundAssign")
	local BINARY, UNARY, TERNARY = get_node_kind("Binary"), get_node_kind("Unary"), get_node_kind("Ternary")
	local ARGS, KEY, VALUES, PARAMS, BODY, FUNC, RIGHT, NO = get_field("args"), get_field("key"), get_field("values"), get_field("params"), get_field("body"), get_field("func"), get_field("right"), get_field("no")
	local IS_BLOCK = { [BODY] = true, [get_field("orelse")] = true, [get_field("statements")] = true } --: is(IS_BLOCK, Set(Number))
	-- A "(" after these nodes would call them.
	local IS_CALLABLE = { [CALL] = true, [METHOD_CALL] = true, [INDEX] = true, [get_node_kind("Name")] = true, [get_node_kind("Paren")] = true } --: is(IS_CALLABLE, Set(Number))

	local wants = {
		semicolons = get_answer(style, "semicolons"), noted_semicolons = get_answer(style, "annotation semicolons"), separators = get_answer(style, "table separators"), sole = get_answer(style, "sole argument"), keys = get_answer(style, "keys"),
		functions = get_answer(style, "short functions"), lone = get_answer(style, "lone parameter"), empty = get_answer(style, "no parameters"), numbers = get_answer(style, "numbers"),
		compound = get_answer(style, "compound assignment"), comments = get_answer(style, "ends of comments"), mark = get_answer(style, "byte order mark"), line_end = get_answer(style, "line end"),
	}
	local strings, is_short = get_answer(style, "strings"), get_answer(style, "long strings") == "for escapes"
	local quote = strings == "double" and '"' or strings == "single" and "'" or nil
	-- The new text of tokens that are replaced independently of what is around them.
	local respelled_tokens = {} --: is(respelled_tokens, Map(Number, String))
	for choice, spellings in pairs({ ["and"] = { "and", "&&" }, ["or"] = { "or", "||" }, ["not"] = { "not", "!" }, unequal = { "~=", "!=" } }) do
		local wanted = get_answer(style, choice)
		for _, name in ipairs(spellings) do
			if wanted ~= "keep" and name ~= wanted then respelled_tokens[get_token_kind(name)] = " " .. wanted .. " " end
		end
	end

	return function(tree)
		--: is(tree, programs.FlatSyntaxTree)
		local source, kinds, ends, node_kind, node_from, node_to, node_parent, node_field = tree.source, tree.token_kind, tree.token_end, tree.node_kind, tree.node_start, tree.node_end, tree.node_parent, tree.node_field
		-- By the index of the token without white space. A token is removed by replacing it with a space, so that its neighbors don't
		-- become one token.
		local text_before, replacement_text, text_after, token = {}, {}, {}, {} --: is(text_before, Map(Number, String)); is(replacement_text, Map(Number, String)); is(text_after, Map(Number, String)); is(token, List(Number))
		local count, is_changed = 0, false
		-- Text around a node goes outside of what was already put around a part of it.
		local function insert_before(i, text)
			--: is(i, Number); is(text, String)
			--: returns()
			text_before[i], is_changed = text .. (text_before[i] or ""), true
		end
		local function insert_after(i, text)
			--: is(i, Number); is(text, String)
			--: returns()
			text_after[i], is_changed = (text_after[i] or "") .. text, true
		end
		local function replace_token(i, text)
			--: is(i, Number); is(text, String)
			--: returns()
			replacement_text[i], is_changed = text, true
		end
		local function get_kind(i)
			--: is(i, Number)
			--: returns(Number)
			return kinds[token[i] or 0] or 0
		end
		local function get_text(i)
			--: is(i, Number)
			--: returns(String)
			local token_index = token[i] or 0
			return source:sub((ends[token_index - 1] or 0) + 1, ends[token_index] or 0)
		end

		local open_nodes, last_element, first_token, last_token, item_count, last_item = {}, {}, {}, {}, {}, {}
		--: is(open_nodes, List(Number)); is(last_element, List(Number)); is(first_token, List(Number)); is(last_token, List(Number)); is(item_count, List(Number)); is(last_item, List(Number))
		local depth, next_node, nodes = 0, 1, #node_kind
		-- last_code_token: The last token that isn't a comment. callable_end_token, statement_end_token: The last token that ended
		-- something callable, or a statement.
		local last_code_token, callable_end_token, statement_end_token = 0, 0, 0
		-- semicolon_answer: The answer that applies here, inside or outside of annotations.
		local semicolon_answer, annotation_level = wants.semicolons, 0

		-- Returns false if something after the function would become a part of its value without the "end".
		local function can_drop_end(node)
			--: is(node, Number)
			--: returns(Boolean)
			while true do
				local parent, node_field_number = node_parent[node] or 0, node_field[node] or 0
				local kind = node_kind[parent] or 0
				if kind == BINARY and node_field_number == RIGHT or kind == UNARY or kind == TERNARY and node_field_number == NO then node = parent
				else return kind ~= BINARY and kind ~= TERNARY end
			end
		end

		-- Returns whether nothing, or only a semicolon, is between the body and the "end" at `to`. An arrow function can't contain that
		-- semicolon.
		local function is_end_after_body(body, to)
			--: is(body, Number); is(to, Number)
			--: returns(Boolean)
			return last_token[body] == to - 1 or last_token[body] == to - 2 and get_kind(to - 1) == SEMICOLON
		end
		local function remove_end(body, to)
			--: is(body, Number); is(to, Number)
			--: returns()
			local final = last_token[body] or 0
			if final == to - 2 then replace_token(to - 1, " ") end
			-- Removes a semicolon that was inserted in this run.
			local inserted_text = text_after[final]
			if inserted_text then text_after[final] = inserted_text:gsub(";$", "") end
			replace_token(to, " ")
		end
		local function respell_function(node)
			--: is(node, Number)
			--: returns()
			local from, to = first_token[node] or 0, last_token[node] or 0
			local own, body = get_kind(from), last_item[node] or 0
			local is_value = item_count[node] == 1 and node_kind[body] == RETURN and item_count[body] == 1
			local arrow = from
			if own == OPEN or node_field[node] == FUNC then return end
			local is_arrow = own == BAR or own == BARS or get_kind(from + 1) == ARROW
			if is_arrow then
				while get_kind(arrow) ~= ARROW do arrow = arrow + 1 end
				local has_do = get_kind(arrow + 1) == DO
				local return_at = first_token[body] or 0
				if wants.functions == "arrow" and has_do and is_value and can_drop_end(node) and return_at == arrow + 2 and is_end_after_body(body, to) then
					replace_token(arrow + 1, " ")
					replace_token(return_at, " ")
					remove_end(body, to)
				elseif wants.functions == "function" or wants.functions == "arrow" and has_do then
					if own == BARS then
						replace_token(from, " function()")
					elseif own == BAR then
						replace_token(from, " function(")
						local bar = arrow - 1
						while get_kind(bar) ~= BAR do bar = bar - 1 end
						replace_token(bar, ")")
					else
						insert_before(from, " function(")
						insert_after(from, ")")
					end
					replace_token(arrow, " ")
					if has_do then
						replace_token(arrow + 1, " ")
					else
						insert_before(first_token[body] or 0, " return ")
						insert_after(to, " end ")
					end
				elseif wants.lone == "bare" and own == BAR and arrow == from + 3 and get_kind(from + 1) ~= get_token_kind("...") then
					replace_token(from, " ")
					replace_token(from + 2, " ")
				elseif wants.lone == "bars" and own ~= BAR and own ~= BARS then
					insert_before(from, " |")
					insert_after(from, "|")
				elseif wants.empty == "||" and own == BAR and arrow == from + 2 then
					replace_token(from, " ||")
					replace_token(from + 1, " ")
				elseif wants.empty == "| |" and own == BARS then
					replace_token(from, " | |")
				end
			elseif wants.functions == "arrow" and is_value and can_drop_end(node) then
				local return_at = first_token[body] or 0
				if get_kind(return_at - 1) == CLOSE and get_kind(from + 1) == OPEN and is_end_after_body(body, to) then
					replace_token(from, " ")
					replace_token(from + 1, " |")
					replace_token(return_at - 1, "| ->")
					replace_token(return_at, " ")
					remove_end(body, to)
				end
			end
		end

		-- Call this when the next token is behind the innermost open node. kind: That of the next token.
		local function close_node(kind)
			--: is(kind, Number)
			--: returns()
			local node = open_nodes[depth] or 0
			last_token[node] = count
			depth = depth - 1
			local own, own_field = node_kind[node] or 0, node_field[node] or 0
			if IS_CALLABLE[own] then callable_end_token = last_code_token end
			if IS_BLOCK[own_field] then
				statement_end_token = last_code_token
				-- `x -> y` returns y without a `return`, and can't have a semicolon after it.
				local is_unsaid = own == RETURN and get_kind(first_token[node] or 0) ~= RETURNS
				if semicolon_answer == "always" and own ~= ANNOTATION and not is_unsaid and kind ~= SEMICOLON then insert_after(last_code_token, ";") end
			elseif own_field == ARGS and item_count[node_parent[node] or 0] == -1 then
				insert_after(count, ")")
			end
			if own == FUNCTION then respell_function(node) end
		end

		for token_index = 1, #kinds do
			local kind = kinds[token_index] or 0
			if kind ~= WHITESPACE and kind ~= MARKER then
				local from = (ends[token_index - 1] or 0) + 1
				if kind == CLOSED then
					while node_kind[open_nodes[depth] or 0] ~= ANNOTATION do close_node(kind) end
				else
					while depth > 1 and (node_to[open_nodes[depth] or 0] or 0) < from do close_node(kind) end
				end
				count = count + 1
				local i = count
				token[i] = token_index
				local is_comment = kind == COMMENT or kind == LONG_COMMENT
				if not is_comment and kind ~= CLOSED and kind ~= END then
					while next_node <= nodes and (node_from[next_node] == from or next_node == 1) do
						local node = next_node
						next_node = next_node + 1
						local parent, own_field = node_parent[node] or 0, node_field[node] or 0
						local above = node_kind[parent] or 0
						if own_field == ARGS and last_element[depth] ~= OPEN and last_element[depth] ~= COMMA then
							if wants.sole == "parentheses" then
								-- -1: Parentheses were inserted. The "(" goes right after the function, because at the start of a line it
								-- could begin a statement.
								item_count[parent] = -1
								insert_after(last_code_token, "(")
							end
						elseif above == FUNCTION and own_field == BODY or above == RETURN and own_field == VALUES or own_field == ARGS then
							item_count[parent], last_item[parent] = (item_count[parent] or 0) + 1, node
						end
						if depth > 0 then last_element[depth] = own_field end
						depth = depth + 1
						open_nodes[depth], last_element[depth], first_token[node], item_count[node], last_item[node] = node, 0, i, 0, 0
					end
				end
				local node = open_nodes[depth] or 0
				local holder, left = node_kind[node] or 0, last_element[depth] or 0
				if is_comment then
					if kind == COMMENT and wants.comments == "trimmed" and source:find("^[ \t\v\f\r]", ends[token_index]) then replace_token(i, (get_text(i):gsub("%s+$", ""))) end
				elseif kind == STRING then
					if quote then
						local text = change_quotes(get_text(i), quote)
						if text then replace_token(i, text) end
					end
				elseif kind == LONG_STRING and is_short then
					local inner = get_text(i):match("^%[=*%[(.*)%]=*%]$")
					if inner and not inner:find("[%c\\]") and not inner:find(quote or '"', 1, true) then replace_token(i, " " .. (quote or '"') .. inner .. (quote or '"')) end
				elseif kind == NUMBER then
					if wants.numbers ~= "keep" then
						local text = get_text(i)
						local wanted = lowercase_number(text, wants.numbers == "upper digits")
						if wanted ~= text then replace_token(i, wanted) end
					end
				elseif kind == MARK then
					if wants.mark == "none" then replace_token(i, "") end
				elseif kind == SEMICOLON and holder == TABLE then
					if wants.separators == "," then replace_token(i, ",") end
				elseif kind == COMMA and holder == TABLE then
					if wants.separators == ";" then replace_token(i, ";") end
				elseif kind == SEMICOLON then
					if semicolon_answer == "always" then
						if statement_end_token ~= last_code_token or statement_end_token == 0 or last_code_token ~= i - 1 then replace_token(i, " ") end
					elseif semicolon_answer == "needed" then
						local following = token_index + 1
						while kinds[following] == WHITESPACE or kinds[following] == MARKER or kinds[following] == COMMENT or kinds[following] == LONG_COMMENT do following = following + 1 end
						if kinds[following] ~= OPEN or callable_end_token ~= last_code_token or statement_end_token ~= last_code_token then replace_token(i, " ") end
					end
				elseif respelled_tokens[kind] and not (kind == BARS and holder == FUNCTION) and not (kind == UNEQUAL and holder == COMPOUND) then
					replace_token(i, respelled_tokens[kind] or "")
				elseif kind == EQUAL and holder == COMPOUND then
					if wants.compound == "=" then replace_token(i, "=") end
				elseif kind == CLOSE and wants.sole == "bare" and left == ARGS and item_count[node] == 1 then
					local own = last_item[node] or 0
					if (node_kind[own] == TEXT or node_kind[own] == TABLE) and last_token[own] == i - 1 and get_kind((first_token[own] or 0) - 1) == OPEN then
						replace_token((first_token[own] or 0) - 1, " ")
						replace_token(i, " ")
					end
				elseif kind == CLOSE_BRACKET and wants.keys == "names" and (holder == INDEX or holder == ITEM) and get_kind(i - 1) == STRING and get_kind(i - 2) == OPEN_BRACKET then
					local name = get_text(i - 1):match("^.([%a_\128-\255][%w_\128-\255]*).$")
					if name and not grammar.keywords[name] then
						replace_token(i - 2, holder == INDEX and get_kind(i - 3) ~= SAFE and "." or " ")
						replace_token(i - 1, name)
						replace_token(i, " ")
					end
				elseif holder == TEXT and wants.keys == "brackets" and kind ~= LONG_STRING and node_field[node] == KEY then
					local above = node_parent[node] or 0
					local outer = above
					while node_kind[outer] == INDEX do outer = node_parent[outer] or 0 end
					if node_kind[above] == ITEM or node_kind[outer] ~= DECLARATION or node_field[above] == FUNC then
						replace_token(i, '["' .. get_text(i) .. '"]')
						if get_kind(i - 1) == PERIOD then replace_token(i - 1, " ") end
					end
				end
				if (kind == LONG_STRING or kind == LONG_COMMENT or kind == STRING) and source:find("[\r\n]", from) then
					local text = replacement_text[i] or get_text(i)
					local plain = text:gsub("\r\n", "\n"):gsub("\n\r", "\n"):gsub("\r", "\n")
					if wants.line_end ~= "line feed" then plain = plain:gsub("\n", "\r\n") end
					if plain ~= text then replace_token(i, plain) end
				end
				last_element[depth] = is_comment and left or kind
				if kind == OPENED then
					annotation_level, semicolon_answer = annotation_level + 1, wants.noted_semicolons
				elseif kind == CLOSED then
					close_node(kind)
					annotation_level = annotation_level - 1
					if annotation_level == 0 then semicolon_answer = wants.semicolons end
				end
				if not is_comment then last_code_token = i end
			end
		end
		local edits_to_apply = {} --: is(edits_to_apply, List(edits.Edit))
		if not is_changed then return edits_to_apply end
		for i = 1, count do
			local text = replacement_text[i]
			if text or text_before[i] or text_after[i] then
				local token_index = token[i] or 0
				edits_to_apply[#edits_to_apply + 1] = { from_byte = ends[token_index - 1] or 0, to_byte = ends[token_index] or 0, replacement = (text_before[i] or "") .. (text or get_text(i)) .. (text_after[i] or "") }
			end
		end
		return edits_to_apply
	end
end

return M
